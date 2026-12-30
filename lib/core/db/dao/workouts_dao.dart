import 'dart:async';

import 'package:collection/collection.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../calc/deload.dart';
import '../../calc/plateau.dart';
import '../../calc/progression.dart';
import '../../calc/recovery.dart';
import '../../calc/schedule.dart';
import '../../calc/volume.dart';
import '../database.dart';
import '../models.dart';
import '../past_workout.dart';

part 'workouts_dao.drift.dart';

/// What [WorkoutsDao.deleteWorkoutCompletely] removed.
class DeletedWorkout {
  const DeletedWorkout({
    required this.existed,
    required this.wasRunning,
    required this.exerciseIds,
    this.healthConnectId,
  });

  final bool existed;

  /// True when the deleted session was the one with `ended_at IS NULL`, so the
  /// caller knows to tear down the timer and the in-progress flag as well.
  final bool wasRunning;

  final Set<String> exerciseIds;

  /// Where the session lives in Health Connect, when FitLog wrote it there,
  /// so it can be taken out there as well.
  final String? healthConnectId;
}

const _uuid = Uuid();

@DriftAccessor(
  tables: [
    WorkoutsTable,
    WorkoutExercisesTable,
    WorkoutSetsTable,
    ExercisesTable,
    ExerciseMachinesTable,
    RoutinesTable,
    RoutineExercisesTable,
    RoutineSetsTable,
    PersonalRecordsTable,
  ],
)
class WorkoutsDao extends DatabaseAccessor<AppDatabase>
    with _$WorkoutsDaoMixin {
  WorkoutsDao(super.db);

  // --- The running session --------------------------------------------------

  /// There can only ever be one workout with `ended_at IS NULL`; the
  /// database holds to that (DECISIONS 245). The newest, should a device
  /// from before the guard have two: a lookup that threw on two stopped
  /// ticking off, totals and hints altogether.
  Future<WorkoutRow?> getActiveWorkoutRow() =>
      (select(workoutsTable)
            ..where((t) => t.endedAt.isNull())
            ..orderBy([(t) => OrderingTerm.desc(t.startedAt)])
            ..limit(1))
          .getSingleOrNull();

  /// The workout finished most recently, by when it started.
  Future<WorkoutRow?> lastFinished() =>
      (select(workoutsTable)
            ..where((t) => t.endedAt.isNotNull())
            ..orderBy([(t) => OrderingTerm.desc(t.startedAt)])
            ..limit(1))
          .getSingleOrNull();

  /// The same, as it changes.
  Stream<WorkoutRow?> watchLastFinished() =>
      (select(workoutsTable)
            ..where((t) => t.endedAt.isNotNull())
            ..orderBy([(t) => OrderingTerm.desc(t.startedAt)])
            ..limit(1))
          .watchSingleOrNull();

  Stream<WorkoutDetail?> watchActiveWorkout() {
    return customSelect(
      'SELECT id FROM workouts WHERE ended_at IS NULL LIMIT 1',
      // The exercises table is in here because the detail carries the
      // exercise row itself, and its type decides which columns the set table
      // offers. Change how an exercise is done while a session is running and
      // the table has to follow on the next frame, not the next write.
      readsFrom: {
        workoutsTable,
        workoutExercisesTable,
        workoutSetsTable,
        exercisesTable,
        exerciseMachinesTable,
      },
    ).watch().asyncMap((rows) async {
      if (rows.isEmpty) return null;
      return getWorkoutDetail(rows.first.read<String>('id'));
    });
  }

  /// Starts a session, optionally pre-filled from a routine.
  ///
  /// Throws when a session is already running: the UI must resume that one.
  Future<String> startWorkout({
    String? routineId,
    String? name,
    required int defaultRestSeconds,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now().millisecondsSinceEpoch;

    await transaction(() async {
      // Asked inside the transaction that starts one: asked before it, two
      // quick taps both heard "none" and both started (DECISIONS 245).
      final running = await getActiveWorkoutRow();
      if (running != null) {
        throw StateError('Er loopt al een workout (${running.id})');
      }
      // One session at a time, and cardio is one too (DECISIONS 384).
      if (await db.cardioDao.runningRow() != null) {
        throw StateError('Er loopt al een cardiosessie');
      }

      RoutineRow? routine;
      if (routineId != null) {
        routine = await (select(
          routinesTable,
        )..where((t) => t.id.equals(routineId))).getSingleOrNull();
      }

      await into(workoutsTable).insert(
        WorkoutsTableCompanion.insert(
          id: id,
          routineId: Value(routine?.id),
          planSessionId: Value(routine?.planId == null ? null : routine?.id),
          name: name ?? routine?.name ?? 'Losse workout',
          colorIndex: Value(routine?.colorIndex),
          startedAt: now,
          notes: const Value(null),
        ),
      );

      if (routine == null) return;

      final routineExercises =
          await (select(routineExercisesTable)
                ..where((t) => t.routineId.equals(routine!.id))
                ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
              .get();
      final usual = await _usualMachines(
        routineExercises.map((e) => e.exerciseId),
      );

      for (var i = 0; i < routineExercises.length; i++) {
        final re = routineExercises[i];
        final weId = _uuid.v4();
        await into(workoutExercisesTable).insert(
          WorkoutExercisesTableCompanion.insert(
            id: weId,
            workoutId: id,
            exerciseId: re.exerciseId,
            sortOrder: i,
            restSeconds: Value(re.restSeconds ?? defaultRestSeconds),
            supersetGroup: Value(re.supersetGroup),
            notes: Value(re.notes),
            pulley: Value(usual[re.exerciseId]?.pulley ?? 1),
            machineId: Value(usual[re.exerciseId]?.machineId),
          ),
        );

        final plannedSets =
            await (select(routineSetsTable)
                  ..where((t) => t.routineExerciseId.equals(re.id))
                  ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
                .get();

        await batch((b) {
          for (var j = 0; j < plannedSets.length; j++) {
            final s = plannedSets[j];
            b.insert(
              workoutSetsTable,
              WorkoutSetsTableCompanion.insert(
                id: _uuid.v4(),
                workoutExerciseId: weId,
                sortOrder: j,
                setType: Value(s.setType),
                rpe: Value(rpeOf(s.setType)),
                weightKg: Value(s.targetWeightKg),
                reps: Value(s.targetReps),
                durationSeconds: Value(s.targetDurationSeconds),
                distanceM: Value(s.targetDistanceM),
              ),
            );
          }
        });
      }
    });

    return id;
  }

  /// Starts a new session with the same shape as [sourceWorkoutId].
  ///
  /// The exercises, their order, their supersets, their rests and their notes
  /// come over, and so does the number of sets and what type each one was. The
  /// weights and reps do not: they are what the previous column is for, and
  /// carrying them over would present last week's numbers as if they were
  /// already logged today.
  /// In one go: a step that failed left an empty session running
  /// (DECISIONS 287).
  Future<String> startFromWorkout(
    String sourceWorkoutId, {
    required int defaultRestSeconds,
  }) => transaction(() async {
    final source = await getWorkoutDetail(sourceWorkoutId);
    if (source == null) {
      throw StateError('Workout $sourceWorkoutId bestaat niet');
    }

    final id = await startWorkout(
      name: source.workout.name,
      defaultRestSeconds: defaultRestSeconds,
    );
    // Doing a session again keeps its colour, the way it keeps its name.
    await (update(workoutsTable)..where((t) => t.id.equals(id))).write(
      WorkoutsTableCompanion(colorIndex: Value(source.workout.colorIndex)),
    );

    await transaction(() async {
      for (var i = 0; i < source.exercises.length; i++) {
        final from = source.exercises[i];
        final weId = _uuid.v4();
        await into(workoutExercisesTable).insert(
          WorkoutExercisesTableCompanion.insert(
            id: weId,
            workoutId: id,
            exerciseId: from.exercise.id,
            sortOrder: i,
            restSeconds: Value(from.workoutExercise.restSeconds),
            supersetGroup: Value(from.workoutExercise.supersetGroup),
            notes: Value(from.workoutExercise.notes),
            isUnilateral: Value(from.workoutExercise.isUnilateral),
            // The machine you last chose, which need not be that day's.
            pulley: Value(from.exercise.usualPulley),
            machineId: Value(from.exercise.machineId),
          ),
        );

        // An attempt at a record is not part of doing the session again. With
        // nothing else to do in it, the exercise gets one ordinary set.
        //
        // Which arm a set was for comes along: without it, three sets per arm
        // came back as six with both (DECISIONS 369).
        final shape = [
          for (final set in from.sets)
            if (!set.isAttempt) (type: set.setType, side: set.side),
        ];
        if (from.hasAttempt &&
            shape.every((s) => s.type == SetType.warmup.wire)) {
          for (final side
              in from.workoutExercise.isUnilateral
                  ? const [SetSide.left, SetSide.right]
                  : const <SetSide?>[null]) {
            shape.add((type: SetType.normal.wire, side: side?.wire));
          }
        }
        await batch((b) {
          for (var j = 0; j < shape.length; j++) {
            b.insert(
              workoutSetsTable,
              WorkoutSetsTableCompanion.insert(
                id: _uuid.v4(),
                workoutExerciseId: weId,
                sortOrder: j,
                setType: Value(shape[j].type),
                rpe: Value(rpeOf(shape[j].type)),
                side: Value(shape[j].side),
              ),
            );
          }
        });
      }
    });

    return id;
  });

  // --- Reading --------------------------------------------------------------

  Future<WorkoutDetail?> getWorkoutDetail(String workoutId) async {
    final workout = await (select(
      workoutsTable,
    )..where((t) => t.id.equals(workoutId))).getSingleOrNull();
    if (workout == null) return null;
    return WorkoutDetail(
      workout: workout,
      exercises: await _loadWorkoutExercises(workoutId),
    );
  }

  Future<bool> isRunning() async => await getActiveWorkoutRow() != null;

  Stream<WorkoutDetail?> watchWorkoutDetail(String workoutId) {
    return customSelect(
      'SELECT id FROM workouts WHERE id = ?',
      variables: [Variable.withString(workoutId)],
      // The exercises table is in here because the detail carries the
      // exercise row itself, and its type decides which columns the set table
      // offers. Change how an exercise is done while a session is running and
      // the table has to follow on the next frame, not the next write.
      readsFrom: {
        workoutsTable,
        workoutExercisesTable,
        workoutSetsTable,
        exercisesTable,
        exerciseMachinesTable,
      },
    ).watch().asyncMap((rows) async {
      if (rows.isEmpty) return null;
      return getWorkoutDetail(workoutId);
    });
  }

  Future<List<WorkoutExerciseDetail>> _loadWorkoutExercises(
    String workoutId,
  ) async {
    final joined =
        await (select(workoutExercisesTable)
              ..where((t) => t.workoutId.equals(workoutId))
              ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
            .join([
              innerJoin(
                exercisesTable,
                exercisesTable.id.equalsExp(workoutExercisesTable.exerciseId),
              ),
              leftOuterJoin(
                exerciseMachinesTable,
                exerciseMachinesTable.id.equalsExp(
                  workoutExercisesTable.machineId,
                ),
              ),
            ])
            .get();
    if (joined.isEmpty) return const [];

    final ids = joined
        .map((r) => r.readTable(workoutExercisesTable).id)
        .toList();
    final sets =
        await (select(workoutSetsTable)
              ..where((t) => t.workoutExerciseId.isIn(ids))
              ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
            .get();

    return joined
        .map((row) {
          final we = row.readTable(workoutExercisesTable);
          return WorkoutExerciseDetail(
            workoutExercise: we,
            exercise: row.readTable(exercisesTable),
            machine: row.readTableOrNull(exerciseMachinesTable),
            sets: sets
                .where((s) => s.workoutExerciseId == we.id)
                .toList(growable: false),
          );
        })
        .toList(growable: false);
  }

  // --- Editing the session --------------------------------------------------

  /// Adds exercises to a session.
  ///
  /// [warmupSets] comes from the user's preference: the exercise then starts
  /// with that many warm-up rows above its first working set.
  Future<List<String>> addExercises(
    String workoutId,
    List<String> exerciseIds, {
    required int defaultRestSeconds,
    int warmupSets = 0,
  }) async {
    final created = <String>[];
    await transaction(() async {
      await db.exercisesDao.settlePulleys(exerciseIds);
      final usual = await _usualMachines(exerciseIds);
      final max = workoutExercisesTable.sortOrder.max();
      final row =
          await (selectOnly(workoutExercisesTable)
                ..addColumns([max])
                ..where(workoutExercisesTable.workoutId.equals(workoutId)))
              .getSingle();
      var next = (row.read(max) ?? -1) + 1;

      for (final exerciseId in exerciseIds) {
        final id = _uuid.v4();
        created.add(id);
        await into(workoutExercisesTable).insert(
          WorkoutExercisesTableCompanion.insert(
            id: id,
            workoutId: workoutId,
            exerciseId: exerciseId,
            sortOrder: next++,
            restSeconds: Value(defaultRestSeconds),
            pulley: Value(usual[exerciseId]?.pulley ?? 1),
            machineId: Value(usual[exerciseId]?.machineId),
          ),
        );
        // A new exercise always ends up with at least one working set so
        // there is something to tap, preceded by the configured warm-ups.
        final rows = <WorkoutSetsTableCompanion>[
          for (var w = 0; w < warmupSets.clamp(0, 5); w++)
            WorkoutSetsTableCompanion.insert(
              id: _uuid.v4(),
              workoutExerciseId: id,
              sortOrder: w,
              setType: Value(SetType.warmup.wire),
            ),
          WorkoutSetsTableCompanion.insert(
            id: _uuid.v4(),
            workoutExerciseId: id,
            sortOrder: warmupSets.clamp(0, 5),
          ),
        ];
        await batch((b) => b.insertAll(workoutSetsTable, rows));
      }
    });
    return created;
  }

  /// Takes the exercise out; a superset it leaves with one in it is no
  /// superset any more (DECISIONS 286).
  Future<void> removeExercise(String workoutExerciseId) =>
      transaction(() async {
        final row = await (select(
          workoutExercisesTable,
        )..where((t) => t.id.equals(workoutExerciseId))).getSingleOrNull();
        await (delete(
          workoutExercisesTable,
        )..where((t) => t.id.equals(workoutExerciseId))).go();
        final group = row?.supersetGroup;
        if (row == null || group == null) return;
        final left =
            await (select(workoutExercisesTable)..where(
                  (t) =>
                      t.workoutId.equals(row.workoutId) &
                      t.supersetGroup.equals(group),
                ))
                .get();
        if (left.length == 1) {
          await (update(
            workoutExercisesTable,
          )..where((t) => t.id.equals(left.single.id))).write(
            const WorkoutExercisesTableCompanion(supersetGroup: Value(null)),
          );
        }
      });

  Future<void> replaceExercise(
    String workoutExerciseId,
    String newExerciseId,
  ) async {
    await db.exercisesDao.settlePulleys([newExerciseId]);
    final usual = await _usualMachines([newExerciseId]);
    await (update(
      workoutExercisesTable,
    )..where((t) => t.id.equals(workoutExerciseId))).write(
      WorkoutExercisesTableCompanion(
        exerciseId: Value(newExerciseId),
        // What was put ready was for the other one.
        stallStep: const Value(null),
        pulley: Value(usual[newExerciseId]?.pulley ?? 1),
        machineId: Value(usual[newExerciseId]?.machineId),
      ),
    );
  }

  Future<void> reorderExercises(List<String> orderedIds) async {
    await batch((b) {
      for (var i = 0; i < orderedIds.length; i++) {
        b.update(
          workoutExercisesTable,
          WorkoutExercisesTableCompanion(sortOrder: Value(i)),
          where: (t) => t.id.equals(orderedIds[i]),
        );
      }
    });
  }

  Future<void> updateWorkoutExercise(
    String workoutExerciseId, {
    Value<int> restSeconds = const Value.absent(),
    Value<int?> supersetGroup = const Value.absent(),
    Value<String?> notes = const Value.absent(),
  }) async {
    await (update(
      workoutExercisesTable,
    )..where((t) => t.id.equals(workoutExerciseId))).write(
      WorkoutExercisesTableCompanion(
        restSeconds: restSeconds,
        supersetGroup: supersetGroup,
        notes: notes,
      ),
    );
  }

  // --- PR attempts ----------------------------------------------------------

  /// Puts an attempt at a record in an exercise: the ladder of warm-ups, and
  /// the attempt after it.
  ///
  /// What you already did stays, in front of the ladder. Only the sets still
  /// open make way for it (DECISIONS 365).
  Future<void> applyPrRamp({
    required String workoutExerciseId,
    required List<({double weightKg, int reps})> ladder,
  }) async {
    await transaction(() async {
      await (delete(workoutSetsTable)..where(
            (t) =>
                t.workoutExerciseId.equals(workoutExerciseId) &
                t.isCompleted.equals(false) &
                t.isSkipped.equals(false) &
                t.isMissed.equals(false),
          ))
          .go();
      final kept =
          await (select(workoutSetsTable)
                ..where((t) => t.workoutExerciseId.equals(workoutExerciseId))
                ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
              .get();

      await batch((b) {
        for (final (i, set) in kept.indexed) {
          b.update(
            workoutSetsTable,
            WorkoutSetsTableCompanion(sortOrder: Value(i)),
            where: (t) => t.id.equals(set.id),
          );
        }
        for (final (i, rung) in ladder.indexed) {
          final isAttempt = i == ladder.length - 1;
          b.insert(
            workoutSetsTable,
            WorkoutSetsTableCompanion.insert(
              id: _uuid.v4(),
              workoutExerciseId: workoutExerciseId,
              sortOrder: kept.length + i,
              setType: Value(
                isAttempt ? SetType.normal.wire : SetType.warmup.wire,
              ),
              weightKg: Value(rung.weightKg),
              reps: Value(rung.reps),
              isAttempt: Value(isAttempt),
            ),
          );
        }
      });
    });
  }

  /// One more attempt, after everything already in the exercise.
  Future<String> addAttempt(
    String workoutExerciseId, {
    required double weightKg,
  }) => transaction(() async {
    final id = await addSet(workoutExerciseId, weightKg: weightKg, reps: 1);
    await (update(workoutSetsTable)..where((t) => t.id.equals(id))).write(
      const WorkoutSetsTableCompanion(isAttempt: Value(true)),
    );
    return id;
  });

  /// Makes the attempts still open in an exercise ordinary sets.
  Future<void> dropOpenAttempts(String workoutExerciseId) =>
      (update(workoutSetsTable)..where(
            (t) =>
                t.workoutExerciseId.equals(workoutExerciseId) &
                t.isAttempt.equals(true) &
                t.isCompleted.equals(false) &
                t.isMissed.equals(false),
          ))
          .write(const WorkoutSetsTableCompanion(isAttempt: Value(false)));

  /// Writes how an attempt went, and nothing else: totals and records are the
  /// caller's.
  ///
  /// [at] is when it was lifted, for an answer given on the spot. Left out,
  /// it is a correction, and the moment stays what it was.
  Future<void> answerAttempt(
    String setId,
    AttemptAnswer answer, {
    DateTime? at,
  }) => updateSet(
    setId,
    isCompleted: Value(answer == AttemptAnswer.made),
    isMissed: Value(answer == AttemptAnswer.missed),
    isSkipped: const Value(false),
    completedAt: answer == AttemptAnswer.open
        ? const Value(null)
        : at == null
        ? const Value.absent()
        : Value(at.millisecondsSinceEpoch),
  );

  /// The heaviest weight that went up for the exercise of [setId], that set
  /// itself left out: the record an attempt has to beat, or null.
  Stream<double?> watchBestWithout(String setId) => customSelect(
    'SELECT MAX(ws.weight_kg) AS best FROM workout_sets ws '
    'JOIN workout_exercises we ON we.id = ws.workout_exercise_id '
    'WHERE we.exercise_id = (SELECT own.exercise_id FROM workout_exercises own '
    'JOIN workout_sets s ON s.workout_exercise_id = own.id WHERE s.id = ?) '
    'AND ws.id != ? AND ws.is_completed = 1 AND ws.set_type != ? '
    'AND ws.side IS NULL AND ws.weight_kg > 0 AND ws.reps > 0',
    variables: [
      Variable.withString(setId),
      Variable.withString(setId),
      Variable.withString(SetType.warmup.wire),
    ],
    readsFrom: {workoutSetsTable, workoutExercisesTable},
  ).watchSingle().map((row) => row.readNullable<double>('best'));

  /// Once, from v71: which sets of before were attempts, and which of those
  /// failed. Returns the exercises whose records have to be worked out again.
  ///
  /// The exercise carried both until then. Its singles were its attempts; the
  /// sets for reps after them were not. What failed is the heaviest single -
  /// one that ended up ticked off anyway, because that was the only way to
  /// say you had done it. A single well below the target is the lighter one
  /// offered after a miss: that one did go up.
  Future<Set<String>> markOldAttempts() async {
    final rows = await customSelect(
      'SELECT ws.id AS id, ws.weight_kg AS kg, we.id AS we_id, '
      'we.exercise_id AS exercise_id, we.workout_id AS workout_id, '
      'we.pr_target_weight_kg AS target, we.pr_result AS result '
      'FROM workout_sets ws '
      'JOIN workout_exercises we ON we.id = ws.workout_exercise_id '
      "WHERE we.is_pr_attempt = 1 AND ws.set_type != 'warmup' "
      'AND ws.side IS NULL AND COALESCE(ws.reps, 1) <= 1 '
      'ORDER BY we.id, ws.sort_order',
    ).get();

    final singles = <String, List<QueryRow>>{};
    for (final row in rows) {
      singles.putIfAbsent(row.read<String>('we_id'), () => []).add(row);
    }

    final changed = <String>{};
    for (final sets in singles.values) {
      var attempts = sets;
      if (sets.first.readNullable<String>('result') == 'failed') {
        double kg(QueryRow row) => row.readNullable<double>('kg') ?? 0;
        var missed = 0;
        for (var i = 1; i < sets.length; i++) {
          if (kg(sets[i]) >= kg(sets[missed])) missed = i;
        }
        final target = sets.first.readNullable<double>('target') ?? 0;
        if (kg(sets[missed]) < target * 0.97) {
          attempts = const [];
        } else {
          attempts = sets.sublist(0, missed + 1);
          await customStatement(
            'UPDATE workout_sets SET is_missed = 1, is_completed = 0, '
            'is_skipped = 0 WHERE id = ?',
            [sets[missed].read<String>('id')],
          );
          changed.add(sets[missed].read<String>('exercise_id'));
          // Its volume and its set go too. In plain SQL, as the step for 65:
          // a later version may have columns this one does not.
          await customStatement(
            'UPDATE workouts SET total_sets = ('
            'SELECT COUNT(*) FROM workout_sets ws '
            'JOIN workout_exercises we ON we.id = ws.workout_exercise_id '
            'WHERE we.workout_id = workouts.id AND ws.is_completed = 1 '
            "AND ws.set_type != 'warmup'), "
            'total_volume_kg = ('
            'SELECT COALESCE(SUM(ws.weight_kg * ws.reps), 0) '
            'FROM workout_sets ws '
            'JOIN workout_exercises we ON we.id = ws.workout_exercise_id '
            'WHERE we.workout_id = workouts.id AND ws.is_completed = 1 '
            "AND ws.set_type != 'warmup' AND ws.weight_kg > 0 "
            'AND ws.reps > 0) WHERE id = ?',
            [sets[missed].read<String>('workout_id')],
          );
        }
      }
      for (final set in attempts) {
        await customStatement(
          'UPDATE workout_sets SET is_attempt = 1 WHERE id = ?',
          [set.read<String>('id')],
        );
      }
    }
    return changed;
  }

  /// The heaviest single that has ever been completed for this exercise,
  /// together with when it happened. Used to prefill an attempt.
  Future<({double weightKg, int reps, DateTime at})?> bestOneRmSet(
    String exerciseId,
  ) async {
    final rows = await customSelect(
      'SELECT ws.weight_kg AS weight_kg, ws.reps AS reps, '
      'COALESCE(ws.completed_at, w.started_at) AS at, '
      // As reliableOneRm ranks them: a single is its own weight, and more
      // than twelve reps estimate nothing (DECISIONS 244).
      'CASE WHEN ws.reps = 1 THEN ws.weight_kg '
      'ELSE ws.weight_kg * (1 + ws.reps / 30.0) END AS estimate '
      'FROM workout_sets ws '
      'JOIN workout_exercises we ON we.id = ws.workout_exercise_id '
      'JOIN workouts w ON w.id = we.workout_id '
      'WHERE we.exercise_id = ? AND ws.is_completed = 1 '
      "AND ws.set_type != 'warmup' "
      'AND ws.weight_kg IS NOT NULL AND ws.reps IS NOT NULL '
      'AND ws.weight_kg > 0 AND ws.reps > 0 AND ws.reps <= 12 '
      'AND w.ended_at IS NOT NULL '
      'ORDER BY estimate DESC LIMIT 1',
      variables: [Variable.withString(exerciseId)],
      readsFrom: {workoutSetsTable, workoutExercisesTable, workoutsTable},
    ).get();
    if (rows.isEmpty) return null;

    final row = rows.first;
    return (
      weightKg: row.read<double>('weight_kg'),
      reps: row.read<int>('reps'),
      at: DateTime.fromMillisecondsSinceEpoch(row.read<int>('at')),
    );
  }

  /// Total working volume for one exercise inside [window], used for the
  /// neutral fatigue remark before an attempt.
  Future<double> recentVolumeFor(
    String exerciseId, {
    required Duration window,
    String? excludingWorkoutId,
  }) async {
    final since = DateTime.now().subtract(window).millisecondsSinceEpoch;
    final rows = await customSelect(
      'SELECT COALESCE(SUM(ws.weight_kg * ws.reps), 0) AS volume '
      'FROM workout_sets ws '
      'JOIN workout_exercises we ON we.id = ws.workout_exercise_id '
      'JOIN workouts w ON w.id = we.workout_id '
      'WHERE we.exercise_id = ? AND ws.is_completed = 1 '
      "AND ws.set_type != 'warmup' AND w.started_at >= ? "
      'AND (? IS NULL OR w.id != ?)',
      variables: [
        Variable.withString(exerciseId),
        Variable.withInt(since),
        Variable<String>(excludingWorkoutId),
        Variable<String>(excludingWorkoutId),
      ],
      readsFrom: {workoutSetsTable, workoutExercisesTable, workoutsTable},
    ).get();
    return rows.first.read<double>('volume');
  }

  /// Every completed working set of every finished workout since [since] - and
  /// every attempt that was missed, which was just as heavy - with the
  /// exercise and session facts the recovery estimate needs.
  ///
  /// The muscle attribution happens in `core/calc/recovery.dart` rather than
  /// here: secondary muscles are a JSON array in a text column, which SQL
  /// cannot split, and the arithmetic is worth testing without a database.
  Future<List<RecoverySet>> recoverySets({required DateTime since}) async =>
      _recoverySetsQuery(since).get().then(_toRecoverySets);

  /// The same, re-emitted whenever anything it reads changes.
  Stream<List<RecoverySet>> watchRecoverySets({required DateTime since}) =>
      _watchHistory(since, () => recoverySets(since: since));

  Selectable<QueryRow> _recoverySetsQuery(DateTime since) {
    return customSelect(
      'SELECT w.id AS workout_id, w.started_at AS started_at, '
      'w.perceived_effort AS perceived_effort, '
      'we.exercise_id AS exercise_id, ws.is_attempt AS is_attempt, '
      'e.name AS exercise_name, e.primary_muscle AS primary_muscle, '
      'e.secondary_muscles AS secondary_muscles, e.category AS category, '
      'ws.weight_kg AS weight_kg, ws.reps AS reps, ws.rpe AS rpe, '
      'ws.set_type AS set_type '
      'FROM workout_sets ws '
      'JOIN workout_exercises we ON we.id = ws.workout_exercise_id '
      'JOIN workouts w ON w.id = we.workout_id '
      'JOIN exercises e ON e.id = we.exercise_id '
      'WHERE (ws.is_completed = 1 OR ws.is_missed = 1) AND ws.set_type != ? '
      'AND w.ended_at IS NOT NULL AND w.started_at >= ? '
      'ORDER BY w.started_at',
      variables: [
        Variable.withString(SetType.warmup.wire),
        Variable.withInt(since.millisecondsSinceEpoch),
      ],
      readsFrom: {
        workoutSetsTable,
        workoutExercisesTable,
        workoutsTable,
        exercisesTable,
      },
    );
  }

  List<RecoverySet> _toRecoverySets(List<QueryRow> rows) {
    return [
      for (final row in rows)
        RecoverySet(
          workoutId: row.read<String>('workout_id'),
          startedAt: DateTime.fromMillisecondsSinceEpoch(
            row.read<int>('started_at'),
          ),
          exerciseId: row.read<String>('exercise_id'),
          exerciseName: row.read<String>('exercise_name'),
          primaryMuscle: row.read<String>('primary_muscle'),
          secondaryMuscles: decodeMuscleList(
            row.read<String>('secondary_muscles'),
          ),
          category: ExerciseCategory.fromWire(row.read<String>('category')),
          setType: SetType.fromWire(row.read<String>('set_type')),
          isPrAttempt: row.read<bool>('is_attempt'),
          effort: PerceivedEffort.fromWire(
            row.readNullable<String>('perceived_effort'),
          ),
          weightKg: row.readNullable<double>('weight_kg'),
          reps: row.readNullable<int>('reps'),
          rpe: row.readNullable<double>('rpe'),
        ),
    ];
  }

  /// Every completed working set since [since], of every exercise, oldest
  /// first: what telling progress from a plateau reads.
  Future<List<ProgressSet>> progressSets({required DateTime since}) =>
      _progressSetsQuery(since).get().then(_toProgressSets);

  /// The same, re-emitted whenever anything it reads changes.
  Stream<List<ProgressSet>> watchProgressSets({required DateTime since}) =>
      _watchHistory(
        since,
        () => progressSets(since: since),
        // Not in the query, but what stands still is counted from there.
        also: [db.stallStepsTable, db.deloadWeeksTable],
      );

  /// What [read] gives over the finished sessions since [since], again each
  /// time those change.
  ///
  /// A set ticked off in the running session touches the same tables and
  /// changes nothing here, yet had years of sets read and counted again,
  /// between two sets (DECISIONS 379). So the finished sets are first boiled
  /// down to one text, in the database, and only another text is news. A
  /// change to [also], or to an exercise itself, always is.
  Stream<List<T>> _watchHistory<T>(
    DateTime since,
    Future<List<T>> Function() read, {
    List<TableInfo<Table, Object?>> also = const [],
  }) {
    final always = {
      exercisesTable.actualTableName,
      for (final table in also) table.actualTableName,
    };
    late final StreamController<List<T>> out;
    StreamSubscription<Set<TableUpdate>>? updates;
    String? last;
    // The first time, and after a change that is news whatever the text says.
    var sure = true;
    // Whether there is anything to look at since the last look.
    var stale = true;
    var looking = false;

    Future<void> look() async {
      if (looking) return;
      looking = true;
      try {
        // Not while nobody takes it in: a page under another one waits until
        // it is on top again.
        while (stale && !out.isPaused && !out.isClosed) {
          stale = false;
          final news = sure;
          sure = false;
          final now = await _historyPrint(since);
          if (!news && now == last) continue;
          final rows = await read();
          last = now;
          if (!out.isClosed) out.add(rows);
        }
      } catch (error, stack) {
        sure = true;
        if (!out.isClosed) out.addError(error, stack);
      } finally {
        looking = false;
      }
    }

    out = StreamController(
      onListen: () {
        updates = db
            .tableUpdates(
              TableUpdateQuery.onAllTables([
                workoutSetsTable,
                workoutExercisesTable,
                workoutsTable,
                exercisesTable,
                ...also,
              ]),
            )
            .listen((touched) {
              sure |= touched.any((update) => always.contains(update.table));
              stale = true;
              unawaited(look());
            });
        unawaited(look());
      },
      onResume: () => unawaited(look()),
      onCancel: () {
        unawaited(out.close());
        return updates?.cancel();
      },
    );
    return out.stream;
  }

  /// Everything that counts of the finished sets since [since], as one text.
  Future<String> _historyPrint(DateTime since) async {
    final row = await customSelect(
      "SELECT group_concat(line, ';') AS print FROM ("
      "SELECT w.rowid || ',' || w.started_at || ',' || w.is_deload || ',' || "
      "w.is_light || ',' || COALESCE(w.perceived_effort, '') || ',' || "
      "we.rowid || ',' || we.exercise_id || ',' || we.sort_order || ',' || "
      "COALESCE(we.machine_id, '') || ',' || ws.rowid || ',' || "
      "ws.sort_order || ',' || ws.set_type || ',' || ws.is_completed || "
      "ws.is_missed || ws.is_attempt || ',' || COALESCE(ws.weight_kg, '') "
      "|| ',' || COALESCE(ws.reps, '') || ',' || "
      "COALESCE(ws.duration_seconds, '') || ',' || COALESCE(ws.rpe, '') || "
      "',' || COALESCE(ws.side, '') AS line "
      'FROM workouts w '
      'JOIN workout_exercises we ON we.workout_id = w.id '
      'JOIN workout_sets ws ON ws.workout_exercise_id = we.id '
      'WHERE w.ended_at IS NOT NULL AND w.started_at >= ? '
      'AND (ws.is_completed = 1 OR ws.is_missed = 1) '
      'ORDER BY w.rowid, we.rowid, ws.rowid)',
      variables: [Variable.withInt(since.millisecondsSinceEpoch)],
    ).getSingle();
    return row.readNullable<String>('print') ?? '';
  }

  /// The same once, up to [until].
  Future<List<ProgressSet>> progressSetsBetween(
    DateTime since,
    DateTime until,
  ) async => _toProgressSets(await _progressSetsQuery(since, until).get());

  Selectable<QueryRow> _progressSetsQuery(DateTime since, [DateTime? until]) {
    return customSelect(
      'SELECT w.id AS workout_id, w.started_at AS started_at, '
      'w.is_deload AS is_deload, w.is_light AS is_light, '
      'we.exercise_id AS exercise_id, e.name AS exercise_name, '
      'e.primary_muscle AS primary_muscle, ws.set_type AS set_type, '
      'e.category AS category, ws.weight_kg AS weight_kg, ws.reps AS reps, '
      'ws.duration_seconds AS duration_seconds, ws.side AS side, '
      'we.machine_id AS machine_id '
      'FROM workout_sets ws '
      'JOIN workout_exercises we ON we.id = ws.workout_exercise_id '
      'JOIN workouts w ON w.id = we.workout_id '
      'JOIN exercises e ON e.id = we.exercise_id '
      'WHERE ws.is_completed = 1 AND ws.set_type != ? '
      'AND w.ended_at IS NOT NULL AND w.started_at >= ? '
      '${until == null ? '' : 'AND w.started_at < ? '}'
      'ORDER BY w.started_at, we.sort_order, ws.sort_order',
      variables: [
        Variable.withString(SetType.warmup.wire),
        Variable.withInt(since.millisecondsSinceEpoch),
        if (until != null) Variable.withInt(until.millisecondsSinceEpoch),
      ],
      readsFrom: {
        workoutSetsTable,
        workoutExercisesTable,
        workoutsTable,
        exercisesTable,
      },
    );
  }

  List<ProgressSet> _toProgressSets(List<QueryRow> rows) {
    return [
      for (final row in rows)
        ProgressSet(
          workoutId: row.read<String>('workout_id'),
          startedAt: DateTime.fromMillisecondsSinceEpoch(
            row.read<int>('started_at'),
          ),
          exerciseName: row.read<String>('exercise_name'),
          exerciseId: row.read<String>('exercise_id'),
          primaryMuscle: row.read<String>('primary_muscle'),
          category: ExerciseCategory.fromWire(row.read<String>('category')),
          weightKg: row.readNullable<double>('weight_kg'),
          reps: row.readNullable<int>('reps'),
          durationSeconds: row.readNullable<int>('duration_seconds'),
          side: row.readNullable<String>('side'),
          machineId: row.readNullable<String>('machine_id'),
          isDeload: row.read<bool>('is_deload'),
          isLight: row.read<bool>('is_light'),
          isDrop: row.read<String>('set_type') == SetType.drop.wire,
        ),
    ];
  }

  /// Records how heavy the session felt. Null clears the rating again.
  Future<void> setPerceivedEffort(
    String workoutId,
    PerceivedEffort? effort,
  ) async {
    await (update(workoutsTable)..where((t) => t.id.equals(workoutId))).write(
      WorkoutsTableCompanion(perceivedEffort: Value(effort?.wire)),
    );
  }

  Future<void> renameWorkout(String workoutId, String name) async {
    await (update(workoutsTable)..where((t) => t.id.equals(workoutId))).write(
      WorkoutsTableCompanion(name: Value(name)),
    );
  }

  Future<void> setWorkoutNotes(String workoutId, String? notes) async {
    await (update(workoutsTable)..where((t) => t.id.equals(workoutId))).write(
      WorkoutsTableCompanion(notes: Value(notes)),
    );
  }

  // --- Sets -----------------------------------------------------------------

  Future<String> addSet(
    String workoutExerciseId, {
    SetType setType = SetType.normal,
    double? weightKg,
    int? reps,
    int? durationSeconds,
    double? distanceM,
    double? rpe,
    SetSide? side,
  }) async {
    final id = _uuid.v4();
    final max = workoutSetsTable.sortOrder.max();
    final row =
        await (selectOnly(workoutSetsTable)
              ..addColumns([max])
              ..where(
                workoutSetsTable.workoutExerciseId.equals(workoutExerciseId),
              ))
            .getSingle();
    await into(workoutSetsTable).insert(
      WorkoutSetsTableCompanion.insert(
        id: id,
        workoutExerciseId: workoutExerciseId,
        sortOrder: (row.read(max) ?? -1) + 1,
        setType: Value(setType.wire),
        weightKg: Value(weightKg),
        reps: Value(reps),
        durationSeconds: Value(durationSeconds),
        distanceM: Value(distanceM),
        rpe: Value(rpe),
        side: Value(side?.wire),
      ),
    );
    return id;
  }

  /// Hangs a drop from the set [parentId], under the drops it has already.
  /// Returns its id, or null when the set is gone (DECISIONS 382).
  Future<String?> addDrop(String parentId, {double? weightKg, int? reps}) =>
      transaction(() async {
        final family = await setWithDrops(parentId);
        if (family.isEmpty) return null;
        final after = family.last;
        await (update(workoutSetsTable)..where(
              (t) =>
                  t.workoutExerciseId.equals(after.workoutExerciseId) &
                  t.sortOrder.isBiggerThanValue(after.sortOrder),
            ))
            .write(
              WorkoutSetsTableCompanion.custom(
                sortOrder: workoutSetsTable.sortOrder + const Constant(1),
              ),
            );
        final id = _uuid.v4();
        await into(workoutSetsTable).insert(
          WorkoutSetsTableCompanion.insert(
            id: id,
            workoutExerciseId: after.workoutExerciseId,
            sortOrder: after.sortOrder + 1,
            setType: Value(SetType.drop.wire),
            side: Value(family.first.side),
            weightKg: Value(weightKg),
            reps: Value(reps),
          ),
        );
        return id;
      });

  /// The set [setId] with the drops that hang from it; of a drop, only itself.
  Future<List<WorkoutSetRow>> setWithDrops(String setId) async {
    final row = await getSet(setId);
    if (row == null) return const [];
    return withDrops(
      await (select(workoutSetsTable)
            ..where((t) => t.workoutExerciseId.equals(row.workoutExerciseId))
            ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
          .get(),
      setId,
    );
  }

  /// Inserts warm-up sets in front of the existing sets of an exercise.
  Future<void> prependWarmupSets(
    String workoutExerciseId,
    List<({double weightKg, int reps})> warmups,
  ) async {
    await transaction(() async {
      final existing =
          await (select(workoutSetsTable)
                ..where((t) => t.workoutExerciseId.equals(workoutExerciseId))
                ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
              .get();

      await batch((b) {
        for (var i = 0; i < existing.length; i++) {
          b.update(
            workoutSetsTable,
            WorkoutSetsTableCompanion(sortOrder: Value(warmups.length + i)),
            where: (t) => t.id.equals(existing[i].id),
          );
        }
        for (var i = 0; i < warmups.length; i++) {
          b.insert(
            workoutSetsTable,
            WorkoutSetsTableCompanion.insert(
              id: _uuid.v4(),
              workoutExerciseId: workoutExerciseId,
              sortOrder: i,
              setType: Value(SetType.warmup.wire),
              weightKg: Value(warmups[i].weightKg),
              reps: Value(warmups[i].reps),
            ),
          );
        }
      });
    });
  }

  Future<WorkoutSetRow?> getSet(String setId) => (select(
    workoutSetsTable,
  )..where((t) => t.id.equals(setId))).getSingleOrNull();

  /// The exercise a set is of, or null when the set is gone.
  Future<String?> exerciseOfSet(String setId) async {
    final row = await customSelect(
      'SELECT we.exercise_id AS exercise_id FROM workout_sets ws '
      'JOIN workout_exercises we ON we.id = ws.workout_exercise_id '
      'WHERE ws.id = ?',
      variables: [Variable.withString(setId)],
      readsFrom: {workoutSetsTable, workoutExercisesTable},
    ).getSingleOrNull();
    return row?.read<String>('exercise_id');
  }

  /// The exercise a session's exercise is, or null when it is gone.
  Future<String?> exerciseOfWorkoutExercise(String workoutExerciseId) async =>
      (await (select(
            workoutExercisesTable,
          )..where((t) => t.id.equals(workoutExerciseId))).getSingleOrNull())
          ?.exerciseId;

  /// Every exercise in [workoutId].
  Future<Set<String>> exercisesOfWorkout(String workoutId) async => {
    for (final row in await (select(
      workoutExercisesTable,
    )..where((t) => t.workoutId.equals(workoutId))).get())
      row.exerciseId,
  };

  Future<void> updateSet(
    String setId, {
    Value<double?> weightKg = const Value.absent(),
    Value<int?> reps = const Value.absent(),
    Value<int?> durationSeconds = const Value.absent(),
    Value<double?> distanceM = const Value.absent(),
    Value<double?> rpe = const Value.absent(),
    Value<String> setType = const Value.absent(),
    Value<bool> isCompleted = const Value.absent(),
    Value<int?> completedAt = const Value.absent(),
    Value<bool> isSkipped = const Value.absent(),
    Value<bool> isMissed = const Value.absent(),
  }) async {
    await (update(workoutSetsTable)..where((t) => t.id.equals(setId))).write(
      WorkoutSetsTableCompanion(
        weightKg: weightKg,
        reps: reps,
        durationSeconds: durationSeconds,
        distanceM: distanceM,
        rpe: rpe,
        setType: setType,
        isCompleted: isCompleted,
        completedAt: completedAt,
        isSkipped: isSkipped,
        isMissed: isMissed,
      ),
    );
  }

  /// Deletes the set with its drops, and closes the gap after it. Returns
  /// what went, so it can be put back ([restoreSet]).
  Future<List<WorkoutSetRow>> deleteSet(String setId) async {
    final rows = await setWithDrops(setId);
    if (rows.isEmpty) return const [];
    final row = rows.first;
    await transaction(() async {
      await (delete(
        workoutSetsTable,
      )..where((t) => t.id.isIn([for (final r in rows) r.id]))).go();
      final remaining =
          await (select(workoutSetsTable)
                ..where(
                  (t) => t.workoutExerciseId.equals(row.workoutExerciseId),
                )
                ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
              .get();
      await batch((b) {
        for (var i = 0; i < remaining.length; i++) {
          b.update(
            workoutSetsTable,
            WorkoutSetsTableCompanion(sortOrder: Value(i)),
            where: (t) => t.id.equals(remaining[i].id),
          );
        }
      });
    });
    return rows;
  }

  /// A set swiped away, back in its own place: the sets from there on move
  /// up one (DECISIONS 280). Nothing when its exercise is gone by now.
  Future<void> restoreSet(WorkoutSetRow row) => transaction(() async {
    final exercise = await (select(
      workoutExercisesTable,
    )..where((t) => t.id.equals(row.workoutExerciseId))).getSingleOrNull();
    if (exercise == null) return;
    final after =
        await (select(workoutSetsTable)
              ..where(
                (t) =>
                    t.workoutExerciseId.equals(row.workoutExerciseId) &
                    t.sortOrder.isBiggerOrEqualValue(row.sortOrder),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.sortOrder)]))
            .get();
    for (final set in after) {
      await (update(workoutSetsTable)..where((t) => t.id.equals(set.id))).write(
        WorkoutSetsTableCompanion(sortOrder: Value(set.sortOrder + 1)),
      );
    }
    await into(workoutSetsTable).insert(row, mode: InsertMode.insertOrIgnore);
  });

  // --- Previous performance -------------------------------------------------

  /// The **working** sets of the most recent finished workout that contained
  /// [exerciseId], in order. Used for the `VORIGE` column.
  ///
  /// Warm-ups are left out on purpose: last week's 40 kg warm-up must never
  /// show up as the thing to beat next to working set 1.
  /// The working sets of the last finished session of this exercise.
  ///
  /// [side] picks which history: null is the last time it was done with both
  /// hands, and a side is the last time it was done one at a time. Switching
  /// the exercise over therefore changes what the previous column shows, which
  /// is the point - a one-armed 15 kg has nothing to say about a two-handed
  /// 30 kg.
  ///
  /// An attempt at a record is not among them, made or missed: one heavy
  /// single is not what the sets of today go by. A session with nothing but
  /// an attempt in it is looked past, to the one before.
  ///
  /// With a [machineId] the last time on that machine goes before any other:
  /// the next one feels different, on the same pulley too (DECISIONS 373).
  /// Never been there, it is the last time anywhere, unless [onlyThere].
  Future<List<WorkoutSetRow>> previousSetsFor(
    String exerciseId, {
    String? excludingWorkoutId,
    SetSide? side,
    String? machineId,
    bool onlyThere = false,
  }) async {
    final rows = await customSelect(
      'SELECT we.id AS we_id FROM workout_exercises we '
      'JOIN workouts w ON w.id = we.workout_id '
      'WHERE we.exercise_id = ? AND w.ended_at IS NOT NULL '
      // A deload is not what you can do: the column and the hint look past
      // it, to the last ordinary time.
      'AND w.is_deload = 0 '
      'AND (? IS NULL OR w.id != ?) '
      'AND we.is_unilateral = ? '
      'AND (NOT EXISTS (SELECT 1 FROM workout_sets a '
      'WHERE a.workout_exercise_id = we.id AND a.is_attempt = 1) '
      'OR EXISTS (SELECT 1 FROM workout_sets o '
      'WHERE o.workout_exercise_id = we.id AND o.is_attempt = 0 '
      'AND o.set_type != ?)) '
      "${onlyThere ? 'AND we.machine_id = ? ' : ''}"
      'ORDER BY COALESCE(we.machine_id = ?, 0) DESC, w.started_at DESC '
      'LIMIT 1',
      variables: [
        Variable.withString(exerciseId),
        Variable<String>(excludingWorkoutId),
        Variable<String>(excludingWorkoutId),
        Variable.withInt(side == null ? 0 : 1),
        Variable.withString(SetType.warmup.wire),
        if (onlyThere) Variable<String>(machineId),
        Variable<String>(machineId),
      ],
      readsFrom: {workoutSetsTable, workoutExercisesTable, workoutsTable},
    ).get();
    if (rows.isEmpty) return const [];

    final weId = rows.first.read<String>('we_id');
    return (select(workoutSetsTable)
          ..where(
            (t) =>
                t.workoutExerciseId.equals(weId) &
                t.setType.equals(SetType.warmup.wire).not() &
                t.isAttempt.equals(false) &
                (side == null ? t.side.isNull() : t.side.equals(side.wire)),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .get();
  }

  /// What every exercise in [workoutId] looked like the last time you did it.
  ///
  /// One call instead of two per exercise per side. The screen used to ask for
  /// each of them separately, so a session with three exercises started seven
  /// queries that finished at seven different moments - and rebuilt the whole
  /// screen at each of them, in the middle of the page transition.
  Future<PreviousSession> previousSessionFor(String workoutId) async {
    final exercises = await (select(
      workoutExercisesTable,
    )..where((t) => t.workoutId.equals(workoutId))).get();

    final sets = <PreviousKey, List<WorkoutSetRow>>{};
    final notes = <String, String>{};

    for (final exercise in exercises) {
      // One hand at a time is two histories; both hands is one. Asking for the
      // sides an exercise is not being done with would be work for nothing.
      final sides = exercise.isUnilateral
          ? const <SetSide?>[SetSide.left, SetSide.right]
          : const <SetSide?>[null];

      for (final side in sides) {
        sets[(
          exerciseId: exercise.exerciseId,
          side: side,
        )] = await previousSetsFor(
          exercise.exerciseId,
          excludingWorkoutId: workoutId,
          side: side,
          machineId: exercise.machineId,
        );
      }

      final note = await previousNoteFor(
        exercise.exerciseId,
        excludingWorkoutId: workoutId,
      );
      if (note != null) notes[exercise.exerciseId] = note;
    }

    // What the routine asks for, per exercise.
    final targets = <String, int>{
      for (final row in await customSelect(
        'SELECT re.exercise_id AS exercise_id, '
        'MAX(rs.target_reps) AS reps '
        'FROM workouts w '
        'JOIN routine_exercises re ON re.routine_id = w.routine_id '
        'JOIN routine_sets rs ON rs.routine_exercise_id = re.id '
        'WHERE w.id = ? AND rs.set_type != ? AND rs.target_reps > 0 '
        'GROUP BY re.exercise_id',
        variables: [
          Variable.withString(workoutId),
          Variable.withString(SetType.warmup.wire),
        ],
      ).get())
        row.read<String>('exercise_id'): row.read<int>('reps'),
    };

    // The weights used on each exercise over the last year, for the step.
    final steps = <String, double>{
      for (final e in exercises)
        e.exerciseId: ?await learnedStepFor(e.exerciseId, pulley: e.pulley),
    };

    return PreviousSession(
      sets: sets,
      notes: notes,
      targetReps: targets,
      weightSteps: steps,
    );
  }

  /// The step you take on [exerciseId], read off the weights of the last year
  /// (see `learnedWeightStep`), or null where the history shows none. A
  /// deload's lighter weights are not a step you took. With a [pulley], off
  /// the times you did it on one like that: 5 on that stack is another step
  /// in the hand than 5 on the next.
  Future<double?> learnedStepFor(String exerciseId, {double? pulley}) async {
    final since = DateTime.now()
        .subtract(const Duration(days: 365))
        .millisecondsSinceEpoch;
    final weights = await customSelect(
      'SELECT DISTINCT ws.weight_kg AS kg FROM workout_sets ws '
      'JOIN workout_exercises we ON we.id = ws.workout_exercise_id '
      'JOIN workouts w ON w.id = we.workout_id '
      'WHERE we.exercise_id = ? AND ws.is_completed = 1 '
      'AND ws.set_type != ? AND ws.weight_kg > 0 '
      'AND w.ended_at IS NOT NULL AND w.started_at >= ? AND w.is_deload = 0 '
      'AND (? IS NULL OR we.pulley = ?) '
      'ORDER BY ws.weight_kg LIMIT 60',
      variables: [
        Variable.withString(exerciseId),
        Variable.withString(SetType.warmup.wire),
        Variable.withInt(since),
        Variable<double>(pulley),
        Variable<double>(pulley),
      ],
    ).get();
    // Learned from the numbers on the stack: those are what is round.
    final on = pulley ?? 1;
    final step = learnedWeightStep([
      for (final row in weights) row.read<double>('kg') * on,
    ]);
    return step == null ? null : step / on;
  }

  /// Makes [workoutId] a session of a week of a schema: [sets] working sets
  /// more or fewer per exercise - never below one - and [reps] more or fewer
  /// per set.
  ///
  /// With [progress], FitLog keeps the numbers: every working set first gets
  /// what the hint would say, from the last time the exercise was done - one
  /// step heavier once every set reached the routine's target, the same
  /// until then - and the week's repetitions go on top of that.
  ///
  /// In one go: halfway, a session had some exercises of this week and
  /// some of last (DECISIONS 287).
  Future<void> makePlanWeek(
    String workoutId, {
    required int sets,
    required int reps,
    required bool progress,
    List<double> platesKg = const [],
    bool pounds = false,
  }) => transaction(() async {
    final workout = await getWorkoutDetail(workoutId);
    if (workout == null) return;

    for (final exercise in workout.exercises) {
      final working = [
        for (final s in exercise.sets)
          if (SetType.fromWire(s.setType).isOwnSet) s,
      ];
      if (working.isEmpty) continue;

      ProgressionHint? hint;
      if (progress) {
        final before = await previousSetsFor(
          exercise.exercise.id,
          excludingWorkoutId: workoutId,
          machineId: exercise.workoutExercise.machineId,
        );
        hint = progressionHint(
          category: exercise.category,
          last: [
            for (final s in before)
              if (s.isCompleted &&
                  !s.isSkipped &&
                  SetType.fromWire(s.setType).isOwnSet)
                HintSet(
                  weightKg: s.weightKg,
                  reps: s.reps,
                  durationSeconds: s.durationSeconds,
                  rpe: s.rpe,
                ),
          ],
          targetReps: working.first.reps,
          step:
              await learnedStepFor(
                exercise.exercise.id,
                pulley: exercise.pulley,
              ) ??
              defaultWeightStep(
                exercise.category,
                platesKg: platesKg,
                pounds: pounds,
                pulley: exercise.pulley,
              ),
        );
      }

      // A set fewer comes off the end; a set more is the last one again.
      var kept = working;
      if (sets < 0) {
        final drop = (-sets).clamp(0, working.length - 1);
        kept = working.sublist(0, working.length - drop);
        for (final gone in working.sublist(working.length - drop)) {
          await (delete(workoutSetsTable)..where(
                (t) => t.id.isIn([
                  for (final s in withDrops(exercise.sets, gone.id)) s.id,
                ]),
              ))
              .go();
        }
      }
      final added = <String>[];
      if (sets > 0) {
        final last = working.last;
        final after = exercise.sets
            .map((s) => s.sortOrder)
            .reduce((a, b) => a > b ? a : b);
        for (var i = 1; i <= sets; i++) {
          final id = _uuid.v4();
          added.add(id);
          await into(workoutSetsTable).insert(
            WorkoutSetsTableCompanion.insert(
              id: id,
              workoutExerciseId: exercise.workoutExercise.id,
              sortOrder: after + i,
              setType: Value(last.setType),
              rpe: Value(rpeOf(last.setType)),
              weightKg: Value(last.weightKg),
              reps: Value(last.reps),
              durationSeconds: Value(last.durationSeconds),
              distanceM: Value(last.distanceM),
              side: Value(last.side),
            ),
          );
        }
      }

      for (final (id, isDrop, setReps) in [
        for (final s in kept)
          for (final part in withDrops(exercise.sets, s.id))
            (part.id, part.isDrop, part.reps),
        for (final id in added) (id, false, working.last.reps),
      ]) {
        // A drop follows the set above it down; what the hint says is for
        // the sets that carry the work.
        final weight = isDrop ? null : hint?.weightKg;
        final base = (isDrop ? null : hint?.reps) ?? setReps;
        await (update(workoutSetsTable)..where((t) => t.id.equals(id))).write(
          WorkoutSetsTableCompanion(
            weightKg: weight == null ? const Value.absent() : Value(weight),
            reps: base == null
                ? const Value.absent()
                : Value((base + reps).clamp(1, 100)),
            durationSeconds: isDrop || hint?.seconds == null
                ? const Value.absent()
                : Value(hint!.seconds),
          ),
        );
      }
    }
  });

  /// Makes [workoutId] a deload session: marked as one, and every exercise
  /// lighter as [plan] says.
  ///
  /// A set with no value of its own takes last ordinary time's in its place
  /// before it is made lighter: a routine without targets would otherwise
  /// show - and store - the full weight greyed in from history. Weights land
  /// on the exercise's step, or on the smallest pair of [platesKg].
  /// [light] marks a single session made lighter outside a deload.
  ///
  /// In one go: halfway, a deload had some exercises lighter and some not
  /// (DECISIONS 287).
  Future<void> makeDeload(
    String workoutId,
    DeloadPlan plan, {
    List<double> platesKg = const [],
    bool pounds = false,
    bool light = false,
  }) => transaction(() async {
    await (update(workoutsTable)..where((t) => t.id.equals(workoutId))).write(
      WorkoutsTableCompanion(
        isDeload: const Value(true),
        isLight: light ? const Value(true) : const Value.absent(),
      ),
    );
    final workout = await getWorkoutDetail(workoutId);
    if (workout == null) return;

    for (final exercise in workout.exercises) {
      final labels = labelsOf(exercise.sets);
      final previous = <SetSide?, List<WorkoutSetRow>>{};
      for (final side in {for (final l in labels) l.side}) {
        previous[side] = await previousSetsFor(
          exercise.exercise.id,
          excludingWorkoutId: workoutId,
          side: side,
          machineId: exercise.workoutExercise.machineId,
        );
      }
      final step =
          await learnedStepFor(exercise.exercise.id, pulley: exercise.pulley) ??
          defaultWeightStep(
            exercise.category,
            platesKg: platesKg,
            pounds: pounds,
            pulley: exercise.pulley,
          );

      final inputs = <DeloadInput>[];
      for (var i = 0; i < exercise.sets.length; i++) {
        final row = exercise.sets[i];
        final last = matchingSet(previous[labels[i].side], labels[i]);
        inputs.add(
          DeloadInput(
            type: SetType.fromWire(row.setType),
            side: labels[i].side,
            weightKg: row.weightKg ?? last?.weightKg,
            reps: row.reps ?? last?.reps,
            durationSeconds: row.durationSeconds ?? last?.durationSeconds,
            distanceM: row.distanceM ?? last?.distanceM,
          ),
        );
      }

      final outputs = deloadExercise(inputs, plan: plan, stepKg: step);
      for (var i = 0; i < exercise.sets.length; i++) {
        final row = exercise.sets[i];
        final out = outputs[i];
        if (!out.kept) {
          await (delete(
            workoutSetsTable,
          )..where((t) => t.id.equals(row.id))).go();
          continue;
        }
        await (update(
          workoutSetsTable,
        )..where((t) => t.id.equals(row.id))).write(
          WorkoutSetsTableCompanion(
            weightKg: Value(out.weightKg),
            reps: Value(out.reps),
            durationSeconds: Value(out.durationSeconds),
            distanceM: Value(out.distanceM),
          ),
        );
      }
    }
  });

  /// Marks every set of an exercise that is still open as skipped, or clears
  /// those marks again.
  ///
  /// Only the open ones: a set you already ticked off was done, and skipping
  /// the exercise afterwards cannot unmake that.
  Future<int> setExerciseSkipped(
    String workoutExerciseId, {
    required bool skipped,
  }) async {
    return (update(workoutSetsTable)..where(
          (t) =>
              t.workoutExerciseId.equals(workoutExerciseId) &
              t.isCompleted.equals(false) &
              t.isMissed.equals(false) &
              t.isSkipped.equals(!skipped),
        ))
        .write(WorkoutSetsTableCompanion(isSkipped: Value(skipped)));
  }

  /// Turns doing this exercise one side at a time on or off.
  ///
  /// The sets are rebuilt, because the two modes are not the same sets: three
  /// sets with both hands become three left and three right, each with its own
  /// weight and reps, and back again. Nothing that was already ticked off is
  /// touched - those rows stay exactly as they were logged, and the rebuild
  /// only covers what is still empty.
  Future<void> setUnilateral(
    String workoutExerciseId, {
    required bool unilateral,
  }) async {
    await transaction(() async {
      final existing =
          await (select(workoutSetsTable)
                ..where((t) => t.workoutExerciseId.equals(workoutExerciseId))
                ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
              .get();

      // A skipped set is settled, the same as a completed one: you already
      // said what happened to it, so switching sides leaves it alone. So is
      // an attempt at a record, which is always done with both.
      final done = existing.where((s) => s.isSettled || s.isAttempt).toList();
      final open = existing.where((s) => !s.isSettled && !s.isAttempt).toList();

      // Warm-ups stay one per pair: warming up an arm at a time is still one
      // warm-up.
      final warmups = open
          .where((s) => SetType.fromWire(s.setType) == SetType.warmup)
          .toList();

      // How many working sets there are, counted as positions rather than as
      // rows: while the exercise is one-sided each position is already two
      // rows, and collapsing has to give one back - not two.
      final workingRows = open
          .where((s) => SetType.fromWire(s.setType) != SetType.warmup)
          .toList();
      final working = workingRows.where((s) => s.side != 'right').toList();

      await (delete(workoutSetsTable)..where(
            (t) =>
                t.workoutExerciseId.equals(workoutExerciseId) &
                t.isAttempt.equals(false) &
                t.isCompleted.equals(false) &
                t.isSkipped.equals(false),
          ))
          .go();

      var order = done.isEmpty ? 0 : done.last.sortOrder + 1;
      await batch((b) {
        for (final warmup in warmups) {
          b.insert(
            workoutSetsTable,
            WorkoutSetsTableCompanion.insert(
              id: _uuid.v4(),
              workoutExerciseId: workoutExerciseId,
              sortOrder: order++,
              setType: Value(warmup.setType),
              weightKg: Value(warmup.weightKg),
              reps: Value(warmup.reps),
              durationSeconds: Value(warmup.durationSeconds),
            ),
          );
        }

        for (final set in working.where((s) => !s.isDrop)) {
          // Going one-sided doubles the row; the weight does not come along,
          // because what you lift with one hand is not what you lifted with
          // two. The previous column fills that in from the right history.
          // Each arm gets the drops of the set.
          final sides = unilateral
              ? <SetSide?>[SetSide.left, SetSide.right]
              : <SetSide?>[null];
          for (final side in sides) {
            for (final part in withDrops(working, set.id)) {
              b.insert(
                workoutSetsTable,
                WorkoutSetsTableCompanion.insert(
                  id: _uuid.v4(),
                  workoutExerciseId: workoutExerciseId,
                  sortOrder: order++,
                  setType: Value(part.setType),
                  rpe: Value(rpeOf(part.setType)),
                  side: Value(side?.wire),
                ),
              );
            }
          }
        }
      });

      await (update(
        workoutExercisesTable,
      )..where((t) => t.id.equals(workoutExerciseId))).write(
        WorkoutExercisesTableCompanion(isUnilateral: Value(unilateral)),
      );
    });
  }

  // --- Pulleys --------------------------------------------------------------

  /// The pulley and the machine each of [exerciseIds] is usually done on.
  Future<Map<String, ({double pulley, String? machineId})>> _usualMachines(
    Iterable<String> exerciseIds,
  ) async => {
    for (final row in await db.exercisesDao.getByIds(exerciseIds.toSet()))
      row.id: (pulley: row.usualPulley, machineId: row.machineId),
  };

  /// How many finished sessions have a weight for [exerciseId] on another
  /// pulley than [notOn]: what there is to ask about when that is chosen. With
  /// a [machineId], only those on that machine.
  Future<int> sessionsWithWeight(
    String exerciseId, {
    required double notOn,
    String? machineId,
  }) async {
    final row = await customSelect(
      'SELECT COUNT(DISTINCT w.id) AS n FROM workouts w '
      'JOIN workout_exercises we ON we.workout_id = w.id '
      'JOIN workout_sets ws ON ws.workout_exercise_id = we.id '
      'WHERE we.exercise_id = ? AND w.ended_at IS NOT NULL '
      'AND we.pulley != ? '
      'AND (? IS NULL OR we.machine_id = ?) '
      'AND ws.weight_kg > 0 AND (ws.is_completed = 1 OR ws.is_missed = 1)',
      variables: [
        Variable.withString(exerciseId),
        Variable.withReal(notOn),
        Variable<String>(machineId),
        Variable<String>(machineId),
      ],
    ).getSingle();
    return row.read<int>('n');
  }

  /// The machine this exercise is done on today, remembered for next time.
  ///
  /// The number on a set you did is what you read off the stack, so it stays
  /// and counts for something else now. A set still open keeps its weight, so
  /// it is as heavy as before on this machine too - unless [numbersStand]:
  /// then nothing was chosen before, and every number so far, in the sessions
  /// and routines before this one as well, is what a stack said
  /// (DECISIONS 372).
  Future<void> setPulley(
    String workoutExerciseId,
    double pulley, {
    required bool numbersStand,
  }) => transaction(() async {
    final row = await (select(
      workoutExercisesTable,
    )..where((t) => t.id.equals(workoutExerciseId))).getSingleOrNull();
    if (row == null) return;
    await restack(workoutExerciseId, pulley, numbersStand: numbersStand);
    await setUsualPulley(row.exerciseId, pulley, numbersStand: numbersStand);
  });

  /// The part of [setPulley] about this one exercise in its session.
  Future<void> restack(
    String workoutExerciseId,
    double pulley, {
    required bool numbersStand,
  }) => transaction(() async {
    final row = await (select(
      workoutExercisesTable,
    )..where((t) => t.id.equals(workoutExerciseId))).getSingleOrNull();
    if (row == null || row.pulley == pulley) return;

    await customUpdate(
      'UPDATE workout_sets SET weight_kg = weight_kg * ? / ? '
      'WHERE workout_exercise_id = ? AND weight_kg IS NOT NULL'
      '${numbersStand ? '' : ' AND (is_completed = 1 OR is_missed = 1)'}',
      variables: [
        Variable.withReal(row.pulley),
        Variable.withReal(pulley),
        Variable.withString(workoutExerciseId),
      ],
      updates: {workoutSetsTable},
    );
    await (update(workoutExercisesTable)
          ..where((t) => t.id.equals(workoutExerciseId)))
        .write(WorkoutExercisesTableCompanion(pulley: Value(pulley)));
    await recalculateTotals(row.workoutId);
  });

  /// Reads the finished sessions of [exerciseId], or only those on
  /// [machineId], as done on this [pulley]: the numbers stand, and count for
  /// something else. The records are the caller's.
  Future<void> restackFinished(
    String exerciseId,
    double pulley, {
    String? machineId,
  }) => transaction(() async {
    final other = await customSelect(
      'SELECT we.id AS id, we.workout_id AS workout_id '
      'FROM workout_exercises we JOIN workouts w ON w.id = we.workout_id '
      'WHERE we.exercise_id = ? AND w.ended_at IS NOT NULL '
      'AND we.pulley != ? AND (? IS NULL OR we.machine_id = ?)',
      variables: [
        Variable.withString(exerciseId),
        Variable.withReal(pulley),
        Variable<String>(machineId),
        Variable<String>(machineId),
      ],
    ).get();
    for (final row in other) {
      final id = row.read<String>('id');
      await customUpdate(
        'UPDATE workout_sets SET weight_kg = weight_kg * '
        '(SELECT pulley FROM workout_exercises WHERE id = ?) / ? '
        'WHERE workout_exercise_id = ? AND weight_kg IS NOT NULL',
        variables: [
          Variable.withString(id),
          Variable.withReal(pulley),
          Variable.withString(id),
        ],
        updates: {workoutSetsTable},
      );
      await (update(workoutExercisesTable)..where((t) => t.id.equals(id)))
          .write(WorkoutExercisesTableCompanion(pulley: Value(pulley)));
    }
    for (final id in {for (final r in other) r.read<String>('workout_id')}) {
      await recalculateTotals(id);
    }
  });

  /// The pulley [exerciseId] is usually done on. With [numbersStand] the
  /// finished sessions, the routines and the goal keep the numbers they show,
  /// read as those of a stack with this pulley; without it they keep what they
  /// weigh. With a [machineId] only the sessions on that machine do.
  Future<void> setUsualPulley(
    String exerciseId,
    double pulley, {
    required bool numbersStand,
    String? machineId,
  }) => transaction(() async {
    final exercise = await db.exercisesDao.getById(exerciseId);
    if (exercise == null) return;

    if (numbersStand) {
      await restackFinished(exerciseId, pulley, machineId: machineId);
      await customUpdate(
        'UPDATE routine_sets SET target_weight_kg = target_weight_kg * ? / ? '
        'WHERE target_weight_kg IS NOT NULL AND routine_exercise_id IN '
        '(SELECT id FROM routine_exercises WHERE exercise_id = ?)',
        variables: [
          Variable.withReal(exercise.usualPulley),
          Variable.withReal(pulley),
          Variable.withString(exerciseId),
        ],
        updates: {routineSetsTable},
      );
      await db.routinesDao.scaleKeptWeights(
        exerciseId,
        exercise.usualPulley / pulley,
      );
    }
    final goal = exercise.goalKg;
    await (update(
      db.exercisesTable,
    )..where((t) => t.id.equals(exerciseId))).write(
      ExercisesTableCompanion(
        pulley: Value(pulley),
        goalKg: goal == null || !numbersStand
            ? const Value.absent()
            : Value(goal * exercise.usualPulley / pulley),
      ),
    );
    await db.recordsDao.rebuildRecordsFor([exerciseId]);
  });

  /// The note the user wrote the last time they did this exercise.
  Future<String?> previousNoteFor(
    String exerciseId, {
    String? excludingWorkoutId,
  }) async {
    final rows = await customSelect(
      'SELECT we.notes AS notes FROM workout_exercises we '
      'JOIN workouts w ON w.id = we.workout_id '
      "WHERE we.exercise_id = ? AND w.ended_at IS NOT NULL "
      "AND we.notes IS NOT NULL AND we.notes != '' "
      'AND (? IS NULL OR w.id != ?) '
      'ORDER BY w.started_at DESC LIMIT 1',
      variables: [
        Variable.withString(exerciseId),
        Variable<String>(excludingWorkoutId),
        Variable<String>(excludingWorkoutId),
      ],
      readsFrom: {workoutExercisesTable, workoutsTable},
    ).get();
    if (rows.isEmpty) return null;
    return rows.first.read<String?>('notes');
  }

  // --- Finishing ------------------------------------------------------------

  /// Recomputes the denormalised totals of a workout from its sets.
  Future<void> recalculateTotals(String workoutId) async {
    final exercises = await _loadWorkoutExercises(workoutId);
    final allSets = exercises.expand((e) => e.sets).toList();
    final volume = workoutVolumeKg(
      allSets.map(
        (s) => SetVolumeInput(
          weightKg: s.weightKg,
          reps: s.reps,
          isCompleted: s.isCompleted,
          setType: SetType.fromWire(s.setType),
        ),
      ),
    );
    // Without the warm-ups, as the volume: they counted, and the coach got
    // the number as its working sets (DECISIONS 284).
    final counted = countedSets(
      allSets.map(
        (s) => SetVolumeInput(
          weightKg: s.weightKg,
          reps: s.reps,
          isCompleted: s.isCompleted,
          setType: SetType.fromWire(s.setType),
        ),
      ),
    );

    await (update(workoutsTable)..where((t) => t.id.equals(workoutId))).write(
      WorkoutsTableCompanion(
        totalVolumeKg: Value(volume),
        totalSets: Value(counted),
      ),
    );
  }

  /// Every workout's set count again, without its warm-ups and its drops:
  /// what the migrations to 65 and 77 do. Only that count changes; the sets themselves,
  /// and everything else on the workout, stay as they are.
  Future<void> recountWorkingSets() => customStatement(
    'UPDATE workouts SET total_sets = ('
    'SELECT COUNT(*) FROM workout_sets ws '
    'JOIN workout_exercises we ON we.id = ws.workout_exercise_id '
    "WHERE we.workout_id = workouts.id AND ws.is_completed = 1 "
    "AND ws.set_type NOT IN ('warmup', 'drop'))",
  );

  /// Once, from v77: a drop with no working set above it has nothing to hang
  /// from, so it becomes the set it looked like (DECISIONS 382). In a routine
  /// the same.
  Future<void> looseDropsToSets() async {
    for (final (table, parent, attempt) in const [
      ('workout_sets', 'workout_exercise_id', 'AND o.is_attempt = 0 '),
      ('routine_sets', 'routine_exercise_id', ''),
    ]) {
      final side = attempt.isEmpty ? '' : 'AND o.side IS $table.side ';
      await customStatement(
        "UPDATE $table SET set_type = 'normal' WHERE set_type = 'drop' "
        'AND NOT EXISTS (SELECT 1 FROM $table o '
        'WHERE o.$parent = $table.$parent $attempt$side'
        "AND o.set_type IN ('normal', 'failure') "
        'AND o.sort_order < $table.sort_order)',
      );
    }
  }

  /// Ends the running session.
  ///
  /// [discardPending] removes every set that was never checked off; keeping
  /// them stores them as incomplete. A set you deliberately skipped is never
  /// removed either way: throwing it out would erase the very thing it was
  /// marked for, which is telling you next time that you left it out. Nor is
  /// an attempt you missed: that was lifted.
  Future<void> finishWorkout(
    String workoutId, {
    required bool discardPending,
    String? notes,
  }) async {
    await transaction(() async {
      // Finished already - a second tap on Afronden: the moment it ended
      // stays the one it was.
      final current = await (select(
        workoutsTable,
      )..where((t) => t.id.equals(workoutId))).getSingleOrNull();
      if (current == null || current.endedAt != null) return;

      if (discardPending) {
        await customStatement(
          'DELETE FROM workout_sets WHERE is_completed = 0 AND '
          'is_skipped = 0 AND is_missed = 0 AND workout_exercise_id IN '
          '(SELECT id FROM workout_exercises WHERE workout_id = ?)',
          [workoutId],
        );
        // An exercise without any set left is noise in the history.
        await customStatement(
          'DELETE FROM workout_exercises WHERE workout_id = ? AND id NOT IN '
          '(SELECT DISTINCT workout_exercise_id FROM workout_sets)',
          [workoutId],
        );
      }

      final workout = await (select(
        workoutsTable,
      )..where((t) => t.id.equals(workoutId))).getSingle();
      final endedAt = DateTime.now().millisecondsSinceEpoch;

      await recalculateTotals(workoutId);
      await (update(workoutsTable)..where((t) => t.id.equals(workoutId))).write(
        WorkoutsTableCompanion(
          endedAt: Value(endedAt),
          durationSeconds: Value(
            ((endedAt - workout.startedAt) / 1000).round(),
          ),
          notes: notes == null ? const Value.absent() : Value(notes),
        ),
      );

      if (workout.routineId != null) {
        await (update(
          routinesTable,
        )..where((t) => t.id.equals(workout.routineId!))).write(
          RoutinesTableCompanion(lastPerformedAt: Value(workout.startedAt)),
        );
      }
    });
  }

  /// Writes a session that was added or corrected afterwards, with its totals,
  /// its records and the stamp on its routine, all or nothing.
  ///
  /// Rows that were there keep their id, so what points at them - a record,
  /// a photo, the coach's answer - still does. A set ticked off here gets no
  /// `completed_at`: nobody knows the minute, and a record then takes the
  /// date of the session (DECISIONS 343).
  Future<SavedPastWorkout> savePastWorkout(
    PastWorkout draft, {
    required int defaultRestSeconds,
  }) => transaction(() async {
    final id = draft.id ?? _uuid.v4();
    final startedAt = draft.startedAt.millisecondsSinceEpoch;
    final endedAt = draft.endedAt.millisecondsSinceEpoch;
    final before = draft.isNew
        ? null
        : await (select(
            workoutsTable,
          )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (!draft.isNew && before == null) {
      throw StateError('deze training bestaat niet meer');
    }
    if (before != null && before.endedAt == null) {
      throw StateError('deze training loopt nog');
    }

    final touched = {
      if (before != null) ...await exercisesOfWorkout(id),
      for (final e in draft.exercises) e.exercise.id,
    };

    // Moved, or longer or shorter: compared as they were read, so saving
    // without touching the time leaves its milliseconds alone.
    final moved =
        before != null &&
        (before.startedAt != startedAt ||
            before.durationSeconds != draft.durationSeconds);
    final notes = draft.notes?.trim();

    if (before == null) {
      final routine = draft.routineId == null
          ? null
          : await (select(
              routinesTable,
            )..where((t) => t.id.equals(draft.routineId!))).getSingleOrNull();
      final deloads = await db.deloadDao.all();
      await into(workoutsTable).insert(
        WorkoutsTableCompanion.insert(
          id: id,
          routineId: Value(routine?.id),
          planSessionId: Value(draft.isPlanSession ? draft.routineId : null),
          name: draft.name.trim(),
          colorIndex: Value(draft.colorIndex),
          startedAt: startedAt,
          endedAt: Value(endedAt),
          durationSeconds: Value(draft.durationSeconds),
          notes: Value(notes == null || notes.isEmpty ? null : notes),
          isDeload: Value(deloads.any((d) => d.isOnAt(draft.startedAt))),
        ),
      );
    } else {
      await (update(workoutsTable)..where((t) => t.id.equals(id))).write(
        WorkoutsTableCompanion(
          name: Value(draft.name.trim()),
          notes: Value(notes == null || notes.isEmpty ? null : notes),
          startedAt: moved ? Value(startedAt) : const Value.absent(),
          endedAt: moved ? Value(endedAt) : const Value.absent(),
          durationSeconds: moved
              ? Value(draft.durationSeconds)
              : const Value.absent(),
          // Measured at the old time, so not of this session any more.
          avgHeartRate: moved ? const Value(null) : const Value.absent(),
          maxHeartRate: moved ? const Value(null) : const Value.absent(),
        ),
      );
      final shift = startedAt - before.startedAt;
      if (shift != 0) {
        await customUpdate(
          'UPDATE workout_sets SET completed_at = completed_at + ? '
          'WHERE completed_at IS NOT NULL AND workout_exercise_id IN '
          '(SELECT id FROM workout_exercises WHERE workout_id = ?)',
          variables: [Variable.withInt(shift), Variable.withString(id)],
          updates: {workoutSetsTable},
        );
      }
    }

    await _writePastExercises(id, draft, defaultRestSeconds);
    await recalculateTotals(id);
    await db.recordsDao.rebuildRecordsFor(touched);
    final routineId = before == null ? draft.routineId : before.routineId;
    if (routineId != null) await refreshLastPerformed(routineId);

    final healthId = before?.healthConnectId;
    return SavedPastWorkout(
      id: id,
      movedInHealth: !moved || healthId == null
          ? null
          : (
              healthConnectId: healthId,
              start: DateTime.fromMillisecondsSinceEpoch(before.startedAt),
              end: DateTime.fromMillisecondsSinceEpoch(before.endedAt!),
            ),
    );
  });

  /// The exercises and sets of [draft], in its order; what is not in it goes.
  Future<void> _writePastExercises(
    String workoutId,
    PastWorkout draft,
    int defaultRestSeconds,
  ) async {
    final exercises = [
      for (final e in draft.exercises)
        (
          exercise: e,
          // A new session holds only what was done, an attempt you missed
          // among it. In one that was there, a set left open or skipped says
          // something, and stays.
          sets: draft.isNew
              ? e.sets.where((s) => s.isDone || s.isMissed).toList()
              : e.sets,
        ),
    ].where((e) => e.sets.isNotEmpty).toList();
    final groups = <int, int>{};
    for (final e in exercises) {
      if (e.exercise.supersetGroup case final group?) {
        groups[group] = (groups[group] ?? 0) + 1;
      }
    }

    final keptExercises = {for (final e in exercises) ?e.exercise.id};
    await (delete(workoutExercisesTable)..where(
          (t) => t.workoutId.equals(workoutId) & t.id.isNotIn(keptExercises),
        ))
        .go();

    for (var i = 0; i < exercises.length; i++) {
      final (:exercise, :sets) = exercises[i];
      // One left on its own is no superset (DECISIONS 286).
      final group = groups[exercise.supersetGroup] == 1
          ? null
          : exercise.supersetGroup;
      final weId = exercise.id ?? _uuid.v4();
      if (exercise.id == null) {
        await into(workoutExercisesTable).insert(
          WorkoutExercisesTableCompanion.insert(
            id: weId,
            workoutId: workoutId,
            exerciseId: exercise.exercise.id,
            sortOrder: i,
            restSeconds: Value(exercise.restSeconds ?? defaultRestSeconds),
            supersetGroup: Value(group),
            notes: Value(exercise.notes),
            isUnilateral: Value(exercise.isUnilateral),
            pulley: Value(exercise.pulley),
            machineId: Value(exercise.machineId),
          ),
        );
      } else {
        await (update(
          workoutExercisesTable,
        )..where((t) => t.id.equals(weId))).write(
          WorkoutExercisesTableCompanion(
            sortOrder: Value(i),
            supersetGroup: Value(group),
            pulley: Value(exercise.pulley),
            machineId: Value(exercise.machineId),
          ),
        );
      }

      final keptSets = {for (final s in sets) ?s.id};
      await (delete(workoutSetsTable)..where(
            (t) => t.workoutExerciseId.equals(weId) & t.id.isNotIn(keptSets),
          ))
          .go();
      for (var j = 0; j < sets.length; j++) {
        final s = sets[j];
        if (s.id == null) {
          await into(workoutSetsTable).insert(
            WorkoutSetsTableCompanion.insert(
              id: _uuid.v4(),
              workoutExerciseId: weId,
              sortOrder: j,
              setType: Value(s.type.wire),
              side: Value(s.side?.wire),
              weightKg: Value(s.weightKg),
              reps: Value(s.reps),
              durationSeconds: Value(s.durationSeconds),
              distanceM: Value(s.distanceM),
              rpe: Value(s.rpe),
              isCompleted: Value(s.isDone),
              isSkipped: Value(s.isSkipped),
              isAttempt: Value(s.isAttempt),
              isMissed: Value(s.isMissed),
            ),
          );
        } else {
          await (update(
            workoutSetsTable,
          )..where((t) => t.id.equals(s.id!))).write(
            WorkoutSetsTableCompanion(
              sortOrder: Value(j),
              weightKg: Value(s.weightKg),
              reps: Value(s.reps),
              durationSeconds: Value(s.durationSeconds),
              distanceM: Value(s.distanceM),
              rpe: Value(s.rpe),
              isCompleted: Value(s.isDone),
              completedAt: s.isDone || s.isMissed
                  ? const Value.absent()
                  : const Value(null),
              isSkipped: Value(s.isSkipped),
              isMissed: Value(s.isMissed),
            ),
          );
        }
      }
    }
  }

  /// Removes a workout and everything that hangs off it, in one transaction.
  ///
  /// Four things have to happen together, or the app is left inconsistent:
  /// the rows go (children follow by cascade), the records of the exercises
  /// that were in it are recomputed from what remains, the routine's
  /// `last_performed_at` falls back to the newest session that is left, and
  /// the caller learns whether it just deleted the running session.
  ///
  /// Returns what was removed so the UI can react.
  Future<DeletedWorkout> deleteWorkoutCompletely(String workoutId) async {
    return transaction(() async {
      final workout = await (select(
        workoutsTable,
      )..where((t) => t.id.equals(workoutId))).getSingleOrNull();
      if (workout == null) {
        return const DeletedWorkout(
          existed: false,
          wasRunning: false,
          exerciseIds: {},
        );
      }

      final exerciseRows =
          await (selectOnly(workoutExercisesTable)
                ..addColumns([workoutExercisesTable.exerciseId])
                ..where(workoutExercisesTable.workoutId.equals(workoutId)))
              .get();
      final exerciseIds = exerciseRows
          .map((row) => row.read(workoutExercisesTable.exerciseId)!)
          .toSet();

      await (delete(workoutsTable)..where((t) => t.id.equals(workoutId))).go();
      // The coach's word before it points at it by id only, with no
      // reference to follow: it goes here. The one after goes by cascade.
      await db.coachPromptsDao.deleteMomentAnswer(
        CoachMoment.before,
        workoutId,
      );

      await db.recordsDao.rebuildRecordsFor(exerciseIds);

      if (workout.routineId != null) {
        await refreshLastPerformed(workout.routineId!);
      }

      return DeletedWorkout(
        existed: true,
        wasRunning: workout.endedAt == null,
        exerciseIds: exerciseIds,
        healthConnectId: workout.healthConnectId,
      );
    });
  }

  /// Points a routine at the newest finished session it still has, or clears
  /// the stamp when none are left.
  Future<void> refreshLastPerformed(String routineId) async {
    // Not a customStatement: that one tells no open screen about it.
    await customUpdate(
      'UPDATE routines SET last_performed_at = '
      '(SELECT MAX(started_at) FROM workouts '
      ' WHERE routine_id = ? AND ended_at IS NOT NULL) '
      'WHERE id = ?',
      variables: [
        Variable.withString(routineId),
        Variable.withString(routineId),
      ],
      updates: {routinesTable},
    );
  }

  /// The plain row delete, without any of the bookkeeping.
  ///
  /// Only for callers that do their own cleanup afterwards.
  Future<void> deleteWorkout(String workoutId) async {
    await (delete(workoutsTable)..where((t) => t.id.equals(workoutId))).go();
  }

  // --- History --------------------------------------------------------------

  Stream<List<WorkoutSummary>> watchFinishedWorkouts({int? limit}) {
    final sql = StringBuffer(
      'SELECT w.*, '
      '(SELECT COUNT(*) FROM workout_exercises we WHERE we.workout_id = w.id) '
      'AS exercise_count, '
      '(SELECT COUNT(*) FROM personal_records pr '
      ' JOIN workout_sets ws ON ws.id = pr.workout_set_id '
      ' JOIN workout_exercises we2 ON we2.id = ws.workout_exercise_id '
      ' WHERE we2.workout_id = w.id) AS pr_count '
      'FROM workouts w WHERE w.ended_at IS NOT NULL '
      'ORDER BY w.started_at DESC',
    );
    if (limit != null) sql.write(' LIMIT $limit');

    return customSelect(
          sql.toString(),
          readsFrom: {
            workoutsTable,
            workoutExercisesTable,
            workoutSetsTable,
            personalRecordsTable,
          },
        )
        .watch()
        .map(
          (rows) => rows
              .map(
                (r) => WorkoutSummary(
                  workout: workoutsTable.map(r.data),
                  exerciseCount: r.read<int>('exercise_count'),
                  prCount: r.read<int>('pr_count'),
                ),
              )
              .toList(),
          // The same list again - a set ticked off in the running session touches
          // these tables - is no new list for the screen (DECISIONS 286).
        )
        .distinct(_sameSummaries);
  }

  static bool _sameSummaries(List<WorkoutSummary> a, List<WorkoutSummary> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].workout != b[i].workout ||
          a[i].exerciseCount != b[i].exerciseCount ||
          a[i].prCount != b[i].prCount) {
        return false;
      }
    }
    return true;
  }

  /// The name and note of every exercise in every finished session, by the
  /// id of the session: what searching the history looks through.
  Stream<Map<String, List<LoggedExerciseText>>> watchLoggedExerciseTexts() =>
      customSelect(
        'SELECT we.workout_id AS workout_id, e.name AS name, '
        'we.notes AS notes FROM workout_exercises we '
        'JOIN workouts w ON w.id = we.workout_id '
        'JOIN exercises e ON e.id = we.exercise_id '
        'WHERE w.ended_at IS NOT NULL ORDER BY we.sort_order',
        readsFrom: {workoutsTable, workoutExercisesTable, exercisesTable},
      ).watch().map((rows) {
        final byWorkout = <String, List<LoggedExerciseText>>{};
        for (final row in rows) {
          (byWorkout[row.read<String>('workout_id')] ??= []).add((
            name: row.read<String>('name'),
            notes: row.read<String?>('notes'),
          ));
        }
        return byWorkout;
      });

  /// One workout's own row, watched.
  Stream<WorkoutRow?> watchWorkout(String id) => (select(
    workoutsTable,
  )..where((t) => t.id.equals(id))).watchSingleOrNull();

  /// Every finished workout that started inside [from] .. [to).
  Stream<List<WorkoutRow>> watchWorkoutsBetween(DateTime from, DateTime to) =>
      _workoutsBetween(from, to).watch();

  /// The same, read once.
  Future<List<WorkoutRow>> workoutsBetween(DateTime from, DateTime to) =>
      _workoutsBetween(from, to).get();

  SimpleSelectStatement<$WorkoutsTableTable, WorkoutRow> _workoutsBetween(
    DateTime from,
    DateTime to,
  ) => select(workoutsTable)
    ..where(
      (t) =>
          t.endedAt.isNotNull() &
          t.startedAt.isBiggerOrEqualValue(from.millisecondsSinceEpoch) &
          t.startedAt.isSmallerThanValue(to.millisecondsSinceEpoch),
    )
    ..orderBy([(t) => OrderingTerm.asc(t.startedAt)]);

  Future<List<WorkoutRow>> getFinishedWorkouts() =>
      (select(workoutsTable)
            ..where((t) => t.endedAt.isNotNull())
            ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]))
          .get();

  /// The finished sessions in which [exerciseId] was performed, newest first,
  /// at most [limit] of them.
  ///
  /// Sorted and cut off in the query. Cut off before sorting, it was the
  /// first [limit] rows the database happened to return - the oldest - so
  /// past that many the newest sessions fell out of the history and the
  /// charts; and a session still running took one of the places.
  Future<List<ExerciseSession>> exerciseSessions(
    String exerciseId, {
    int limit = 200,
  }) async {
    final finished =
        await (select(workoutExercisesTable).join([
                innerJoin(
                  workoutsTable,
                  workoutsTable.id.equalsExp(workoutExercisesTable.workoutId),
                ),
                leftOuterJoin(
                  exerciseMachinesTable,
                  exerciseMachinesTable.id.equalsExp(
                    workoutExercisesTable.machineId,
                  ),
                ),
              ])
              ..where(
                workoutExercisesTable.exerciseId.equals(exerciseId) &
                    workoutsTable.endedAt.isNotNull(),
              )
              ..orderBy([OrderingTerm.desc(workoutsTable.startedAt)])
              ..limit(limit))
            .get();
    if (finished.isEmpty) return const [];

    final ids = finished
        .map((r) => r.readTable(workoutExercisesTable).id)
        .toList();
    final sets =
        await (select(workoutSetsTable)
              ..where((t) => t.workoutExerciseId.isIn(ids))
              ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
            .get();

    return finished
        .map((r) {
          final we = r.readTable(workoutExercisesTable);
          return ExerciseSession(
            workout: r.readTable(workoutsTable),
            workoutExercise: we,
            machine: r.readTableOrNull(exerciseMachinesTable),
            sets: sets
                .where((s) => s.workoutExerciseId == we.id)
                .toList(growable: false),
          );
        })
        .toList(growable: false);
  }

  // --- Aggregates -----------------------------------------------------------

  Future<LifetimeStats> lifetimeStats() async {
    final rows = await customSelect(
      'SELECT COUNT(*) AS workouts, '
      'COALESCE(SUM(total_sets), 0) AS sets, '
      'COALESCE(SUM(total_volume_kg), 0) AS volume, '
      'COALESCE(SUM(duration_seconds), 0) AS duration '
      'FROM workouts WHERE ended_at IS NOT NULL',
      readsFrom: {workoutsTable},
    ).get();
    final r = rows.first;

    final weekday = await customSelect(
      // strftime('%w') gives 0 = Sunday .. 6 = Saturday. Four hours back: the
      // training day (kDayStartHour).
      "SELECT CAST(strftime('%w', started_at / 1000 - $kDayStartHour * 3600, "
      "'unixepoch', 'localtime') "
      'AS INTEGER) AS wd, COUNT(*) AS n FROM workouts '
      'WHERE ended_at IS NOT NULL GROUP BY wd ORDER BY n DESC LIMIT 1',
      readsFrom: {workoutsTable},
    ).get();

    int? busiest;
    if (weekday.isNotEmpty) {
      final wd = weekday.first.read<int>('wd');
      busiest = wd == 0 ? 7 : wd;
    }

    return LifetimeStats(
      workouts: r.read<int>('workouts'),
      sets: r.read<int>('sets'),
      volumeKg: r.read<double>('volume'),
      durationSeconds: r.read<int>('duration'),
      busiestWeekday: busiest,
    );
  }

  /// The start of every finished session that was not a deload, oldest
  /// first: what "weeks of training without a break" is counted from. One
  /// session made lighter on its own is no break.
  Future<List<DateTime>> ordinarySessionStarts() async {
    final rows = await customSelect(
      'SELECT started_at FROM workouts '
      'WHERE ended_at IS NOT NULL AND (is_deload = 0 OR is_light = 1) '
      'ORDER BY started_at',
      readsFrom: {workoutsTable},
    ).get();
    return [
      for (final row in rows)
        DateTime.fromMillisecondsSinceEpoch(row.read<int>('started_at')),
    ];
  }

  /// When each finished deload session began - not one made lighter on its
  /// own: what makes a week one of rest (DECISIONS 272).
  Future<List<DateTime>> deloadSessionStarts() async {
    final rows = await customSelect(
      'SELECT started_at FROM workouts '
      'WHERE ended_at IS NOT NULL AND is_deload = 1 AND is_light = 0 '
      'ORDER BY started_at',
      readsFrom: {workoutsTable},
    ).get();
    return [
      for (final row in rows)
        DateTime.fromMillisecondsSinceEpoch(row.read<int>('started_at')),
    ];
  }

  /// An exercise of the last ordinary session that had weight on it, for the
  /// deload sheet to show what a deload does to it: its name, how many
  /// working sets, and the first one's weight and reps. Null with none.
  Future<
    ({
      String name,
      ExerciseCategory category,
      String exerciseId,
      int sets,
      double weightKg,
      int reps,
      double pulley,
    })?
  >
  lastOrdinaryExample() async {
    final found = await customSelect(
      'SELECT e.id AS id, e.name AS name, e.category AS category, '
      'we.id AS we_id, we.pulley AS pulley FROM workouts w '
      'JOIN workout_exercises we ON we.workout_id = w.id '
      'JOIN exercises e ON e.id = we.exercise_id '
      'WHERE w.ended_at IS NOT NULL AND w.is_deload = 0 AND EXISTS ('
      '  SELECT 1 FROM workout_sets ws WHERE ws.workout_exercise_id = we.id '
      '  AND ws.is_completed = 1 AND ws.weight_kg > 0 AND ws.reps > 0 '
      '  AND ws.set_type != ?) '
      'ORDER BY w.started_at DESC, we.sort_order LIMIT 1',
      variables: [Variable.withString(SetType.warmup.wire)],
    ).getSingleOrNull();
    if (found == null) return null;
    final sets = await customSelect(
      'SELECT weight_kg, reps FROM workout_sets '
      'WHERE workout_exercise_id = ? AND is_completed = 1 AND set_type != ? '
      "AND set_type != 'drop' "
      'ORDER BY sort_order',
      variables: [
        Variable.withString(found.read<String>('we_id')),
        Variable.withString(SetType.warmup.wire),
      ],
    ).get();
    final first = sets.firstWhere(
      (row) =>
          (row.readNullable<double>('weight_kg') ?? 0) > 0 &&
          (row.readNullable<int>('reps') ?? 0) > 0,
    );
    return (
      name: found.read<String>('name'),
      category: ExerciseCategory.fromWire(found.read<String>('category')),
      exerciseId: found.read<String>('id'),
      sets: sets.length,
      weightKg: first.read<double>('weight_kg'),
      reps: first.read<int>('reps'),
      pulley: found.read<double>('pulley'),
    );
  }

  /// The training day of every finished workout, oldest first: at midnight,
  /// and the day before for a session begun before four in the morning, as
  /// on Start (DECISIONS 368). The streak works on this list.
  Future<List<DateTime>> finishedWorkoutDates() => _finishedDaysQuery().get();

  /// The same, as it changes. The running session is in that table too, and
  /// the same days again are no news.
  Stream<List<DateTime>> watchFinishedWorkoutDates() => _finishedDaysQuery()
      .watch()
      .distinct(const ListEquality<DateTime>().equals);

  Selectable<DateTime> _finishedDaysQuery() {
    return customSelect(
      'SELECT started_at FROM workouts WHERE ended_at IS NOT NULL '
      'ORDER BY started_at ASC',
      readsFrom: {workoutsTable},
    ).map(
      (r) => trainingDay(
        DateTime.fromMillisecondsSinceEpoch(r.read<int>('started_at')),
      ),
    );
  }
}
