/// What you eat, counted: an entry from a food and an amount, a day's
/// totals, and the average over the days you logged (DECISIONS 320, 321).
///
/// Pure Dart, and in core rather than in the nutrition feature, so the
/// coach, the morning report, the week review and Start can count with it
/// without importing that feature.
library;

import 'schedule.dart';

/// A meal of the day. Stored by its English [wire] name.
enum Meal {
  breakfast('breakfast', 'Ontbijt'),
  lunch('lunch', 'Middag'),
  dinner('dinner', 'Avond'),
  snack('snack', 'Tussendoor');

  const Meal(this.wire, this.label);

  final String wire;
  final String label;

  static Meal fromWire(String wire) =>
      values.firstWhere((m) => m.wire == wire, orElse: () => Meal.snack);

  /// The meal an entry made at [now] most likely belongs to.
  static Meal at(DateTime now) => switch (now.hour) {
    >= 4 && < 11 => Meal.breakfast,
    >= 11 && < 15 => Meal.lunch,
    >= 17 && < 22 => Meal.dinner,
    _ => Meal.snack,
  };
}

/// Where a food comes from.
abstract final class FoodSource {
  static const own = 'own';
  static const openFoodFacts = 'off';
  static const base = 'base';
}

/// How an entry was made.
abstract final class EntrySource {
  static const food = 'food';
  static const quick = 'quick';
  static const photo = 'photo';
  static const coach = 'coach';
  static const meal = 'meal';
}

/// The training day [at] belongs to, as `yyyymmdd`: a snack at one in the
/// night counts for the day before, as a set does.
int nutritionDay(DateTime at) {
  final day = trainingDay(at);
  return day.year * 10000 + day.month * 100 + day.day;
}

/// Energy and the three macros. A macro that is null is not known - not
/// the same as none, so it is never counted as 0.
class Macros {
  const Macros({required this.kcal, this.protein, this.carbs, this.fat});

  static const zero = Macros(kcal: 0, protein: 0, carbs: 0, fat: 0);

  final double kcal;
  final double? protein;
  final double? carbs;
  final double? fat;

  /// These values per 100 g, for [grams].
  Macros forGrams(double grams) {
    final f = grams / 100;
    return Macros(
      kcal: kcal * f,
      protein: protein == null ? null : protein! * f,
      carbs: carbs == null ? null : carbs! * f,
      fat: fat == null ? null : fat! * f,
    );
  }

  /// These values scaled from [from] grams to [to] grams, as when you
  /// change the amount of a photo estimate.
  Macros rescaled({required double from, required double to}) => from <= 0
      ? this
      : Macros(
          kcal: kcal * to / from,
          protein: protein == null ? null : protein! * to / from,
          carbs: carbs == null ? null : carbs! * to / from,
          fat: fat == null ? null : fat! * to / from,
        );

  @override
  bool operator ==(Object other) =>
      other is Macros &&
      other.kcal == kcal &&
      other.protein == protein &&
      other.carbs == carbs &&
      other.fat == fat;

  @override
  int get hashCode => Object.hash(kcal, protein, carbs, fat);

  @override
  String toString() => 'Macros($kcal kcal, $protein P, $carbs C, $fat F)';
}

/// One summed macro: what is known, and how many entries did not say.
class MacroSum {
  const MacroSum(this.known, this.missing);

  final double known;

  /// Entries without this value. Above 0, [known] is a lower bound.
  final int missing;

  bool get complete => missing == 0;
}

/// What a set of entries adds up to.
class NutritionTotals {
  const NutritionTotals({
    required this.kcal,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.entries,
  });

  static const empty = NutritionTotals(
    kcal: 0,
    protein: MacroSum(0, 0),
    carbs: MacroSum(0, 0),
    fat: MacroSum(0, 0),
    entries: 0,
  );

  final double kcal;
  final MacroSum protein;
  final MacroSum carbs;
  final MacroSum fat;
  final int entries;

