import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/db/dao/routines_dao.dart'
    show draftOf, routineContentFromJson, routineContentToJson;
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/db/models.dart';
import 'package:fitlog/core/db/past_workout.dart';
import 'package:fitlog/core/formatting/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// Pulleys: what the stack says against what is counted (DECISIONS 372).
void main() {
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late String routineId;

  Future<void> addExercise(
    String id, {
    String category = 'cable',
    String? equipment,
  }) => db
      .into(db.exercisesTable)
      .insert(
        ExercisesTableCompanion.insert(
          id: id,
          name: id,
          primaryMuscle: 'triceps',
          category: category,
          equipment: Value(equipment),
          createdAt: 0,
        ),
      );

  Future<ExerciseRow> exercise(String id) async =>
      (await db.exercisesDao.getById(id))!;

  /// A finished session of the pushdown with [kg] in every set.
  Future<String> logged(int daysAgo, List<double> kg) async {
    final row = await exercise('pushdown');
    return (await db.workoutsDao.savePastWorkout(
      PastWorkout(
        name: 'Push',
        startedAt: DateTime.now().subtract(Duration(days: daysAgo)),
        exercises: [
          PastExercise(
            exercise: row,
            pulley: 1,
            sets: [
              for (final w in kg) PastSet(weightKg: w, reps: 10, isDone: true),
            ],
          ),
        ],
      ),
      defaultRestSeconds: 90,
    )).id;
  }

  Future<WorkoutDetail> detail(String id) async =>
      (await db.workoutsDao.getWorkoutDetail(id))!;

  Future<double> heaviest() async =>
      (await db.recordsDao.recordsForExercise('pushdown'))
          .firstWhere((r) => r.recordType == PrType.maxWeight.wire)
          .value;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    await addExercise('pushdown');
    routineId = await db.routinesDao.createRoutine(
      const RoutineDraft(
        name: 'Push',
        exercises: [
          RoutineExerciseDraft(
            exerciseId: 'pushdown',
            sets: [
              RoutineSetDraft(targetReps: 10, targetWeightKg: 90),
              RoutineSetDraft(targetReps: 10, targetWeightKg: 90),
            ],
          ),
        ],
      ),
    );
  });

  tearDown(() => db.close());

  Future<String> start() =>
      db.workoutsDao.startWorkout(routineId: routineId, defaultRestSeconds: 90);

  test('de formatter toont het toestel en telt wat je trekt', () {
    final stack = const Formatters().onPulley(2);
    expect(stack.weight(45), '90 kg');
    expect(stack.fromDisplayWeight(90), 45);
    expect(stack.pulleyCounts(45), '90 kg telt als 45 kg');
    expect(Formatters.pulleyName(1), 'Gewoon 1:1');
    expect(Formatters.pulleyName(1.5), 'Katrol 1,5:1');
    // Een volume is gewicht dat verplaatst is, geen getal op een toestel.
    expect(stack.volume(500), const Formatters().volume(500));
    // Wat je typt komt precies terug, ook als het niet mooi deelt.
    final third = const Formatters().onPulley(3);
    expect(third.toDisplayWeight(third.fromDisplayWeight(100)), 100);
    final pounds = const Formatters(weightUnit: WeightUnit.lb).onPulley(2);
    expect(pounds.toDisplayWeight(pounds.fromDisplayWeight(95)), 95);
  });

  test('ja: alles van voordien telt voor de helft, met dezelfde getallen op '
      'het toestel', () async {
    final before = await logged(7, [90, 100]);
    await db.exercisesDao.setGoal('pushdown', 120);
    expect(await heaviest(), 100);
    final id = await start();
    final now = (await detail(id)).exercises.single;
    await db.workoutsDao.updateSet(
      now.sets.first.id,
      isCompleted: const Value(true),
      reps: const Value(10),
    );
    expect(await db.workoutsDao.sessionsWithWeight('pushdown', notOn: 2), 1);

    await db.workoutsDao.setPulley(
      now.workoutExercise.id,
      2,
      numbersStand: true,
    );

    final past = await detail(before);
    expect(past.exercises.single.pulley, 2);
    expect(past.exercises.single.sets.map((s) => s.weightKg), [45, 50]);
    expect(past.workout.totalVolumeKg, 950);
    expect(await heaviest(), 50);
    final today = await detail(id);
    expect(today.exercises.single.sets.map((s) => s.weightKg), [45, 45]);
    expect(today.workout.totalVolumeKg, 450);
    final row = await exercise('pushdown');
    expect((row.pulley, row.goalKg), (2, 60));
    final routine = await db.routinesDao.getRoutineDetail(routineId);
    expect(routine!.exercises.single.sets.map((s) => s.targetWeightKg), [
      45,
      45,
    ]);
    // Nu is er niets meer om naar te vragen.
    expect(await db.workoutsDao.sessionsWithWeight('pushdown', notOn: 2), 0);
  });

  test('nee: voordien blijft staan, een set die open staat voelt even '
      'zwaar, en een gedane houdt haar getal', () async {
    final before = await logged(7, [45, 45]);
    final id = await start();
    final now = (await detail(id)).exercises.single;
    await db.workoutsDao.updateSet(
      now.sets.first.id,
      isCompleted: const Value(true),
      reps: const Value(10),
    );
    await db.workoutsDao.setPulley(
      now.workoutExercise.id,
      2,
      numbersStand: false,
    );

    expect((await detail(before)).exercises.single.sets.first.weightKg, 45);
    final sets = (await detail(id)).exercises.single.sets;
    expect(sets.map((s) => s.weightKg), [45, 90]);
    final routine = await db.routinesDao.getRoutineDetail(routineId);
    expect(routine!.exercises.single.sets.first.targetWeightKg, 90);
  });

  test(
    'een ander toestel en weer terug laat de gewichten zoals ze waren',
    () async {
      await logged(7, [90]);
      await db.workoutsDao.setUsualPulley('pushdown', 3, numbersStand: true);
      expect(await heaviest(), closeTo(30, 1e-9));
      await db.workoutsDao.setUsualPulley('pushdown', 1, numbersStand: true);
      expect(await heaviest(), closeTo(90, 1e-9));
      final routine = await db.routinesDao.getRoutineDetail(routineId);
      expect(
        routine!.exercises.single.sets.first.targetWeightKg,
        closeTo(90, 1e-9),
      );
    },
  );

  test('een bewaarde versie van een routine rekent mee', () async {
    final routine = (await db.routinesDao.getRoutineDetail(routineId))!;
    await db
        .into(db.routineVersionsTable)
        .insert(
          RoutineVersionsTableCompanion.insert(
            id: 'v',
            routineId: routineId,
            savedAt: 1,
            content: jsonEncode(routineContentToJson(draftOf(routine))),
          ),
        );
    await db.workoutsDao.setUsualPulley('pushdown', 2, numbersStand: true);
    final version = await db.select(db.routineVersionsTable).getSingle();
    final draft = routineContentFromJson(
      jsonDecode(version.content) as Map<String, Object?>,
    );
    expect(draft.exercises.single.sets.first.targetWeightKg, 45);
  });

  test('de volgende keer begint op het toestel van de laatste keer', () async {
    await db.workoutsDao.setUsualPulley('pushdown', 2, numbersStand: true);
    final id = await start();
    expect((await detail(id)).exercises.single.pulley, 2);
    await addExercise('bench', category: 'barbell');
    final we = (await detail(id)).exercises.single.workoutExercise.id;
    await db.workoutsDao.replaceExercise(we, 'bench');
    expect((await detail(id)).exercises.single.pulley, 1);
    await db.workoutsDao.replaceExercise(we, 'pushdown');
    expect((await detail(id)).exercises.single.pulley, 2);
  });

  test('de standaard geldt alleen voor een oefening die nieuw is, op een '
      'kabel', () async {
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(defaultPulley: Value(2)),
    );
    await addExercise('fly');
    await addExercise('band', equipment: 'weerstandsbanden');
    await addExercise('press', category: 'machine');
    await addExercise('squat', category: 'barbell');
    final id = await db.workoutsDao.startWorkout(
      name: 'Los',
      defaultRestSeconds: 90,
    );
    await db.workoutsDao.addExercises(id, [
      'fly',
      'band',
      'press',
      'squat',
      'pushdown',
    ], defaultRestSeconds: 90);
    expect(
      {for (final e in (await detail(id)).exercises) e.exercise.id: e.pulley},
      // De pushdown staat al in een routine, met gewichten die iets betekenen.
      {'fly': 2, 'band': 1, 'press': 1, 'squat': 1, 'pushdown': 1},
    );
  });

  test('de stap is die van het toestel', () async {
    await logged(21, [50]);
    await logged(14, [55]);
    await logged(7, [60]);
    expect(await db.workoutsDao.learnedStepFor('pushdown', pulley: 1), 5);
    expect(await db.workoutsDao.learnedStepFor('pushdown', pulley: 3), isNull);
    await db.workoutsDao.setUsualPulley('pushdown', 3, numbersStand: true);
    expect(
      await db.workoutsDao.learnedStepFor('pushdown', pulley: 3),
      closeTo(5 / 3, 1e-9),
    );
  });

  test('een training achteraf verbeteren verandert alleen die', () async {
    final first = await logged(14, [90]);
    final second = await logged(7, [90]);
    final draft = PastWorkout.of(await detail(second));
    draft.exercises.single.changePulley(2);
    await db.workoutsDao.savePastWorkout(draft, defaultRestSeconds: 90);
    expect((await detail(first)).exercises.single.sets.single.weightKg, 90);
    final changed = (await detail(second)).exercises.single;
    expect((changed.pulley, changed.sets.single.weightKg), (2, 45));
    expect((await exercise('pushdown')).pulley, isNull);
  });

  test('de lijst in de instellingen: wat je deed op een kabel, en wat zelf '
      'een katrol heeft', () async {
    Future<List<String>> listed() async => [
      for (final e in await db.exercisesDao.watchWithPulley().first) e.id,
    ];
    await addExercise('fly');
    expect(await listed(), isEmpty);
    await logged(7, [90]);
    expect(await listed(), ['pushdown']);
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(pulleyOnCables: Value(false)),
    );
    expect(await listed(), isEmpty);
    await db.workoutsDao.setUsualPulley('fly', 2, numbersStand: false);
    expect(await listed(), ['fly']);
  });
}
