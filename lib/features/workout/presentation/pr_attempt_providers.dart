import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/one_rm.dart';
import '../../../core/calc/plates.dart';
import '../../../core/calc/progression.dart';
import '../../../core/db/database.dart';
import '../../../core/providers/core_providers.dart';
import '../domain/pr_ramp.dart';
import 'workout_providers.dart';

part 'pr_attempt_providers.g.dart';

/// What the app already knows about this exercise before an attempt starts.
class PrBaseline {
  const PrBaseline({
    required this.estimatedOneRmKg,
    required this.sourceWeightKg,
    required this.sourceReps,
    required this.sourceDate,
    required this.recentVolumeKg,
    this.learnedStepKg,
  });

  const PrBaseline.unknown()
    : estimatedOneRmKg = null,
      sourceWeightKg = null,
      sourceReps = null,
      sourceDate = null,
      learnedStepKg = null,
      recentVolumeKg = 0;

  /// Epley estimate from the best working set on record.
  final double? estimatedOneRmKg;

  final double? sourceWeightKg;
  final int? sourceReps;
  final DateTime? sourceDate;

  /// Working volume for this exercise in the last 48 hours.
  final double recentVolumeKg;

  /// The step between the weights you have used, where they show one.
  final double? learnedStepKg;

  bool get hasEstimate => estimatedOneRmKg != null;

  /// True when this exercise was worked hard recently enough to matter.
  bool get trainedRecently => recentVolumeKg > 0;
}

@riverpod
Future<PrBaseline> prBaseline(
  Ref ref,
  String exerciseId, {
  double pulley = 1,
}) async {
  final dao = ref.watch(databaseProvider).workoutsDao;
  final active = await dao.getActiveWorkoutRow();

  final best = await dao.bestOneRmSet(exerciseId);
  final recent = await dao.recentVolumeFor(
    exerciseId,
    window: kFatigueWindow,
    excludingWorkoutId: active?.id,
  );

  final step = await dao.learnedStepFor(exerciseId, pulley: pulley);

  if (best == null) {
    return PrBaseline(
      estimatedOneRmKg: null,
      sourceWeightKg: null,
      sourceReps: null,
      sourceDate: null,
      recentVolumeKg: recent,
      learnedStepKg: step,
    );
  }

  return PrBaseline(
    estimatedOneRmKg: estimatedOneRm(weightKg: best.weightKg, reps: best.reps),
    sourceWeightKg: best.weightKg,
    sourceReps: best.reps,
    sourceDate: best.at,
    recentVolumeKg: recent,
    learnedStepKg: step,
  );
}

/// The heaviest weight that went up for the exercise of the attempt [setId],
/// that attempt itself left out: what it has to beat.
@riverpod
Stream<double?> attemptRecord(Ref ref, String setId) =>
    ref.watch(databaseProvider).workoutsDao.watchBestWithout(setId);

/// Everything the configuration screen holds while the user tweaks it.
class PrAttemptConfig {
  const PrAttemptConfig({
    required this.targetKg,
    required this.warmupSets,
    required this.barKg,
    required this.platesKg,
    this.stepKg,
  });

  final double targetKg;
  final int warmupSets;
  final double barKg;
  final List<double> platesKg;

  /// The step between weights where there is no bar; null on a bar.
  final double? stepKg;

  PrAttemptConfig copyWith({
    double? targetKg,
    int? warmupSets,
    double? barKg,
    List<double>? platesKg,
  }) {
    return PrAttemptConfig(
      targetKg: targetKg ?? this.targetKg,
      warmupSets: warmupSets ?? this.warmupSets,
      barKg: barKg ?? this.barKg,
      platesKg: platesKg ?? this.platesKg,
      stepKg: stepKg,
    );
  }

  /// Rebuilt on every change, which is what makes the preview live.
  PrRamp? get ramp => buildPrRamp(
    targetKg: targetKg,
    warmupSets: warmupSets,
    barKg: barKg,
    platesKg: platesKg,
    stepKg: stepKg,
  );
}

