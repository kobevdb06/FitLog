import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/formatting/formatters.dart';
import 'package:fitlog/core/security/secret_store.dart';
import 'package:fitlog/features/history/presentation/workout_detail_screen.dart';
import 'package:fitlog/features/settings/presentation/pulley_settings_screen.dart';
import 'package:fitlog/features/workout/data/workout_notice_channel.dart';
import 'package:fitlog/features/workout/domain/workout_notice.dart';
import 'package:fitlog/features/workout/presentation/active_workout_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// The pulley under the name of an exercise, and its page in the settings
/// (DECISIONS 372).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late String routineId;

  Future<void> logged(int daysAgo, double kg) async {
    final at = DateTime.now().subtract(Duration(days: daysAgo));
    await db
        .into(db.workoutsTable)
        .insert(
          WorkoutsTableCompanion.insert(
            id: 'w-$daysAgo',
            name: 'Push',
            startedAt: at.millisecondsSinceEpoch,
            endedAt: Value(at.millisecondsSinceEpoch + 3600000),
          ),
        );
    await db
        .into(db.workoutExercisesTable)
        .insert(
          WorkoutExercisesTableCompanion.insert(
            id: 'we-$daysAgo',
            workoutId: 'w-$daysAgo',
            exerciseId: 'pushdown',
            sortOrder: 0,
          ),
        );
    await db
        .into(db.workoutSetsTable)
        .insert(
          WorkoutSetsTableCompanion.insert(
            id: 'ws-$daysAgo',
            workoutExerciseId: 'we-$daysAgo',
            sortOrder: 0,
            weightKg: Value(kg),
            reps: const Value(12),
            isCompleted: const Value(true),
          ),
        );
  }

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    await db
        .into(db.exercisesTable)
        .insert(
          ExercisesTableCompanion.insert(
            id: 'pushdown',
            name: 'Triceps Pushdown',
            primaryMuscle: 'triceps',
            category: 'cable',
            createdAt: 0,
          ),
        );
    routineId = await db.routinesDao.createRoutine(
      const RoutineDraft(
        name: 'Push',
        exercises: [
          RoutineExerciseDraft(
            exerciseId: 'pushdown',
            sets: [RoutineSetDraft(targetReps: 12, targetWeightKg: 90)],
          ),
        ],
      ),
    );
  });

  tearDown(() => db.close());

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    Size size = const Size(500, 1400),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        secretStoreProvider.overrideWithValue(InMemorySecretStore()),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      wrapWithContainer(
        container,
        MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(textScale),
          ),
          child: screen,
        ),
      ),
    );
    await settle(tester);
  }

  Future<String> start(WidgetTester tester) async => (await tester.runAsync(
    () => db.workoutsDao.startWorkout(
      routineId: routineId,
      defaultRestSeconds: 90,
    ),
  ))!;

  /// Takes the screen away, and with it what was still moving on it.
  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
  }

  Finder line(String text) => find.byWidgetPredicate(
    (w) => w is RichText && w.text.toPlainText() == text,
  );

  testWidgets('kiezen, de vraag over vroeger, en typen wat er op het toestel '
      'staat', (tester) async {
    await tester.runAsync(() => logged(7, 90));
    final id = await start(tester);
    await pump(tester, const ActiveWorkoutScreen());

    await tester.tap(line('Gewoon 1:1, gewicht telt volledig'));
    await settle(tester);
    expect(find.text('Welk toestel is het?'), findsOneWidget);
    await tester.tap(find.text('Katrol 2:1'));
    await settle(tester);
    expect(
      find.text(
        'Je deed Triceps Pushdown al 1 keer. Stond je toen aan een toestel '
        'met katrol 2:1, dan telt FitLog die gewichten ook voor de helft.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Ja, alles omrekenen'));
    await settle(tester);

    expect(line('Katrol 2:1, 90 kg telt als 45 kg'), findsOneWidget);
    // Dezelfde getallen als voordien: het zijn die van het toestel.
    expect(find.text('90 × 12'), findsOneWidget);
    expect(find.text('90'), findsWidgets);

    // Honderd op het toestel is vijftig in de hand.
    await tester.tap(find.text('90').last);
    await settle(tester);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byIcon(Icons.backspace_outlined));
      await tester.pump(const Duration(milliseconds: 50));
    }
    for (final key in const ['1', '0', '0']) {
      await tester.tap(find.text(key).last);
      await tester.pump(const Duration(milliseconds: 50));
    }
    await settle(tester);
    final detail = await tester.runAsync(
      () => db.workoutsDao.getWorkoutDetail(id),
    );
    expect(detail!.exercises.single.sets.single.weightKg, 50);
    expect(line('Katrol 2:1, 100 kg telt als 50 kg'), findsOneWidget);
  });

  testWidgets('een kabel zonder geschiedenis vraagt niets', (tester) async {
    await start(tester);
    await pump(tester, const ActiveWorkoutScreen());
    await tester.tap(line('Gewoon 1:1, gewicht telt volledig'));
    await settle(tester);
    await tester.tap(find.text('Katrol 2:1'));
    await settle(tester);
    expect(find.text('Ook je vorige trainingen?'), findsNothing);
    expect(line('Katrol 2:1, 90 kg telt als 45 kg'), findsOneWidget);
  });

  testWidgets('uitgezet staat er niets, tenzij er een katrol is', (
    tester,
  ) async {
    await tester.runAsync(
      () => db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(pulleyOnCables: Value(false)),
      ),
    );
    final id = await start(tester);
    await pump(tester, const ActiveWorkoutScreen());
    expect(find.textContaining('Gewoon 1:1', findRichText: true), findsNothing);
    await tester.runAsync(() async {
      final detail = await db.workoutsDao.getWorkoutDetail(id);
      await db.workoutsDao.setPulley(
        detail!.exercises.single.workoutExercise.id,
        2,
        numbersStand: true,
      );
    });
    await settle(tester);
    expect(line('Katrol 2:1, 90 kg telt als 45 kg'), findsOneWidget);
  });

  testWidgets('de geschiedenis toont het toestel, en waarvoor het telt', (
    tester,
  ) async {
    await tester.runAsync(() async {
      // The heavier one is the record, and says so instead.
      await logged(14, 100);
      await logged(7, 90);
      await db.workoutsDao.setUsualPulley('pushdown', 2, numbersStand: true);
    });
    await pump(tester, const WorkoutDetailScreen(workoutId: 'w-7'));
    expect(find.text('Katrol 2:1'), findsOneWidget);
    expect(find.text('90'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('telt als 45 kg'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('de instellingen: de standaard, en een oefening van jou', (
    tester,
  ) async {
    await tester.runAsync(() => logged(7, 90));
    await pump(tester, const PulleySettingsScreen());
    expect(
      find.text(
        'Sommige kabels trekken via een katrol. Dan voelt 90 kg op het '
        'toestel als 45 kg.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('2:1'));
    await settle(tester);
    final settings = await tester.runAsync(db.settingsDao.getSettings);
    expect(settings!.defaultPulley, 2);

    await tester.tap(find.text('Triceps Pushdown'));
    await settle(tester);
    await tester.tap(find.text('Katrol 2:1'));
    await settle(tester);
    await tester.tap(find.text('Nee, vanaf vandaag'));
    await settle(tester);
    expect(find.text('Katrol 2:1'), findsOneWidget);
    final before = await tester.runAsync(
      () => db.workoutsDao.getWorkoutDetail('w-7'),
    );
    expect(before!.exercises.single.sets.single.weightKg, 90);
  });

  testWidgets('smal scherm en grote letters: alles past', (tester) async {
    const phone = Size(360, 780);
    await tester.runAsync(() => logged(7, 90));
    await start(tester);
    await pump(
      tester,
      const ActiveWorkoutScreen(),
      size: phone,
      textScale: 1.4,
    );
    await tester.tap(line('Gewoon 1:1, gewicht telt volledig'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Katrol 2:1'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    await pump(
      tester,
      const PulleySettingsScreen(),
      size: phone,
      textScale: 1.4,
    );
    expect(tester.takeException(), isNull);
    await leave(tester);
  });

  test('het paneel buiten de app krijgt de kilo van het toestel', () {
    const set = NoticeSet(
      setId: 's',
      exerciseName: 'Triceps Pushdown',
      label: 'Set 1 van 1',
      marks: [SetMark.open],
      category: ExerciseCategory.cable,
      weightStepKg: 2.5,
      weightKg: 45,
      reps: 12,
      pulley: 2,
    );
    expect(panelSetPayload(set)['weightKg'], 90);
    expect(panelSetPayload(set)['stepKg'], 5);
    expect(noticeChip(set, const Formatters()), '90×12');
    expect(noticeValues(set, const Formatters()), '90 kg × 12');
  });
}
