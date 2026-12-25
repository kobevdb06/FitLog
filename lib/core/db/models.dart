import 'package:collection/collection.dart';

import '../calc/routine_time.dart';
import '../calc/set_numbering.dart';
import 'database.dart';

// Read-model types that join a few tables together. They are plain immutable
// value objects so that the presentation layer never has to run its own
// queries.

/// What an exercise is called, and how it is measured.
///
/// The eight built-in categories are not a list of names but a list of
/// behaviours: each decides which columns a set has, which records make sense,
/// and whether the plate calculator has anything to say. A category the user
/// adds cannot invent a behaviour, so it borrows one - a choice is always a
/// built-in category, and sometimes a name of your own on top of it.
class CategoryChoice {
  const CategoryChoice(this.base, [this.name]);

  /// What an exercise row says it is.
  factory CategoryChoice.of(String categoryWire, String? customName) =>
      CategoryChoice(ExerciseCategory.fromWire(categoryWire), customName);

  /// How it is logged. Always one of the built-in eight.
  final ExerciseCategory base;

  /// The user's name for it, or null when it simply is [base].
  final String? name;

  String get label => name ?? base.label;

  bool get isOwn => name != null;

  @override
  bool operator ==(Object other) =>
      other is CategoryChoice && other.base == base && other.name == name;

  @override
  int get hashCode => Object.hash(base, name);

  @override
  String toString() => 'CategoryChoice($label)';
}

extension ExerciseCategoryLabel on ExerciseRow {
  /// The category to show: your own name for it when there is one.
  CategoryChoice get categoryChoice =>
      CategoryChoice.of(category, customCategory);

  String get categoryLabel => categoryChoice.label;

  /// "Barbell · halterstang": the category, and the equipment where it says
  /// something the category does not. A machine exercise's equipment is
  /// "machine", and "Machine · machine" said the same thing twice.
  String get categoryAndEquipment {
    final equipment = this.equipment?.trim();
    if (equipment == null ||
        equipment.isEmpty ||
        equipment.toLowerCase() == categoryLabel.toLowerCase()) {
      return categoryLabel;
    }
    return '$categoryLabel, $equipment';
  }
}

class RoutineSummary {
  const RoutineSummary({
    required this.routine,
    required this.exerciseCount,
    required this.setCount,
    this.muscles = const [],
    this.timing = const [],
  });

  final RoutineRow routine;
  final int exerciseCount;
  final int setCount;

  /// The primary muscles it trains, most sets first.
  final List<String> muscles;

  /// Every planned set, for how long the routine takes.
  final List<PlannedSetTime> timing;
}

class RoutineExerciseDetail {
  const RoutineExerciseDetail({
    required this.routineExercise,
    required this.exercise,
    required this.sets,
  });

  final RoutineExerciseRow routineExercise;
  final ExerciseRow exercise;
  final List<RoutineSetRow> sets;

  ExerciseCategory get category => ExerciseCategory.fromWire(exercise.category);
}

class RoutineDetail {
  const RoutineDetail({required this.routine, required this.exercises});

  final RoutineRow routine;
  final List<RoutineExerciseDetail> exercises;

  int get totalSets => exercises.fold(
    0,
    (sum, e) =>
        sum + e.sets.where((s) => s.setType != SetType.drop.wire).length,
  );
}

extension WorkoutSetState on WorkoutSetRow {
  /// Nothing left to do here: done, left out on purpose, or an attempt that
  /// was lifted and did not go up.
  bool get isSettled => isCompleted || isSkipped || isMissed;

  /// Lifted, whether it went up or not.
  bool get isDone => isCompleted || isMissed;

  /// A branch of the set above it, and no set of its own.
  bool get isDrop => setType == SetType.drop.wire;

  /// The answer an attempt has so far.
  AttemptAnswer get attemptAnswer => isMissed
      ? AttemptAnswer.missed
      : isCompleted
      ? AttemptAnswer.made
      : AttemptAnswer.open;
}

/// How every set of an exercise is labelled (`set_numbering.dart`).
List<SetLabel> labelsOf(List<WorkoutSetRow> sets) => labelSetsWithSides(
  [
    for (final s in sets)
      (SetType.fromWire(s.setType), SetSide.fromWire(s.side)),
  ],
  attempts: {
    for (final (i, s) in sets.indexed)
      if (s.isAttempt) i,
  },
);

