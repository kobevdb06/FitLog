/// Targets that follow what you actually eat and weigh, and more on a
/// training day than on a rest day (DECISIONS 330-331).
///
/// Pure Dart, offline: Vandaag and the tests use the same numbers.
library;

import 'nutrition_targets.dart';

/// How many training days the adjustment looks back over, ending yesterday.
const int kAdaptWindowDays = 21;

/// Days that count: at least this many in the window.
const int kAdaptMinDays = 14;

/// A day counts when at least this share of the kcal target is logged - a
/// day with one snack is no measurement.
const double kAdaptDayShare = 0.5;

/// Weighing days needed, and how far apart the first and last must be.
const int kAdaptMinWeighings = 3;
const int kAdaptMinWeighSpanDays = 14;

/// A weight that changes faster than this per week is not trusted.
const double kAdaptMaxKgPerWeek = 1;

/// The kcal in a kilogram of body weight, roughly.
const double kKcalPerKg = 7700;

/// The most a target moves in one proposal, and the least worth proposing.
const double kAdaptMaxStep = 200;
const double kAdaptMinStep = 100;

/// One logged training day: its key (`yyyymmdd`) and its kcal.
typedef IntakeDay = ({int day, double kcal});

/// One weighing day: its key and the last weighing of that day.
typedef WeighDay = ({int day, double kg});

/// What an adjustment works from.
class AdaptInput {
  const AdaptInput({
    required this.days,
    required this.weighings,
    required this.currentKcal,
    this.currentProtein,
    required this.goal,
    required this.weightKg,
    required this.heightCm,
    required this.male,
  });

  /// Logged days in the window, each once.
  final List<IntakeDay> days;

  /// Weighing days in the window, each once.
  final List<WeighDay> weighings;

  final double currentKcal;

  /// The protein target now, kept - only lowered to 35 % of the new energy;
  /// null works one out as 326 does.
  final double? currentProtein;
  final NutritionGoal goal;

  /// Your last weight, for the BMI rule and the macros.
  final double weightKg;
  final double heightCm;
  final bool? male;
}

/// A proposed new target, with what it rests on.
class AdaptProposal {
  const AdaptProposal({
    required this.days,
    required this.averageKcal,
    required this.kgPerWeek,
    required this.useKcal,
    required this.kcal,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.floored,
  });

  /// How many days counted.
  final int days;
  final double averageKcal;
  final double kgPerWeek;

  /// What you burn, as the numbers say.
  final double useKcal;
  final double kcal;
  final double protein;
  final double carbs;
  final double fat;

  /// On the floor, which the card says is low.
  final bool floored;
}

/// Days since 1 January 1970 for a key `yyyymmdd`, in UTC so a clock change
/// does not shift it.
int dayNumber(int key) =>
    DateTime.utc(
      key ~/ 10000,
      key ~/ 100 % 100,
      key % 100,
    ).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

/// The ISO week of [date] as `yyyyww`, with the ISO week-year: 29 December
/// 2025 is week 1 of 2026, so 202601.
int isoWeekKey(DateTime date) {
  final d = DateTime.utc(date.year, date.month, date.day);
  // The Thursday of this week decides the year.
  final thursday = d.add(Duration(days: 4 - d.weekday));
  final jan1 = DateTime.utc(thursday.year);
  final week = thursday.difference(jan1).inDays ~/ 7 + 1;
  return thursday.year * 100 + week;
}

/// The slope of kg on the day number, in kg per day; null when the days do
/// not spread.
double? weightSlope(List<WeighDay> weighings) {
  final n = weighings.length;
  if (n < 2) return null;
  final xs = [for (final w in weighings) dayNumber(w.day).toDouble()];
  final ys = [for (final w in weighings) w.kg];
  final mx = xs.reduce((a, b) => a + b) / n;
  final my = ys.reduce((a, b) => a + b) / n;
  var sxy = 0.0;
  var sxx = 0.0;
  for (var i = 0; i < n; i++) {
    sxy += (xs[i] - mx) * (ys[i] - my);
    sxx += (xs[i] - mx) * (xs[i] - mx);
  }
  if (sxx == 0) return null;
  return sxy / sxx;
}

