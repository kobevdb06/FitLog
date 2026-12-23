import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/db/models.dart';
import 'package:fitlog/core/security/secret_store.dart';
import 'package:fitlog/core/util/paths.dart';
import 'package:fitlog/features/exercises/presentation/exercise_detail_screen.dart';
import 'package:fitlog/features/exercises/presentation/machines.dart';
import 'package:fitlog/features/history/presentation/past_workout_screen.dart';
import 'package:fitlog/features/history/presentation/workout_detail_screen.dart';
import 'package:fitlog/features/settings/presentation/pulley_settings_screen.dart';
import 'package:fitlog/features/workout/presentation/active_workout_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Your own machines while training, with an exercise and in the history
/// (DECISIONS 373).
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
        // No plugin for the folder of the photos here: it would keep trying.
        appPathsProvider.overrideWith((ref) => AppPaths(Directory.systemTemp)),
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

  Future<ExerciseMachineRow> add(
    WidgetTester tester,
    String name, {
    String? setup,
    double pulley = 1,
  }) async => (await tester.runAsync(
    () => db.machinesDao.add(
      'pushdown',
      name: name,
      setup: setup,
      pulley: pulley,
    ),
  ))!;

  Future<WorkoutExerciseDetail> only(WidgetTester tester, String id) async =>
      (await tester.runAsync(() => db.workoutsDao.getWorkoutDetail(id)))!
          .exercises
          .single;

  Future<void> category(WidgetTester tester, String wire) => tester.runAsync(
    () => db
        .update(db.exercisesTable)
        .write(ExercisesTableCompanion(category: Value(wire))),
  );

  testWidgets('een eerste toestel, vanaf de regel van de katrol', (
    tester,
  ) async {
    final id = await start(tester);
    await pump(tester, const ActiveWorkoutScreen());
    await tester.tap(line('Gewoon 1:1, gewicht telt volledig'));
    await settle(tester);
    await tester.tap(find.text('Nieuw toestel'));
    await settle(tester);

    // Alleen de naam moet.
    await tester.tap(find.text('Bewaren'));
    await settle(tester);
    expect(find.text('Geef het toestel een naam.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'Kabel bij het raam');
    await tester.enterText(find.byType(TextField).at(1), 'Hoogte 12');
    await tester.tap(find.text('2:1'));
    await settle(tester);
    expect(find.text('45 kg op het toestel telt als 22,5 kg.'), findsOneWidget);
    await tester.tap(find.text('Bewaren'));
    await settle(tester);

    expect(find.text('Kabel bij het raam'), findsOneWidget);
    expect(find.text('Katrol 2:1, hoogte 12'), findsOneWidget);
    // Nooit gedaan: het getal in de routine stond al op dit toestel.
    expect(find.text('90'), findsWidgets);
    final detail = await only(tester, id);
    expect(detail.machine!.name, 'Kabel bij het raam');
    expect(detail.sets.single.weightKg, 45);
    await leave(tester);
  });

  testWidgets('wisselen brengt de cijfers van dat toestel', (tester) async {
    final raam = await add(tester, 'Raam', setup: 'Hoogte 12', pulley: 2);
    final spiegel = await add(tester, 'Spiegel', setup: 'Hoogte 9');
    await tester.runAsync(() async {
      for (final (days, kg, machine) in [(9, 45.0, raam), (4, 42.5, spiegel)]) {
        await logged(days, kg);
        await db.customStatement(
          'UPDATE workout_exercises SET machine_id = ?, pulley = ? '
          'WHERE id = ?',
          [machine.id, machine.pulley, 'we-$days'],
        );
      }
      await db.machinesDao.setUsual('pushdown', raam.id);
    });
    final id = await start(tester);
    await pump(tester, const ActiveWorkoutScreen());
    expect(find.text('90 × 12'), findsOneWidget);

    await tester.tap(find.text('Katrol 2:1, hoogte 12'));
    await settle(tester);
    expect(find.text('Welk toestel?'), findsOneWidget);
    expect(find.text('Gewoon 1:1, hoogte 9'), findsOneWidget);
    await tester.tap(find.text('Spiegel'));
    await settle(tester);

    expect(find.text('Ook je vorige trainingen?'), findsNothing);
    expect(find.text('42,5 × 12'), findsOneWidget);
    expect((await only(tester, id)).sets.single.weightKg, 42.5);
    await leave(tester);
  });

  testWidgets('het potlood: naam en katrol verbeteren, en weg', (tester) async {
    final raam = await add(tester, 'Raam');
    await tester.runAsync(() async {
      await logged(9, 90);
      await db.customStatement(
        "UPDATE workout_exercises SET machine_id = '${raam.id}'",
      );
      await db.machinesDao.setUsual('pushdown', raam.id);
    });
    await start(tester);
    await pump(tester, const ActiveWorkoutScreen());
    await tester.tap(find.text('Raam'));
    await settle(tester);
    await tester.tap(find.byTooltip('Raam wijzigen'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).at(0), 'Kabel links');
    await tester.tap(find.text('2:1'));
    await settle(tester);
    await tester.tap(find.text('Bewaren'));
    await settle(tester);
    expect(
      find.text(
        'Je deed Triceps Pushdown al 1 keer op dit toestel. Was de katrol '
        'toen al 2:1, dan telt FitLog die gewichten ook zo.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Ja, alles omrekenen'));
    await settle(tester);
    // Terug in de lijst, om te kiezen.
    expect(find.text('Welk toestel?'), findsOneWidget);
    expect(find.text('Kabel links'), findsWidgets);
    expect((await only(tester, 'w-9')).sets.single.weightKg, 45);

    await tester.tap(find.byTooltip('Kabel links wijzigen'));
    await settle(tester);
    await tester.tap(find.text('Toestel verwijderen'));
    await settle(tester);
    await tester.tap(find.text('Verwijderen').last);
    await settle(tester);
    expect(
      await tester.runAsync(() => db.machinesDao.machinesOf('pushdown')),
      isEmpty,
    );
    expect((await only(tester, 'w-9')).machine!.name, 'Kabel links');
    await leave(tester);
  });

  testWidgets('een machine: via het menu, en geen woord over een katrol', (
    tester,
  ) async {
    await category(tester, 'machine');
    await start(tester);
    await pump(tester, const ActiveWorkoutScreen());
    expect(find.textContaining('1:1'), findsNothing);

    await tester.tap(find.byIcon(Icons.more_vert).last);
    await settle(tester);
    await tester.tap(find.text('Meer opties'));
    await settle(tester);
    await tester.tap(find.text('Toestel kiezen'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).at(0), 'Machine achteraan');
    await tester.enterText(find.byType(TextField).at(1), 'Zadel 4, rol 2');
    await tester.tap(find.text('Bewaren'));
    await settle(tester);
    expect(find.text('Machine achteraan'), findsOneWidget);
    expect(find.text('Zadel 4, rol 2'), findsOneWidget);
    expect(find.textContaining('1:1'), findsNothing);
    await leave(tester);
  });

  testWidgets('bij de oefening: toevoegen, en het is meteen je toestel', (
    tester,
  ) async {
    await pump(tester, const ExerciseDetailScreen(exerciseId: 'pushdown'));
    expect(find.text('Toestellen'), findsOneWidget);
    await tester.tap(find.text('Nieuw toestel'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).at(0), 'Raam');
    await tester.tap(find.text('Bewaren'));
    await settle(tester);
    expect(find.text('Raam'), findsOneWidget);
    final row = await tester.runAsync(
      () => db.exercisesDao.getById('pushdown'),
    );
    expect(row!.machineId, isNotNull);

    // Dezelfde naam twee keer kun je niet uit elkaar houden.
    await tester.tap(find.text('Nieuw toestel'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).at(0), 'raam');
    await tester.tap(find.text('Bewaren'));
    await settle(tester);
    expect(find.text('Je hebt al een toestel met deze naam.'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('een oefening met een stang heeft geen toestellen', (
    tester,
  ) async {
    await category(tester, 'barbell');
    await pump(tester, const ExerciseDetailScreen(exerciseId: 'pushdown'));
    expect(find.text('Toestellen'), findsNothing);
    await leave(tester);
  });

  testWidgets('de geschiedenis noemt het toestel', (tester) async {
    final raam = await add(tester, 'Kabel bij het raam', pulley: 2);
    await tester.runAsync(() async {
      await logged(3, 45);
      await db.customStatement(
        "UPDATE workout_exercises SET machine_id = '${raam.id}', pulley = 2",
      );
    });
    await pump(tester, const WorkoutDetailScreen(workoutId: 'w-3'));
    expect(find.text('Kabel bij het raam, katrol 2:1'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('een training verbeteren: kiezen zonder potlood', (tester) async {
    await add(tester, 'Raam', pulley: 2);
    await tester.runAsync(() => logged(3, 90));
    await pump(tester, const PastWorkoutScreen(workoutId: 'w-3'));
    await tester.tap(line('Gewoon 1:1, gewicht telt volledig'));
    await settle(tester);
    expect(find.byTooltip('Raam wijzigen'), findsNothing);
    await tester.tap(find.text('Raam'));
    await settle(tester);
    expect(find.text('Raam'), findsOneWidget);
    // Het getal dat er stond, stond op dit toestel.
    expect(find.text('90'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('de instellingen kiezen uit je toestellen', (tester) async {
    final raam = await add(tester, 'Raam', pulley: 2);
    await add(tester, 'Spiegel');
    await tester.runAsync(() => db.machinesDao.setUsual('pushdown', raam.id));
    await pump(tester, const PulleySettingsScreen());
    expect(find.text('Raam, katrol 2:1'), findsOneWidget);
    await tester.tap(find.text('Triceps Pushdown'));
    await settle(tester);
    await tester.tap(find.text('Spiegel'));
    await settle(tester);
    expect(find.text('Spiegel'), findsOneWidget);
    final row = await tester.runAsync(
      () => db.exercisesDao.getById('pushdown'),
    );
    expect(row!.usualPulley, 1);
    await leave(tester);
  });

  testWidgets('smal scherm en grote letters: alles past', (tester) async {
    final raam = await add(
      tester,
      'Kabel helemaal achteraan bij het raam',
      setup: 'Zadel op 4, rol op 2, touw met twee knopen',
      pulley: 2,
    );
    await tester.runAsync(() => db.machinesDao.setUsual('pushdown', raam.id));
    await start(tester);
    await pump(
      tester,
      const ActiveWorkoutScreen(),
      size: const Size(360, 780),
      textScale: 1.4,
    );
    await tester.tap(find.text(raam.name));
    await settle(tester);
    await tester.tap(find.byTooltip('${raam.name} wijzigen'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    await leave(tester);
  });

  test('de instelling staat in de zin', () {
    ExerciseMachineRow machine(String? setup, double pulley) =>
        ExerciseMachineRow(
          id: 'm',
          exerciseId: 'e',
          name: 'Raam',
          setup: setup,
          pulley: pulley,
          isArchived: false,
          createdAt: 0,
        );
    ExerciseRow exercise(String category) => ExerciseRow(
      stallMuted: false,
      id: 'e',
      name: 'e',
      primaryMuscle: 'triceps',
      category: category,
      isCustom: false,
      isFavourite: false,
      categoryOverridden: false,
      secondaryMuscles: '[]',
      isArchived: false,
      imagesGenerated: false,
      createdAt: 0,
    );
    expect(
      machineSetup(machine('Hoogte 9', 1), exercise('cable')),
      'Gewoon 1:1, hoogte 9',
    );
    expect(
      machineSetup(machine('TRX', 2), exercise('machine')),
      'Katrol 2:1, TRX',
    );
    expect(machineSetup(machine(null, 1), exercise('machine')), isNull);
    expect(machineOf(null, 1), isNull);
    expect(machineOf(null, 2), 'Katrol 2:1');
    expect(machineOf(machine(null, 1), 1), 'Raam');
  });
}