/// The RPE a set of [setType] comes with: to failure is a ten, and nothing to
/// fill in (DECISIONS 383). Any other set has none until you say so.
double? rpeOf(String setType) =>
    setType == SetType.failure.wire ? kFailureRpe : null;

/// The set in [previous] that sits where [label] sits today: working set 1
/// with working set 1, and its first drop with the first drop. Null when there
/// is none, or for a warm-up.
WorkoutSetRow? matchingSet(List<WorkoutSetRow>? previous, SetLabel label) {
  if (previous == null || label.workingIndex == null) return null;
  final at = labelsOf(previous).indexWhere(
    (l) =>
        l.workingIndex == label.workingIndex && l.dropIndex == label.dropIndex,
  );
  return at < 0 ? null : previous[at];
}

/// The set [setId] with the drops that hang from it, in order. Of a drop,
/// only itself.
List<WorkoutSetRow> withDrops(List<WorkoutSetRow> sets, String setId) {
  final at = sets.indexWhere((s) => s.id == setId);
  if (at < 0) return const [];
  return [sets[at], for (final i in dropsUnder(labelsOf(sets), at)) sets[i]];
}

/// Which exercises have a stack with a pulley between it and your hand.
extension ExercisePulley on ExerciseRow {
  ExerciseCategory get _kind => ExerciseCategory.fromWire(category);

  /// A band has no stack, though the catalogue files it under cables.
  bool get isOnCable =>
      _kind == ExerciseCategory.cable && equipment != 'weerstandsbanden';

  bool get isOnMachine => _kind == ExerciseCategory.machine;

  /// Done on something that stands in a gym, so there may be more of them.
  bool get isOnStack => isOnCable || isOnMachine;

  /// The one it is usually done on.
  double get usualPulley => pulley ?? 1;

  /// Whether the user wants to see and choose the pulley here.
  bool showsPulley(AppSettingsRow? settings) =>
      (isOnCable && (settings?.pulleyOnCables ?? true)) ||
      (isOnMachine && (settings?.pulleyOnMachines ?? false));
}

class WorkoutExerciseDetail {
  const WorkoutExerciseDetail({
    required this.workoutExercise,
    required this.exercise,
    required this.sets,
    this.machine,
  });

  final WorkoutExerciseRow workoutExercise;
  final ExerciseRow exercise;
  final List<WorkoutSetRow> sets;

  /// Which of your machines it is on, or null when you did not say.
  final ExerciseMachineRow? machine;

  ExerciseCategory get category => ExerciseCategory.fromWire(exercise.category);

  double get pulley => workoutExercise.pulley;

  /// Without the drops: those belong to the set above them.
  Iterable<WorkoutSetRow> get ownSets => sets.where((s) => !s.isDrop);

  int get completedSets => ownSets.where((s) => s.isCompleted).length;

  int get skippedSets => ownSets.where((s) => s.isSkipped).length;

  /// Lifted: what is ticked off, and the attempts that did not go up.
  int get doneSets => ownSets.where((s) => s.isDone).length;

  int get openSets => ownSets.where((s) => !s.isSettled).length;

  /// Whether one of its sets is an attempt at a record.
  bool get hasAttempt => sets.any((s) => s.isAttempt);

  /// The attempt still to be answered, or null.
  WorkoutSetRow? get openAttempt =>
      sets.firstWhereOrNull((s) => s.isAttempt && !s.isSettled);

  WorkoutExerciseDetail copyWith({List<WorkoutSetRow>? sets}) {
    return WorkoutExerciseDetail(
      workoutExercise: workoutExercise,
      exercise: exercise,
      sets: sets ?? this.sets,
      machine: machine,
    );
  }
}

class WorkoutDetail {
  const WorkoutDetail({required this.workout, required this.exercises});

  final WorkoutRow workout;
  final List<WorkoutExerciseDetail> exercises;

  bool get isActive => workout.endedAt == null;

  int get totalSets => exercises.fold(0, (s, e) => s + e.ownSets.length);

  int get completedSets => exercises.fold(0, (s, e) => s + e.completedSets);

  int get skippedSets => exercises.fold(0, (s, e) => s + e.skippedSets);

  /// Lifted, an attempt that did not go up included: how far you are.
  int get doneSets => exercises.fold(0, (s, e) => s + e.doneSets);

  /// Sets that are neither done nor deliberately skipped, nor an attempt you
  /// answered.
  ///
  /// A skipped set is not pending: you already said what you wanted to happen
  /// to it, so finishing the session has nothing to ask about it.
  int get pendingSets => exercises.fold(0, (s, e) => s + e.openSets);

