import 'package:fitlog/core/calc/units.dart';
import 'package:fitlog/core/formatting/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('weight conversion', () {
    test('kg to lb uses the documented factor', () {
      expect(kgToLb(100), closeTo(220.462, 0.001));
      expect(kgToLb(0), 0);
    });

    test('lb to kg is the inverse', () {
      expect(lbToKg(kgToLb(87.5)), closeTo(87.5, 0.0001));
    });

    test('display rounding', () {
      expect(displayKg(100.134), 100.13);
      expect(displayKg(100.0001), 100.0);
      expect(displayLb(100), closeTo(220.5, 0.001));
    });
  });

  test('a weight that no plates make shows as it was typed', () {
    const formatters = Formatters();
    for (final typed in [10.3, 4.55, 11.35, 82.3, 10.25]) {
      final kg = formatters.fromDisplayWeight(typed);
      expect(formatters.toDisplayWeight(kg), closeTo(typed, 1e-9));
      final pulley = formatters.onPulley(2);
      final pulled = pulley.fromDisplayWeight(typed);
      expect(pulley.toDisplayWeight(pulled), closeTo(typed, 1e-9));
    }
    expect(formatters.weight(10.3), '10,3 kg');
    expect(formatters.setSummary(weightKg: 10.3, reps: 8), '10,3 kg × 8');
  });

  test('a weight that was worked out stays on a quarter of a kilo', () {
    expect(const Formatters().workedOut(118.333), '118,25 kg');
  });

  group('roundToStep', () {
    test('rounds to the nearest multiple', () {
      expect(roundToStep(2.4, 0.5), 2.5);
      expect(roundToStep(2.2, 0.5), 2.0);
      expect(roundToStep(101.3, 2.5), 102.5);
    });

    test('a non-positive step leaves the value alone', () {
      expect(roundToStep(2.4, 0), 2.4);
      expect(roundToStep(2.4, -1), 2.4);
    });
  });

  group('length and distance', () {
    test('cm and inch round trip', () {
      expect(cmToInch(2.54), closeTo(1, 0.0001));
      expect(inchToCm(cmToInch(180)), closeTo(180, 0.0001));
    });

    test('metres convert to km and miles', () {
      expect(metersToKm(5000), 5);
      expect(metersToMiles(1609.344), closeTo(1, 0.0001));
      expect(kmToMeters(5), 5000);
      expect(milesToMeters(1), closeTo(1609.344, 0.0001));
    });
  });
}
