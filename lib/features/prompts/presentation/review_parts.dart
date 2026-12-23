import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/muscle_bars.dart';
import '../../../core/widgets/rows.dart';
import '../../progress/presentation/sleep_section.dart';
import '../data/moment_facts.dart';

/// What the month and the year show the same way.

/// The working sets per muscle, next to those of [previous] where there is
/// something to hold them against. Nothing without a set.
class MuscleCard extends StatelessWidget {
  const MuscleCard(this.numbers, {super.key, this.previous, this.against = ''});

  final MonthNumbers numbers;
  final MonthNumbers? previous;

  /// What [previous] is: `oktober`, `2025`.
  final String against;

  @override
  Widget build(BuildContext context) {
    if (numbers.muscles.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        0,
      ),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(
              'Sets per spiergroep',
              padding: EdgeInsets.only(bottom: AppSpacing.sm),
            ),
            MuscleBars(
              gap: AppSpacing.sm,
              bars: [
                for (final MapEntry(key: muscle, value: sets)
                    in numbers.muscles.entries)
                  MuscleBar(
                    muscle: muscle,
                    value: sets.toDouble(),
                    label: '$sets',
                    difference: switch (previous) {
                      final before? => _difference(
                        sets - (before.muscles[muscle] ?? 0),
                      ),
                      null => null,
                    },
                  ),
              ],
            ),
            if (previous != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Rechts het verschil met $against.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _difference(int sets) => sets == 0
      ? 'gelijk'
      : sets > 0
      ? '+$sets'
      : '−${-sets}';
}

/// What you weighed from the first day to the last, and the average night.
class BodySection extends ConsumerWidget {
  const BodySection(this.numbers, {super.key, this.sleepNote});

  final MonthNumbers numbers;
  final String? sleepNote;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formatters = ref.watch(formattersProvider);
    final first = numbers.weightFirst;
    final minutes = numbers.sleepMinutes;
    if (first == null && minutes == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('Lichaam'),
        RowList(
          children: [
            if (first != null) _weight(first, numbers.weightLast!, formatters),
            if (minutes != null)
              LooseRow(
                title: 'Slaap per nacht',
                subtitle: sleepNote,
                value: nightLength(Duration(minutes: minutes)),
              ),
          ],
        ),
      ],
    );
  }

  static Widget _weight(double first, double last, Formatters formatters) {
    // From what is shown: 79,4 to 80,1 is 0,7, whatever is behind it.
    final change = last - first;
    if (first == last) {
      return LooseRow(title: 'Gewicht', value: formatters.weight(first));
    }
    return LooseRow(
      title: 'Gewicht',
      subtitle:
          'Van ${formatters.weightValue(first)} naar '
          '${formatters.weight(last)}',
      value: '${change > 0 ? '+' : '−'}${formatters.weight(change.abs())}',
    );
  }
}
