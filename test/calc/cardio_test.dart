import 'package:fitlog/core/calc/cardio.dart';
import 'package:flutter_test/flutter_test.dart';

/// The arithmetic of a session on a machine (DECISIONS 384).
void main() {
  Duration min(num m) => Duration(milliseconds: (m * 60000).round());

  test('de tijd loopt door zonder de pauzes, en staat stil in een pauze', () {
    Duration at(int now, {int? pausedAt, int? endedAt}) => cardioElapsed(
      startedAt: 1000,
      pausedMs: 5000,
      now: now,
      pausedAt: pausedAt,
      endedAt: endedAt,
    );
    expect(at(61000), const Duration(seconds: 55));
    expect(at(99000, pausedAt: 61000), const Duration(seconds: 55));
    expect(at(99000, endedAt: 31000), const Duration(seconds: 25));
    // A clock that was set back is no time below nothing.
    expect(at(0), Duration.zero);
  });

  group('een verandering', () {
    test('vlak na de vorige neemt haar plaats in', () {
      var c = withCardioChange(const [], Duration.zero, 9);
      for (var i = 1; i <= 10; i++) {
        c = withCardioChange(
          c,
          min(5) + Duration(milliseconds: 300 * i),
          9 + i / 10,
        );
      }
      expect(c, [
        const CardioChange(Duration.zero, 9),
        CardioChange(min(5) + const Duration(milliseconds: 300), 10),
      ]);
    });

    test('naar wat er al stond is er geen', () {
      final c = [const CardioChange(Duration.zero, 9)];
      expect(withCardioChange(c, min(2), 9), c);
      // Up and at once down again: nothing happened.
      final up = withCardioChange(c, min(2), 10);
      expect(withCardioChange(up, min(2) + const Duration(seconds: 2), 9), c);
    });
  });

  test('het gemiddelde telt hoe lang een stand aanstond', () {
    final c = [const CardioChange(Duration.zero, 10), CardioChange(min(30), 4)];
    expect(cardioAverage(c, min(40)), closeTo(8.5, 1e-9));
    expect(cardioDistance(c, min(40)), closeTo(5 + 4 / 6, 1e-9));
    expect(cardioAverage(const [], min(40)), isNull);
    expect(cardioDistance(const [], min(40)), isNull);
    // Just begun: what stands there.
    expect(cardioAverage(c.take(1).toList(), Duration.zero), 10);
  });

  test('terugkijken leest de stand van dat moment', () {
    final c = [const CardioChange(Duration.zero, 1), CardioChange(min(8), 3)];
    expect(cardioAt(c, min(7.9)), 1);
    expect(cardioAt(c, min(8)), 3);
    expect(cardioAt(c, min(50)), 3);
    expect(cardioAt(const [], min(1)), isNull);
  });

  test('de knoppen gaan per tiende, en nooit onder nul', () {
    var v = 9.5;
    for (var i = 0; i < 7; i++) {
      v = cardioStepped(v, CardioRole.speed, 1);
    }
    expect(v, 10.2);
    expect(cardioStepped(0.5, CardioRole.incline, -1), 0);
    expect(cardioStepped(0, CardioRole.incline, -1), 0);
    expect(cardioStepped(4, null, 1), 5);
  });

  test('hoe lang een afstand nog duurt', () {
    expect(cardioTimeFor(5, 10), min(30));
    expect(cardioTimeFor(5, 0), isNull);
    expect(cardioTimeFor(5, null), isNull);
  });

  test('een record verslaat iets: een eerste keer niet', () {
    CardioTotals t(num m, double? km) => (time: min(m), km: km, kcal: null);
    expect(cardioRecords(t(30, 5), const []), isEmpty);
    expect(cardioRecords(t(32, 5.2), [t(30, 4.8), t(20, 4)]), {
      CardioRecord.distance: 4.8,
      CardioRecord.time: 1800.0,
    });
    expect(cardioRecords(t(20, 4.8), [t(30, 4.8)]), isEmpty);
    // A distance never written down before is a first time.
    expect(cardioRecords(t(20, 4), [t(30, null)]), isEmpty);
  });
}