/// A new target from [input], or null when there is none to propose
/// (DECISIONS 330):
///
/// 1. days that count: at least half the current target logged, at least
///    14 of them;
/// 2. at least three weighing days, the first and last 14 days apart; the
///    trend by linear regression, no more than 1 kg a week;
/// 3. use = average intake − kg per day × 7700;
/// 4. the goal of the intake (−20 / 0 / +10 %), rounded to 10;
/// 5. no more than 200 kcal from the current target;
/// 6. the safety of 326: losing under a BMI of 18.5 is keeping, the floor
///    holds for losing only;
/// 7. less than 100 kcal from the current target: nothing.
AdaptProposal? proposeAdjustment(AdaptInput input) {
  final current = input.currentKcal;
  if (!current.isFinite || current <= 0) return null;
  final counted = [
    for (final d in input.days)
      if (d.kcal.isFinite && d.kcal >= current * kAdaptDayShare) d,
  ];
  if (counted.length < kAdaptMinDays) return null;

  final weighings = [
    for (final w in input.weighings)
      if (w.kg.isFinite && w.kg > 0) w,
  ]..sort((a, b) => a.day.compareTo(b.day));
  if (weighings.length < kAdaptMinWeighings) return null;
  final span = dayNumber(weighings.last.day) - dayNumber(weighings.first.day);
  if (span < kAdaptMinWeighSpanDays) return null;
  final slope = weightSlope(weighings);
  if (slope == null || (slope * 7).abs() > kAdaptMaxKgPerWeek) return null;

  final average =
      counted.map((d) => d.kcal).reduce((a, b) => a + b) / counted.length;
  final use = average - slope * kKcalPerKg;
  if (!use.isFinite || use <= 0) return null;

  var goal = input.goal;
  var fellBack = false;
  if (goal == NutritionGoal.lose &&
      !canAimToLose(input.weightKg, input.heightCm)) {
    goal = NutritionGoal.keep;
    fellBack = true;
  }
  final floor = input.male == false ? kMinKcalFemale : kMinKcalMale;
  // Losing that the floor would undo is keeping, as in 326.
  if (goal == NutritionGoal.lose && floor >= use) {
    goal = NutritionGoal.keep;
    fellBack = true;
  }
  final factor = switch (goal) {
    NutritionGoal.lose => 0.8,
    NutritionGoal.keep => 1.0,
    NutritionGoal.gain => 1.1,
  };
  final aimed = _round10(use * factor);
  // The floor holds for losing only, as in 326.
  final wanted = goal == NutritionGoal.lose && aimed < floor ? floor : aimed;
  // Within 200 of the current target, rounded to 10 towards it so the
  // rounding never takes it past the 200.
  final low = current - kAdaptMaxStep;
  final high = current + kAdaptMaxStep;
  final kcal = wanted > current
      ? ((wanted < high ? wanted : high) / 10).floorToDouble() * 10
      : ((wanted > low ? wanted : low) / 10).ceilToDouble() * 10;
  // No safe value within the step: nothing (DECISIONS 330). Losing stays
  // below what you burn.
  if (goal == NutritionGoal.lose && (kcal < floor || kcal >= use)) {
    return null;
  }
  // Falling back to keeping is keeping: only when the step reaches it.
  if (fellBack && kcal != aimed) return null;
  if ((kcal - current).abs() < kAdaptMinStep) return null;
  final floored = goal == NutritionGoal.lose && kcal <= floor;

  final macros = splitMacros(
    kcal: kcal,
    weightKg: input.weightKg,
    heightCm: input.heightCm,
    losing: goal == NutritionGoal.lose,
    protein: input.currentProtein,
  );
  return AdaptProposal(
    days: counted.length,
    averageKcal: average,
    kgPerWeek: slope * 7,
    useKcal: use,
    kcal: kcal,
    protein: macros.protein,
    carbs: macros.carbs,
    fat: macros.fat,
    floored: floored,
  );
}

/// The shift of today's kcal target on a training or rest day (DECISIONS
/// 331): + [extra] on a training day, and on a rest day − [extra] × T /
/// (7 − T), so the week stays the same. [trainingDays] is T, the training
/// days of this Monday-to-Sunday week. Rounded to 10; 0 for no shift.
///
/// No shift without training days or without rest days, nor in a week where
/// a rest day would go below [floor] or below no carbohydrates.
double trainingShift({
  required int extra,
  required int trainingDays,
  required bool trainingToday,
  required double targetKcal,
  required double targetCarbs,
  required double floor,
}) {
  if (extra <= 0 || trainingDays <= 0 || trainingDays >= 7) return 0;
  final rest = _round10(extra * trainingDays / (7 - trainingDays));
  if (targetKcal - rest < floor || targetCarbs - rest / 4 < 0) return 0;
  return trainingToday ? extra.toDouble() : -rest;
}

double _round10(double kcal) => (kcal / 10).round() * 10.0;
