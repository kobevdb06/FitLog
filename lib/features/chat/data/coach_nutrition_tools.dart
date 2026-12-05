part of 'coach_tools.dart';

/// What you eat, as the coach reads it and offers lines and targets
/// (DECISIONS 325). Offered only with nutrition on and your health data
/// shared, and refused when either went off since.
abstract final class _NutritionTools {
  static const Set<String> names = {
    'nutrition',
    'propose_food_log',
    'propose_nutrition_targets',
  };

  /// The most days of totals, and of lines, one lookup may send.
  static const int maxDays = 14;
  static const int maxLineDays = 3;
  static const int maxLines = 60;

  static const Map<String, Object?> _macros = {
    'kcal': {'type': 'number'},
    'protein': {'type': 'number', 'description': 'g; weglaten als onbekend'},
    'carbs': {'type': 'number', 'description': 'g; weglaten als onbekend'},
    'fat': {'type': 'number', 'description': 'g; weglaten als onbekend'},
  };

  static const List<Map<String, Object?>> definitions = [
    {
      'name': 'nutrition',
      'description':
          'Wat de gebruiker at: per dag de totalen (kcal, eiwit, '
          'koolhydraten, vet) en zijn doelen. Met lines true ook de regels per '
          'maaltijd, voor hoogstens 3 dagen. Een macro null is niet bekend, '
          'niet nul.',
      'input_schema': {
        'type': 'object',
        'properties': {
          'days': {
            'type': 'integer',
            'description': 'Hoeveel dagen terug, vandaag inbegrepen (1-14).',
          },
          'lines': {'type': 'boolean'},
        },
      },
    },
    {
      'name': 'propose_food_log',
      'description':
          'Stel een regel voor in het voedingslogboek als de gebruiker zegt '
          'wat hij at: een kaart met Toevoegen. Bewaart zelf niets. Schat '
          'kcal en macro\'s voor de hoeveelheid.',
      'input_schema': {
        'type': 'object',
        'properties': {
          'name': {'type': 'string'},
          'grams': {'type': 'number'},
          ..._macros,
          'meal': {
            'type': 'string',
            'enum': ['breakfast', 'lunch', 'dinner', 'snack'],
          },
          'day': {
            'type': 'string',
            'description': 'JJJJ-MM-DD; zonder: vandaag.',
          },
        },
        'required': ['name', 'kcal', 'meal'],
      },
    },
    {
      'name': 'propose_nutrition_targets',
      'description':
          'Stel doelen per dag voor, alleen als de gebruiker erom vraagt: een '
          'kaart met Overnemen en Aanpassen. Bewaart zelf niets. Bij '
          'zwangerschap, medicatie of klachten: eerst een arts of diëtist. '
          'Geen doel voor iemand die tekenen van een eetstoornis laat zien; '
          'verwijs dan door.',
      'input_schema': {
        'type': 'object',
        'properties': {
          ..._macros,
          'reason': {
            'type': 'string',
            'description': 'Waarom, in één korte zin.',
          },
        },
      },
    },
  ];
}

extension _NutritionLookups on CoachTools {
  Future<CoachLookup> _nutrition(Map<String, Object?> input) async {
    final asked = input['days'];
    final days = (asked is num ? asked.toInt() : 7).clamp(
      1,
      _NutritionTools.maxDays,
    );
    final lines = input['lines'] == true;
    final today = nutritionDay(DateTime.now());
    final from = _shiftDay(today, 1 - days);
    final rows = await db.nutritionDao.entries(from: from, to: today);
    final settings = await db.settingsDao.getSettings();

    final byDay = <int, List<FoodEntryRow>>{};
    for (final row in rows) {
      (byDay[row.day] ??= []).add(row);
    }
    Map<String, Object?> sum(MacroSum s) => {
      'g': double.parse(s.known.toStringAsFixed(1)),
      if (!s.complete) 'regels_zonder': s.missing,
    };

    final lineFrom = _shiftDay(today, 1 - _NutritionTools.maxLineDays);
    var lineCount = 0;
    final out = <Map<String, Object?>>[];
    for (var day = from; day <= today; day = _shiftDay(day, 1)) {
      final entries = byDay[day];
      if (entries == null) continue;
      final totals = NutritionTotals.of(entries.map((e) => e.macros));
      out.add({
        'dag': _dayString(day),
        'kcal': totals.kcal.round(),
        'eiwit': sum(totals.protein),
        'koolhydraten': sum(totals.carbs),
        'vet': sum(totals.fat),
        if (lines && day >= lineFrom)
          'regels': [
            for (final e in entries)
              if (lineCount++ < _NutritionTools.maxLines)
                {
                  'maaltijd': e.meal,
                  'naam': e.name,
                  'gram': e.grams?.round(),
                  'kcal': e.kcal.round(),
                  'eiwit': e.protein?.round(),
                },
          ],
      });
    }
    return CoachLookup(
      json: jsonEncode({
        'dagen': out,
        'dagen_zonder_regels': days - out.length,
        'doelen': {
          'kcal': settings.targetKcal,
          'eiwit': settings.targetProtein,
          'koolhydraten': settings.targetCarbs,
          'vet': settings.targetFat,
        },
      }),
      summary: lines
          ? '$kNutritionLookupPrefix van de laatste $days '
                '${days == 1 ? 'dag' : 'dagen'}, met wat je at'
          : '$kNutritionLookupPrefix van de laatste $days '
                '${days == 1 ? 'dag' : 'dagen'}',
    );
  }

