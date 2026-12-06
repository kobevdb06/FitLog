/// What the coach offers about what you eat, as cards with a button: a line
/// for your log, or your daily targets (DECISIONS 325).
library;

import 'dart:convert';

import '../../../core/calc/nutrition.dart';
import '../../../core/db/database.dart';

/// The summary of a lookup of your food starts with this, so the chat can
/// tell from what is stored with an answer that it rested on your food.
const String kNutritionLookupPrefix = 'je voeding';

/// From which turn on a conversation has held what you eat: the question
/// before the first answer that looked your food up or carried a card of
/// it - and everything after, as a later answer can repeat the numbers
/// without looking them up again. [rows] is the conversation in order, as
/// (role, lookups JSON, proposals JSON); `rows.length` when it never did
/// (DECISIONS 325).
int nutritionHistoryCut(
  List<({String role, String? lookups, String? proposals})> rows,
) {
  for (var i = 0; i < rows.length; i++) {
    final row = rows[i];
    if (!_mentionsFood(row.lookups, row.proposals)) continue;
    // A question marked itself - the intake sent to the coach - is cut
    // from itself, even when no answer came.
    if (row.role != 'assistant') return i;
    return i > 0 && rows[i - 1].role == 'user' ? i - 1 : i;
  }
  return rows.length;
}

/// [rows] as they may go to the coach: all of them with [nutrition]
/// allowed, otherwise up to where they first held your food. Used for
/// every conversation that goes out: a follow-up, /samenvat, the Sunday
/// evening check (DECISIONS 325).
List<ChatMessageRow> shareableHistory(
  List<ChatMessageRow> rows, {
  required bool nutrition,
}) {
  if (nutrition) return rows;
  return rows.sublist(0, foodCutOf(rows));
}

/// [nutritionHistoryCut] for stored messages.
int foodCutOf(List<ChatMessageRow> rows) => nutritionHistoryCut([
  for (final row in rows)
    (role: row.role, lookups: row.lookups, proposals: row.proposals),
]);

bool _mentionsFood(String? lookups, String? proposals) {
  // What was looked up is stored one line each.
  if (lookups != null &&
      lookups
          .split('\n')
          .any((line) => line.trim().startsWith(kNutritionLookupPrefix))) {
    return true;
  }
  if (proposals != null) {
    try {
      final list = jsonDecode(proposals);
      if (list is List &&
          list.any(
            (p) =>
                p is Map &&
                (p['kind'] == 'food_log' || p['kind'] == 'nutrition_targets'),
          )) {
        return true;
      }
    } on FormatException {
      // Unreadable: nothing to go by.
    }
  }
  return false;
}

sealed class NutritionCard {
  const NutritionCard();

  /// What the card is called.
  String get name;

  Map<String, Object?> toJson();
}

/// "Zal ik 250 g magere kwark bij Ontbijt zetten?", with Toevoegen.
class FoodLogProposal extends NutritionCard {
  const FoodLogProposal({
    required this.foodName,
    required this.day,
    required this.meal,
    required this.macros,
    this.grams,
  });

  final String foodName;

  /// The training day, `yyyymmdd`.
  final int day;
  final Meal meal;
  final double? grams;
  final Macros macros;

  @override
  String get name => foodName;

  /// "250 g · 150 kcal · Ontbijt".
  String get summary => [
    if (grams case final g?) '${_n(g)} g',
    '${_n(macros.kcal)} kcal',
    meal.label,
  ].join(' · ');

  @override
  Map<String, Object?> toJson() => {
    'type': 'food_log',
    'name': foodName,
    'day': day,
    'meal': meal.wire,
    'grams': grams,
    'kcal': macros.kcal,
    'protein': macros.protein,
    'carbs': macros.carbs,
    'fat': macros.fat,
  };

  static FoodLogProposal? fromJson(Map<String, Object?> json) {
    final name = json['name'];
    final day = json['day'];
    final kcal = _num(json['kcal']);
    if (name is! String || day is! int || kcal == null) return null;
    return FoodLogProposal(
      foodName: name,
      day: day,
      meal: Meal.fromWire(json['meal'] as String? ?? ''),
      grams: _num(json['grams']),
      macros: Macros(
        kcal: kcal,
        protein: _num(json['protein']),
        carbs: _num(json['carbs']),
        fat: _num(json['fat']),
      ),
    );
  }
}

/// Daily targets the coach proposes, with Overnemen; a target left null is
/// left as it is.
class TargetsProposal extends NutritionCard {
  const TargetsProposal({
    this.kcal,
    this.protein,
    this.carbs,
    this.fat,
    this.reason,
  });

  final double? kcal;
  final double? protein;
  final double? carbs;
  final double? fat;
  final String? reason;

  @override
  String get name => 'Doelen per dag';

  /// "2.400 kcal · 150 g eiwit".
  String get summary => [
    if (kcal case final v?) '${_n(v)} kcal',
    if (protein case final v?) '${_n(v)} g eiwit',
    if (carbs case final v?) '${_n(v)} g koolhydraten',
    if (fat case final v?) '${_n(v)} g vet',
  ].join(' · ');

  @override
  Map<String, Object?> toJson() => {
    'type': 'targets',
    'kcal': kcal,
    'protein': protein,
    'carbs': carbs,
    'fat': fat,
    'reason': reason,
  };

  static TargetsProposal? fromJson(Map<String, Object?> json) {
    final card = TargetsProposal(
      kcal: _num(json['kcal']),
      protein: _num(json['protein']),
      carbs: _num(json['carbs']),
      fat: _num(json['fat']),
      reason: json['reason'] as String?,
    );
    return card.summary.isEmpty ? null : card;
  }
}

double? _num(Object? value) {
  final n = value is num ? value.toDouble() : null;
  return isNutritionValue(n) ? n : null;
}

String _n(double value) {
  final whole = value.round();
  return whole >= 1000
      ? '${whole ~/ 1000}.${(whole % 1000).toString().padLeft(3, '0')}'
      : '$whole';
}
