import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/formatting/formatters.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../routing/routes.dart';
import 'today_providers.dart';

/// This week on one line: a full circle where you trained, an open one where
/// something is planned, and a line under today.
class StartDays extends ConsumerWidget {
  const StartDays({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(startWeekProvider);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md + 2),
      child: Row(
        children: [for (final day in days) Expanded(child: _Day(day: day))],
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({required this.day});

  final StartDay day;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colours = theme.colorScheme;
    final open = day.planned.isNotEmpty && !day.trained;
    final text = day.trained
        ? colours.onPrimary
        : open || day.isToday
        ? colours.onSurface
        : colours.onSurfaceVariant;
    final route = day.workouts.length == 1
        ? Routes.workoutDetail(day.workouts.single.id)
        : day.trained
        ? Routes.history
        : day.planned.isNotEmpty
        ? Routes.routineDetail(day.planned.first.id)
        : null;
    final label = [
      Formatters.capitalised(Formatters.weekdayDayMonth(day.date)),
      if (day.isToday) 'vandaag',
      if (day.trained)
        '${day.workouts.map((w) => w.name).join(' en ')} gedaan'
      else if (open)
        '${day.planned.map((r) => r.name).join(' en ')} gepland',
    ].join(', ');

    return Semantics(
      label: label,
      button: route != null,
      excludeSemantics: true,
      onTap: route == null ? null : () => context.push(route),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        onTap: route == null ? null : () => context.push(route),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  Formatters.weekdayShort(day.date.weekday),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 13,
                    fontWeight: day.isToday ? FontWeight.w600 : null,
                    color: day.isToday
                        ? colours.onSurface
                        : colours.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: day.trained ? colours.primary : null,
                  border: open
                      ? Border.all(color: AppColors.edgeOf(context), width: 1.5)
                      : null,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${day.date.day}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: text,
                      fontWeight: day.trained || day.isToday
                          ? FontWeight.w600
                          : null,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: 18,
                height: 3,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(2),
                  color: day.isToday ? colours.onSurface : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
