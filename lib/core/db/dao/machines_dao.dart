import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../database.dart';
import '../models.dart';

part 'machines_dao.drift.dart';

const _uuid = Uuid();

/// The machines you do an exercise on (DECISIONS 373).
///
/// A machine belongs to one exercise. Taking one away hides it from the
/// choice; the sessions done on it go on saying so.
@DriftAccessor(
  tables: [
    ExerciseMachinesTable,
    ExercisesTable,
    WorkoutExercisesTable,
    WorkoutSetsTable,
    WorkoutsTable,
  ],
)
class MachinesDao extends DatabaseAccessor<AppDatabase>
    with _$MachinesDaoMixin {
  MachinesDao(super.db);

  SimpleSelectStatement<$ExerciseMachinesTableTable, ExerciseMachineRow> _of(
    String exerciseId,
  ) => select(exerciseMachinesTable)
    ..where((t) => t.exerciseId.equals(exerciseId) & t.isArchived.not())
    ..orderBy([
      (t) => OrderingTerm.asc(t.createdAt),
      // Two in the same millisecond: the one written first.
      (t) => OrderingTerm.asc(t.rowId),
    ]);

  /// The ones to choose from, oldest first: the order you learned them in.
  Future<List<ExerciseMachineRow>> machinesOf(String exerciseId) =>
      _of(exerciseId).get();

  Stream<List<ExerciseMachineRow>> watchMachinesOf(String exerciseId) =>
      _of(exerciseId).watch();

  /// Every machine there ever was, by id: an old session may name one that is
  /// no longer in the choice.
  Stream<Map<String, ExerciseMachineRow>> watchAll() =>
      select(exerciseMachinesTable)
          .watch()
          .map((rows) => {for (final row in rows) row.id: row});

  Future<ExerciseMachineRow?> getById(String id) => (select(
    exerciseMachinesTable,
  )..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<ExerciseMachineRow> add(
    String exerciseId, {
    required String name,
    String? setup,
    double pulley = 1,
  }) async {
    final id = _uuid.v4();
    await into(exerciseMachinesTable).insert(
      ExerciseMachinesTableCompanion.insert(
        id: id,
        exerciseId: exerciseId,
        name: name.trim(),
        setup: Value(_text(setup)),
        pulley: Value(pulley),
        createdAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    return (await getById(id))!;
  }

  static String? _text(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  /// The machine this exercise is on in the running session, remembered for
  /// next time.
  ///
  /// The numbers follow the pulley as [WorkoutsDao.setPulley] has it. Were
  /// you on this machine before, the open sets take the weight of that time:
  /// what the last machine asked for says nothing here. Not in a deload,
  /// whose weights are lighter on purpose.
  Future<void> choose(
    String workoutExerciseId,
    String machineId, {
    bool numbersStand = false,
  }) => transaction(() async {
    final row = await (select(
      workoutExercisesTable,
    )..where((t) => t.id.equals(workoutExerciseId))).getSingleOrNull();
    final machine = await getById(machineId);
    if (row == null || machine == null) return;

    await db.workoutsDao.setPulley(
      workoutExerciseId,
      machine.pulley,
      numbersStand: numbersStand,
    );
    await (update(
      workoutExercisesTable,
    )..where((t) => t.id.equals(workoutExerciseId))).write(
      WorkoutExercisesTableCompanion(
        machineId: Value(machineId),
        // A weight put ready for the other one says nothing here
        // (DECISIONS 375).
        stallStep:
            row.machineId != machineId &&
                PreparedStep.of(row.stallStep)?.weightKg != null
            ? const Value(null)
            : const Value.absent(),
      ),
    );
    await (update(exercisesTable)..where((t) => t.id.equals(row.exerciseId)))
        .write(ExercisesTableCompanion(machineId: Value(machineId)));
    if (row.machineId != machineId) {
      await _takeLastTime(workoutExerciseId, machineId);
    }
  });

  Future<void> _takeLastTime(String workoutExerciseId, String machineId) async {
    final row = await (select(
      workoutExercisesTable,
    )..where((t) => t.id.equals(workoutExerciseId))).getSingle();
    final workout = await (select(
      workoutsTable,
    )..where((t) => t.id.equals(row.workoutId))).getSingle();
    if (workout.isDeload) return;

    final sets =
        await (select(workoutSetsTable)
              ..where((t) => t.workoutExerciseId.equals(workoutExerciseId))
              ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
            .get();
    final labels = labelsOf(sets);
    final before = <SetSide?, List<WorkoutSetRow>>{};
    for (final side in {for (final l in labels) l.side}) {
      before[side] = await db.workoutsDao.previousSetsFor(
        row.exerciseId,
        excludingWorkoutId: row.workoutId,
        side: side,
        machineId: machineId,
        onlyThere: true,
      );
    }
    for (var i = 0; i < sets.length; i++) {
      final set = sets[i];
      final index = labels[i].workingIndex;
      // Only a weight that stands there is replaced: an empty cell already
      // shows last time's in grey.
      if (index == null ||
          set.isSettled ||
          set.isAttempt ||
          set.weightKg == null) {
        continue;
      }
      final there = before[labels[i].side] ?? const <WorkoutSetRow>[];
      if (there.isEmpty) continue;
      final match = matchingSet(there, labels[i]);
      // A drop you did not do there has no number to take over.
      if (match == null && set.isDrop) continue;
      final kg = (match ?? there.lastWhere((s) => !s.isDrop)).weightKg;
      if (kg == null) continue;
      await (update(workoutSetsTable)..where((t) => t.id.equals(set.id))).write(
        WorkoutSetsTableCompanion(weightKg: Value(kg)),
      );
    }
  }

  /// The machine [exerciseId] is usually on, chosen outside a session.
  Future<void> setUsual(
    String exerciseId,
    String machineId, {
    bool numbersStand = false,
  }) => transaction(() async {
    final machine = await getById(machineId);
    if (machine == null) return;
    await db.workoutsDao.setUsualPulley(
      exerciseId,
      machine.pulley,
      numbersStand: numbersStand,
    );
    await (update(exercisesTable)..where((t) => t.id.equals(exerciseId))).write(
      ExercisesTableCompanion(machineId: Value(machineId)),
    );
  });

  /// Corrects a machine. Another [pulley] is a correction too: the machine is
  /// the same one, only described better. With [numbersStand] the sessions on
  /// it keep the numbers its stack said and count for something else; without
  /// it only what comes after goes by the new one.
  Future<void> edit(
    String machineId, {
    required String name,
    String? setup,
    required double pulley,
    bool numbersStand = false,
  }) => transaction(() async {
    final machine = await getById(machineId);
    if (machine == null) return;
    await (update(
      exerciseMachinesTable,
    )..where((t) => t.id.equals(machineId))).write(
      ExerciseMachinesTableCompanion(
        name: Value(name.trim()),
        setup: Value(_text(setup)),
        pulley: Value(pulley),
      ),
    );
    if (machine.pulley == pulley) return;

    final exercise = await db.exercisesDao.getById(machine.exerciseId);
    if (exercise == null) return;
    final running =
        await (select(workoutExercisesTable).join([
              innerJoin(
                workoutsTable,
                workoutsTable.id.equalsExp(workoutExercisesTable.workoutId),
              ),
            ])..where(
              workoutExercisesTable.machineId.equals(machineId) &
                  workoutsTable.endedAt.isNull(),
            ))
            .map((r) => r.readTable(workoutExercisesTable))
            .get();
    for (final row in running) {
      await db.workoutsDao.restack(row.id, pulley, numbersStand: numbersStand);
    }
    if (exercise.machineId == machineId) {
      await db.workoutsDao.setUsualPulley(
        machine.exerciseId,
        pulley,
        numbersStand: numbersStand,
        machineId: machineId,
      );
    } else {
      if (numbersStand) {
        await db.workoutsDao.restackFinished(
          machine.exerciseId,
          pulley,
          machineId: machineId,
        );
      }
      await db.recordsDao.rebuildRecordsFor([machine.exerciseId]);
    }
  });

  /// Out of the choice. What was done on it keeps its name and its pulley;
  /// a session still running goes on without one.
  Future<void> remove(String machineId) => transaction(() async {
    await (update(exerciseMachinesTable)..where((t) => t.id.equals(machineId)))
        .write(const ExerciseMachinesTableCompanion(isArchived: Value(true)));
    await (update(exercisesTable)..where((t) => t.machineId.equals(machineId)))
        .write(const ExercisesTableCompanion(machineId: Value(null)));
    await customUpdate(
      'UPDATE workout_exercises SET machine_id = NULL WHERE machine_id = ? '
      'AND workout_id IN (SELECT id FROM workouts WHERE ended_at IS NULL)',
      variables: [Variable.withString(machineId)],
      updates: {workoutExercisesTable},
    );
  });
}
