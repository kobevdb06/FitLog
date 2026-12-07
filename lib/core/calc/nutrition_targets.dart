/// Daily targets worked out from who you are and how you train, and what a
/// day of training burns - both estimates, said as such (DECISIONS 326).
///
/// Pure Dart: the intake, the settings and the coach use the same numbers.
library;

/// How often you train, in the bands the intake asks: 1-3, 3-5, 5+.
enum TrainingBand {
  low('low', '1-3 keer per week'),
  mid('mid', '3-5 keer per week'),
  high('high', '5+ keer per week');

  const TrainingBand(this.wire, this.label);
  final String wire;
  final String label;

  static TrainingBand? fromWire(String? wire) =>
      values.where((b) => b.wire == wire).firstOrNull;

  /// The band an average of workouts per week falls in: below 3 is 1-3,
  /// from 5 on is 5+. Nothing trained is 1-3 too.
  static TrainingBand of(double perWeek) => perWeek >= 5
      ? TrainingBand.high
      : perWeek >= 3
      ? TrainingBand.mid
      : TrainingBand.low;
}

/// How you move outside the gym.
enum DailyActivity {
  sitting('sitting', 'Vooral zittend', 'Kantoor, studeren, weinig wandelen'),
  light('light', 'Licht actief', 'Veel rechtstaan of wandelen'),
  active('active', 'Actief', 'Lichamelijk werk, veel te voet of met de fiets');

  const DailyActivity(this.wire, this.label, this.description);
  final String wire;
  final String label;
  final String description;

  static DailyActivity? fromWire(String? wire) =>
      values.where((a) => a.wire == wire).firstOrNull;
}

enum NutritionGoal {
  lose('lose', 'Afvallen'),
  keep('keep', 'Op gewicht blijven'),
  gain('gain', 'Aankomen');

  const NutritionGoal(this.wire, this.label);
  final String wire;
  final String label;

  static NutritionGoal? fromWire(String? wire) =>
      values.where((g) => g.wire == wire).firstOrNull;
}

/// What the intake knows. [male] null when you did not say.
class TargetInput {
  const TargetInput({
    required this.weightKg,
    required this.heightCm,
    required this.age,
    required this.male,
    required this.training,
    required this.activity,
    required this.goal,
  });

  final double weightKg;
  final double heightCm;
  final int age;
  final bool? male;
  final TrainingBand training;
  final DailyActivity activity;
  final NutritionGoal goal;
}

/// The worked-out targets, and the steps on the way, for *Zo komen we
/// eraan*.
class TargetResult {
  const TargetResult({
    required this.restingKcal,
    required this.factor,
    required this.maintenanceKcal,
    required this.kcal,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.floored,
    required this.goal,
  });

  /// The goal used: losing becomes keeping when the floor would undo it.
  final NutritionGoal goal;

  /// Mifflin-St Jeor.
  final double restingKcal;
  final double factor;
  final double maintenanceKcal;
  final double kcal;
  final double protein;
  final double carbs;
  final double fat;

  /// Losing would have gone below the floor; the floor is what is used, and
  /// the screen says it is low (DECISIONS 326).
  final bool floored;
}

/// The lowest daily target FitLog will work out: 1500 for a man or when the
/// sex is not given, 1200 for a woman.
const double kMinKcalMale = 1500;
const double kMinKcalFemale = 1200;

/// The factor on your resting energy, from training and the rest of the
/// day - an estimate of FitLog's, after the NIDDK's activity levels: 1.30,
/// 1.45 or 1.60 for the day, plus 0.05, 0.15 or 0.30 for training, within
/// 1.30 to 1.90 (DECISIONS 326).
double activityFactor(TrainingBand training, DailyActivity activity) {
  const base = {
    DailyActivity.sitting: 1.3,
    DailyActivity.light: 1.45,
    DailyActivity.active: 1.6,
  };
  const extra = {
    TrainingBand.low: 0.05,
    TrainingBand.mid: 0.15,
    TrainingBand.high: 0.3,
  };
  return (base[activity]! + extra[training]!).clamp(1.3, 1.9);
}

/// Body mass index.
double bmi(double weightKg, double heightCm) =>
    weightKg / ((heightCm / 100) * (heightCm / 100));

/// Why FitLog works out no target, said to the person; null when it may.
/// The log stays open either way (DECISIONS 326).
String? noTargetReason({
  required double? weightKg,
  required double? heightCm,
  required int? age,
  required bool expecting,
}) {
  if (age == null) return 'Vul je geboortedatum in.';
  if (age < 18) {
    return 'Onder de 18 rekent FitLog geen doel uit: je groeit nog. Praat '
        'erover met een arts of diëtist.';
  }
  if (age > 100) return 'Die leeftijd klopt niet.';
  if (expecting) {
    return 'Zwanger of tijdens borstvoeding rekent FitLog geen doel uit. '
        'Praat erover met je arts, vroedvrouw of diëtist.';
  }
  if (weightKg == null || weightKg < 30 || weightKg > 300) {
    return 'Vul een gewicht tussen 30 en 300 kg in.';
  }
  if (heightCm == null || heightCm < 120 || heightCm > 230) {
    return 'Vul een lengte tussen 120 en 230 cm in.';
  }
  return null;
}

