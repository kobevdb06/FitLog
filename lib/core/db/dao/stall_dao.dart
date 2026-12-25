import 'dart:convert';

import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../calc/progression.dart';
import '../../calc/stall_advice.dart';
import '../database.dart';
import '../models.dart';

part 'stall_dao.drift.dart';

const _uuid = Uuid();

/// Where a chosen proposal stands.
extension StallStepTime on StallStepRow {
  DateTime get began => DateTime.fromMillisecondsSinceEpoch(startedAt);
  StallKind? get what => StallKind.fromWire(kind);

  /// Being followed at [at]: its sessions are put ready.
  bool isOnAt(DateTime at) =>
      endedAt == null && at.difference(began) < kStallStepFor;

  /// Over at [at], and still worth saying that it helped.
  bool isJustOverAt(DateTime at) {
    final age = at.difference(began);
    return endedAt == null &&
        age >= kStallStepFor &&
        age < kStallStepFor + kStallHelpedFor;
  }
}

/// What a proposal put ready on an exercise of the running session, and what
/// stood there before: "not today" puts that back.
class PreparedStep {
  const PreparedStep({
    required this.stepId,
    required this.kind,
    this.sets,
    this.weightKg,
    this.reps,
    this.added = const [],
    this.before = const {},
  });

  final String stepId;
  final StallKind kind;

  /// How many sets it makes, for one set more. The same every time: one more
  /// than you did, not one more than last time.
  final int? sets;

  /// What the sets ask for, where the proposal is about that.
  final double? weightKg;
  final int? reps;

  /// The sets it put in.
  final List<String> added;

  /// The sets it changed, as they were.
  final Map<String, ({double? weightKg, int? reps})> before;

  String toJson() => jsonEncode({
    'step': stepId,
    'kind': kind.wire,
    'sets': ?sets,
    'kg': ?weightKg,
    'reps': ?reps,
    if (added.isNotEmpty) 'added': added,
    if (before.isNotEmpty)
      'before': {
        for (final MapEntry(:key, :value) in before.entries)
          key: [value.weightKg, value.reps],
      },
  });

  /// Null for nothing, and for what this version does not know.
  static PreparedStep? of(String? json) {
    if (json == null) return null;
    final Object? map;
    try {
      map = jsonDecode(json);
    } on FormatException {
      return null;
    }
    if (map is! Map<String, Object?>) return null;
    final kind = StallKind.fromWire(map['kind'] as String?);
    final step = map['step'];
    if (kind == null || step is! String) return null;
    return PreparedStep(
      stepId: step,
      kind: kind,
      sets: (map['sets'] as num?)?.toInt(),
      weightKg: (map['kg'] as num?)?.toDouble(),
      reps: (map['reps'] as num?)?.toInt(),
      added: [for (final id in map['added'] as List? ?? const []) '$id'],
      before: {
        for (final MapEntry(:key, :value)
            in (map['before'] as Map<String, Object?>? ?? const {}).entries)
          if (value case [final num? kg, final num? reps])
            key: (weightKg: kg?.toDouble(), reps: reps?.toInt()),
      },
    );
  }
}

/// What you do about an exercise that stands still (DECISIONS 375).
@DriftAccessor(
  tables: [
    StallStepsTable,
    ExercisesTable,
    WorkoutsTable,
    WorkoutExercisesTable,
    WorkoutSetsTable,
  ],
)
class StallDao extends DatabaseAccessor<AppDatabase> with _$StallDaoMixin {
  StallDao(super.db);

  /// Everything chosen, oldest first.
  Future<List<StallStepRow>> all() => _all().get();
  Stream<List<StallStepRow>> watchAll() => _all().watch();

  SimpleSelectStatement<$StallStepsTableTable, StallStepRow> _all() =>
      select(stallStepsTable)..orderBy([(t) => OrderingTerm.asc(t.startedAt)]);

  /// The exercises FitLog says nothing about.
  Future<Set<String>> muted() => _muted().get().then((ids) => ids.toSet());
  Stream<Set<String>> watchMuted() =>
      _muted().watch().map((ids) => ids.toSet());

  Selectable<String> _muted() => (select(
    exercisesTable,
  )..where((t) => t.stallMuted.equals(true))).map((row) => row.id);

