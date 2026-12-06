import 'package:fitlog/core/calc/nutrition_targets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Daily targets from the intake, and what training burns (DECISIONS 326).
void main() {
  const man = TargetInput(
    weightKg: 80,
    heightCm: 180,
    age: 30,
    male: true,
    training: TrainingBand.mid,
    activity: DailyActivity.sitting,
    goal: NutritionGoal.keep,
  );

  test('Mifflin-St Jeor, times the activity, rounded', () {
    final r = workOutTargets(man);
    // 800 + 1125 - 150 + 5
    expect(r.restingKcal, 1780);
    expect(r.factor, closeTo(1.45, 1e-9));
    expect(r.maintenanceKcal, closeTo(2581, 1));
    expect(r.kcal, 2580);
    expect(r.protein, 144, reason: '1.8 g per kg');
    expect(r.fat, 72, reason: '25 % of 2580 kcal, / 9');
    // (2580 - 144*4 - 72*9) / 4
    expect(r.carbs, 339);
    expect(r.floored, isFalse);
  });

  test('losing takes a fifth off and asks more protein; gaining adds a '
      'tenth', () {
    final lose = workOutTargets(
      const TargetInput(
        weightKg: 80,
        heightCm: 180,
        age: 30,
        male: true,
        training: TrainingBand.mid,
        activity: DailyActivity.sitting,
        goal: NutritionGoal.lose,
      ),
    );
    expect(lose.kcal, 2060);
    expect(lose.protein, 160);
    final gain = workOutTargets(
      const TargetInput(
        weightKg: 80,
        heightCm: 180,
        age: 30,
        male: true,
        training: TrainingBand.mid,
        activity: DailyActivity.sitting,
        goal: NutritionGoal.gain,
      ),
    );
    expect(gain.kcal, 2840);
  });

  test('never below the floor', () {
    final small = workOutTargets(
      const TargetInput(
        weightKg: 45,
        heightCm: 150,
        age: 60,
        male: false,
        training: TrainingBand.low,
        activity: DailyActivity.sitting,
        goal: NutritionGoal.lose,
      ),
    );
    expect(small.kcal, kMinKcalFemale);
    expect(small.floored, isTrue);
    expect(small.carbs, greaterThanOrEqualTo(0));
  });

  test('losing that the floor would undo is keeping', () {
    final r = workOutTargets(
      const TargetInput(
        weightKg: 40,
        heightCm: 150,
        age: 80,
        male: false,
        training: TrainingBand.low,
        activity: DailyActivity.sitting,
        goal: NutritionGoal.lose,
      ),
    );
    expect(r.goal, NutritionGoal.keep);
    expect(r.floored, isFalse, reason: 'the floor is for losing only');
    // (400 + 937.5 - 400 - 161) × 1.35
    expect(r.kcal, closeTo(1050, 10));
  });

  test('protein of a heavier body goes by the weight at a BMI of 27, and '
      'never above 35 % of the energy', () {
    final heavy = workOutTargets(
      const TargetInput(
        weightKg: 100,
        heightCm: 160,
        age: 60,
        male: false,
        training: TrainingBand.low,
        activity: DailyActivity.sitting,
        goal: NutritionGoal.lose,
      ),
    );
    expect(heavy.kcal, closeTo(1660, 10));
    expect(heavy.protein, closeTo(138, 1), reason: '27 × 1.6² × 2.0');
    final capped = workOutTargets(
      const TargetInput(
        weightKg: 55,
        heightCm: 150,
        age: 60,
        male: false,
        training: TrainingBand.low,
        activity: DailyActivity.sitting,
        goal: NutritionGoal.lose,
      ),
    );
    expect(capped.kcal, kMinKcalFemale);
    expect(capped.floored, isTrue);
    expect(capped.protein, 105, reason: '35 % of 1200 kcal / 4, not 110');
    expect(capped.protein * 4 / capped.kcal, lessThanOrEqualTo(0.35));
    expect(capped.carbs, greaterThan(0));
  });

  test('says why there is no target', () {
    String? why({
      double? kg = 70,
      double? cm = 175,
      int? age = 30,
      bool expecting = false,
    }) => noTargetReason(
      weightKg: kg,
      heightCm: cm,
      age: age,
      expecting: expecting,
    );
    expect(why(), isNull);
    expect(why(age: 16), contains('Onder de 18'));
    expect(why(expecting: true), contains('borstvoeding'));
    expect(why(kg: 20), contains('gewicht'));
    expect(why(cm: 300), contains('lengte'));
    expect(why(age: null), contains('geboortedatum'));
    expect(canAimToLose(45, 160), isFalse, reason: 'BMI 17.6');
    expect(canAimToLose(60, 160), isTrue);
  });

  test('on the floor after rounding is on the floor', () {
    final r = workOutTargets(
      const TargetInput(
        weightKg: 53.5,
        heightCm: 150,
        age: 40,
        male: false,
        training: TrainingBand.low,
        activity: DailyActivity.sitting,
        goal: NutritionGoal.lose,
      ),
    );
    expect(r.kcal, 1200);
    expect(r.floored, isTrue);
  });

  test('without a sex, halfway between, with the higher floor', () {
    final none = workOutTargets(
      const TargetInput(
        weightKg: 70,
        heightCm: 170,
        age: 40,
        male: null,
        training: TrainingBand.low,
        activity: DailyActivity.light,
        goal: NutritionGoal.keep,
      ),
    );
    expect(none.restingKcal, 700 + 1062.5 - 200 - 78);
  });

  test('the factor stays between 1.3 and 1.9', () {
    expect(activityFactor(TrainingBand.low, DailyActivity.sitting), 1.35);
    expect(activityFactor(TrainingBand.high, DailyActivity.active), 1.9);
  });

  test('a band from an average of workouts per week', () {
    expect(TrainingBand.of(0), TrainingBand.low);
    expect(TrainingBand.of(2.9), TrainingBand.low);
    expect(TrainingBand.of(3), TrainingBand.mid);
    expect(TrainingBand.of(4.75), TrainingBand.mid);
    expect(TrainingBand.of(5), TrainingBand.high);
  });

  test('what training and steps burn, roughly', () {
    expect(
      workoutKcal(weightKg: 80, duration: const Duration(minutes: 60)),
      320,
      reason: 'net of resting: (5 - 1) MET',
    );
    expect(stepsKcal(weightKg: 80, steps: 10000), 400);
  });
}
