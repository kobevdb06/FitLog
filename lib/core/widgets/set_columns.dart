/// Which value columns the set table offers, per exercise.
///
/// Not everything is weight times reps. A plank is a number of seconds, a run
/// is a distance and a time, and offering kilograms there is asking for a
/// number that means nothing. The category already knows which of the four
/// make sense; this turns that into the columns on screen.
library;

import '../db/enums.dart';
import '../formatting/formatters.dart';
import 'numeric_keypad.dart';

/// The four numbers a set can carry, whatever it is stored in.
///
/// A running set and a set in a routine template hold the same four values in
/// two different tables; this is what the column rule needs to see of either,
/// so both get the same answer.
typedef SetValues = ({
  double? weightKg,
  int? reps,
  int? durationSeconds,
  double? distanceM,
  double? rpe,
});

/// The columns for [category], in the order they are filled in.
///
/// Weight travels with reps rather than with `ExerciseCategory.hasWeight`:
/// almost anything you count in reps can be loaded - a belt on dips, a plate
/// on a push-up - so hiding the column for body-weight exercises would take
/// away something people log today. What weight genuinely means nothing for is
/// the timed and the measured-out work, and those are exactly the categories
/// that ask for a time or a distance instead.
///
/// A column also appears when one of [sets] already holds a value for it, even
/// if the category says otherwise. Sessions logged before the table knew about
/// categories put weights on anything, and hiding the column would hide what
/// was recorded - the number would still be in the database, with no way to
/// see or correct it.
List<KeypadFieldKind> setColumnsFor(
  ExerciseCategory category,
  Iterable<SetValues> sets, {
  bool trackRpe = false,
}) {
  final rows = sets.toList(growable: false);
  bool anyHas(bool Function(SetValues) has) => rows.any(has);

  return [
    if (category.hasReps || anyHas((s) => s.weightKg != null))
      KeypadFieldKind.weight,
    if (category.hasDistance || anyHas((s) => s.distanceM != null))
      KeypadFieldKind.distance,
    if (category.hasDuration || anyHas((s) => s.durationSeconds != null))
      KeypadFieldKind.duration,
    if (category.hasReps || anyHas((s) => s.reps != null)) KeypadFieldKind.reps,
    // Last, and only when asked for: it is a note about the set rather than
    // one of the numbers that make it. A set that already carries one keeps
    // the column even after the setting goes off, or the value would sit
    // there with no way to see or correct it.
    if (trackRpe || anyHas((s) => s.rpe != null)) KeypadFieldKind.rpe,
  ];
}

/// The columns to look back on [sets] with: only those with a number in them.
/// There is nothing to fill in there, so an empty one says nothing.
List<KeypadFieldKind> filledColumns(Iterable<SetValues> sets) {
  final rows = sets.toList(growable: false);
  final columns = [
    if (rows.any((s) => s.weightKg != null)) KeypadFieldKind.weight,
    if (rows.any((s) => s.distanceM != null)) KeypadFieldKind.distance,
    if (rows.any((s) => s.durationSeconds != null)) KeypadFieldKind.duration,
    if (rows.any((s) => s.reps != null)) KeypadFieldKind.reps,
    if (rows.any((s) => s.rpe != null)) KeypadFieldKind.rpe,
  ];
  return columns.isEmpty ? [KeypadFieldKind.reps] : columns;
}

/// What the header of a value column says.
String columnLabel(KeypadFieldKind kind, Formatters formatters) =>
    switch (kind) {
      KeypadFieldKind.weight => _capital(formatters.weightUnitLabel),
      KeypadFieldKind.reps => 'Keer',
      KeypadFieldKind.duration => 'Tijd',
      KeypadFieldKind.distance => _capital(formatters.distanceUnitLabel),
      KeypadFieldKind.rpe => 'RPE',
    };

/// What [set] shows in the column of [kind].
String columnValue(
  KeypadFieldKind kind,
  SetValues set,
  Formatters formatters,
) => switch (kind) {
  KeypadFieldKind.weight => formatters.weightValue(set.weightKg),
  KeypadFieldKind.distance => formatters.distanceValue(set.distanceM),
  KeypadFieldKind.duration => switch (set.durationSeconds) {
    final seconds? => Formatters.duration(seconds),
    null => '-',
  },
  KeypadFieldKind.reps => '${set.reps ?? '-'}',
  KeypadFieldKind.rpe => formatters.rpeValue(set.rpe),
};

String _capital(String unit) =>
    unit.isEmpty ? unit : unit[0].toUpperCase() + unit.substring(1);
