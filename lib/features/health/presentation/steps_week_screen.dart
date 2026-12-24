import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/db/database.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/week_navigator.dart';
import 'health_providers.dart';
import '../../../core/widgets/appear.dart';

/// `8.432`: steps with the thousands apart, the Dutch way.
String formatSteps(int steps) =>
    NumberFormat.decimalPattern('nl').format(steps);

/// The steps of every day, a week at a time.
class StepsWeekScreen extends StatelessWidget {
  const StepsWeekScreen({super.key, this.now});

  /// Fixed in tests; the real clock otherwise.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Stappen')),
      body: WeekPager(
        now: now,
        needs: (ref, start) => [ref.watch(stepsInWeekProvider(start))],
        builder: (context, start, end) =>
            _Steps(start: start, now: now ?? DateTime.now()),
      ),
    );
  }
}

class _Steps extends ConsumerWidget {
  const _Steps({required this.start, required this.now});

  final DateTime start;
  final DateTime now;

  static const _days = ['ma', 'di', 'wo', 'do', 'vr', 'za', 'zo'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final rows = ref.watch(stepsInWeekProvider(start)).value;
    if (rows == null) {
      return const PageLoading();
    }

    final byDay = <int, int>{
      for (final DailyVitalsRow row in rows)
        DateTime.fromMillisecondsSinceEpoch(row.day).weekday: ?row.steps,
    };
    final counted = byDay.values.toList();
    final total = counted.fold<int>(0, (sum, s) => sum + s);
    final best = counted.isEmpty ? 0 : counted.reduce((a, b) => a > b ? a : b);
    final today = DateTime(now.year, now.month, now.day);

    if (counted.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Text(
            'Geen stappen in deze week.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        OpeningSentence(
          'Gemiddeld ${formatSteps((total / counted.length).round())} '
          'stappen per dag',
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            kPageInset,
            AppSpacing.sm,
            kPageInset,
            AppSpacing.lg,
          ),
          child: StatRow(
            children: [
              StatTile(value: formatSteps(total), label: 'In deze week'),
              StatTile(value: formatSteps(best), label: 'Beste dag'),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: AppCard(
            child: DayBars(
              height: 120,
              values: [for (var d = 1; d <= 7; d++) byDay[d]?.toDouble()],
              labels: _days,
              current: weekStartOf(today) == start ? today.weekday - 1 : null,
              say: (v) => '${formatSteps(v.round())} stappen',
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        RowList(
          children: [
            for (var d = 7; d >= 1; d--)
              if (DateTime(start.year, start.month, start.day + d - 1)
                  case final day when !day.isAfter(today))
                LooseRow(
                  title: Formatters.capitalised(
                    DateFormat('EEEE d MMMM', 'nl').format(day),
                  ),
                  value: byDay[d] == null ? '-' : formatSteps(byDay[d]!),
                ),
          ],
        ),
      ],
    );
  }
}