/// Whether losing weight is offered: not with a BMI under 18.5.
bool canAimToLose(double weightKg, double heightCm) =>
    bmi(weightKg, heightCm) >= 18.5;

/// Daily targets from [input], in this order (DECISIONS 326):
///
/// 1. resting energy with Mifflin-St Jeor: 10 × kg + 6.25 × cm − 5 × age,
///    + 5 for a man, − 161 for a woman, − 78 without either;
/// 2. maintenance: times [activityFactor];
/// 3. the goal: losing − 20 %, keeping 0, gaining + 10 %;
/// 4. the floor, when losing; losing that the floor would put at or above
///    maintenance is keeping, at maintenance;
/// 5. rounded to 10 kcal;
/// 6. protein 1.8 g per kg (2.0 while losing) - above a BMI of 30 of the
///    weight at a BMI of 27 - and never above 35 % of the energy;
/// 7. fat 25 % of the energy, at least 0.6 g per kg of that same weight;
/// 8. carbohydrates the rest, at 4 kcal a gram (protein 4, fat 9), never
///    below zero.
TargetResult workOutTargets(TargetInput input) {
  final sex = switch (input.male) {
    true => 5.0,
    false => -161.0,
    null => -78.0,
  };
  final resting =
      10 * input.weightKg + 6.25 * input.heightCm - 5 * input.age + sex;
  final factor = activityFactor(input.training, input.activity);
  final maintenance = resting * factor;
  final floor = input.male == false ? kMinKcalFemale : kMinKcalMale;

  var goal = input.goal;
  // Losing that the floor would undo is not losing.
  if (goal == NutritionGoal.lose && floor >= maintenance) {
    goal = NutritionGoal.keep;
  }
  final aimed = switch (goal) {
    NutritionGoal.lose => maintenance * 0.8,
    NutritionGoal.keep => maintenance,
    NutritionGoal.gain => maintenance * 1.1,
  };
  // The floor holds for losing only: keeping is what you burn, and gaining
  // is more.
  final belowFloor = goal == NutritionGoal.lose && aimed < floor;
  final kcal = ((belowFloor ? floor : aimed) / 10).round() * 10.0;
  // On the floor after rounding is on the floor too.
  final floored = goal == NutritionGoal.lose && kcal <= floor;

  final macros = splitMacros(
    kcal: kcal,
    weightKg: input.weightKg,
    heightCm: input.heightCm,
    losing: goal == NutritionGoal.lose,
  );
  return TargetResult(
    restingKcal: resting,
    factor: factor,
    maintenanceKcal: maintenance,
    kcal: kcal,
    protein: macros.protein,
    carbs: macros.carbs,
    fat: macros.fat,
    floored: floored,
    goal: goal,
  );
}

/// Protein, fat and carbohydrates for [kcal], steps 6-8 of
/// [workOutTargets]: the same split for a target the intake worked out and
/// for one adjusted later (DECISIONS 330). A [protein] given is kept, only
/// lowered to 35 % of the energy.
({double protein, double carbs, double fat}) splitMacros({
  required double kcal,
  required double weightKg,
  required double heightCm,
  required bool losing,
  double? protein,
}) {
  final heightM = heightCm / 100;
  final basis = bmi(weightKg, heightCm) > 30
      ? 27 * heightM * heightM
      : weightKg;
  final perKg = losing ? 2.0 : 1.8;
  final cap = (kcal * 0.35 / 4).floorToDouble();
  final kept = protein != null && protein.isFinite && protein > 0
      ? protein
      : (basis * perKg).floorToDouble();
  final grams = kept < cap ? kept : cap;
  var fat = (kcal * 0.25 / 9).roundToDouble();
  final minFat = (basis * 0.6).ceilToDouble();
  if (fat < minFat) fat = minFat;
  final carbs = ((kcal - grams * 4 - fat * 9) / 4)
      .clamp(0, double.infinity)
      .roundToDouble();
  return (protein: grams, carbs: carbs, fat: fat);
}

/// What a strength workout burns above resting, roughly: (MET − 1) × kg ×
/// hours, with a MET of 5 for lifting with rest between sets (the
/// Compendium's vigorous resistance training is 6; the rests bring it
/// down). Net: the resting part is already in your resting energy.
double workoutKcal({required double weightKg, required Duration duration}) =>
    (5.0 - 1) * weightKg * duration.inSeconds / 3600;

/// What walking [steps] burns above resting: about 0.0005 kcal per step per
/// kg - 0.04 kcal a step at 80 kg.
double stepsKcal({required double weightKg, required int steps}) =>
    0.0005 * weightKg * steps;