  static NutritionTotals of(Iterable<Macros> entries) {
    var kcal = 0.0;
    var count = 0;
    final known = [0.0, 0.0, 0.0];
    final missing = [0, 0, 0];
    for (final e in entries) {
      count++;
      kcal += e.kcal;
      for (final (i, v) in [e.protein, e.carbs, e.fat].indexed) {
        if (v == null) {
          missing[i]++;
        } else {
          known[i] += v;
        }
      }
    }
    return NutritionTotals(
      kcal: kcal,
      protein: MacroSum(known[0], missing[0]),
      carbs: MacroSum(known[1], missing[1]),
      fat: MacroSum(known[2], missing[2]),
      entries: count,
    );
  }
}

/// The average per day over the days that have an entry, with how many
/// days that is: "over 5 of the 7 days" (DECISIONS 321).
class DailyAverage {
  const DailyAverage({
    required this.days,
    required this.kcal,
    required this.protein,
    required this.carbs,
    required this.fat,
  });

  /// Days with at least one entry; the divisor.
  final int days;
  final double kcal;
  final MacroSum protein;
  final MacroSum carbs;
  final MacroSum fat;

  /// Null when no day has an entry.
  static DailyAverage? of(Map<int, NutritionTotals> byDay) {
    final logged = [
      for (final t in byDay.values)
        if (t.entries > 0) t,
    ];
    if (logged.isEmpty) return null;
    final n = logged.length;
    MacroSum avg(MacroSum Function(NutritionTotals) pick) => MacroSum(
      logged.fold(0.0, (sum, t) => sum + pick(t).known) / n,
      logged.fold(0, (sum, t) => sum + pick(t).missing),
    );
    return DailyAverage(
      days: n,
      kcal: logged.fold(0.0, (sum, t) => sum + t.kcal) / n,
      protein: avg((t) => t.protein),
      carbs: avg((t) => t.carbs),
      fat: avg((t) => t.fat),
    );
  }
}

/// Whether [value] can be stored as an amount, energy or macro: a real
/// number, not below zero.
bool isNutritionValue(double? value) =>
    value != null && value.isFinite && value >= 0;

/// Kilojoules to kilocalories.
double kjToKcal(double kj) => kj / 4.184;

/// A scanned or typed barcode as the one key FitLog stores: EAN-13 or
/// EAN-8, digits only, leading zeros kept. UPC-A becomes EAN-13 with a
/// leading zero and UPC-E is expanded first, so one product has one key.
/// Null for anything whose check digit is wrong, or that is no product code.
///
/// Eight digits are EAN-8 unless the scanner said UPC-E ([upcE]): both
/// have eight digits and the check digit cannot tell them apart.
String? normalizeBarcode(String raw, {bool upcE = false}) {
  final code = raw.trim();
  if (!RegExp(r'^\d+$').hasMatch(code)) return null;
  final full = switch (code.length) {
    8 when upcE => _upcEToUpcA(code),
    8 => code,
    12 => code,
    13 => code,
    _ => null,
  };
  if (full == null) return null;
  final ean = full.length == 12 ? '0$full' : full;
  return _checks(ean) ? ean : null;
}

/// The GS1 check digit: the last digit makes the weighted sum a multiple
/// of ten, the weights 3 and 1 alternating from the right.
bool _checks(String code) {
  var sum = 0;
  for (var i = 0; i < code.length - 1; i++) {
    final digit = code.codeUnitAt(code.length - 2 - i) - 48;
    sum += digit * (i.isEven ? 3 : 1);
  }
  return (10 - sum % 10) % 10 == code.codeUnitAt(code.length - 1) - 48;
}

/// UPC-E (number system 0 or 1, six digits, check digit) to UPC-A.
String? _upcEToUpcA(String upcE) {
  final system = upcE[0];
  if (system != '0' && system != '1') return null;
  final d = upcE.substring(1, 7);
  final check = upcE[7];
  final body = switch (d[5]) {
    '0' || '1' || '2' => '${d[0]}${d[1]}${d[5]}0000${d[2]}${d[3]}${d[4]}',
    '3' => '${d[0]}${d[1]}${d[2]}00000${d[3]}${d[4]}',
    '4' => '${d[0]}${d[1]}${d[2]}${d[3]}00000${d[4]}',
    _ => '${d[0]}${d[1]}${d[2]}${d[3]}${d[4]}0000${d[5]}',
  };
  return '$system$body$check';
}
