import 'package:fitlog/core/calc/nutrition.dart';
import 'package:flutter_test/flutter_test.dart';

/// Counting what you eat: entries, totals with values that are not known,
/// the average over logged days, and barcodes (DECISIONS 320, 321).
void main() {
  group('an entry', () {
    test('is its food per 100 g, for the grams eaten', () {
      const kwark = Macros(kcal: 60, protein: 10, carbs: 4, fat: 0.2);
      final eaten = kwark.forGrams(250);
      expect(eaten.kcal, 150);
      expect(eaten.protein, 25);
      expect(eaten.carbs, 10);
      expect(eaten.fat, closeTo(0.5, 1e-9));
    });

    test('keeps a macro it does not know unknown, not 0', () {
      const half = Macros(kcal: 200, protein: 8);
      final eaten = half.forGrams(50);
      expect(eaten.kcal, 100);
      expect(eaten.protein, 4);
      expect(eaten.carbs, isNull);
      expect(eaten.fat, isNull);
    });

    test('follows another amount in proportion, as on a photo estimate', () {
      const plate = Macros(kcal: 250, protein: 20, carbs: 12, fat: 14);
      final more = plate.rescaled(from: 180, to: 270);
      expect(more.kcal, 375);
      expect(more.protein, 30);
      expect(more.carbs, 18);
      expect(more.fat, 21);
      expect(
        plate.rescaled(from: 0, to: 100),
        plate,
        reason: 'nothing to scale from',
      );
    });
  });

  group('a day', () {
    test('adds up, and says how many entries did not know a macro', () {
      final day = NutritionTotals.of(const [
        Macros(kcal: 300, protein: 30, carbs: 20, fat: 10),
        Macros(kcal: 500),
        Macros(kcal: 200, protein: 54, carbs: 0, fat: 2),
      ]);
      expect(day.kcal, 1000);
      expect(day.entries, 3);
      expect(day.protein.known, 84);
      expect(day.protein.missing, 1);
      expect(day.protein.complete, isFalse, reason: 'so it shows as ≥ 84 g');
      expect(day.carbs.known, 20);
      expect(day.fat.known, 12);
    });

    test('with nothing logged is nothing, complete', () {
      final day = NutritionTotals.of(const []);
      expect(day.kcal, 0);
      expect(day.entries, 0);
      expect(day.protein.complete, isTrue);
    });

    test('turns at four in the morning, as a training day does', () {
      expect(nutritionDay(DateTime(2026, 12, 5, 1, 0)), 20261204);
      expect(nutritionDay(DateTime(2026, 12, 5, 4, 0)), 20261205);
      expect(nutritionDay(DateTime(2026, 12, 31, 23, 59)), 20261231);
      expect(nutritionDay(DateTime(2027, 1, 1, 2, 0)), 20261231);
    });

    test('suggests the meal by the hour', () {
      expect(Meal.at(DateTime(2026, 12, 5, 7)), Meal.breakfast);
      expect(Meal.at(DateTime(2026, 12, 5, 12)), Meal.lunch);
      expect(Meal.at(DateTime(2026, 12, 5, 16)), Meal.snack);
      expect(Meal.at(DateTime(2026, 12, 5, 19)), Meal.dinner);
      expect(Meal.at(DateTime(2026, 12, 5, 1)), Meal.snack);
      expect(Meal.fromWire('lunch'), Meal.lunch);
      expect(Meal.fromWire('brunch'), Meal.snack, reason: 'unknown wire');
    });
  });

  group('the average of a week', () {
    test('is over the days you logged, and says how many', () {
      final week = DailyAverage.of({
        20261130: NutritionTotals.of(const [
          Macros(kcal: 2000, protein: 120, carbs: 200, fat: 60),
        ]),
        20261201: NutritionTotals.empty,
        20261202: NutritionTotals.of(const [
          Macros(kcal: 2500, protein: 150, carbs: 250, fat: 80),
        ]),
      })!;
      expect(week.days, 2);
      expect(week.kcal, 2250);
      expect(week.protein.known, 135);
      expect(week.protein.complete, isTrue);
    });

    test('stays a lower bound when a day missed a macro', () {
      final week = DailyAverage.of({
        20261130: NutritionTotals.of(const [Macros(kcal: 800)]),
        20261201: NutritionTotals.of(const [Macros(kcal: 1200, protein: 90)]),
      })!;
      expect(week.protein.known, 45);
      expect(week.protein.missing, 1);
      expect(week.protein.complete, isFalse);
    });

    test('is nothing without a logged day', () {
      expect(DailyAverage.of(const {}), isNull);
      expect(DailyAverage.of({20261130: NutritionTotals.empty}), isNull);
    });
  });

  test('a value is a real number, not below zero', () {
    expect(isNutritionValue(0), isTrue);
    expect(isNutritionValue(12.5), isTrue);
    expect(isNutritionValue(null), isFalse);
    expect(isNutritionValue(-1), isFalse);
    expect(isNutritionValue(double.nan), isFalse);
    expect(isNutritionValue(double.infinity), isFalse);
    expect(kjToKcal(418.4), closeTo(100, 1e-9));
  });

  group('a barcode', () {
    test('EAN-13 and EAN-8 stay as they are', () {
      expect(normalizeBarcode('5449000000996'), '5449000000996');
      expect(normalizeBarcode(' 5410041001204 '), '5410041001204');
      expect(normalizeBarcode('96385074'), '96385074');
    });

    test('UPC-A becomes EAN-13 with its leading zero, so one product has '
        'one key', () {
      expect(normalizeBarcode('036000291452'), '0036000291452');
      expect(normalizeBarcode('0036000291452'), '0036000291452');
    });

    test('UPC-E is expanded, when the scanner says it is one', () {
      expect(normalizeBarcode('04252614', upcE: true), '0042100005264');
    });

    test('with a wrong check digit, or no product code, is nothing', () {
      expect(normalizeBarcode('5449000000997'), isNull);
      expect(normalizeBarcode('96385075'), isNull);
      expect(normalizeBarcode('12345'), isNull);
      expect(normalizeBarcode('544900000099A'), isNull);
      expect(normalizeBarcode(''), isNull);
    });
  });
}