  /// All exercises that belong to the same superset group as [group],
  /// in display order.
  List<WorkoutExerciseDetail> supersetMembers(int group) => exercises
      .where((e) => e.workoutExercise.supersetGroup == group)
      .toList(growable: false);

  WorkoutExerciseDetail? exerciseById(String id) =>
      exercises.firstWhereOrNull((e) => e.workoutExercise.id == id);
}

/// One historical performance of a single exercise.
class ExerciseSession {
  const ExerciseSession({
    required this.workout,
    required this.workoutExercise,
    required this.sets,
    this.machine,
  });

  final WorkoutRow workout;
  final WorkoutExerciseRow workoutExercise;
  final List<WorkoutSetRow> sets;
  final ExerciseMachineRow? machine;

  DateTime get date => DateTime.fromMillisecondsSinceEpoch(workout.startedAt);
}

/// A single entry in the history list.
class WorkoutSummary {
  const WorkoutSummary({
    required this.workout,
    required this.exerciseCount,
    required this.prCount,
  });

  final WorkoutRow workout;
  final int exerciseCount;
  final int prCount;
}

/// What there is to read about an exercise in a session, for searching.
typedef LoggedExerciseText = ({String name, String? notes});

/// One point on a progress chart.
class ChartPoint {
  const ChartPoint(this.at, this.value);

  final DateTime at;
  final double value;
}

/// A personal record joined with the exercise it belongs to.
class RecordWithExercise {
  const RecordWithExercise({required this.record, required this.exercise});

  final PersonalRecordRow record;
  final ExerciseRow exercise;

  PrType get type => PrType.fromWire(record.recordType);
}

/// A record a workout set, next to the set it beat: how the summary says what
/// you got better at.
class BeatenRecord {
  const BeatenRecord({
    required this.exercise,
    required this.type,
    required this.now,
    required this.before,
  });

  final ExerciseRow exercise;
  final PrType type;
  final RecordSet now;

  /// Null when this was the first time.
  final RecordSet? before;
}

/// The set behind a record, and what it is worth as one.
class RecordSet {
  const RecordSet({
    required this.value,
    this.weightKg,
    this.reps,
    this.durationSeconds,
    this.distanceM,
  });

  final double value;
  final double? weightKg;
  final int? reps;
  final int? durationSeconds;
  final double? distanceM;
}

/// Lifetime totals shown on the profile screen.
class LifetimeStats {
  const LifetimeStats({
    required this.workouts,
    required this.sets,
    required this.volumeKg,
    required this.durationSeconds,
    required this.busiestWeekday,
  });

  const LifetimeStats.empty()
    : workouts = 0,
      sets = 0,
      volumeKg = 0,
      durationSeconds = 0,
      busiestWeekday = null;

  final int workouts;
  final int sets;
  final double volumeKg;
  final int durationSeconds;

  /// 1 = Monday .. 7 = Sunday, or null when there is no data yet.
  final int? busiestWeekday;
}

/// One exercise and, when it is done one hand at a time, which hand.
typedef PreviousKey = ({String exerciseId, SetSide? side});

/// What every exercise in a session looked like the last time round.
///
/// Loaded in one go and keyed by exercise, so the screen asks once instead of
/// twice per exercise per side.
class PreviousSession {
  const PreviousSession({
    required this.sets,
    required this.notes,
    this.targetReps = const {},
    this.weightSteps = const {},
  });

  static const PreviousSession empty = PreviousSession(sets: {}, notes: {});

  final Map<PreviousKey, List<WorkoutSetRow>> sets;

  /// Only the exercises you actually wrote something about last time.
  final Map<String, String> notes;

  /// Per exercise, the repetitions the session's routine asks for - the
  /// highest of its working sets. Only exercises with a target.
  final Map<String, int> targetReps;

  /// Per exercise, the step you take in weight, read off what you used on it
  /// (see `learnedWeightStep`). Only where the history shows one.
  final Map<String, double> weightSteps;

  /// Null rather than empty when that exercise has no history at all: the
  /// column shows a dash for the first, and nothing at all for the second.
  List<WorkoutSetRow>? setsFor(String exerciseId, SetSide? side) =>
      sets[(exerciseId: exerciseId, side: side)];

  String? noteFor(String exerciseId) => notes[exerciseId];
}
