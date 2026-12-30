/// How the numbers of what you eat are written: whole kcal, grams to one
/// decimal below ten, and a lower bound with ≥ when a value is missing
/// (DECISIONS 321).
library;

import 'package:intl/intl.dart';

import '../../../core/calc/nutrition.dart';
import '../../../core/db/database.dart';

final NumberFormat _whole = NumberFormat('#,##0', 'nl');
final NumberFormat _one = NumberFormat('#,##0.#', 'nl');

/// "1.640".
String kcalNumber(double kcal) =>
    kcal.isFinite ? _whole.format(kcal.round()) : '?';

/// "1.640 kcal".
String kcalLabel(double kcal) => '${kcalNumber(kcal)} kcal';

/// "84" or "2,5": a decimal only where it says something.
String gramsNumber(double grams) => !grams.isFinite
    ? '?'
    : grams < 10
    ? _one.format(grams)
    : _whole.format(grams.round());

/// "84 g", or "≥ 84 g" when entries did not say.
String macroLabel(MacroSum sum) => sum.complete
    ? '${gramsNumber(sum.known)} g'
    // A lower bound, rounded down so it stays one.
    : '≥ ${gramsNumber(sum.known.floorToDouble())} g';

/// One value of a single entry: "12 g", or "?" when it is not known.
String entryMacro(double? grams) =>
    grams == null ? '?' : '${gramsNumber(grams)} g';

/// The amount and energy of an entry: "250 g, 150 kcal".
String entryLine(FoodEntryRow entry) => [
  if (entry.grams case final grams?) '${gramsNumber(grams)} g',
  kcalLabel(entry.kcal),
].join(', ');

/// A food's values per 100 g: "60 kcal, 10 g eiwit per 100 g", and where
/// it came from when that was Open Food Facts (its licence asks for it).
String foodLine(FoodRow food) => [
  if (food.source == FoodSource.openFoodFacts) 'Open Food Facts',
  if (food.brand case final brand? when brand.isNotEmpty) brand,
  '${kcalLabel(food.kcal100g)}'
      '${food.protein100g == null ? '' : ', ${gramsNumber(food.protein100g!)} g eiwit'}'
      ' per 100 g',
].join(', ');

/// Reads "2,5" and "2.5" alike; null for anything that is not a number of
/// zero or more. With [above0], zero is not one either.
double? parseNutritionNumber(String text, {bool above0 = false}) {
  final value = double.tryParse(text.trim().replaceAll(',', '.'));
  if (!isNutritionValue(value)) return null;
  if (above0 && value! <= 0) return null;
  return value;
}

/// A number for a text field: "2,5", "100", and nothing for null.
String fieldNumber(double? value) {
  if (value == null) return '';
  if (value == value.roundToDouble()) return value.round().toString();
  return value
      .toStringAsFixed(1)
      .replaceFirst(RegExp(r'\.0$'), '')
      .replaceAll('.', ',');
}

/// "Woensdag 23 december".
String fullDay(int day) => toBeginningOfSentenceCase(
  DateFormat(
    'EEEE d MMMM',
    'nl',
  ).format(DateTime(day ~/ 10000, day ~/ 100 % 100, day % 100)),
);

/// "Vandaag", "Gisteren", "Morgen", or "za 5 dec".
String dayTitle(int day, int today) {
  // In UTC: a day with the clock change is 23 or 25 hours long locally.
  DateTime of(int key) =>
      DateTime.utc(key ~/ 10000, key ~/ 100 % 100, key % 100);
  final diff = of(day).difference(of(today)).inDays;
  return switch (diff) {
    0 => 'Vandaag',
    -1 => 'Gisteren',
    1 => 'Morgen',
    _ => DateFormat(
      'EEE d MMM',
      'nl',
    ).format(DateTime(day ~/ 10000, day ~/ 100 % 100, day % 100)),
  };
}

/// The day [count] days after [day], both `yyyymmdd`.
int shiftDay(int day, int count) {
  final d = DateTime(day ~/ 10000, day ~/ 100 % 100, day % 100 + count);
  return d.year * 10000 + d.month * 100 + d.day;
}
