import 'package:flutter/material.dart';

import '../../../core/calc/set_numbering.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/drop_line.dart';
import '../../../core/widgets/number_columns.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../../../core/widgets/set_columns.dart';
import 'workout_providers.dart' show setValues;

/// Sets as you look back on them: in the columns they were typed in, so every
/// number stands under the one before it (DECISIONS 390).
///
/// The room beside the numbers is always there, for a word such as *Record*,
/// so the columns of one list stay in line.
const double _numberWidth = 34;
const double _wordWidth = 58;

/// The names of the columns, once above the sets.
class SetTableHeader extends StatelessWidget {
  const SetTableHeader({
    super.key,
    required this.columns,
    required this.formatters,
    this.addedWeight = false,
    this.words = true,
  });

  final List<KeypadFieldKind> columns;
  final Formatters formatters;

  /// The weight is on top of your own.
  final bool addedWeight;

  /// Whether the rows under it can have a word beside their numbers.
  final bool words;

  @override
  Widget build(BuildContext context) => ColumnNames(
    [
      for (final kind in columns)
        kind == KeypadFieldKind.weight && addedWeight
            ? '${columnLabel(kind, formatters)} erbij'
            : columnLabel(kind, formatters),
    ],
    lead: 'Set',
    leadWidth: _numberWidth,
    leadAlignment: Alignment.center,
    afterWidth: words ? _wordWidth : null,
  );
}

/// The number of a set before its values: its letter, or for a drop the
/// branch to the set above it.
class _SetNumber extends StatelessWidget {
  const _SetNumber({required this.label, required this.height});

  final SetLabel label;

  /// How high the rows are, for the branch.
  final double height;

  @override
  Widget build(BuildContext context) {
    if (label.isDrop) {
      return SizedBox(
        height: height,
        child: DropLine(
          first: label.dropIndex == 0,
          rowHeight: height,
          numberHeight: 22,
        ),
      );
    }
    final theme = Theme.of(context);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        label.text,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: label.type == SetType.failure
              ? AppColors.recordOf(context)
              : theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

/// A set as it is planned in a routine: nothing was done yet, so there is no
/// word beside it.
class PlannedSetRow extends StatelessWidget {
  const PlannedSetRow({
    super.key,
    required this.values,
    required this.label,
    required this.columns,
    required this.formatters,
  });

  final SetValues values;
  final SetLabel label;
  final List<KeypadFieldKind> columns;
  final Formatters formatters;

  @override
  Widget build(BuildContext context) => ColumnNumbers(
    [for (final kind in columns) columnValue(kind, values, formatters)],
    said:
        '${setName(label)}, ${formatters.setSummary(weightKg: values.weightKg, reps: values.reps, durationSeconds: values.durationSeconds, distanceM: values.distanceM)}',
    lead: _SetNumber(label: label, height: kReadRowHeight),
    leadWidth: _numberWidth,
    quiet: label.isWarmup,
  );
}

/// One set in those columns.
class SetTableRow extends StatelessWidget {
  const SetTableRow({
    super.key,
    required this.row,
    required this.label,
    required this.columns,
    required this.formatters,
    required this.height,
    this.isRecord = false,
    this.showPulled = false,
  });

  final WorkoutSetRow row;
  final SetLabel label;
  final List<KeypadFieldKind> columns;

  /// On the pulley of the machine it was done on.
  final Formatters formatters;

  /// At least this high; large letters make it higher.
  final double height;
  final bool isRecord;

  /// Whether to say what a weight on a pulley counts for.
  final bool showPulled;

  // A drop has no RPE to fill in (DECISIONS 383).
  String _value(KeypadFieldKind kind) =>
      kind == KeypadFieldKind.rpe && label.isDrop && row.rpe == null
      ? ''
      : columnValue(kind, setValues(row), formatters);

  /// What stands beside the numbers.
  String? get _word {
    if (isRecord) return 'Record';
    if (row.isSkipped) return null;
    if (label.isAttempt && row.isDone) return row.attemptAnswer.label;
    if (!row.isDone) return label.isAttempt ? 'Niet gedaan' : 'Niet afgevinkt';
    if (label.isDrop) return 'Drop';
    if (showPulled && formatters.pulley != 1 && row.weightKg != null) {
      return 'telt als ${formatters.onPulley(1).weight(row.weightKg)}';
    }
    return null;
  }

  String get _spoken => [
    setName(label),
    if (row.isSkipped)
      'Overgeslagen'
    else
      formatters.setSummary(
        weightKg: row.weightKg,
        reps: row.reps,
        durationSeconds: row.durationSeconds,
        distanceM: row.distanceM,
        rpe: row.rpe,
      ),
    if (!label.isDrop || isRecord || !row.isDone) ?_word,
  ].join(', ');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final number = _SetNumber(label: label, height: height);

    if (row.isSkipped) {
      return Semantics(
        label: _spoken,
        excludeSemantics: true,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: height),
          child: Row(
            children: [
              SizedBox(
                width: MediaQuery.textScalerOf(context).scale(_numberWidth),
                child: number,
              ),
              Expanded(
                child: Text(
                  'Overgeslagen',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
              ),
              SizedBox(
                width: MediaQuery.textScalerOf(context).scale(_wordWidth),
              ),
            ],
          ),
        ),
      );
    }

    return ColumnNumbers(
      [for (final kind in columns) _value(kind)],
      said: _spoken,
      height: height,
      quiet: label.isWarmup || !row.isDone,
      best: isRecord ? 0 : null,
      lead: number,
      leadWidth: _numberWidth,
      afterWidth: _wordWidth,
      after: Text(
        _word ?? '',
        textAlign: TextAlign.end,
        style: theme.textTheme.bodySmall?.copyWith(
          fontSize: 13,
          height: 1.15,
          color: isRecord
              ? AppColors.successOf(context)
              : label.isDrop && row.isDone
              ? AppColors.accentOf(context)
              : muted,
        ),
      ),
    );
  }
}
