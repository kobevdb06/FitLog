/// What the coach offers to put in the workout that is running: exercises to
/// add, sets to add, and open sets to fill in (DECISIONS 399). Nothing of it
/// is in the workout until Toepassen, and nothing is ticked off by it: what
/// you lifted is yours to say.
library;

import '../../../core/db/enums.dart';

/// The numbers of one set; null is what is not said.
class SetNumbers {
  const SetNumbers({
    this.weightKg,
    this.reps,
    this.seconds,
    this.distanceM,
    this.rpe,
  });

  final double? weightKg;
  final int? reps;
  final int? seconds;
  final double? distanceM;
  final double? rpe;

  bool get isEmpty =>
      weightKg == null &&
      reps == null &&
      seconds == null &&
      distanceM == null &&
      rpe == null;

  /// These, with what they leave open taken from [before].
  SetNumbers over(SetNumbers before) => SetNumbers(
    weightKg: weightKg ?? before.weightKg,
    reps: reps ?? before.reps,
    seconds: seconds ?? before.seconds,
    distanceM: distanceM ?? before.distanceM,
    rpe: rpe ?? before.rpe,
  );

  Map<String, Object?> toJson() => {
    'weight_kg': ?weightKg,
    'reps': ?reps,
    'seconds': ?seconds,
    'meters': ?distanceM,
    'rpe': ?rpe,
  };

  static SetNumbers fromJson(Object? json) {
    if (json is! Map) return const SetNumbers();
    double? number(String key) => (json[key] as num?)?.toDouble();
    return SetNumbers(
      weightKg: number('weight_kg'),
      reps: number('reps')?.round(),
      seconds: number('seconds')?.round(),
      distanceM: number('meters'),
      rpe: number('rpe'),
    );
  }
}

/// One set to add, or - with a [setId] - an open one to fill in.
class ProposedWorkoutSet {
  const ProposedWorkoutSet({
    required this.label,
    required this.numbers,
    this.setId,
    this.type = SetType.normal,
    this.side,
    this.before = const SetNumbers(),
  });

  final String? setId;

  /// `Set 2`, `Warming-up`, `Set 1, links`.
  final String label;

  final SetType type;
  final SetSide? side;

  /// What to write; what is null stays as it is.
  final SetNumbers numbers;

  /// What the set held when the coach read it.
  final SetNumbers before;

  bool get isNew => setId == null;

  Map<String, Object?> toJson() => {
    'set_id': ?setId,
    'label': label,
    'type': type.wire,
    'side': ?side?.wire,
    'numbers': numbers.toJson(),
    if (!before.isEmpty) 'before': before.toJson(),
  };

  static ProposedWorkoutSet fromJson(Map<Object?, Object?> json) =>
      ProposedWorkoutSet(
        setId: json['set_id'] as String?,
        label: '${json['label'] ?? 'Set'}',
        type: SetType.fromWire('${json['type']}'),
        side: SetSide.fromWire(json['side'] as String?),
        numbers: SetNumbers.fromJson(json['numbers']),
        before: SetNumbers.fromJson(json['before']),
      );
}

/// One exercise the proposal touches: one to add, or - with a
/// [workoutExerciseId] - one that is in the workout.
class ProposedWorkoutExercise {
  const ProposedWorkoutExercise({
    required this.exerciseId,
    required this.name,
    required this.sets,
    this.workoutExerciseId,
    this.pulley = 1,
  });

  final String exerciseId;
  final String name;
  final String? workoutExerciseId;

  /// The pulley its weights are shown on.
  final double pulley;

  final List<ProposedWorkoutSet> sets;

  bool get isNew => workoutExerciseId == null;

  Map<String, Object?> toJson() => {
    'exercise_id': exerciseId,
    'name': name,
    'workout_exercise_id': ?workoutExerciseId,
    'pulley': pulley,
    'sets': [for (final set in sets) set.toJson()],
  };

  static ProposedWorkoutExercise fromJson(Map<Object?, Object?> json) =>
      ProposedWorkoutExercise(
        exerciseId: json['exercise_id']! as String,
        name: '${json['name']}',
        workoutExerciseId: json['workout_exercise_id'] as String?,
        pulley: (json['pulley'] as num?)?.toDouble() ?? 1,
        sets: [
          for (final set in json['sets'] as List? ?? const [])
            if (set is Map) ProposedWorkoutSet.fromJson(set),
        ],
      );
}

class WorkoutProposal {
  const WorkoutProposal({
    required this.workoutId,
    required this.name,
    required this.exercises,
    this.reason,
    this.left = 0,
  });

  final String workoutId;

  /// What the workout is called.
  final String name;

  final String? reason;
  final List<ProposedWorkoutExercise> exercises;

  /// How many sets were left alone on Toepassen, as they were done or gone
  /// by then.
  final int left;

  int get totalSets => exercises.fold(0, (sum, e) => sum + e.sets.length);

  WorkoutProposal withLeft(int left) => WorkoutProposal(
    workoutId: workoutId,
    name: name,
    exercises: exercises,
    reason: reason,
    left: left,
  );

  Map<String, Object?> toJson() => {
    'workout_id': workoutId,
    'name': name,
    'reason': ?reason,
    'left': left,
    'exercises': [for (final exercise in exercises) exercise.toJson()],
  };

  static WorkoutProposal? fromJson(Map<String, Object?> json) {
    final id = json['workout_id'];
    if (id is! String) return null;
    final exercises = [
      for (final entry in json['exercises'] as List? ?? const [])
        if (entry is Map && entry['exercise_id'] is String)
          ProposedWorkoutExercise.fromJson(entry),
    ];
    if (exercises.isEmpty) return null;
    return WorkoutProposal(
      workoutId: id,
      name: '${json['name'] ?? 'Workout'}',
      reason: json['reason'] as String?,
      left: (json['left'] as num?)?.toInt() ?? 0,
      exercises: exercises,
    );
  }
}