  Future<CoachLookup> _proposeFoodLog(Map<String, Object?> input) async {
    CoachLookup wrong(String error) => CoachLookup(
      json: jsonEncode({'ok': false, 'error': error}),
      summary: 'een voorstel voor je voeding',
    );
    final name = _text(input['name']);
    if (name == null) return wrong('name ontbreekt');
    final kcal = _nutritionValue(input['kcal']);
    if (kcal == null) return wrong('kcal ontbreekt of is geen getal >= 0');
    final (protein, carbs, fat) = (
      _nutritionValue(input['protein']),
      _nutritionValue(input['carbs']),
      _nutritionValue(input['fat']),
    );
    for (final key in ['protein', 'carbs', 'fat']) {
      if (input[key] != null && _nutritionValue(input[key]) == null) {
        return wrong('$key is geen getal >= 0');
      }
    }
    final grams = _nutritionValue(input['grams']);
    // The same bounds as a photo estimate: a gram to five kilo, at most
    // 950 kcal per 100 g, no more of a macro than it weighs.
    if (grams != null) {
      if (grams < 1 || grams > 5000) return wrong('grams tussen 1 en 5000');
      if (kcal / grams * 100 > 950) return wrong('meer dan 950 kcal per 100 g');
      for (final m in [protein, carbs, fat]) {
        if (m != null && m > grams) return wrong('meer gram macro dan gewicht');
      }
    } else if (kcal > 5000) {
      return wrong('kcal hoogstens 5000');
    }
    var day = nutritionDay(DateTime.now());
    if (_text(input['day']) case final text?) {
      final parsed = DateTime.tryParse(text);
      if (parsed == null) return wrong('day is geen datum; JJJJ-MM-DD');
      day = parsed.year * 10000 + parsed.month * 100 + parsed.day;
    }
    final card = FoodLogProposal(
      foodName: name.length > 60 ? name.substring(0, 60) : name,
      day: day,
      meal: Meal.fromWire(_text(input['meal']) ?? ''),
      grams: grams,
      macros: Macros(kcal: kcal, protein: protein, carbs: carbs, fat: fat),
    );
    return CoachLookup(
      json: jsonEncode({
        'ok': true,
        'shown_to_user': true,
        'kaart': '${card.foodName}: ${card.summary}',
        'note': 'De gebruiker ziet een kaart met Toevoegen.',
      }),
      summary: 'een voorstel: ${card.foodName}',
      proposal: CoachProposal.ofNutrition(card),
    );
  }

  Future<CoachLookup> _proposeTargets(Map<String, Object?> input) async {
    for (final key in ['kcal', 'protein', 'carbs', 'fat']) {
      final value = input[key];
      if (value != null) {
        final n = _nutritionValue(value);
        if (n == null || n <= 0) {
          return CoachLookup(
            json: jsonEncode({'ok': false, 'error': '$key is geen getal > 0'}),
            summary: 'een voorstel voor je doelen',
          );
        }
      }
    }
    final card = TargetsProposal(
      kcal: _nutritionValue(input['kcal']),
      protein: _nutritionValue(input['protein']),
      carbs: _nutritionValue(input['carbs']),
      fat: _nutritionValue(input['fat']),
      reason: _text(input['reason']),
    );
    if (card.summary.isEmpty) {
      return CoachLookup(
        json: jsonEncode({'ok': false, 'error': 'geen enkel doel gegeven'}),
        summary: 'een voorstel voor je doelen',
      );
    }
    return CoachLookup(
      json: jsonEncode({
        'ok': true,
        'shown_to_user': true,
        'kaart': card.summary,
        'note': 'De gebruiker ziet een kaart met Overnemen.',
      }),
      summary: 'een voorstel voor je doelen',
      proposal: CoachProposal.ofNutrition(card),
    );
  }

  double? _nutritionValue(Object? value) {
    final n = value is num ? value.toDouble() : null;
    return isNutritionValue(n) ? n : null;
  }

  static int _shiftDay(int day, int count) {
    final d = DateTime(day ~/ 10000, day ~/ 100 % 100, day % 100 + count);
    return d.year * 10000 + d.month * 100 + d.day;
  }

  static String _dayString(int day) =>
      '${day ~/ 10000}-${(day ~/ 100 % 100).toString().padLeft(2, '0')}-'
      '${(day % 100).toString().padLeft(2, '0')}';
}
