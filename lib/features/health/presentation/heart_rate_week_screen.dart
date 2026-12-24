import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/week_navigator.dart';
import 'health_providers.dart';
import 'workout_heart_row.dart';
import '../../../core/widgets/appear.dart';

/// Every session, a week at a time, with the heart rate a watch measured
/// during it.
class HeartRateWeekScreen extends StatelessWidget {
  const HeartRateWeekScreen({super.key, this.now});

  /// Fixed in tests; the real clock otherwise.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Hartslag')),
      body: WeekPager(
        now: now,
        needs: (ref, start) => [ref.watch(workoutsInWeekProvider(start))],
        builder: (context, start, end) => _Workouts(start: start),
      ),
    );
  }
}

class _Workouts extends ConsumerWidget {
  const _Workouts({required this.start});

  final DateTime start;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final workouts = ref.watch(workoutsInWeekProvider(start)).value;

    if (workouts == null) {
      return const PageLoading();
    }
    if (workouts.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Text(
            'Geen trainingen in deze week.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final measured = [
      for (final w in workouts)
        if (w.avgHeartRate != null) w,
    ];

    final highest = measured.isEmpty
        ? null
        : measured
              .map((w) => w.maxHeartRate ?? w.avgHeartRate!)
              .reduce((a, b) => a > b ? a : b);

    return ListView(
      padding: EdgeInsets.only(
        bottom: 32 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        OpeningSentence(
          measured.isEmpty
              ? 'Geen hartslag gemeten tijdens je trainingen'
              : 'Gemiddeld ${(measured.fold<int>(0, (sum, w) => sum + w.avgHeartRate!) / measured.length).round()} tijdens je trainingen',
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
              if (highest != null)
                StatTile(value: '$highest', label: 'Hoogste'),
              StatTile(
                value: '${workouts.length}',
                label: workouts.length == 1 ? 'Training' : 'Trainingen',
              ),
            ],
          ),
        ),
        CardRows(
          children: [
            for (final workout in workouts) WorkoutHeartRow(workout: workout),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            kPageInset,
            AppSpacing.md,
            kPageInset,
            0,
          ),
          child: Text(
            measured.isEmpty
                ? 'Draag je horloge tijdens een training in FitLog; bij het '
                      'volgende ophalen staat de hartslag erbij.'
                : 'Slagen per minuut, gemeten door je horloge.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