/// The starting point for the configuration screen.
///
/// The target is prefilled with the current estimate plus the smallest step
/// the available plates can make, so the default is a real, loadable attempt.
/// Anything but a barbell goes by the steps of its own weights, counted from
/// the one the estimate came from.
PrAttemptConfig initialPrConfig({
  required PrBaseline baseline,
  required AppSettingsRow settings,
  required BarbellSetup setup,
  ExerciseCategory category = ExerciseCategory.barbell,
  double pulley = 1,
}) {
  final estimate = baseline.estimatedOneRmKg;
  final warmupSets = settings.prDefaultWarmupSets.clamp(
    kMinPrWarmupSets,
    kMaxPrWarmupSets,
  );

  if (category != ExerciseCategory.barbell) {
    final step =
        baseline.learnedStepKg ??
        defaultWeightStep(
          category,
          pounds: settings.unitWeight == WeightUnit.lb.wire,
          pulley: pulley,
        );
    final used = baseline.sourceWeightKg ?? 0;
    return PrAttemptConfig(
      targetKg: estimate == null
          ? step * 4
          : used + ((estimate + step - used) / step).round() * step,
      warmupSets: warmupSets,
      barKg: setup.barKg,
      platesKg: setup.platesKg,
      stepKg: step,
    );
  }

  final smallestStep = setup.platesKg.isEmpty
      ? 2.5
      : setup.platesKg.reduce((a, b) => a < b ? a : b) * 2;

  final proposed = estimate == null
      ? setup.barKg + smallestStep * 4
      : estimate + smallestStep;

  return PrAttemptConfig(
    targetKg: nearestAchievableWeightKg(
      targetKg: proposed,
      barKg: setup.barKg,
      availablePlatesKg: setup.platesKg,
    ),
    warmupSets: warmupSets,
    barKg: setup.barKg,
    platesKg: setup.platesKg,
  );
}

// Kept alive on purpose. These objects hold a `Ref` and every one of their
// callers uses them across an async gap: a confirmation dialog, the photo
// picker, the PR configuration screen. An auto-disposing provider is torn down
// while that gap is open, and the next call throws on a dead `Ref`.
@Riverpod(keepAlive: true)
PrAttemptActions prAttemptActions(Ref ref) => PrAttemptActions(ref);

/// Starting an attempt, adding another, and undoing one.
///
/// How it went is the workout controller's (`answerAttempt`).
class PrAttemptActions {
  const PrAttemptActions(this.ref);

  final Ref ref;

  AppDatabase get _db => ref.read(databaseProvider);

  /// Puts the ladder into the running session, starting one if needed.
  ///
  /// Returns the id of the workout exercise that now holds the attempt.
  Future<String> start({
    required String exerciseId,
    required PrAttemptConfig config,
    String? existingWorkoutExerciseId,
  }) async {
    final ramp = config.ramp;
    if (ramp == null) {
      throw ArgumentError('Dit doelgewicht past niet op de stang');
    }

    final controller = ref.read(workoutControllerProvider);

    var workoutExerciseId = existingWorkoutExerciseId;
    if (workoutExerciseId == null) {
      final running = await _db.workoutsDao.getActiveWorkoutRow();
      final workoutId = running?.id ?? await controller.startEmpty();

      final before = await _db.workoutsDao.getWorkoutDetail(workoutId);
      await controller.addExercises(workoutId, [exerciseId]);
      final after = await _db.workoutsDao.getWorkoutDetail(workoutId);

      final known = {
        for (final e in before?.exercises ?? const []) e.workoutExercise.id,
      };
      workoutExerciseId = after!.exercises
          .firstWhere((e) => !known.contains(e.workoutExercise.id))
          .workoutExercise
          .id;
    }

    await _db.workoutsDao.applyPrRamp(
      workoutExerciseId: workoutExerciseId,
      ladder: [
        for (final set in ramp.sets) (weightKg: set.weightKg, reps: set.reps),
      ],
    );

    return workoutExerciseId;
  }

  /// Another attempt, after what is already there.
  Future<String> addAttempt(
    String workoutExerciseId, {
    required double weightKg,
  }) => _db.workoutsDao.addAttempt(workoutExerciseId, weightKg: weightKg);

  /// The attempt still open becomes an ordinary set, warm-ups and all.
  Future<void> revertToNormalExercise(String workoutExerciseId) =>
      _db.workoutsDao.dropOpenAttempts(workoutExerciseId);
}
