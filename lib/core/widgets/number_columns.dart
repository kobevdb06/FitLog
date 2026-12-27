import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Numbers in columns: the names once on top, and every number right under
/// the one above it (DECISIONS 390 and 391).
///
/// [ColumnNames] and the [ColumnNumbers] under it line up when they get the
/// same widths and stand equally far from the edges. All widths grow with the
/// letters.
class ColumnNames extends StatelessWidget {
  const ColumnNames(
    this.names, {
    super.key,
    this.lead,
    this.leadWidth,
    this.leadAlignment = Alignment.centerLeft,
    this.numberWidth,
    this.afterWidth,
  });

  final List<String> names;

  /// What stands before the numbers: *Set*, *Dag*.
  final String? lead;

  /// See [ColumnNumbers.leadWidth].
  final double? leadWidth;
  final Alignment leadAlignment;

  /// See [ColumnNumbers.numberWidth].
  final double? numberWidth;
  final double? afterWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget name(String text, [Alignment alignment = Alignment.center]) =>
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: alignment,
          child: Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 13,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        );
    // Every row says its own numbers with what they are.
    return ExcludeSemantics(
      child: _InColumns(
        lead: lead == null ? null : name(lead!, leadAlignment),
        leadWidth: leadWidth,
        cells: [for (final text in names) name(text)],
        numberWidth: numberWidth,
        afterWidth: afterWidth,
      ),
    );
  }
}

/// One row of numbers under [ColumnNames].
class ColumnNumbers extends StatelessWidget {
  const ColumnNumbers(
    this.values, {
    super.key,
    required this.said,
    this.lead,
    this.leadWidth,
    this.numberWidth,
    this.after,
    this.afterWidth,
    this.height = kReadRowHeight,
    this.quiet = false,
    this.best,
  });

  final List<String> values;

  /// The row as a sentence, for who hears it instead of seeing it.
  final String said;

  final Widget? lead;

  /// How wide [lead] is. Null gives it the room the numbers leave, which asks
  /// for a [numberWidth].
  final double? leadWidth;

  /// How wide a number is. Null shares the room between them.
  final double? numberWidth;

  final Widget? after;
  final double? afterWidth;

  /// At least this high; large letters make it higher.
  final double height;

  /// In grey: a warm-up, or a set that was not done.
  final bool quiet;

  /// Which number is a record, in green.
  final int? best;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w500,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Semantics(
      label: said,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: _InColumns(
          lead: lead,
          leadWidth: leadWidth,
          cells: [
            for (final (i, value) in values.indexed)
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: style?.copyWith(
                    color: i == best
                        ? AppColors.successOf(context)
                        : quiet || value == '-'
                        ? theme.colorScheme.onSurfaceVariant
                        : null,
                  ),
                ),
              ),
          ],
          numberWidth: numberWidth,
          after: after,
          afterWidth: afterWidth,
        ),
      ),
    );
  }
}

class _InColumns extends StatelessWidget {
  const _InColumns({
    required this.cells,
    this.lead,
    this.leadWidth,
    this.numberWidth,
    this.after,
    this.afterWidth,
  });

  final Widget? lead;
  final double? leadWidth;
  final List<Widget> cells;
  final double? numberWidth;
  final Widget? after;
  final double? afterWidth;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return Row(
      children: [
        if (leadWidth case final width?)
          SizedBox(width: scaler.scale(width), child: lead)
        else if (lead case final lead?)
          Expanded(child: lead),
        for (final cell in cells)
          if (numberWidth case final width?)
            SizedBox(width: scaler.scale(width), child: _apart(cell))
          else
            Expanded(child: _apart(cell)),
        if (afterWidth case final width?)
          SizedBox(width: scaler.scale(width), child: after),
      ],
    );
  }

  Widget _apart(Widget cell) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
    child: cell,
  );
}

/// The height of a row you only read, against [AppSpacing.minTouch] for one
/// you can tap.
const double kReadRowHeight = 34;
