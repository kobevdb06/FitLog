import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/db/past_workout.dart';
import 'package:fitlog/core/providers/core_providers.dart';
import 'package:fitlog/core/widgets/exercise_image.dart';
import 'package:fitlog/features/exercises/presentation/exercise_library_screen.dart';
import 'package:fitlog/features/routines/presentation/routine_editor_screen.dart';
import 'package:fitlog/features/workout/presentation/active_workout_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Replacing an exercise opens the list on its muscle, with what you did
/// before on top (DECISIONS 344, 392).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late ProviderContainer container;
  final now = DateTime.now();

  Future<void> add(
    String id,
    String name, {
    String muscle = 'borst',
    String? equipment = 'Halterstang',
    String category = 'barbell',
    bool archived = false,
  }) => db
      .into(db.exercisesTable)
      .insert(
        ExercisesTableCompanion.insert(
          id: id,
          name: name,
          primaryMuscle: muscle,
          equipment: Value(equipment),
          category: category,
          createdAt: 0,
          isArchived: Value(archived),
        ),
      );

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        exerciseImagesProvider.overrideWith(
          (ref) => const ExerciseImageManifest(
            format: 'webp',
            animated: {},
            staticOnly: {},
            withoutImages: {'bench', 'incline', 'fly', 'dips', 'squat'},
          ),
        ),
      ],
    );
    await add('bench', 'Bench Press');
    await add('incline', 'Incline Press');
    await add('fly', 'Cable Fly', equipment: 'Kabel', category: 'machine');
    await add('dips', 'Dips', equipment: null, category: 'bodyweight');
    await add('squat', 'Squat', muscle: 'quadriceps');
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  /// A finished session [daysAgo] with one set of [id].
  Future<void> did(String id, {int daysAgo = 3, bool done = true}) async {
    final extra = (await db.exercisesDao.getById('squat'))!;
    await db.workoutsDao.savePastWorkout(
      PastWorkout(
        name: 'Sessie',
        startedAt: now.subtract(Duration(days: daysAgo)),
        exercises: [
          PastExercise(
            exercise: (await db.exercisesDao.getById(id))!,
            sets: [PastSet(weightKg: 40, reps: 10, isDone: done)],
          ),
          PastExercise(
            exercise: extra,
            sets: [PastSet(weightKg: 40, reps: 10, isDone: true)],
          ),
        ],
      ),
      defaultRestSeconds: 90,
    );
  }

  Future<List<String>> alternatives(
    String id, {
    Set<String> exclude = const {},
  }) async => [
    for (final e in await db.exercisesDao.doneInsteadOf(
      id,
      exclude: exclude,
      now: now,
    ))
      e.id,
  ];

  group('de volgorde', () {
    test('zonder geschiedenis: niets', () async {
      expect(await alternatives('bench'), isEmpty);
    });

    test('wat je het vaakst deed, gaat voor', () async {
      await did('dips');
      await did('dips', daysAgo: 10);
      await did('fly');
      expect(await alternatives('bench'), ['dips', 'fly']);
    });

    test('langer dan een jaar geleden telt niet', () async {
      await did('dips', daysAgo: 400);
      expect(await alternatives('bench'), isEmpty);
    });

    test('een oefening zonder afgevinkte set telt niet als gedaan', () async {
      final id = await db.workoutsDao.startWorkout(defaultRestSeconds: 90);
      await db.workoutsDao.addExercises(id, [
        'dips',
        'squat',
      ], defaultRestSeconds: 90);
      final squat = (await db.workoutsDao.getWorkoutDetail(id))!
          .exercises
          .last
          .sets
          .first;
      await db.workoutsDao.updateSet(
        squat.id,
        reps: const Value(5),
        isCompleted: const Value(true),
      );
      await db.workoutsDao.finishWorkout(id, discardPending: false);
      expect(await alternatives('bench'), isEmpty);
    });

    test('meer sets in één training is nog altijd één keer', () async {
      final fly = (await db.exercisesDao.getById('fly'))!;
      await db.workoutsDao.savePastWorkout(
        PastWorkout(
          name: 'Veel sets',
          startedAt: now.subtract(const Duration(days: 2)),
          exercises: [
            PastExercise(
              exercise: fly,
              sets: [
                for (var i = 0; i < 5; i++) PastSet(reps: 10, isDone: true),
              ],
            ),
          ],
        ),
        defaultRestSeconds: 90,
      );
      await did('dips');
      await did('dips', daysAgo: 9);
      expect(await alternatives('bench'), ['dips', 'fly']);
    });
  });

  test('niet wat er al in zit of verborgen is, en hoogstens tien', () async {
    await did('incline');
    await did('fly');
    await did('dips');
    await db.exercisesDao.setArchived('dips', archived: true);
    expect(await alternatives('bench', exclude: {'bench', 'incline'}), ['fly']);
    for (var i = 0; i < 12; i++) {
      await add('x$i', 'Extra $i');
      await did('x$i');
    }
    expect(await alternatives('bench', exclude: {'x0'}), hasLength(10));
    expect(await alternatives('squat'), isEmpty);
    expect(await alternatives('bestaat-niet'), isEmpty);
  });

  group('in de kiezer', () {
    Future<void> pump(WidgetTester tester, Widget screen) async {
      // Kobe's phone: 360 wide, with large text.
      tester.view.physicalSize = const Size(1080, 4800);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(wrapWithContainer(container, screen));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
    }

    ExerciseLibraryScreen picker({String? replacing}) => ExerciseLibraryScreen(
      selectionMode: true,
      singleSelection: true,
      excludeIds: const {'bench'},
      replacingId: replacing,
    );

    testWidgets('staat de spier al aan, met bovenaan wat je al deed', (
      tester,
    ) async {
      await did('fly');
      await pump(tester, picker(replacing: 'bench'));
      expect(find.text('In plaats van Bench Press'), findsOneWidget);
      expect(find.text('Deed je al eens'), findsOneWidget);
      expect(find.text('Andere voor borst'), findsOneWidget);
      // Each once: what you did is not in the rest as well.
      expect(find.text('Cable Fly'), findsOneWidget);
      expect(find.text('Incline Press'), findsOneWidget);
      expect(find.text('Squat'), findsNothing);
      expect(
        tester.getTopLeft(find.text('Cable Fly')).dy,
        lessThan(tester.getTopLeft(find.text('Incline Press')).dy),
      );
      // One tap is the choice, so there is nothing to tick.
      expect(find.byIcon(Icons.circle_outlined), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('zijn de koppen weg zodra je zoekt', (tester) async {
      await did('fly');
      await pump(tester, picker(replacing: 'bench'));
      await tester.enterText(find.byType(TextField), 'fly');
      await settle(tester);
      expect(find.text('Deed je al eens'), findsNothing);
      expect(find.text('Cable Fly'), findsOneWidget);
    });

    testWidgets('kan je naar een andere spier', (tester) async {
      await pump(tester, picker(replacing: 'bench'));
      expect(find.text('Squat'), findsNothing);
      await tester.tap(find.text('Alles'));
      await settle(tester);
      expect(find.text('Squat'), findsOneWidget);
    });

    testWidgets('is er geen kop als je er nog geen deed', (tester) async {
      await pump(tester, picker(replacing: 'bench'));
      expect(find.text('Deed je al eens'), findsNothing);
      expect(find.text('3 oefeningen'), findsOneWidget);
    });

    testWidgets('en gewoon toevoegen toont alles', (tester) async {
      await did('fly');
      await pump(tester, picker());
      expect(find.text('Deed je al eens'), findsNothing);
      expect(find.text('Squat'), findsOneWidget);
    });

    testWidgets('in een routine', (tester) async {
      final routineId = await db.routinesDao.createRoutine(
        const RoutineDraft(
          name: 'Push',
          exercises: [
            RoutineExerciseDraft(
              exerciseId: 'bench',
              sets: [RoutineSetDraft(targetReps: 8)],
            ),
          ],
        ),
      );
      await pump(tester, RoutineEditorScreen(routineId: routineId));
      await tester.tap(
        find.byWidgetPredicate((w) => w is PopupMenuButton<String>).last,
      );
      await settle(tester);
      await tester.tap(find.text('Oefening vervangen'));
      await settle(tester);
      expect(find.text('In plaats van Bench Press'), findsOneWidget);
      await tester.tap(find.text('Incline Press').first);
      await settle(tester);
      expect(find.text('Incline Press'), findsOneWidget);
      expect(find.text('Bench Press'), findsNothing);
    });

    testWidgets('in een workout', (tester) async {
      final id = await db.workoutsDao.startWorkout(defaultRestSeconds: 90);
      await db.workoutsDao.addExercises(id, ['bench'], defaultRestSeconds: 90);
      await pump(tester, const ActiveWorkoutScreen());
      await tester.tap(
        find.byWidgetPredicate((w) => w is PopupMenuButton<String>).first,
      );
      await settle(tester);
      await tester.tap(find.text('Oefening vervangen'));
      await settle(tester);
      expect(find.text('In plaats van Bench Press'), findsOneWidget);
      await tester.tap(find.text('Incline Press').first);
      await settle(tester);
      expect(
        (await db.workoutsDao.getWorkoutDetail(id))!
            .exercises
            .single
            .exercise
            .id,
        'incline',
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
    });
  });
}
