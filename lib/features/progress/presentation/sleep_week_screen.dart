import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/week_navigator.dart';
import '../../../core/widgets/rows.dart';
import 'recovery_providers.dart';
import 'sleep_section.dart';
import 'sleep_stages_bar.dart';
import '../../../core/widgets/appear.dart';

/// Every night, a week at a time: when, how long, the score, the stages and
/// where it came from - and the way to correct one.
class SleepWeekScreen extends StatelessWidget {
  const SleepWeekScreen({super.key, this.now});

  /// Fixed in tests; the real clock otherwise.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Slaap')),
      body: WeekPager(
        now: now,
        needs: (ref, start) => [
          ref.watch(nightsInWeekProvider(start)),
          ref.watch(vitalsForWeekProvider(start)),
        ],
        builder: (context, start, end) => _Nights(start: start),
      ),
    );
  }
}

class _Nights extends ConsumerWidget {
  const _Nights({required this.start});

  final DateTime start;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final nights = ref.watch(nightsInWeekProvider(start)).value;
    final vitals = ref.watch(vitalsForWeekProvider(start)).value ?? const [];

    if (nights == null) {
      return const PageLoading();
    }
    if (nights.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Text(
            'Geen nachten in deze week.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final minutes = nights.fold<int>(
      0,
      (sum, n) => sum + (n.wokeAt - n.fellAsleepAt) ~/ 60000,
    );
    final scores = [for (final n in nights) nightScore(n, vitals).value];

    final average = (scores.reduce((a, b) => a + b) / scores.length).round();
    final stages = {
      for (final n in nights)
        for (final (stage, _) in stagesOf(n)) stage,
    };
    final fromWatch = nights.any((n) => n.source != null);

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        OpeningSentence(
          'Je sliep gemiddeld ${stageLength(minutes ~/ nights.length)}',
          more:
              'Gemiddelde slaapscore $average, over '
              '${nights.length == 1 ? '1 nacht' : '${nights.length} nachten'}.',
        ),
        const SizedBox(height: AppSpacing.sm),
        if (stages.isNotEmpty) ...[
          SleepStagesLegend(stages: stages),
          const SizedBox(height: AppSpacing.md),
        ],
        CardRows(
          children: [
            for (final night in nights)
              NightRow(
                row: night,
                score: nightScore(night, vitals),
                onTap: () => editNight(
                  context,
                  ref,
                  wakeDay: DateTime.fromMillisecondsSinceEpoch(night.wokeAt),
                  existing: night,
                ),
              ),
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
            [
              if (fromWatch) 'Van je horloge, via Health Connect.',
              'Tik op een nacht om ze aan te passen.',
            ].join(' '),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