  /// "This is on purpose", or following it again. What was being tried on it
  /// stops: nobody wants a set more on an exercise they keep level.
  Future<void> setMuted(String exerciseId, bool muted) => transaction(() async {
    await (update(exercisesTable)..where((t) => t.id.equals(exerciseId))).write(
      ExercisesTableCompanion(stallMuted: Value(muted)),
    );
    if (muted) await _endOpen(exerciseId, DateTime.now());
  });

  /// Does [advice] from the next session on.
  Future<void> choose(
    String exerciseId,
    StallAdvice advice, {
    required double bestBefore,
    String? machineId,
    DateTime? now,
  }) => transaction(() async {
    final at = now ?? DateTime.now();
    await _endOpen(exerciseId, at);
    await into(stallStepsTable).insert(
      StallStepsTableCompanion.insert(
        id: _uuid.v4(),
        exerciseId: exerciseId,
        kind: advice.kind.wire,
        startedAt: at.millisecondsSinceEpoch,
        weightKg: Value(advice.weightKg),
        reps: Value(advice.reps),
        machineId: Value(machineId),
        bestBefore: bestBefore,
      ),
    );
  });

  Future<void> _endOpen(String exerciseId, DateTime at) =>
      (update(
            stallStepsTable,
          )..where((t) => t.exerciseId.equals(exerciseId) & t.endedAt.isNull()))
          .write(
            StallStepsTableCompanion(endedAt: Value(at.millisecondsSinceEpoch)),
          );

  /// Puts away that it helped.
  Future<void> end(String stepId, {DateTime? now}) =>
      (update(stallStepsTable)..where((t) => t.id.equals(stepId))).write(
        StallStepsTableCompanion(
          endedAt: Value((now ?? DateTime.now()).millisecondsSinceEpoch),
        ),
      );

  /// "Not after all": as if it was never chosen, so it can be proposed again.
  Future<void> undo(String stepId) =>
      (delete(stallStepsTable)..where((t) => t.id.equals(stepId))).go();

  // --- In a session ---------------------------------------------------------

  /// Puts ready in [workoutId] what you chose for its exercises: a set more,
  /// or the weight and repetitions to do.
  ///
  /// Only where something is still open, and not in a deload. With [only],
  /// for those exercises of the session: the ones just put in. The others had
  /// their turn, and may have been told "not today".
  Future<void> prepare(
    String workoutId, {
    required double Function(WorkoutExerciseDetail) defaultStep,
    Set<String>? only,
    DateTime? now,
  }) => transaction(() async {
    final at = now ?? DateTime.now();
    final steps = {
      for (final step in await all())
        if (step.isOnAt(at) && (step.what?.inSession ?? false))
          step.exerciseId: step,
    };
    if (steps.isEmpty) return;
    final workout = await db.workoutsDao.getWorkoutDetail(workoutId);
    if (workout == null || workout.workout.isDeload) return;

    // Twice in one session gets it once.
    final had = {
      for (final e in workout.exercises)
        if (e.workoutExercise.stallStep != null) e.exercise.id,
    };
    for (final exercise in workout.exercises) {
      if (only != null && !only.contains(exercise.workoutExercise.id)) continue;
      final step = steps[exercise.exercise.id];
      if (step == null || had.contains(step.exerciseId)) continue;
      if (exercise.hasAttempt || exercise.workoutExercise.isUnilateral) {
        continue;
      }
      final open = [
        for (final s in exercise.sets)
          if (!s.isSettled && SetType.fromWire(s.setType).isOwnSet) s,
      ];
      if (open.isEmpty) continue;

      final prepared = step.what == StallKind.moreSets
          ? await _setMore(step, exercise, open.last)
          : await _numbers(step, exercise, open, defaultStep);
      if (prepared == null) continue;
      had.add(step.exerciseId);
      await _write(exercise.workoutExercise.id, prepared.toJson());
    }
  });

  Future<PreparedStep> _setMore(
    StallStepRow step,
    WorkoutExerciseDetail exercise,
    WorkoutSetRow like,
  ) async {
    final before = [
      for (final s in await db.workoutsDao.previousSetsFor(
        exercise.exercise.id,
        excludingWorkoutId: exercise.workoutExercise.workoutId,
        machineId: exercise.workoutExercise.machineId,
      ))
        if (s.isCompleted && !s.isDrop) s,
    ];
    final here = exercise.sets
        .where((s) => SetType.fromWire(s.setType).isOwnSet)
        .length;
    final target =
        (await _lastFollowed(step.id))?.prepared.sets ??
        math.max(here, before.length) + 1;
    return PreparedStep(
      stepId: step.id,
      kind: StallKind.moreSets,
      sets: target,
      added: [
        for (var i = here; i < target; i++)
          await db.workoutsDao.addSet(
            exercise.workoutExercise.id,
            weightKg: like.weightKg ?? before.lastOrNull?.weightKg,
            reps: like.reps ?? before.lastOrNull?.reps,
            durationSeconds:
                like.durationSeconds ?? before.lastOrNull?.durationSeconds,
          ),
      ],
    );
  }

