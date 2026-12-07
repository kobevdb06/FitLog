import 'package:fitlog/core/calc/adaptive_energy.dart';
import 'package:fitlog/core/calc/nutrition_targets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Keys for [n] days ending 21 December 2026.
List<int> _keys(int n) => [
  for (var i = n - 1; i >= 0; i--)
    () {
      final d = DateTime.utc(2026, 12, 21).subtract(Duration(days: i));
      return d.year * 10000 + d.month * 100 + d.day;
    }(),
];

AdaptInput _input({
  double kcal = 2840,
  int days = 21,
  double kgPerWeek = 0.3,
  int weighEvery = 3,
  double current = 2600,
  NutritionGoal goal = NutritionGoal.keep,
  double weightKg = 80,
  double heightCm = 180,
  bool? male = true,
}) {
  final keys = _keys(days);
  return AdaptInput(
    days: [for (final k in keys) (day: k, kcal: kcal)],
    weighings: [
      for (var i = 0; i < keys.length; i += weighEvery)
        (day: keys[i], kg: 80 + kgPerWeek / 7 * i),
    ],
    currentKcal: current,
    goal: goal,
    weightKg: weightKg,
    heightCm: heightCm,
    male: male,
  );
}

void main() {
  group('isoWeekKey', () {
    test('uses the ISO week-year', () {
      expect(isoWeekKey(DateTime(2025, 12, 29)), 202601);
      expect(isoWeekKey(DateTime(2027, 1, 1)), 202653);
      expect(isoWeekKey(DateTime(2026, 12, 7)), 202650);
    });
  });

  group('weightSlope', () {
    test('finds kg per day', () {
      final slope = weightSlope([
        (day: 20261201, kg: 80),
        (day: 20261208, kg: 80.7),
        (day: 20261215, kg: 81.4),
      ]);
      expect(slope, closeTo(0.1, 1e-9));
    });

    test('is null on one day', () {
      expect(weightSlope([(day: 20261201, kg: 80)]), isNull);
    });
  });

  group('proposeAdjustment', () {
    test('gaining on 2840 kcal: burn about 2510, capped at +200', () {
      final p = proposeAdjustment(_input(current: 2200))!;
      expect(p.days, 21);
      expect(p.averageKcal, 2840);
      expect(p.kgPerWeek, closeTo(0.3, 1e-9));
      expect(p.useKcal, closeTo(2510, 1));
      expect(p.kcal, 2400);
      expect(p.protein, greaterThan(0));
    });

    test('nothing when less than 100 kcal from the target', () {
      expect(proposeAdjustment(_input(current: 2550)), isNull);
    });

    test('nothing with fewer than 14 days that count', () {
      expect(proposeAdjustment(_input(days: 13, current: 2200)), isNull);
    });

    test('a day under half the target does not count', () {
      final input = _input(current: 2200);
      final few = AdaptInput(
        days: [
          for (final d in input.days.take(10)) d,
          for (final d in input.days.skip(10)) (day: d.day, kcal: 500.0),
        ],
        weighings: input.weighings,
        currentKcal: 2200,
        goal: NutritionGoal.keep,
        weightKg: 80,
        heightCm: 180,
        male: true,
      );
      expect(proposeAdjustment(few), isNull);
    });

    test('nothing when the weighings span less than 14 days', () {
      final input = _input(current: 2200);
      final close = AdaptInput(
        days: input.days,
        weighings: [
          (day: 20261210, kg: 80),
          (day: 20261215, kg: 80.2),
          (day: 20261220, kg: 80.3),
        ],
        currentKcal: 2200,
        goal: NutritionGoal.keep,
        weightKg: 80,
        heightCm: 180,
        male: true,
      );
      expect(proposeAdjustment(close), isNull);
    });

    test('nothing when the weight moves more than 1 kg a week', () {
      expect(proposeAdjustment(_input(kgPerWeek: 1.5, current: 2200)), isNull);
    });

    test('losing takes 20 % off what you burn, within 200', () {
      final p = proposeAdjustment(
        _input(
          kgPerWeek: 0,
          kcal: 2500,
          current: 2200,
          goal: NutritionGoal.lose,
        ),
      )!;
      // 2500 × 0.8 = 2000, 200 under 2200.
      expect(p.kcal, 2000);
      expect(p.floored, isFalse);
    });

    test('losing stops at the floor and says so', () {
      final p = proposeAdjustment(
        _input(
          kgPerWeek: 0,
          kcal: 1700,
          current: 1700,
          goal: NutritionGoal.lose,
        ),
      )!;
      expect(p.kcal, kMinKcalMale);
      expect(p.floored, isTrue);
    });

    test('losing under a BMI of 18.5 is keeping', () {
      final p = proposeAdjustment(
        _input(
          kgPerWeek: 0,
          kcal: 2500,
          current: 2300,
          goal: NutritionGoal.lose,
          weightKg: 55,
          heightCm: 180,
        ),
      )!;
      expect(p.kcal, 2500);
    });

    test('no safe value within the step: nothing', () {
      // A man at 1200 by hand, losing: the step reaches 1400, the floor is
      // 1500.
      expect(
        proposeAdjustment(
          _input(
            kgPerWeek: 0,
            kcal: 1900,
            current: 1200,
            goal: NutritionGoal.lose,
          ),
        ),
        isNull,
      );
    });

    test('losing never above what you burn', () {
      // Burn 1600, losing: 1500 wanted; from 2000 the step stops at 1800.
      expect(
        proposeAdjustment(
          _input(
            kgPerWeek: 0,
            kcal: 1600,
            current: 2000,
            goal: NutritionGoal.lose,
          ),
        ),
        isNull,
      );
    });

    test('rounding never takes it past the step', () {
      final p = proposeAdjustment(
        _input(kgPerWeek: 0, kcal: 2600, current: 2005),
      )!;
      expect(p.kcal, 2200);
      expect(p.kcal - 2005, lessThanOrEqualTo(200));
    });

    test('falling back to keeping only when the step reaches it', () {
      // Losing undone by the floor (burn 1450 < 1500) is keeping at 1450;
      // from 2000 the step stops at 1800, above the burn: nothing.
      expect(
        proposeAdjustment(
          _input(
            kgPerWeek: 0,
            kcal: 1450,
            current: 2000,
            goal: NutritionGoal.lose,
          ),
        ),
        isNull,
      );
    });

    test('the protein target is kept, only lowered to 35 %', () {
      final input = _input(kgPerWeek: 0, kcal: 2500, current: 2200);
      AdaptInput withProtein(double protein) => AdaptInput(
        days: input.days,
        weighings: input.weighings,
        currentKcal: 2200,
        currentProtein: protein,
        goal: NutritionGoal.keep,
        weightKg: 80,
        heightCm: 180,
        male: true,
      );
      expect(proposeAdjustment(withProtein(100))!.protein, 100);
      // 2400 × 0.35 / 4 = 210.
      expect(proposeAdjustment(withProtein(260))!.protein, 210);
    });

    test('protein stays at or under 35 % of the energy', () {
      final p = proposeAdjustment(_input(current: 2200))!;
      expect(p.protein * 4, lessThanOrEqualTo(p.kcal * 0.35));
    });
  });

  group('trainingShift', () {
    double shift({
      int extra = 200,
      int t = 3,
      bool today = true,
      double kcal = 2500,
      double carbs = 300,
    }) => trainingShift(
      extra: extra,
      trainingDays: t,
      trainingToday: today,
      targetKcal: kcal,
      targetCarbs: carbs,
      floor: kMinKcalMale,
    );

    test('adds on a training day', () => expect(shift(), 200));

    test('takes off so the week stays the same', () {
      // 200 × 3 / 4 = 150.
      expect(shift(today: false), -150);
      expect(shift(t: 4, today: false), -270);
    });

    test('nothing without training or rest days, or when off', () {
      expect(shift(t: 0, today: false), 0);
      expect(shift(t: 7), 0);
      expect(shift(extra: 0), 0);
    });

    test('nothing when a rest day would go under the floor', () {
      expect(shift(kcal: 1600, today: false), 0);
      expect(shift(kcal: 1600), 0);
    });

    test('nothing when a rest day would run out of carbohydrates', () {
      expect(shift(carbs: 30, today: false), 0);
    });
  });
}
