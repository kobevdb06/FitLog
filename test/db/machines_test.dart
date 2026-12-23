import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/db/models.dart';
import 'package:fitlog/core/db/past_workout.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// The machines you do an exercise on (DECISIONS 373).
void main() {
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late String routineId;

  Future<ExerciseRow> exercise() async =>
      (await db.exercisesDao.getById('pushdown'))!;

  Future<String> logged(
    int daysAgo,
    List<double> kg, {
    ExerciseMachineRow? machine,
  }) async => (await db.workoutsDao.savePastWorkout(
    PastWorkout(
      name: 'Push',
      startedAt: DateTime.now().subtract(Duration(days: daysAgo)),
      exercises: [
        PastExercise(
          exercise: await exercise(),
          pulley: machine?.pulley ?? 1,
          sets: [
            for (final w in kg) PastSet(weightKg: w, reps: 10, isDone: true),
          ],
        )..machineId = machine?.id,
      ],
    ),
    defaultRestSeconds: 90,
  )).id;

  Future<WorkoutExerciseDetail> only(String id) async =>
      (await db.workoutsDao.getWorkoutDetail(id))!.exercises.single;

  Future<List<double?>> weights(String id) async => [
    for (final s in (await only(id)).sets) s.weightKg,
  ];

  Future<String> start() =>
      db.workoutsDao.startWorkout(routineId: routineId, defaultRestSeconds: 90);

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    await db
        .into(db.exercisesTable)
        .insert(
          ExercisesTableCompanion.insert(
            id: 'pushdown',
            name: 'Pushdown',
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
            sets: [
              RoutineSetDraft(targetReps: 10, targetWeightKg: 40),
              RoutineSetDraft(targetReps: 10, targetWeightKg: 40),
              RoutineSetDraft(targetReps: 10, targetWeightKg: 40),
            ],
          ),
        ],
      ),
    );
  });

  tearDown(() => db.close());

  Future<ExerciseMachineRow> add(String name, {double pulley = 1}) =>
      db.machinesDao.add('pushdown', name: name, pulley: pulley);

  test('bewaard zoals getypt, een lege instelling is er geen', () async {
    final row = await db.machinesDao.add(
      'pushdown',
      name: '  Raam ',
      setup: '  ',
      pulley: 2,
    );
    expect((row.name, row.setup, row.pulley), ('Raam', null, 2));
    expect(await db.machinesDao.machinesOf('pushdown'), [row]);
    expect(await db.machinesDao.machinesOf('iets anders'), isEmpty);
  });

  test('terug op een toestel: de gewichten en vorige van die keer', () async {
    final raam = await add('Raam', pulley: 2);
    final spiegel = await add('Spiegel');
    await logged(9, [45, 44], machine: raam);
    await logged(2, [30, 30, 30], machine: spiegel);

    final id = await start();
    final row = (await only(id)).workoutExercise.id;
    await db.machinesDao.choose(row, spiegel.id);
    expect(await weights(id), [30, 30, 30]);

    await db.machinesDao.choose(row, raam.id);
    // Drie sets nu, twee toen: de laatste telt door.
    expect(await weights(id), [45, 44, 44]);
    expect((await only(id)).machine!.name, 'Raam');
    expect((await only(id)).pulley, 2);

    final before = await db.workoutsDao.previousSessionFor(id);
    expect(
      [for (final s in before.setsFor('pushdown', null)!) s.weightKg],
      [45, 44],
    );
  });

  test('nooit op geweest: even zwaar, en vorige is de laatste keer', () async {
    final raam = await add('Raam', pulley: 2);
    await logged(2, [40, 40, 40]);
    final id = await start();
    final row = (await only(id)).workoutExercise.id;
    await db.workoutsDao.setPulley(row, 1, numbersStand: false);
    await db.machinesDao.choose(row, raam.id);
    expect(await weights(id), [40, 40, 40]);
    final before = await db.workoutsDao.previousSetsFor(
      'pushdown',
      excludingWorkoutId: id,
      machineId: raam.id,
    );
    expect([for (final s in before) s.weightKg], [40, 40, 40]);
    expect(
      await db.workoutsDao.previousSetsFor(
        'pushdown',
        machineId: raam.id,
        onlyThere: true,
      ),
      isEmpty,
    );
  });

  test(
    'wat afgevinkt is, wordt niet het gewicht van een andere keer',
    () async {
      final raam = await add('Raam');
      final spiegel = await add('Spiegel');
      await logged(5, [55, 55, 55], machine: spiegel);
      final id = await start();
      final row = (await only(id)).workoutExercise.id;
      await db.machinesDao.choose(row, raam.id);
      await db.workoutsDao.updateSet(
        (await only(id)).sets.first.id,
        isCompleted: const Value(true),
      );
      await db.machinesDao.choose(row, spiegel.id);
      expect(await weights(id), [40, 55, 55]);
    },
  );

  test('de volgende training begint op het laatste toestel', () async {
    final raam = await add('Raam', pulley: 2);
    final first = await start();
    await db.machinesDao.choose(
      (await only(first)).workoutExercise.id,
      raam.id,
    );
    await db.workoutsDao.deleteWorkoutCompletely(first);
    final next = await start();
    expect((await only(next)).machine!.id, raam.id);
    expect((await only(next)).pulley, 2);
  });

  test('een katrol verbeterd: alleen de trainingen op dat toestel', () async {
    final raam = await add('Raam');
    final spiegel = await add('Spiegel');
    final a = await logged(9, [90], machine: raam);
    final b = await logged(5, [50], machine: spiegel);
    final c = await logged(2, [60]);
    expect(
      await db.workoutsDao.sessionsWithWeight(
        'pushdown',
        notOn: 2,
        machineId: raam.id,
      ),
      1,
    );

    await db.machinesDao.edit(
      raam.id,
      name: 'Raam',
      setup: 'Hoogte 12',
      pulley: 2,
      numbersStand: true,
    );
    expect(await weights(a), [45]);
    expect((await only(a)).pulley, 2);
    expect(await weights(b), [50]);
    expect(await weights(c), [60]);
    // De negentig telt niet meer: zestig is het zwaarste.
    final records = await db.recordsDao.recordsForExercise('pushdown');
    expect(
      records.firstWhere((r) => r.recordType == PrType.maxWeight.wire).value,
      60,
    );
    // De zwaarste training telt ook in haar totaal mee zoals ze nu is.
    expect(
      (await db.workoutsDao.getWorkoutDetail(a))!.workout.totalVolumeKg,
      450,
    );
  });

  test('zonder ja blijft wat er was, en gaat de lopende mee', () async {
    final raam = await add('Raam');
    final a = await logged(9, [90], machine: raam);
    final id = await start();
    await db.machinesDao.choose((await only(id)).workoutExercise.id, raam.id);
    expect(await weights(id), [90, 90, 90]);
    await db.machinesDao.edit(raam.id, name: 'Raam', pulley: 2);
    expect(await weights(a), [90]);
    expect((await only(a)).pulley, 1);
    expect((await only(id)).pulley, 2);
    expect(await weights(id), [90, 90, 90]);
    expect((await exercise()).pulley, 2);
  });

  test('verwijderd: uit de keuze, maar vroeger heet het nog zo', () async {
    final raam = await add('Raam', pulley: 2);
    final a = await logged(9, [45], machine: raam);
    final id = await start();
    await db.machinesDao.choose((await only(id)).workoutExercise.id, raam.id);
    await db.machinesDao.remove(raam.id);

    expect(await db.machinesDao.machinesOf('pushdown'), isEmpty);
    expect((await only(a)).machine!.name, 'Raam');
    expect((await only(id)).machine, isNull);
    expect((await only(id)).pulley, 2);
    expect((await exercise()).machineId, isNull);
  });

  test('achteraf een ander toestel: de getallen blijven staan', () async {
    final raam = await add('Raam', pulley: 2);
    final a = await logged(9, [90]);
    final draft = PastWorkout.of((await db.workoutsDao.getWorkoutDetail(a))!);
    expect(draft.exercises.single.machineId, isNull);
    draft.exercises.single.changeMachine(raam);
    await db.workoutsDao.savePastWorkout(draft, defaultRestSeconds: 90);
    expect(await weights(a), [45]);
    expect((await only(a)).machine!.name, 'Raam');
    // Wat je gewoonlijk gebruikt, kies je hier niet.
    expect((await exercise()).machineId, isNull);
  });
}
