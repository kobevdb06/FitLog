import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/calc/deload.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/db/models.dart';
import 'package:fitlog/core/security/secret_store.dart';
import 'package:fitlog/features/workout/presentation/active_workout_screen.dart';
import 'package:fitlog/features/workout/presentation/rest_timer_bar.dart';
import 'package:fitlog/features/workout/presentation/workout_summary_screen.dart';
import 'package:fitlog/core/widgets/numeric_keypad.dart';
import 'package:fitlog/core/widgets/reorderable_cards.dart';
import 'package:fitlog/features/workout/presentation/workout_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Checking a set off runs a chain of awaits (database write, record check,
/// haptic feedback with its own delays, then the timer), so the test clock has
/// to be advanced a few times before the result is visible.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late String workoutId;
  late String setId;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();

    await db
        .into(db.exercisesTable)
        .insert(
          ExercisesTableCompanion.insert(
            id: 'ex-bench',
            name: 'Barbell Bench Press',
            primaryMuscle: 'borst',
            category: 'barbell',
            createdAt: DateTime.now().millisecondsSinceEpoch,
          ),
        );

    workoutId = await db.workoutsDao.startWorkout(
      name: 'Push',
      defaultRestSeconds: 90,
    );
    final created = await db.workoutsDao.addExercises(workoutId, [
      'ex-bench',
    ], defaultRestSeconds: 90);
    final detail = await db.workoutsDao.getWorkoutDetail(workoutId);
    setId = detail!.exercises.single.sets.single.id;
    expect(created, hasLength(1));

    await db.workoutsDao.updateSet(
      setId,
      weightKg: const Value(100),
      reps: const Value(5),
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<ProviderContainer> pumpScreen(WidgetTester tester) async {
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        // Keeps the key manager off the platform channels.
        secretStoreProvider.overrideWithValue(InMemorySecretStore()),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      wrapWithContainer(container, const ActiveWorkoutScreen()),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    return container;
  }

  /// The summary of the session that setUp started, once it is finished.
  ///
  /// On a tall view on purpose: the summary is a list, so a question below the
  /// fold is never built and "not found" would prove nothing.
  Future<void> pumpSummary(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1100, 3600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await db.workoutsDao.finishWorkout(workoutId, discardPending: false);
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        secretStoreProvider.overrideWithValue(InMemorySecretStore()),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      wrapWithContainer(container, WorkoutSummaryScreen(workoutId: workoutId)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('the session shows its exercise and set row', (tester) async {
    await pumpScreen(tester);

    expect(find.text('Push'), findsOneWidget);
    expect(find.text('Barbell Bench Press'), findsOneWidget);
    expect(find.byType(SetRow), findsOneWidget);
    // Column headers of the set table.
    expect(find.text('Vorige'), findsOneWidget);
    expect(find.text('Keer'), findsOneWidget);
  });

  group('een set wegvegen (DECISIONS 280)', () {
    // The row lies next to the cells you tap and scroll all the time, and a
    // swipe took it at once: no question, no way back.
    testWidgets('kan ongedaan gemaakt worden, op dezelfde plek', (
      tester,
    ) async {
      final detail = await db.workoutsDao.getWorkoutDetail(workoutId);
      final exercise = detail!.exercises.single.workoutExercise.id;
      await db.workoutsDao.addSet(exercise, weightKg: 105, reps: 5);
      await pumpScreen(tester);
      expect(find.byType(SetRow), findsNWidgets(2));

      await tester.drag(find.byType(SetRow).first, const Offset(-600, 0));
      await tester.pump();
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(find.byType(SetRow), findsOneWidget);
      expect(find.text('Set verwijderd'), findsOneWidget);
      // The bar slides in first.
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      await tester.tap(find.text('Zet terug'));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.byType(SetRow), findsNWidgets(2));

      final sets = (await db.workoutsDao.getWorkoutDetail(workoutId))!
          .exercises
          .single
          .sets;
      expect(sets, hasLength(2));
      expect(sets.first.weightKg, 100, reason: 'back in its own place');
      expect(sets.map((s) => s.sortOrder), [0, 1]);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('en ook zonder vegen, in het venster van het settype', (
      tester,
    ) async {
      await pumpScreen(tester);

      await tester.tap(find.text('1').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Set verwijderen'), findsOneWidget);

      await tester.tap(find.text('Set verwijderen'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        (await db.workoutsDao.getWorkoutDetail(workoutId))!
            .exercises
            .single
            .sets,
        isEmpty,
      );
      expect(find.text('Set verwijderd'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });

  testWidgets('a cell stays on one line, with RPE on, on 360 dp at 1,4', (
    tester,
  ) async {
    // About 43 dp a cell is left, and "102,5" needs about 58 at 1,4: it
    // broke in two and the bottom half was cut off (DECISIONS 289).
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(trackRpe: Value(true)),
    );
    final set = (await db.workoutsDao.getWorkoutDetail(workoutId))!
        .exercises
        .single
        .sets
        .single;
    await db.workoutsDao.updateSet(set.id, weightKg: const Value(102.5));
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpScreen(tester);

    final cell = tester.renderObject<RenderParagraph>(find.text('102,5'));
    // The whole number gets the room it needs, on one line.
    expect(
      cell.size.width,
      greaterThanOrEqualTo(cell.getMaxIntrinsicWidth(double.infinity) - 0.5),
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('checking a set off writes it and starts the rest timer', (
    tester,
  ) async {
    // One more to come: after the last set there is no rest (DECISIONS 385).
    final exercise = (await db.workoutsDao.getWorkoutDetail(workoutId))!
        .exercises
        .single;
    await db.workoutsDao.addSet(exercise.workoutExercise.id);
    final container = await pumpScreen(tester);

    expect(container.read(restTimerProvider).isActive, isFalse);

    await tester.tap(find.bySemanticsLabel('Set afvinken').first);
    await settle(tester);

    final stored = await db.workoutsDao.getSet(setId);
    expect(stored!.isCompleted, isTrue);
    expect(stored.completedAt, isNotNull);

    final timer = container.read(restTimerProvider);
    expect(timer.isActive, isTrue);
    expect(timer.totalSeconds, 90);
    expect(timer.exerciseName, 'Barbell Bench Press');

    await tester.pump();
    expect(find.byType(RestTimerBar), findsOneWidget);
  });

  testWidgets('checking a set off records the first personal records', (
    tester,
  ) async {
    await pumpScreen(tester);

    await tester.tap(find.bySemanticsLabel('Set afvinken'));
    await settle(tester);

    final records = await db.recordsDao.recordsForExercise('ex-bench');
    expect(records, hasLength(4));
    expect(records.map((r) => PrType.fromWire(r.recordType)).toSet(), {
      PrType.maxWeight,
      PrType.est1rm,
      PrType.maxSetVolume,
      PrType.maxReps,
    });
  });

  testWidgets('a second tap marks the set as skipped', (tester) async {
    await pumpScreen(tester);

    await tester.tap(find.bySemanticsLabel('Set afvinken'));
    await settle(tester);
    expect((await db.workoutsDao.getSet(setId))!.isCompleted, isTrue);

    await tester.tap(find.bySemanticsLabel('Set voltooid'));
    await settle(tester);

    final stored = await db.workoutsDao.getSet(setId);
    expect(stored!.isCompleted, isFalse);
    expect(stored.completedAt, isNull);
    expect(stored.isSkipped, isTrue);

    // The values themselves survive, so a third tap loses nothing.
    expect(stored.weightKg, 100);
    expect(stored.reps, 5);

    // And the button says so: a cross where the tick was.
    expect(find.bySemanticsLabel('Set overgeslagen'), findsOneWidget);
    expect(find.byIcon(Icons.close), findsOneWidget);
  });

  testWidgets('a third tap brings the set back to empty', (tester) async {
    await pumpScreen(tester);

    await tester.tap(find.bySemanticsLabel('Set afvinken'));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Set voltooid'));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Set overgeslagen'));
    await settle(tester);

    final stored = await db.workoutsDao.getSet(setId);
    expect(stored!.isCompleted, isFalse);
    expect(stored.isSkipped, isFalse);
    expect(find.bySemanticsLabel('Set afvinken'), findsOneWidget);
  });

  testWidgets('a long press clears a checked set in one gesture', (
    tester,
  ) async {
    await pumpScreen(tester);

    await tester.tap(find.bySemanticsLabel('Set afvinken'));
    await settle(tester);

    await tester.longPress(find.bySemanticsLabel('Set voltooid'));
    await settle(tester);

    final stored = await db.workoutsDao.getSet(setId);
    expect(stored!.isCompleted, isFalse);
    expect(stored.isSkipped, isFalse, reason: 'niet via geskipt eromheen');
    expect(stored.weightKg, 100);
  });

  testWidgets('a long press clears a skipped set too', (tester) async {
    await pumpScreen(tester);

    await tester.tap(find.bySemanticsLabel('Set afvinken'));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Set voltooid'));
    await settle(tester);

    await tester.longPress(find.bySemanticsLabel('Set overgeslagen'));
    await settle(tester);

    expect((await db.workoutsDao.getSet(setId))!.isSkipped, isFalse);
  });

  testWidgets('the previous column says which set was skipped last time', (
    tester,
  ) async {
    // A finished session where the one set was deliberately left out.
    await db
        .into(db.workoutsTable)
        .insert(
          WorkoutsTableCompanion.insert(
            id: 'w-old',
            name: 'Push',
            startedAt: 1000,
            endedAt: const Value(2000),
          ),
        );
    await db
        .into(db.workoutExercisesTable)
        .insert(
          WorkoutExercisesTableCompanion.insert(
            id: 'we-old',
            workoutId: 'w-old',
            exerciseId: 'ex-bench',
            sortOrder: 0,
          ),
        );
    await db
        .into(db.workoutSetsTable)
        .insert(
          WorkoutSetsTableCompanion.insert(
            id: 's-old',
            workoutExerciseId: 'we-old',
            sortOrder: 0,
            isSkipped: const Value(true),
          ),
        );

    await pumpScreen(tester);

    // Not a dash, which would read as "no data": last time you left it out.
    expect(find.text('Overgeslagen'), findsOneWidget);
  });

  group('the note line', () {
    Future<String> exerciseRow() async =>
        (await db.workoutsDao.getWorkoutDetail(workoutId))!
            .exercises
            .single
            .workoutExercise
            .id;

    testWidgets('is not there without a note', (tester) async {
      await pumpScreen(tester);

      expect(find.text('Notitie toevoegen'), findsNothing);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('shows the note of this session', (tester) async {
      await db.workoutsDao.updateWorkoutExercise(
        await exerciseRow(),
        notes: const Value('Stang laag'),
      );
      await pumpScreen(tester);

      expect(find.text('Stang laag'), findsOneWidget);
    });

    testWidgets("and last time's, as a hint", (tester) async {
      await db
          .into(db.workoutsTable)
          .insert(
            WorkoutsTableCompanion.insert(
              id: 'w-old',
              name: 'Push',
              startedAt: 1000,
              endedAt: const Value(2000),
            ),
          );
      await db
          .into(db.workoutExercisesTable)
          .insert(
            WorkoutExercisesTableCompanion.insert(
              id: 'we-old',
              workoutId: 'w-old',
              exerciseId: 'ex-bench',
              sortOrder: 0,
              notes: const Value('Smalle greep'),
            ),
          );
      await pumpScreen(tester);

      expect(find.text('Smalle greep'), findsOneWidget);
    });

    testWidgets('one written from the menu shows up on the card', (
      tester,
    ) async {
      await pumpScreen(tester);

      // The exercise's menu, not the workout's in the app bar.
      final cardMenu = find
          .byTooltip('Menu tonen')
          .evaluate()
          .firstWhere(
            (element) =>
                element.findAncestorWidgetOfExactType<AppBar>() == null,
          );
      await tester.tap(find.byElementPredicate((e) => e == cardMenu));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Notitie'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Diep zakken');
      await tester.tap(find.text('Opslaan'));
      await tester.pumpAndSettle();

      // The dialog is gone; this is the card.
      expect(find.text('Diep zakken'), findsOneWidget);
    });

    testWidgets('emptied while typing, it stays until you leave it', (
      tester,
    ) async {
      await db.workoutsDao.updateWorkoutExercise(
        await exerciseRow(),
        notes: const Value('Stang laag'),
      );
      await pumpScreen(tester);

      await tester.tap(find.text('Stang laag'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), '');
      await settle(tester);
      expect(
        find.byType(TextField),
        findsOneWidget,
        reason: 'nog aan het typen',
      );

      FocusManager.instance.primaryFocus?.unfocus();
      await settle(tester);
      expect(find.byType(TextField), findsNothing);
    });
  });

  testWidgets('a timed exercise asks for a time instead of kilograms', (
    tester,
  ) async {
    await db
        .into(db.exercisesTable)
        .insert(
          ExercisesTableCompanion.insert(
            id: 'ex-plank',
            name: 'Plank',
            primaryMuscle: 'core',
            category: 'duration',
            createdAt: DateTime.now().millisecondsSinceEpoch,
          ),
        );
    await db.workoutsDao.addExercises(workoutId, [
      'ex-plank',
    ], defaultRestSeconds: 90);

    await pumpScreen(tester);

    // The bench press still has its own two columns...
    expect(find.text('Kg'), findsOneWidget);
    expect(find.text('Keer'), findsOneWidget);
    // ...and the plank asks for seconds instead.
    await tester.tap(find.text('Plank'));
    await tester.pumpAndSettle();
    expect(find.text('Tijd'), findsOneWidget);
    expect(find.text('Kg'), findsNothing);
  });

  testWidgets('a swiped set is gone', (tester) async {
    await pumpScreen(tester);

    await tester.drag(find.byType(SetRow), const Offset(-500, 0));
    await tester.pumpAndSettle();

    expect(find.byType(SetRow), findsNothing);
    expect(await db.workoutsDao.getSet(setId), isNull);
  });

  testWidgets('changing the type changes what the set asks for', (
    tester,
  ) async {
    await pumpScreen(tester);
    expect(find.text('Kg'), findsOneWidget);
    expect(find.text('Tijd'), findsNothing);

    // The same call the "Type wijzigen" menu makes.
    await db.exercisesDao.setCategory(
      'ex-bench',
      const CategoryChoice(ExerciseCategory.duration),
    );
    await settle(tester);

    expect(find.text('Tijd'), findsOneWidget);
    final row = await db.exercisesDao.getById('ex-bench');
    expect(
      row!.categoryOverridden,
      isTrue,
      reason: 'een cataloguscorrectie mag dit niet terugdraaien',
    );
  });

  testWidgets('tapping the exercise name shows it without leaving the '
      'workout', (tester) async {
    await pumpScreen(tester);

    await tester.tap(find.text('Barbell Bench Press'));
    await tester.pumpAndSettle();

    // The sheet, over the session - not the four-tab exercise page.
    expect(find.text('Records en grafieken'), findsOneWidget);
    expect(
      find.byType(SetRow),
      findsOneWidget,
      reason: 'de sessie staat er nog',
    );
  });

  group('tapping the previous column', () {
    /// A finished session of the bench press to compare against.
    Future<void> lastTime({double weightKg = 80, int reps = 8}) async {
      await db
          .into(db.workoutsTable)
          .insert(
            WorkoutsTableCompanion.insert(
              id: 'w-old',
              name: 'Push',
              startedAt: 1000,
              endedAt: const Value(2000),
            ),
          );
      await db
          .into(db.workoutExercisesTable)
          .insert(
            WorkoutExercisesTableCompanion.insert(
              id: 'we-old',
              workoutId: 'w-old',
              exerciseId: 'ex-bench',
              sortOrder: 0,
            ),
          );
      await db
          .into(db.workoutSetsTable)
          .insert(
            WorkoutSetsTableCompanion.insert(
              id: 's-old',
              workoutExerciseId: 'we-old',
              sortOrder: 0,
              weightKg: Value(weightKg),
              reps: Value(reps),
              isCompleted: const Value(true),
            ),
          );
    }

    testWidgets('puts those numbers in the row', (tester) async {
      await lastTime();
      // Start this set empty, so the copy is the only thing that could fill it.
      await db.workoutsDao.updateSet(
        setId,
        weightKg: const Value(null),
        reps: const Value(null),
      );
      await pumpScreen(tester);

      await tester.tap(find.text('80 × 8'));
      await settle(tester);

      final stored = await db.workoutsDao.getSet(setId);
      expect(stored!.weightKg, 80);
      expect(stored.reps, 8);
      expect(stored.isCompleted, isFalse, reason: 'invullen is niet afvinken');
    });

    testWidgets('does nothing when there is nothing to take', (tester) async {
      await pumpScreen(tester);

      await tester.tap(find.text('-').first);
      await settle(tester);

      // Untouched: the set still holds what it held.
      final stored = await db.workoutsDao.getSet(setId);
      expect(stored!.weightKg, 100);
      expect(stored.reps, 5);
    });
  });

  group('the keypad arriving and leaving', () {
    testWidgets('it slides in rather than appearing', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text('100').first);
      await tester.pump();

      // A frame in, it is on its way but not yet in place.
      await tester.pump(const Duration(milliseconds: 60));
      final moving = tester.widget<SlideTransition>(
        find
            .ancestor(
              of: find.byType(NumericKeypad),
              matching: find.byType(SlideTransition),
            )
            .first,
      );
      expect(moving.position.value.dy, greaterThan(0));
      expect(moving.position.value.dy, lessThan(1));

      await tester.pumpAndSettle();
      final settled = tester.widget<SlideTransition>(
        find
            .ancestor(
              of: find.byType(NumericKeypad),
              matching: find.byType(SlideTransition),
            )
            .first,
      );
      expect(settled.position.value.dy, 0, reason: 'aangekomen');
    });

    testWidgets('a flick down on the handle puts it away', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text('100').first);
      await tester.pumpAndSettle();

      await tester.fling(
        find.bySemanticsLabel('Toetsenblok sluiten'),
        const Offset(0, 200),
        800,
      );
      await tester.pumpAndSettle();

      expect(find.byType(NumericKeypad), findsNothing);
    });

    testWidgets('a swipe down over the keys puts it away, and types nothing', (
      tester,
    ) async {
      await pumpScreen(tester);
      await tester.tap(find.text('100').first);
      await tester.pumpAndSettle();

      await tester.drag(find.text('2').last, const Offset(0, 90));
      await tester.pumpAndSettle();

      expect(find.byType(NumericKeypad), findsNothing);
      expect((await db.workoutsDao.getSet(setId))!.weightKg, 100);
    });

    testWidgets('a finger that slips a little on a key does not', (
      tester,
    ) async {
      await pumpScreen(tester);
      await tester.tap(find.text('100').first);
      await tester.pumpAndSettle();

      await tester.drag(find.text('2').last, const Offset(0, 26));
      await tester.pumpAndSettle();

      expect(find.byType(NumericKeypad), findsOneWidget);
    });

    testWidgets('a tap beside it puts it away', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text('100').first);
      await tester.pumpAndSettle();

      // The words above the columns: nothing there listens to a tap.
      await tester.tap(find.text('Vorige').first);
      await tester.pumpAndSettle();

      expect(find.byType(NumericKeypad), findsNothing);
    });

    testWidgets('a tap on another number moves it there', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text('100').first);
      await tester.pumpAndSettle();
      expect(find.text(KeypadFieldKind.weight.label), findsOneWidget);

      await tester.tap(find.text('5').first);
      await tester.pumpAndSettle();

      expect(find.byType(NumericKeypad), findsOneWidget);
      expect(
        tester.widget<NumericKeypad>(find.byType(NumericKeypad)).kind,
        KeypadFieldKind.reps,
      );
    });

    testWidgets('a weight no plates make stays as it was typed', (
      tester,
    ) async {
      await (db.update(db.workoutSetsTable)..where((t) => t.id.equals(setId)))
          .write(const WorkoutSetsTableCompanion(weightKg: Value(10.3)));
      await pumpScreen(tester);

      expect(find.text('10,3'), findsOneWidget);
      await tester.tap(find.text('10,3'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<NumericKeypad>(find.byType(NumericKeypad)).value.text,
        '10,3',
      );
    });

    testWidgets('scrolling the sets leaves it open', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text('100').first);
      await tester.pumpAndSettle();

      await tester.drag(find.text('Vorige').first, const Offset(0, -60));
      await tester.pumpAndSettle();

      expect(find.byType(NumericKeypad), findsOneWidget);
    });

    testWidgets('a flick up on the handle does not', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text('100').first);
      await tester.pumpAndSettle();

      await tester.fling(
        find.bySemanticsLabel('Toetsenblok sluiten'),
        const Offset(0, -200),
        800,
      );
      await tester.pumpAndSettle();

      expect(find.byType(NumericKeypad), findsOneWidget);
    });
  });

  group('the set you are typing in', () {
    /// Ten sets of 100 to 109 kg on a phone-sized view: most of them start
    /// out where the pad is about to come up.
    Future<void> tenSets(WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final detail = await db.workoutsDao.getWorkoutDetail(workoutId);
      final exercise = detail!.exercises.single.workoutExercise.id;
      for (var kg = 101; kg <= 109; kg++) {
        await db.workoutsDao.addSet(exercise, weightKg: kg.toDouble(), reps: 5);
      }
      await pumpScreen(tester);
    }

    Finder weightCell(int kg) =>
        find.descendant(of: find.byType(SetRow), matching: find.text('$kg'));

    /// The heaviest set whose weight is on screen before the pad arrives.
    int lowestOnScreen(WidgetTester tester) => [
      for (var kg = 100; kg <= 109; kg++)
        if (weightCell(kg).evaluate().isNotEmpty &&
            tester.getRect(weightCell(kg)).bottom <= 640)
          kg,
    ].last;

    double padTop(WidgetTester tester) =>
        tester.getRect(find.byType(NumericKeypad)).top;

    testWidgets('comes up above the pad when you tap it low on the screen', (
      tester,
    ) async {
      await tenSets(tester);
      final kg = lowestOnScreen(tester);
      expect(
        kg,
        greaterThan(102),
        reason: 'onderaan het scherm, niet bovenaan',
      );

      await tester.tap(weightCell(kg));
      await tester.pumpAndSettle();

      expect(
        tester.getRect(weightCell(kg)).bottom,
        lessThanOrEqualTo(padTop(tester) + 0.5),
      );
    });

    testWidgets('and so does the next one, reached with the next key', (
      tester,
    ) async {
      await tenSets(tester);
      final kg = lowestOnScreen(tester);
      await tester.tap(weightCell(kg));
      await tester.pumpAndSettle();

      // Weight, reps, then the weight of the set below.
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.bySemanticsLabel('Volgend veld'));
        await tester.pumpAndSettle();
      }

      expect(
        tester.getRect(weightCell(kg + 1)).bottom,
        lessThanOrEqualTo(padTop(tester) + 0.5),
      );
    });

    testWidgets('and the pad says which set and which exercise it is', (
      tester,
    ) async {
      await tenSets(tester);
      await tester.tap(weightCell(103));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(NumericKeypad),
          matching: find.text('Set 4, Barbell Bench Press'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(NumericKeypad),
          matching: find.text('Gewicht'),
        ),
        findsOneWidget,
        reason: 'wat je typt, staat er nog',
      );
    });

    testWidgets('a warm-up is called one', (tester) async {
      await db.workoutsDao.updateSet(
        setId,
        setType: Value(SetType.warmup.wire),
      );
      await pumpScreen(tester);
      await tester.tap(find.text('100').first);
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(NumericKeypad),
          matching: find.text('Warming-up, Barbell Bench Press'),
        ),
        findsOneWidget,
      );
    });
  });

  group('scoring a set', () {
    Future<void> withRpeOn(WidgetTester tester) async {
      await db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(trackRpe: Value(true)),
      );
      await pumpScreen(tester);
    }

    testWidgets('the column asks how many reps were left, not for a number', (
      tester,
    ) async {
      await withRpeOn(tester);

      await tester.tap(find.text('-').last);
      await tester.pumpAndSettle();

      expect(find.text('Hoeveel had je er nog gekund?'), findsOneWidget);
      expect(
        find.byType(NumericKeypad),
        findsNothing,
        reason: 'geen cijferblok',
      );
    });

    testWidgets('choosing two in reserve stores an eight', (tester) async {
      await withRpeOn(tester);
      await tester.tap(find.text('-').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Nog 2 reps'));
      await settle(tester);

      expect((await db.workoutsDao.getSet(setId))!.rpe, 8);
    });

    testWidgets('everything below six is one choice', (tester) async {
      await withRpeOn(tester);
      await tester.tap(find.text('-').last);
      await tester.pumpAndSettle();

      // Nobody can tell four reps in reserve from six, so there is no 5.
      expect(find.text('Nog veel'), findsOneWidget);
      expect(find.text('≤6'), findsOneWidget);

      await tester.tap(find.text('Nog veel'));
      await settle(tester);

      expect((await db.workoutsDao.getSet(setId))!.rpe, 6);
    });

    testWidgets('and a score can be taken off again', (tester) async {
      await db.workoutsDao.updateSet(setId, rpe: const Value(9));
      await withRpeOn(tester);

      await tester.tap(find.text('9'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Geen cijfer'));
      await settle(tester);

      expect((await db.workoutsDao.getSet(setId))!.rpe, isNull);
    });
  });

  group('room for the previous column', () {
    testWidgets('the RPE column takes a sliver, not an equal share', (
      tester,
    ) async {
      await db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(trackRpe: Value(true)),
      );
      await pumpScreen(tester);

      final rpe = tester.getSize(
        find
            .ancestor(of: find.text('RPE'), matching: find.byType(SizedBox))
            .first,
      );
      final reps = tester.getSize(
        find
            .ancestor(of: find.text('Keer'), matching: find.byType(Expanded))
            .first,
      );

      expect(rpe.width, kRpeColumnWidth);
      expect(
        rpe.width,
        lessThan(reps.width),
        reason: 'een 8 heeft minder plek nodig dan 102,5',
      );
    });

    testWidgets('so the previous column keeps its width with RPE on', (
      tester,
    ) async {
      double previousWidth() => tester
          .getSize(
            find
                .ancestor(
                  of: find.text('Vorige'),
                  matching: find.byType(Expanded),
                )
                .first,
          )
          .width;

      await pumpScreen(tester);
      final without = previousWidth();

      await db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(trackRpe: Value(true)),
      );
      await settle(tester);
      final with_ = previousWidth();

      // It used to lose a third of its width to the new column and start
      // cutting off what you did last time.
      expect(with_, greaterThan(without * 0.9));
    });

    testWidgets('and the RPE cell suggests nothing from last time', (
      tester,
    ) async {
      // How hard a set felt is about this set. Showing last session's number
      // in grey would look like a value that ticking the set off would use,
      // and nothing uses it.
      await db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(trackRpe: Value(true)),
      );
      await pumpScreen(tester);

      expect(find.text('RPE'), findsOneWidget);
      expect((await db.workoutsDao.getSet(setId))!.rpe, isNull);
    });
  });

  testWidgets('with RPE on, the summary stops asking how heavy it was', (
    tester,
  ) async {
    // Both questions ask the same thing, and the recovery estimate listens to
    // the per-set answer. Asking anyway would be asking twice and using one.
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(trackRpe: Value(true)),
    );
    await pumpSummary(tester);

    expect(find.text('Hoe zwaar was het?'), findsNothing);
  });

  testWidgets('without it, the question is still there', (tester) async {
    await pumpSummary(tester);

    expect(find.text('Hoe zwaar was het?'), findsOneWidget);
  });

  group('the plate calculator from the pad', () {
    testWidgets('is offered on the weight of a barbell exercise', (
      tester,
    ) async {
      await pumpScreen(tester);
      await tester.tap(find.text('100').first);
      await tester.pumpAndSettle();

      expect(find.byTooltip('Schijven berekenen'), findsOneWidget);
    });

    testWidgets('but not on the reps', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text('5').first);
      await tester.pumpAndSettle();

      expect(find.byTooltip('Schijven berekenen'), findsNothing);
    });

    testWidgets('and not where there is no bar to load', (tester) async {
      // A dumbbell has no bar to take off the total.
      await db.exercisesDao.setCategory(
        'ex-bench',
        const CategoryChoice(ExerciseCategory.dumbbell),
      );
      await pumpScreen(tester);
      await tester.tap(find.text('100').first);
      await tester.pumpAndSettle();

      expect(find.byTooltip('Schijven berekenen'), findsNothing);
    });

    testWidgets('it opens on the number you typed', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text('100').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Leegmaken'));
      await tester.pumpAndSettle();
      for (final digit in ['6', '0']) {
        await tester.tap(find.text(digit));
        await tester.pumpAndSettle();
      }

      await tester.tap(find.byTooltip('Schijven berekenen'));
      await tester.pumpAndSettle();

      expect(find.text('Schijvenberekening'), findsOneWidget);
      // The number you typed, not a guess from the heaviest set.
      expect(find.textContaining('60'), findsWidgets);
    });
  });

  group("the exercise's menu", () {
    Future<void> openMenu(WidgetTester tester) async {
      // Tall enough for every item without the menu scrolling.
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpScreen(tester);

      // The exercise's menu, not the workout's in the app bar.
      final cardMenu = find
          .byTooltip('Menu tonen')
          .evaluate()
          .firstWhere(
            (element) =>
                element.findAncestorWidgetOfExactType<AppBar>() == null,
          );
      await tester.tap(find.byElementPredicate((e) => e == cardMenu));
      await tester.pumpAndSettle();
    }

    testWidgets('has no plate calculator: the pad offers it', (tester) async {
      await openMenu(tester);

      expect(find.text('Rusttimer instellen'), findsOneWidget);
      expect(find.text('Schijvenberekening'), findsNothing);
    });

    testWidgets('offers a warm-up only where there is a weight to warm up to', (
      tester,
    ) async {
      await db.exercisesDao.setCategory(
        'ex-bench',
        const CategoryChoice(ExerciseCategory.bodyweight),
      );
      await openMenu(tester);
      await tester.tap(find.text('Meer opties'));
      await tester.pumpAndSettle();

      expect(find.text('Sets overnemen'), findsOneWidget);
      expect(find.text('Warming-up berekenen'), findsNothing);
    });

    testWidgets('met een poging erin staat er geen tweede manier om er een te '
        'maken', (tester) async {
      await (db.update(db.workoutSetsTable)..where((t) => t.id.equals(setId)))
          .write(const WorkoutSetsTableCompanion(isAttempt: Value(true)));
      await openMenu(tester);

      expect(find.text('Poging niet gelukt'), findsNothing);
      expect(find.text('Poging afbreken'), findsNothing);
      await tester.tap(find.text('Meer opties'));
      await tester.pumpAndSettle();
      expect(find.text('Omzetten naar PR-poging'), findsNothing);
      expect(find.text('Eén arm per keer'), findsNothing);
      expect(find.text('Terug naar gewone oefening'), findsOneWidget);
    });

    testWidgets('what you need often first, the rest under Meer opties', (
      tester,
    ) async {
      await openMenu(tester);
      List<double> tops(List<String> labels) => [
        for (final label in labels) tester.getRect(find.text(label)).top,
      ];

      final short = tops([
        'Oefening vervangen',
        'Notitie',
        'Rusttimer instellen',
        'Oefening overslaan',
        'Meer opties',
        'Verwijderen',
      ]);
      expect(short, orderedEquals([...short]..sort()));
      // A line before what throws it away.
      final line = tester.getRect(find.byType(PopupMenuDivider)).top;
      expect(line, greaterThan(short[4]));
      expect(line, lessThan(short[5]));
      expect(find.text('Superset maken'), findsNothing);

      await tester.tap(find.text('Meer opties'));
      await tester.pumpAndSettle();
      final rest = tops([
        'Meer opties',
        'Warming-up berekenen',
        'Sets overnemen',
        'Superset maken',
        'Eén arm per keer',
        'Omzetten naar PR-poging',
      ]);
      expect(rest, orderedEquals([...rest]..sort()));
      expect(find.text('Verwijderen'), findsNothing);

      // And back to the short one.
      await tester.tap(find.text('Meer opties'));
      await tester.pumpAndSettle();
      expect(find.text('Verwijderen'), findsOneWidget);
    });
  });

  group('een poging op een record (DECISIONS 365)', () {
    /// The set of setUp as an attempt at 102,5 kg, after one warm-up.
    Future<void> ladder({bool warmedUp = true}) async {
      final exercise = (await db.workoutsDao.getWorkoutDetail(workoutId))!
          .exercises
          .single
          .workoutExercise;
      await (db.update(
        db.workoutSetsTable,
      )..where((t) => t.id.equals(setId))).write(
        const WorkoutSetsTableCompanion(
          isAttempt: Value(true),
          weightKg: Value(102.5),
          reps: Value(1),
        ),
      );
      await db.workoutsDao.prependWarmupSets(exercise.id, [
        (weightKg: 90, reps: 1),
      ]);
      if (!warmedUp) return;
      final warmup = (await db.workoutsDao.getWorkoutDetail(workoutId))!
          .exercises
          .single
          .sets
          .first;
      await db.workoutsDao.updateSet(warmup.id, isCompleted: const Value(true));
    }

    Future<WorkoutSetRow> stored() async =>
        (await db.workoutsDao.getSet(setId))!;

    testWidgets('eerst zie je waar je naartoe werkt', (tester) async {
      await ladder(warmedUp: false);
      await pumpScreen(tester);

      expect(find.text('Je poging, na nog 1 opwarmset'), findsOneWidget);
      expect(find.text('Gehaald'), findsNothing);

      // Wie de rest van de ladder overslaat, opent ze met een tik.
      await tester.tap(find.text('Je poging, na nog 1 opwarmset'));
      await settle(tester);
      expect(find.text('Gehaald'), findsOneWidget);
    });

    testWidgets('niet gehaald: bewaard, geen record, en dan kies je', (
      tester,
    ) async {
      await ladder();
      await pumpScreen(tester);
      expect(find.textContaining('Opwarmen'), findsOneWidget);

      await tester.tap(find.text('Niet gehaald'));
      await settle(tester);

      expect((await stored()).isMissed, isTrue);
      expect((await stored()).isCompleted, isFalse);
      expect(await db.recordsDao.recordsForExercise('ex-bench'), isEmpty);
      expect(find.text('Kies zelf het gewicht'), findsOneWidget);

      await tester.tap(find.text('Sets voor reps'));
      await settle(tester);
      final sets = (await db.workoutsDao.getWorkoutDetail(workoutId))!
          .exercises
          .single
          .sets;
      expect(sets, hasLength(3));
      expect(sets.last.isAttempt, isFalse);
      expect(find.text('Set toevoegen'), findsOneWidget);
      expect(find.text('Sets voor reps'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('gehaald is een record, tot je het wijzigt', (tester) async {
      await ladder();
      await pumpScreen(tester);

      await tester.tap(find.text('Gehaald'));
      await settle(tester);
      expect(find.text('Gehaald, nieuw record'), findsOneWidget);
      expect(find.textContaining('Voorstel: '), findsOneWidget);

      await tester.tap(find.text('Wijzig'));
      await settle(tester);
      expect(find.text('Hoe ging 102,5 kg?'), findsOneWidget);
      await tester.tap(find.text('Niet gehaald'));
      await settle(tester);

      expect((await stored()).isMissed, isTrue);
      expect(await db.recordsDao.recordsForExercise('ex-bench'), isEmpty);
    });

    testWidgets('past op 360 dp met grote letters', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await ladder();
      await pumpScreen(tester);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Gehaald'));
      await settle(tester);
      expect(tester.takeException(), isNull);
    });
  });

  group('one exercise open', () {
    /// A second and a third exercise, one set each.
    Future<void> more() async {
      for (final (id, name) in [('ex-row', 'Barbell Row'), ('ex-ohp', 'OHP')]) {
        await db
            .into(db.exercisesTable)
            .insert(
              ExercisesTableCompanion.insert(
                id: id,
                name: name,
                primaryMuscle: 'schouders',
                category: 'barbell',
                createdAt: 0,
              ),
            );
      }
      await db.workoutsDao.addExercises(workoutId, [
        'ex-row',
        'ex-ohp',
      ], defaultRestSeconds: 0);
    }

    testWidgets('the one you are at, the others on one row', (tester) async {
      await more();
      await pumpScreen(tester);

      expect(find.byType(SetRow), findsOneWidget);
      expect(find.text('1 set'), findsNWidgets(2));

      await tester.tap(find.text('OHP'));
      await tester.pumpAndSettle();
      expect(find.byType(SetRow), findsOneWidget);
      expect(find.text('1 set, 100 kg'), findsOneWidget);
    });

    testWidgets('done, the next one opens; the done one folds once you '
        'start there', (tester) async {
      await more();
      await pumpScreen(tester);

      await tester.tap(find.bySemanticsLabel('Set afvinken'));
      await settle(tester);

      // Still open: its last number can be corrected, its RPE given.
      expect(find.byType(SetRow), findsNWidgets(2));
      expect(find.bySemanticsLabel('Set voltooid'), findsOneWidget);

      final before = tester.getRect(find.byType(SetRow).last);
      await tester.tap(find.bySemanticsLabel('Set afvinken'));
      await tester.pump();
      await tester.pump();
      expect(find.text('1 set gedaan'), findsOneWidget);
      // It did not jump away from under your finger, as far as there is a
      // list to hold it.
      expect(
        tester.getRect(find.byType(SetRow).first).top,
        lessThanOrEqualTo(before.top),
      );
      await settle(tester);
    });

    /// The height of the card of [name], on its way or not.
    double height(WidgetTester tester, String name) => tester
        .getSize(
          find
              .ancestor(of: find.text(name), matching: find.byType(FoldingCard))
              .first,
        )
        .height;

    testWidgets('een andere openen: de ene dicht, de andere open, even snel', (
      tester,
    ) async {
      await more();
      await pumpScreen(tester);
      final full = height(tester, 'Barbell Bench Press');
      final row = height(tester, 'OHP');
      expect(full, greaterThan(row + 100));

      await tester.tap(find.text('OHP'));
      await tester.pump();
      final closing = <double>[];
      final opening = <double>[];
      for (var i = 0; i < 16; i++) {
        closing.add(height(tester, 'Barbell Bench Press'));
        opening.add(height(tester, 'OHP'));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
      final closed = height(tester, 'Barbell Bench Press');
      final open = height(tester, 'OHP');
      expect(closed, closeTo(row, 25));
      expect(open, greaterThan(row + 100));

      var onTheWay = 0;
      for (var i = 0; i < closing.length; i++) {
        final gone = (full - closing[i]) / (full - closed);
        final come = (opening[i] - row) / (open - row);
        expect(gone, closeTo(come, 0.02), reason: 'frame $i');
        if (come > 0.02 && come < 0.98) onTheWay++;
      }
      expect(onTheWay, greaterThan(4));
    });

    testWidgets('wat je opent, blijft staan waar je tikte', (tester) async {
      tester.view.physicalSize = const Size(360, 420);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await more();
      final bench = (await db.workoutsDao.getWorkoutDetail(workoutId))!
          .exercises
          .first
          .workoutExercise
          .id;
      for (var i = 0; i < 5; i++) {
        await db.workoutsDao.addSet(bench);
      }
      await pumpScreen(tester);
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();

      double top() => tester
          .getTopLeft(
            find
                .ancestor(
                  of: find.text('Barbell Row'),
                  matching: find.byType(FoldingCard),
                )
                .first,
          )
          .dy;
      final at = top();
      final from = position.pixels;
      await tester.tap(find.text('Barbell Row'));
      await tester.pump();
      var last = at;
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final now = top();
        // Kept in place for as long as there is a list above to hold it, and
        // never a leap.
        if (position.pixels > 0) expect(now, closeTo(at, 1));
        expect((now - last).abs(), lessThan(80), reason: 'frame $i');
        last = now;
      }
      expect(position.pixels, lessThan(from));
      await tester.pumpAndSettle();
    });

    testWidgets('met minder beweging gaat ze meteen open', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await more();
      await pumpScreen(tester);
      await tester.tap(find.text('OHP'));
      await tester.pump();
      await tester.pump();
      expect(find.byType(SetRow), findsOneWidget);
      expect(find.text('1 set, 100 kg'), findsOneWidget);
      await tester.pumpAndSettle();
    });

    testWidgets('a superset is open together', (tester) async {
      await more();
      final detail = (await db.workoutsDao.getWorkoutDetail(workoutId))!;
      for (final exercise in detail.exercises.take(2)) {
        await db.workoutsDao.updateWorkoutExercise(
          exercise.workoutExercise.id,
          supersetGroup: const Value(0),
        );
      }
      await pumpScreen(tester);

      expect(find.byType(SetRow), findsNWidgets(2));
      expect(find.text('Superset A'), findsNWidgets(2));
    });
  });

  group('going back with the keypad up', () {
    testWidgets('puts the keypad away instead of leaving the session', (
      tester,
    ) async {
      await pumpScreen(tester);
      await tester.tap(find.text('100').first);
      await tester.pumpAndSettle();
      expect(find.byType(NumericKeypad), findsOneWidget);

      // What the Android back button and the back gesture both come in as.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(NumericKeypad), findsNothing);
      expect(
        find.byType(SetRow),
        findsOneWidget,
        reason: 'de sessie staat er nog',
      );
    });

    testWidgets('and leaves it once the keypad is gone', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text('100').first);
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      // Second time: nothing in front of it any more, so back means back.
      final handled = await tester.binding.handlePopRoute();

      expect(handled, isFalse, reason: 'het scherm houdt hem niet meer tegen');
    });
  });

  testWidgets('tapping a weight cell opens the custom keypad, not the '
      'system keyboard', (tester) async {
    await pumpScreen(tester);

    // No text field at all: without a note there is no note line either.
    expect(find.byType(EditableText), findsNothing);

    // The weight cell shows the stored value.
    await tester.tap(find.text('100').first);
    await tester.pump();

    // The custom pad appears, and no extra text field is focused for it.
    expect(find.byType(NumericKeypad), findsOneWidget);
    expect(find.text('+2,5'), findsOneWidget);
    expect(find.byType(EditableText), findsNothing);
  });

  group('in een deload', () {
    Future<void> deload({bool prAttempts = false}) async {
      await db.deloadDao.start(
        from: DateTime.now(),
        days: 7,
        plan: DeloadPlan(prAttempts: prAttempts),
        source: 'user',
      );
      await (db.update(db.workoutsTable)..where((t) => t.id.equals(workoutId)))
          .write(const WorkoutsTableCompanion(isDeload: Value(true)));
    }

    testWidgets('zegt het, en geen hint om zwaarder te gaan', (tester) async {
      await tester.runAsync(deload);
      await pumpScreen(tester);
      await settle(tester);

      expect(find.text('Deload'), findsOneWidget);
      expect(
        find.text('Deload: 100 kg × 5, het mag licht voelen.'),
        findsOneWidget,
      );
      expect(find.textContaining('Probeer'), findsNothing);
    });

    testWidgets('één sessie lichter zegt lichter, niet deload', (tester) async {
      await tester.runAsync(
        () =>
            (db.update(
              db.workoutsTable,
            )..where((t) => t.id.equals(workoutId))).write(
              const WorkoutsTableCompanion(
                isDeload: Value(true),
                isLight: Value(true),
              ),
            ),
      );
      await pumpScreen(tester);
      await settle(tester);

      expect(find.text('Lichter'), findsOneWidget);
      expect(
        find.text('Lichter: 100 kg × 5, het mag licht voelen.'),
        findsOneWidget,
      );
      expect(find.textContaining('Deload'), findsNothing);
    });

    testWidgets('geen recordpoging, tenzij de deload ze toelaat', (
      tester,
    ) async {
      await tester.runAsync(deload);
      await pumpScreen(tester);
      await settle(tester);

      // The exercise's menu, not the workout's in the app bar.
      final cardMenu = find
          .byTooltip('Menu tonen')
          .evaluate()
          .firstWhere(
            (element) =>
                element.findAncestorWidgetOfExactType<AppBar>() == null,
          );
      await tester.tap(find.byElementPredicate((e) => e == cardMenu));
      await tester.pumpAndSettle();
      expect(find.text('Rusttimer instellen'), findsOneWidget);
      await tester.tap(find.text('Meer opties'));
      await tester.pumpAndSettle();
      expect(find.text('Superset maken'), findsOneWidget);
      expect(find.text('Omzetten naar PR-poging'), findsNothing);
    });
  });
}
