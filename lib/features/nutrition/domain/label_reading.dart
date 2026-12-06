/// The nutrition table of a package, as Gemini reads it from a photo, read
/// strictly: per 100 g, only values a label can hold, and nothing when the
/// answer is not what was asked for (DECISIONS 329).
library;

import 'dart:convert';

import '../../../core/calc/nutrition.dart';
import 'photo_estimate.dart' show PhotoEstimateException, kPhotoAnswerMaxBytes;

/// The fixed question that goes with the photo of a label.
const String kLabelPrompt = '''
Je leest voor een voedingslogboek de voedingswaardetabel op deze verpakking.
Geef de waarden per 100 g (of per 100 ml). Staat er alleen een waarde per
portie, reken dan om naar 100 g met het portiegewicht op het etiket. Staat
er alleen kJ, reken om naar kcal (kJ / 4,184). Koolhydraten zijn de
koolhydraten zoals op het etiket (zonder vezels). Laat een waarde weg als ze
niet op het etiket staat. Geef ook de productnaam en het merk als die te
lezen zijn, en het gewicht van één portie als het etiket dat noemt. Is er
geen voedingstabel te zien, geef dan "found": false.

Antwoord alleen met JSON, zonder uitleg en zonder codeblok, in deze vorm:
{"found":true,"name":"Volle yoghurt","brand":"Boni","kcal_100g":62,"protein_100g":3.4,"carbs_100g":4.5,"fat_100g":3.3,"fiber_100g":0,"serving_grams":125}''';

/// What a label said. Null where it said nothing.
class LabelReading {
  const LabelReading({
    this.name,
    this.brand,
    required this.kcal100g,
    this.protein100g,
    this.carbs100g,
    this.fat100g,
    this.fiber100g,
    this.servingGrams,
  });

  final String? name;
  final String? brand;
  final double kcal100g;
  final double? protein100g;
  final double? carbs100g;
  final double? fat100g;
  final double? fiber100g;
  final double? servingGrams;
}

const _unreadable = PhotoEstimateException(
  'Gemini kon geen voedingstabel lezen. Probeer een scherpere foto van de '
  'tabel, of vul het zelf in.',
);

/// Reads [text] as a label. No kcal, a value no label holds (above 950 kcal
/// or 100 g of a macro per 100 g, or macros that add up to more than 100 g),
/// or anything but such JSON: [PhotoEstimateException].
LabelReading parseLabel(String text) {
  if (utf8.encode(text).length > kPhotoAnswerMaxBytes) throw _unreadable;
  var body = text.trim();
  final fence = RegExp(r'^```(?:json)?\s*([\s\S]*?)\s*```$').firstMatch(body);
  if (fence != null) body = fence.group(1)!.trim();
  if (!body.startsWith('{') || !body.endsWith('}')) throw _unreadable;
  final Object? json;
  try {
    json = jsonDecode(body);
  } on FormatException {
    throw _unreadable;
  }
  if (json is! Map || json['found'] == false) throw _unreadable;
  // Promoted once, for the closures below.
  final Map<Object?, Object?> map = json;

  double? number(String key, {double max = 100}) {
    final value = map[key];
    if (value == null) return null;
    final n = value is num ? value.toDouble() : null;
    if (!isNutritionValue(n) || n! > max) throw _unreadable;
    return n;
  }

  String? words(String key) {
    final value = map[key];
    if (value is! String || value.trim().isEmpty) return null;
    final t = value.trim();
    return t.length > 60 ? t.substring(0, 60) : t;
  }

  final kcal = number('kcal_100g', max: 950);
  if (kcal == null) throw _unreadable;
  final protein = number('protein_100g');
  final carbs = number('carbs_100g');
  final fat = number('fat_100g');
  final fiber = number('fiber_100g');
  final known = [protein, carbs, fat, fiber].whereType<double>();
  if (known.fold(0.0, (a, b) => a + b) > 101) throw _unreadable;
  final serving = number('serving_grams', max: 5000);

  return LabelReading(
    name: words('name'),
    brand: words('brand'),
    kcal100g: kcal,
    protein100g: protein,
    carbs100g: carbs,
    fat100g: fat,
    fiber100g: fiber,
    servingGrams: serving != null && serving > 0 ? serving : null,
  );
}