  Future<PreparedStep?> _numbers(
    StallStepRow step,
    WorkoutExerciseDetail exercise,
    List<WorkoutSetRow> open,
    double Function(WorkoutExerciseDetail) defaultStep,
  ) async {
    final machine = exercise.workoutExercise.machineId;
    // Another machine: that weight says nothing there.
    if (step.machineId != machine) return null;
    var weight = step.weightKg;
    var reps = step.reps;
    if (weight == null || reps == null) return null;

    // The first time what was proposed, after that on from there: one step
    // heavier once every set got there.
    if (await _lastFollowed(step.id) case final followed?) {
      weight = followed.prepared.weightKg ?? weight;
      final hint = progressionHint(
        category: exercise.category,
        last: [
          for (final s in followed.sets)
            if (s.isCompleted)
              HintSet(weightKg: s.weightKg, reps: s.reps, rpe: s.rpe),
        ],
        targetReps: reps,
        step:
            await db.workoutsDao.learnedStepFor(
              exercise.exercise.id,
              pulley: exercise.pulley,
            ) ??
            defaultStep(exercise),
      );
      weight = hint?.weightKg ?? weight;
      reps = hint?.reps ?? reps;
    }

    for (final set in open) {
      await db.workoutsDao.updateSet(
        set.id,
        weightKg: Value(weight),
        reps: Value(reps),
      );
    }
    return PreparedStep(
      stepId: step.id,
      kind: step.what!,
      weightKg: weight,
      reps: reps,
      before: {
        for (final s in open) s.id: (weightKg: s.weightKg, reps: s.reps),
      },
    );
  }

  /// What the proposal [stepId] put ready the last time it was followed, and
  /// the working sets of that time.
  Future<({PreparedStep prepared, List<WorkoutSetRow> sets})?> _lastFollowed(
    String stepId,
  ) async {
    final row =
        await (select(workoutExercisesTable).join([
                innerJoin(
                  workoutsTable,
                  workoutsTable.id.equalsExp(workoutExercisesTable.workoutId),
                ),
              ])
              ..where(
                workoutsTable.endedAt.isNotNull() &
                    workoutExercisesTable.stallStep.contains(stepId),
              )
              ..orderBy([OrderingTerm.desc(workoutsTable.startedAt)])
              ..limit(1))
            .map((r) => r.readTable(workoutExercisesTable))
            .getSingleOrNull();
    final prepared = PreparedStep.of(row?.stallStep);
    if (row == null || prepared == null) return null;
    final sets =
        await (select(workoutSetsTable)..where(
              (t) =>
                  t.workoutExerciseId.equals(row.id) &
                  t.setType.isIn([SetType.normal.wire, SetType.failure.wire]),
            ))
            .get();
    return (prepared: prepared, sets: sets);
  }

  /// "Not today": what was put ready goes, as far as it is still open.
  Future<void> notToday(String workoutExerciseId) => transaction(() async {
    final row = await (select(
      workoutExercisesTable,
    )..where((t) => t.id.equals(workoutExerciseId))).getSingleOrNull();
    final prepared = PreparedStep.of(row?.stallStep);
    if (prepared == null) return;
    for (final id in prepared.added) {
      final set = await db.workoutsDao.getSet(id);
      if (set != null && !set.isSettled) await db.workoutsDao.deleteSet(id);
    }
    for (final MapEntry(key: id, value: was) in prepared.before.entries) {
      final set = await db.workoutsDao.getSet(id);
      if (set == null || set.isSettled) continue;
      await db.workoutsDao.updateSet(
        id,
        weightKg: Value(was.weightKg),
        reps: Value(was.reps),
      );
    }
    await _write(workoutExerciseId, null);
  });

  Future<void> _write(String workoutExerciseId, String? json) =>
      (update(workoutExercisesTable)
            ..where((t) => t.id.equals(workoutExerciseId)))
          .write(WorkoutExercisesTableCompanion(stallStep: Value(json)));
}
