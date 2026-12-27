import 'package:flutter/material.dart';

import '../../../core/calc/set_numbering.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/drop_line.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../domain/set_columns.dart';

/// Sets as you look back on them: in the columns they were typed in, so every
/// number stands under the one before it (DECISIONS 390).
///
/// The room beside the numbers is always there, for a word such as *Record*,
/// so the columns of one list stay in line.
double _numberWidth(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(34);

double _wordWidth(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(58);

/// The names of the columns, once above the sets.
class SetTableHeader extends StatelessWidget {
  const SetTableHeader({
    super.key,
    required this.columns,
    required this.formatters,
    this.addedWeight = false,
  });

  final List<KeypadFieldKind> columns;
  final Formatters formatters;

  /// The weight is on top of your own.
  final bool addedWeight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall?.copyWith(
      fontSize: 13,
      color: theme.colorScheme.onSurfaceVariant,
    );
    Widget name(String text) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, style: style),
    );
    return ExcludeSemantics(
      child: Row(
        children: [
          SizedBox(width: _numberWidth(context), child: name('Set')),
          for (final kind in columns)
            Expanded(
              child: name(
                kind == KeypadFieldKind.weight && addedWeight
                    ? '${columnLabel(kind, formatters)} erbij'
                    : columnLabel(kind, formatters),
              ),
            ),
          SizedBox(width: _wordWidth(context)),
        ],
      ),
    );
  }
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

  String _value(KeypadFieldKind kind) => switch (kind) {
    KeypadFieldKind.weight => formatters.weightValue(row.weightKg),
    KeypadFieldKind.distance => formatters.distanceValue(row.distanceM),
    KeypadFieldKind.duration => switch (row.durationSeconds) {
      final seconds? => Formatters.duration(seconds),
      null => '-',
    },
    KeypadFieldKind.reps => '${row.reps ?? '-'}',
    // A drop has none to fill in (DECISIONS 383).
    KeypadFieldKind.rpe =>
      label.isDrop && row.rpe == null ? '' : formatters.rpeValue(row.rpe),
  };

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
    final better = AppColors.successOf(context);
    final quiet = label.isWarmup || !row.isDone;
    final number = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w500,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Semantics(
      label: _spoken,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Row(
          children: [
            SizedBox(
              width: _numberWidth(context),
              height: label.isDrop ? height : null,
              child: label.isDrop
                  ? DropLine(
                      first: label.dropIndex == 0,
                      rowHeight: height,
                      numberHeight: 22,
                    )
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label.text,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: label.type == SetType.failure
                              ? AppColors.recordOf(context)
                              : muted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
            ),
            if (row.isSkipped)
              Expanded(
                child: Text(
                  'Overgeslagen',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
              )
            else
              for (final (i, kind) in columns.indexed)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _value(kind),
                        style: number?.copyWith(
                          color: isRecord && i == 0
                              ? better
                              : quiet || _value(kind) == '-'
                              ? muted
                              : null,
                        ),
                      ),
                    ),
                  ),
                ),
            SizedBox(
              width: _wordWidth(context),
              child: Text(
                _word ?? '',
                textAlign: TextAlign.end,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 13,
                  height: 1.15,
                  color: isRecord
                      ? better
                      : label.isDrop && row.isDone
                      ? AppColors.accentOf(context)
                      : muted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The height of a set you only read, against [AppSpacing.minTouch] for one
/// you can tap.
const double kReadSetHeight = 34;
