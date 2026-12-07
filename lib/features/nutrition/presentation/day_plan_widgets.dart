import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/db/database.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../data/day_plan.dart';
import '../domain/nutrition_format.dart';
import 'day_plan_providers.dart';

final NumberFormat _kg = NumberFormat('0.0', 'nl');

/// The weekly proposal to adjust the kcal target, at the top of today
/// (DECISIONS 330).
class AdaptCard extends ConsumerStatefulWidget {
  const AdaptCard({super.key});

  @override
  ConsumerState<AdaptCard> createState() => _AdaptCardState();
}

class _AdaptCardState extends ConsumerState<AdaptCard> {
  /// One answer at a time: a second tap waits for the first (DECISIONS 330).
  bool _busy = false;

  Future<void> _answer(
    Future<void> Function(AppDatabase db, DateTime now) action,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action(ref.read(databaseProvider), DateTime.now());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(adaptProposalProvider).value;
    if (p == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final trend = p.kgPerWeek.abs() < 0.05
        ? 'bleef je gewicht gelijk'
        : 'kwam je ${_kg.format(p.kgPerWeek.abs())} kg per week '
              '${p.kgPerWeek > 0 ? 'aan' : 'af'}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        0,
      ),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Doel bijstellen?', style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'De laatste 3 weken $trend bij gemiddeld '
              '${kcalLabel(p.averageKcal)}. Je verbruik ligt rond '
              '${kcalLabel(p.useKcal)}. Doel bijstellen naar '
              '${kcalLabel(p.kcal)}?',
            ),
            if (p.floored) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Dat is de ondergrens van FitLog: lager rekent het niet. '
                'Praat bij twijfel met een arts of diëtist.',
                style: theme.textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Een schatting uit wat je logde en woog.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: AppSpacing.sm,
              children: [
                TextButton(
                  onPressed: _busy ? null : () => _answer(dismissProposal),
                  child: const Text('Niet nu'),
                ),
                FilledButton(
                  onPressed: _busy ? null : () => _answer(acceptProposal),
                  child: const Text('Overnemen'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// *Trainingsdag: +200 kcal* or *Rustdag: −150 kcal* (DECISIONS 331).
class ShiftLabel extends ConsumerWidget {
  const ShiftLabel({super.key, required this.day});

  final int day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shift = ref.watch(dayShiftProvider(day)).value ?? 0;
    if (shift == 0) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Chip(
      avatar: Icon(
        shift > 0 ? Icons.fitness_center : Icons.self_improvement,
        size: 18,
      ),
      label: Text(
        shift > 0
            ? 'Trainingsdag: +${kcalLabel(shift)}'
            : 'Rustdag: −${kcalLabel(-shift)}',
      ),
      labelStyle: theme.textTheme.bodyMedium,
      visualDensity: VisualDensity.compact,
    );
  }
}

/// The water of a day: how much, a bar against the target, and a glass
/// more or less (DECISIONS 332).
class WaterRow extends ConsumerWidget {
  const WaterRow({super.key, required this.day});

  final int day;

  static const int glass = 250;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ml = ref.watch(dayWaterProvider(day)).value ?? 0;
    final target = ref.watch(settingsProvider).value?.waterTargetMl;
    final db = ref.watch(databaseProvider);
    final water = theme.brightness == Brightness.light
        ? const Color(0xFF00838F)
        : const Color(0xFF4DD0E1);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          Icon(Icons.water_drop_outlined, color: water),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  target == null || target <= 0
                      ? 'Water: ${_ml(ml)}'
                      : 'Water: ${_ml(ml)} / ${_ml(target)}',
                  style: theme.textTheme.bodyLarge,
                ),
                if (target != null && target > 0) ...[
                  const SizedBox(height: AppSpacing.xs),
                  LinearProgressIndicator(
                    value: (ml / target).clamp(0.0, 1.0),
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                    color: water,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.remove),
            tooltip: 'Water: $glass ml minder',
            onPressed: ml <= 0 ? null : () => addWater(db, day, -glass),
          ),
          IconButton.filledTonal(
            icon: const Icon(Icons.add),
            tooltip: 'Water: $glass ml erbij',
            onPressed: () => addWater(db, day, glass),
          ),
        ],
      ),
    );
  }
}

String _ml(int ml) =>
    ml >= 1000 ? '${NumberFormat('0.##', 'nl').format(ml / 1000)} l' : '$ml ml';

/// *Sinds je workout: 12 g eiwit*, on a workout's summary with nutrition on
/// (DECISIONS 331).
class ProteinSinceWorkout extends ConsumerWidget {
  const ProteinSinceWorkout({
    super.key,
    required this.startedAt,
    required this.endedAt,
  });

  /// When the workout began and ended, in ms.
  final int startedAt;
  final int endedAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final since = ref
        .watch(proteinSinceWorkoutProvider(startedAt, endedAt))
        .value;
    if (since == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    // A lower bound is rounded down, so it never says more than is known.
    final grams = since.missing > 0
        ? gramsNumber(since.protein.floorToDouble())
        : gramsNumber(since.protein);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Row(
        children: [
          Icon(Icons.egg_alt_outlined, color: theme.colorScheme.primary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Sinds je workout: ${since.missing > 0 ? '≥ ' : ''}$grams g '
              'eiwit',
              style: theme.textTheme.bodyLarge,
            ),
          ),
        ],
      ),
    );
  }
}
