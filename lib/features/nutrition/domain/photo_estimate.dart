/// What Gemini estimates from a photo of a plate, read strictly: only JSON,
/// only values that can be stored, and nothing at all when the answer is
/// not what was asked for (DECISIONS 324).
library;

import 'dart:convert';

import '../../../core/calc/nutrition.dart';

/// The fixed question that goes with the photo, and nothing else does.
const String kPhotoEstimatePrompt = '''
Je schat voor een voedingslogboek wat er op deze foto gegeten wordt.
Benoem elk onderdeel dat je ziet, in het Nederlands, met een geschat gewicht
in gram, en per onderdeel de kcal, eiwit, koolhydraten en vet in gram voor
dat gewicht. Laat een macro weg als je hem niet kunt schatten. Zeg hoe zeker
je bent: low, medium of high. Is er geen eten te zien, geef dan een lege
lijst.

Antwoord alleen met JSON, zonder uitleg en zonder codeblok, in deze vorm:
{"items":[{"name":"Spaghetti bolognese","grams":350,"kcal":520,"protein":25,"carbs":70,"fat":15}],"confidence":"medium","note":"Een korte opmerking, of leeg."}''';

/// The most an answer may be, the most parts it may name, and the most one
/// part may weigh in kcal: beyond these it is not an estimate of a plate.
const int kPhotoAnswerMaxBytes = 8 * 1024;
const int kPhotoMaxItems = 12;
const double kPhotoMaxKcal = 5000;

/// One part of the plate, as estimated, or as you changed it.
class PhotoItem {
  const PhotoItem({
    required this.name,
    required this.grams,
    required this.macros,
  });

  final String name;
  final double grams;
  final Macros macros;

  /// Another weight: the values follow in proportion.
  PhotoItem withGrams(double to) => PhotoItem(
    name: name,
    grams: to,
    macros: macros.rescaled(from: grams, to: to),
  );
}

class PhotoEstimate {
  const PhotoEstimate({
    required this.items,
    required this.confidence,
    this.note,
  });

  final List<PhotoItem> items;

  /// `low`, `medium` or `high`.
  final String confidence;
  final String? note;

  /// "Vrij zeker", said the way the screen says it.
  String get confidenceLabel => switch (confidence) {
    'high' => 'Vrij zeker',
    'medium' => 'Redelijk zeker',
    _ => 'Onzeker',
  };
}

/// Why there is no estimate.
class PhotoEstimateException implements Exception {
  const PhotoEstimateException(this.message);

  final String message;

  @override
  String toString() => message;
}

const _unreadable = PhotoEstimateException(
  'Gemini kon hier geen schatting van maken. Probeer een andere foto, of '
  'voeg het zelf toe.',
);

/// Reads [text] as an estimate. A part with a value that cannot be stored
/// is left out; an answer with no part left, or that is no such JSON, is
/// [PhotoEstimateException]. An empty list means no food was seen.
PhotoEstimate parsePhotoEstimate(String text) {
  if (utf8.encode(text).length > kPhotoAnswerMaxBytes) throw _unreadable;
  // A code fence around it, against the instructions, is forgiven.
  final start = text.indexOf('{');
  final end = text.lastIndexOf('}');
  if (start < 0 || end <= start) throw _unreadable;
  final Object? json;
  try {
    json = jsonDecode(text.substring(start, end + 1));
  } on FormatException {
    throw _unreadable;
  }
  if (json is! Map) throw _unreadable;
  final raw = json['items'];
  if (raw is! List) throw _unreadable;

  double? number(Object? value) {
    final n = value is num ? value.toDouble() : null;
    return isNutritionValue(n) ? n : null;
  }

  final items = <PhotoItem>[];
  for (final entry in raw.take(kPhotoMaxItems)) {
    if (entry is! Map) continue;
    final name = entry['name'];
    final grams = number(entry['grams']);
    final kcal = number(entry['kcal']);
    if (name is! String || name.trim().isEmpty) continue;
    if (grams == null || grams <= 0 || kcal == null || kcal > kPhotoMaxKcal) {
      continue;
    }
    // A macro that is there but cannot be stored makes the part unsure as
    // a whole: left out, rather than half believed.
    final macros = <String, double?>{};
    var bad = false;
    for (final key in ['protein', 'carbs', 'fat']) {
      final value = entry[key];
      if (value == null) {
        macros[key] = null;
        continue;
      }
      final n = number(value);
      if (n == null) bad = true;
      macros[key] = n;
    }
    if (bad) continue;
    final trimmed = name.trim();
    items.add(
      PhotoItem(
        name: trimmed.length > 60 ? trimmed.substring(0, 60) : trimmed,
        grams: grams,
        macros: Macros(
          kcal: kcal,
          protein: macros['protein'],
          carbs: macros['carbs'],
          fat: macros['fat'],
        ),
      ),
    );
  }
  if (raw.isNotEmpty && items.isEmpty) throw _unreadable;

  final confidence = json['confidence'];
  final note = json['note'];
  return PhotoEstimate(
    items: items,
    confidence:
        confidence is String &&
            const {'low', 'medium', 'high'}.contains(confidence)
        ? confidence
        : 'low',
    note: note is String && note.trim().isNotEmpty
        ? (note.trim().length > 200
              ? note.trim().substring(0, 200)
              : note.trim())
        : null,
  );
}
