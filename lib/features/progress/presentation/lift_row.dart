import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/calc/main_lifts.dart';
import '../../../core/calc/plateau.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/rows.dart';
import '../../../routing/routes.dart';
import '../data/main_lifts_loader.dart';
import 'progress_providers.dart';

/// How far a lift came, between the two ends as they are shown: the change is
/// what the numbers on screen add up to. Null without two ends to compare.
int? shownLiftChange(LiftTrend trend, Formatters formatters) =>
    switch (trend.earliest) {
      final from? =>
        LiftRow._shown(formatters, trend.measure, trend.latest) -
            LiftRow._shown(formatters, trend.measure, from),
      null => null,
    };

/// One exercise: its name, the line it made, and where it stands with how far
/// it came under it.
class LiftRow extends ConsumerWidget {
  const LiftRow({super.key, required this.lift, this.showGoal = true});

  final MainLift lift;

  /// The weight you work towards: of now, so not beside a year gone by.
  final bool showGoal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formatters = ref.watch(formattersProvider);
    final trend = lift.trend;
    final goals = showGoal ? ref.watch(exerciseGoalsProvider).value : null;
    final goal = goals?[lift.exercise.id];
    final what = switch (trend.measure) {
      ProgressMeasure.oneRm => 'Geschatte 1RM',
      ProgressMeasure.loadedOneRm => 'Geschatte 1RM met je lichaam',
      ProgressMeasure.reps => 'Meeste herhalingen',
      ProgressMeasure.hold => 'Langste tijd',
    };
    final sessions = Formatters.amount(
      trend.points.length,
      'sessie',
      'sessies',
    );
    final latest = _shown(formatters, trend.measure, trend.latest);
    final change = shownLiftChange(trend, formatters);
    final up = change != null && change > 0;
    final value = _value(formatters, trend.measure, latest);
    // Without two ends to compare, how often it was done.
    final moved = change == null
        ? sessions
        : _difference(formatters, trend.measure, change);

    return InkWell(
      onTap: () => context.push(Routes.exerciseCharts(lift.exercise.id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: kPageInset,
          vertical: AppSpacing.sm + 2,
        ),
        child: MergeSemantics(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lift.exercise.name,
                      style: theme.textTheme.bodyLarge,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (goal != null)
                      Text(
                        'Doel ${formatters.weight(goal)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              ExcludeSemantics(
                child: SizedBox(
                  // The name needs the room more, in large letters.
                  width: MediaQuery.textScalerOf(context).scale(1) > 1.2
                      ? 48
                      : 74,
                  child: Sparkline(
                    values: [for (final p in trend.points) p.value],
                    height: 28,
                  ),
                ),
              ),
              SizedBox(
                width: MediaQuery.textScalerOf(context).scale(80),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        value,
                        // The header says it once for the eye; a screen
                        // reader hears it with every number.
                        semanticsLabel: '$what $value',
                        style: rowValueStyle(context),
                      ),
                    ),
                    Text(
                      moved,
                      semanticsLabel: change == null
                          ? null
                          : '$moved sinds ${Formatters.dayMonth(trend.since)}',
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: up
                            ? AppColors.successOf(context)
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// [value] as it is shown, in the unit it is shown in: an estimate to the
  /// whole kilo or pound, repetitions and seconds whole.
  static int _shown(
    Formatters formatters,
    ProgressMeasure measure,
    double value,
  ) => switch (measure) {
    ProgressMeasure.oneRm ||
    ProgressMeasure.loadedOneRm => formatters.estimateValue(value),
    _ => value.round(),
  };

  /// A number from [_shown], with its unit.
  static String _value(
    Formatters formatters,
    ProgressMeasure measure,
    int shown,
  ) => switch (measure) {
    ProgressMeasure.oneRm || ProgressMeasure.loadedOneRm =>
      '${formatters.count(shown)} ${formatters.weightUnitLabel}',
    ProgressMeasure.reps => '$shown reps',
    ProgressMeasure.hold => Formatters.minutesSeconds(shown),
  };

  static String _difference(
    Formatters formatters,
    ProgressMeasure measure,
    int change,
  ) {
    if (change == 0) return 'Gelijk';
    final sign = change > 0 ? '+' : '-';
    return '$sign${_value(formatters, measure, change.abs())}';
  }
}
