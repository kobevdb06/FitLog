import 'plates.dart';

/// One proposed warm-up set.
class WarmupSet {
  const WarmupSet({
    required this.percentage,
    required this.weightKg,
    required this.reps,
  });

  /// The share of the working weight this set was derived from, 0..1.
  final double percentage;

  /// Rounded to a weight that is really there: on the bar, or in the rack.
  final double weightKg;

  final int reps;
}

/// The fixed ramp used by the warm-up calculator: 40% x 5, 60% x 3,
/// 80% x 2, 90% x 1.
const List<({double percentage, int reps})> kWarmupRamp = [
  (percentage: 0.40, reps: 5),
  (percentage: 0.60, reps: 3),
  (percentage: 0.80, reps: 2),
  (percentage: 0.90, reps: 1),
];

/// Builds the warm-up sets leading up to [workWeightKg], at most four.
///
/// On a bar every weight is snapped to the nearest one the available plates
/// can make. Everything else - dumbbells, a stack, a cable - has no bar and
/// no plates: with [stepKg] the weights are whole steps below the working
/// weight instead. Dumbbells of 14 kg came out as four sets with 20
/// (DECISIONS 368).
///
/// A weight that comes out the same as the one before, or no lighter than
/// the work itself, is left out: it warms nothing up. Empty where the work is
/// too light to build up to.
List<WarmupSet> calculateWarmupSets({
  required double workWeightKg,
  double barKg = kDefaultBarWeightKg,
  List<double> availablePlatesKg = kDefaultPlatesKg,
  double? stepKg,
}) {
  if (workWeightKg <= 0) return const [];

  double weightAt(double percentage) {
    final target = workWeightKg * percentage;
    if (stepKg == null || stepKg <= 0) {
      return nearestAchievableWeightKg(
        targetKg: target,
        barKg: barKg,
        availablePlatesKg: availablePlatesKg,
      );
    }
    // Counted down from the working weight: that one is there for sure.
    final steps = ((workWeightKg - target) / stepKg).round();
    return workWeightKg - (steps < 1 ? 1 : steps) * stepKg;
  }

  final sets = <WarmupSet>[];
  var last = 0.0;
  for (final step in kWarmupRamp) {
    final weight = weightAt(step.percentage);
    if (weight < last + 1e-6 || weight > workWeightKg - 1e-6) continue;
    last = weight;
    sets.add(
      WarmupSet(percentage: step.percentage, weightKg: weight, reps: step.reps),
    );
  }
  return sets;
}
