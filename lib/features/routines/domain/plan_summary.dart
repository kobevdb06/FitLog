import '../../../core/calc/set_numbering.dart';
import '../../../core/db/enums.dart';
import '../../../core/formatting/formatters.dart';

/// One planned set, as the page and the editor of a routine both have it.
typedef PlannedSet = ({
  SetType type,
  double? weightKg,
  int? reps,
  int? durationSeconds,
  double? distanceM,
});

double _heaviest(List<PlannedSet> sets) => [
  for (final set in sets)
    if (set.type != SetType.warmup) set.weightKg ?? 0.0,
].fold(0, (a, b) => a > b ? a : b);

/// `3 sets, 50 kg`: how many, and the heaviest of them.
String setsAndWeight(List<PlannedSet> sets, Formatters formatters) {
  final count = Formatters.amount(sets.length, 'set', 'sets');
  final heaviest = _heaviest(sets);
  return heaviest > 0 ? '$count, ${formatters.weight(heaviest)}' : count;
}

/// `3 × 8, 50 kg` when every set is the same, `4 sets, tot 90 kg` when they
/// are not.
String planSummary(List<PlannedSet> sets, Formatters formatters) {
  final count = Formatters.amount(sets.length, 'set', 'sets');
  if (sets.isEmpty) return count;
  final first = sets.first;
  final heaviest = _heaviest(sets);
  if (sets.length == 1 || sets.any((set) => set != first)) {
    if (sets.length > 1 && heaviest > 0) {
      return '$count, tot ${formatters.weight(heaviest)}';
    }
    return heaviest > 0 ? '$count, ${formatters.weight(heaviest)}' : count;
  }
  final weight = first.weightKg;
  if (first.reps case final reps?) {
    return [
      '${sets.length} × $reps',
      if (weight != null && weight > 0) formatters.weight(weight),
    ].join(', ');
  }
  if (first.durationSeconds != null || first.distanceM != null) {
    return '${sets.length} × '
        '${formatters.setSummary(durationSeconds: first.durationSeconds, distanceM: first.distanceM)}';
  }
  return setsAndWeight(sets, formatters);
}

/// A set by its name, where there is room for more than a letter: `Set 2`,
/// `Opwarmen`, `Dropset`.
String setName(SetLabel label) => switch (label.type) {
  _ when label.isAttempt => 'Poging',
  SetType.normal => 'Set ${label.text}',
  SetType.warmup => 'Opwarmen',
  final type => type.label,
};
