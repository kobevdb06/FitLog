/// A finished session while it is being added or corrected afterwards.
///
/// Nothing here touches the database: the screen changes this copy, and
/// `WorkoutsDao.savePastWorkout` writes it in one go. Backing out therefore
/// changes nothing (DECISIONS 343).
library;

import '../calc/set_numbering.dart';
import 'database.dart';
import 'models.dart';

/// How long a session added or given a new length afterwards may last.
const int kPastWorkoutMinSeconds = 60;
const int kPastWorkoutMaxSeconds = 12 * 60 * 60;

/// What a new one starts out as, until you say how long it took.
const int kPastWorkoutUsualSeconds = 60 * 60;

class PastSet {
  PastSet({
    this.id,
    this.type = SetType.normal,
    this.side,
    this.weightKg,
    this.reps,
    this.durationSeconds,
    this.distanceM,
    this.rpe,
    this.isDone = false,
    this.isSkipped = false,
    this.isAttempt = false,
    this.isMissed = false,
  }) : _stoodDone = id != null && isDone;

  /// The row it came from, or null for a set that is new.
  final String? id;
  final SetType type;
  final SetSide? side;
  double? weightKg;
  int? reps;
  int? durationSeconds;
  double? distanceM;
  double? rpe;
  bool isDone;
  bool isSkipped;

  /// An attempt at a record, and whether it was lifted without going up.
  final bool isAttempt;
  bool isMissed;

  /// Ticked off before, whatever was in it: a session from before is not
  /// refused for a set nobody touched.
  final bool _stoodDone;
  bool _changed = false;

  void markChanged() => _changed = true;

  bool get _hasResult =>
      (reps ?? 0) > 0 || (durationSeconds ?? 0) > 0 || (distanceM ?? 0) > 0;

  bool get _lacksResult => isDone && !_hasResult && !(_stoodDone && !_changed);

  void setDone(bool done) {
    isDone = done;
    if (done) isSkipped = false;
    isMissed = false;
    markChanged();
  }

  /// A tap on its box: done or not. An attempt has a third answer in between,
  /// lifted but missed.
  void tick() {
    if (isAttempt && isDone) {
      isDone = false;
      isMissed = true;
      markChanged();
    } else {
      setDone(!isDone && !isMissed);
    }
  }

  /// The next set starts from this one, not ticked off yet.
  PastSet next() => PastSet(
    type: type,
    rpe: rpeOf(type.wire),
    side: side,
    weightKg: weightKg,
    reps: reps,
    durationSeconds: durationSeconds,
    distanceM: distanceM,
  );
}

class PastExercise {
  PastExercise({
    this.id,
    required this.exercise,
    this.restSeconds,
    this.supersetGroup,
    this.notes,
    this.isUnilateral = false,
    double? pulley,
    String? machineId,
    required this.sets,
    // One that was there says itself what it was on, null included.
  }) : pulley = pulley ?? exercise.usualPulley,
       machineId = id == null ? machineId ?? exercise.machineId : machineId;

  /// The row it came from, or null for an exercise that is new.
  final String? id;
  final ExerciseRow exercise;
  final int? restSeconds;
  int? supersetGroup;
  final String? notes;
  final bool isUnilateral;

  /// The pulley of the machine it was done on.
  double pulley;

  /// Which of your machines it was, or null when you did not say.
  String? machineId;
  final List<PastSet> sets;

  List<SetLabel> get labels => labelSetsWithSides(
    [for (final s in sets) (s.type, s.side)],
    attempts: {
      for (final (i, s) in sets.indexed)
        if (s.isAttempt) i,
    },
  );

  /// [set] with the drops that hang from it (DECISIONS 382).
  List<PastSet> _withDrops(PastSet set) {
    final at = sets.indexOf(set);
    if (at < 0) return const [];
    return [set, for (final i in dropsUnder(labels, at)) sets[i]];
  }

  /// A tap on the box of [set]: its drops go along.
  void tick(PastSet set) {
    final drops = _withDrops(set).skip(1).toList();
    set.tick();
    for (final drop in drops) {
      drop.setDone(set.isDone);
    }
  }

  void removeSet(PastSet set) {
    final gone = _withDrops(set);
    sets.removeWhere(gone.contains);
  }

  /// Another machine than it said: the numbers stay what the stack read, and
  /// count for something else.
  void changePulley(double to) {
    for (final set in sets) {
      if (set.weightKg case final kg?) set.weightKg = kg * pulley / to;
    }
    pulley = to;
  }

  void changeMachine(ExerciseMachineRow to) {
    changePulley(to.pulley);
    machineId = to.id;
  }

  /// One set more, with the values of the last one - or one for each side
  /// when it is done one side at a time.
  void addSet() {
    // Not from an attempt at a record: what comes after it is for reps.
    final ordinary = sets.where((s) => !s.isAttempt && s.type != SetType.drop);
    if (!isUnilateral) {
      sets.add(ordinary.lastOrNull?.next() ?? PastSet());
      return;
    }
    final added = [
      for (final side in SetSide.values)
        ordinary.where((s) => s.side == side).lastOrNull?.next() ??
            PastSet(side: side),
    ];
    sets.addAll(added);
  }
}

class PastWorkout {
  PastWorkout({
    this.id,
    this.routineId,
    this.isPlanSession = false,
    this.colorIndex,
    required this.name,
    required this.startedAt,
    this.durationSeconds = kPastWorkoutUsualSeconds,
    this.notes,
    List<PastExercise>? exercises,
  }) : exercises = exercises ?? [],
       _durationBefore = id == null ? null : durationSeconds;

  /// A finished session, to correct.
  factory PastWorkout.of(WorkoutDetail detail) => PastWorkout(
    id: detail.workout.id,
    routineId: detail.workout.routineId,
    colorIndex: detail.workout.colorIndex,
    name: detail.workout.name,
    startedAt: DateTime.fromMillisecondsSinceEpoch(detail.workout.startedAt),
    durationSeconds: detail.workout.durationSeconds,
    notes: detail.workout.notes,
    exercises: [
      for (final e in detail.exercises)
        PastExercise(
          id: e.workoutExercise.id,
          exercise: e.exercise,
          restSeconds: e.workoutExercise.restSeconds,
          supersetGroup: e.workoutExercise.supersetGroup,
          notes: e.workoutExercise.notes,
          isUnilateral: e.workoutExercise.isUnilateral,
          pulley: e.workoutExercise.pulley,
          machineId: e.workoutExercise.machineId,
          sets: [
            for (final s in e.sets)
              PastSet(
                id: s.id,
                type: SetType.fromWire(s.setType),
                side: SetSide.values
                    .where((side) => side.wire == s.side)
                    .firstOrNull,
                weightKg: s.weightKg,
                reps: s.reps,
                durationSeconds: s.durationSeconds,
                distanceM: s.distanceM,
                rpe: s.rpe,
                isDone: s.isCompleted,
                isSkipped: s.isSkipped,
                isAttempt: s.isAttempt,
                isMissed: s.isMissed,
              ),
          ],
        ),
    ],
  );

  /// A new one with what the routine plans, nothing ticked off.
  factory PastWorkout.fromRoutine(
    RoutineDetail detail, {
    required DateTime startedAt,
  }) => PastWorkout(
    routineId: detail.routine.id,
    isPlanSession: detail.routine.planId != null,
    colorIndex: detail.routine.colorIndex,
    name: detail.routine.name,
    startedAt: startedAt,
    exercises: [
      for (final e in detail.exercises)
        PastExercise(
          exercise: e.exercise,
          restSeconds: e.routineExercise.restSeconds,
          supersetGroup: e.routineExercise.supersetGroup,
          notes: e.routineExercise.notes,
          sets: [
            for (final s in e.sets)
              PastSet(
                type: SetType.fromWire(s.setType),
                rpe: rpeOf(s.setType),
                weightKg: s.targetWeightKg,
                reps: s.targetReps,
                durationSeconds: s.targetDurationSeconds,
                distanceM: s.targetDistanceM,
              ),
          ],
        ),
    ],
  );

  /// Null for one that is added.
  final String? id;
  final String? routineId;

  /// Whether the routine is a session of a schema, which then counts as done.
  final bool isPlanSession;
  final int? colorIndex;
  String name;
  DateTime startedAt;
  int durationSeconds;
  String? notes;
  final List<PastExercise> exercises;
  final int? _durationBefore;

  bool get isNew => id == null;

  DateTime get endedAt => startedAt.add(Duration(seconds: durationSeconds));

  /// Takes an exercise out; a superset it leaves with one in it is none.
  void removeExercise(PastExercise exercise) {
    exercises.remove(exercise);
    final group = exercise.supersetGroup;
    if (group == null) return;
    final left = exercises.where((e) => e.supersetGroup == group).toList();
    if (left.length == 1) left.single.supersetGroup = null;
  }

  /// The sets [tickAll] ticks off: not done, and not skipped. An attempt at a
  /// record is not among them; only you know how that went.
  Iterable<PastSet> get _tickable => exercises
      .expand((e) => e.sets)
      .where((s) => !s.isDone && !s.isSkipped && !s.isAttempt);

  bool get canTickAll => _tickable.isNotEmpty;

  void tickAll() {
    for (final set in _tickable.toList()) {
      set.setDone(true);
    }
  }

  /// Why it cannot be saved yet, in the user's words, or null.
  String? problem(DateTime now) {
    if (name.trim().isEmpty) return 'Geef de training een naam.';
    // A session that was forgotten open is far too long already, and may
    // stay that way while something else is corrected.
    if (durationSeconds != _durationBefore &&
        (durationSeconds < kPastWorkoutMinSeconds ||
            durationSeconds > kPastWorkoutMaxSeconds)) {
      return 'De duur ligt tussen 1 minuut en 12 uur.';
    }
    if (endedAt.isAfter(now)) {
      return 'De training eindigt in de toekomst. Pas de tijd of duur aan.';
    }
    final done = [
      for (final e in exercises)
        for (final s in e.sets)
          if (s.isDone) (e, s),
    ];
    if (done.isEmpty &&
        !exercises.expand((e) => e.sets).any((s) => s.isMissed)) {
      return 'Vink minstens één set af.';
    }
    for (final (exercise, set) in done) {
      if (set._lacksResult) {
        return '${exercise.exercise.name}: vul reps, een tijd of een afstand '
            'in bij elke afgevinkte set.';
      }
    }
    return null;
  }
}

/// What `WorkoutsDao.savePastWorkout` did.
class SavedPastWorkout {
  const SavedPastWorkout({required this.id, this.movedInHealth});

  final String id;

  /// Where it still stands in Health Connect at its old time, when that time
  /// changed. Null when there is nothing to move there.
  final ({String healthConnectId, DateTime start, DateTime end})? movedInHealth;
}
