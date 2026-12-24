import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/calc/schedule.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/rows.dart';
import '../../nutrition/domain/nutrition_format.dart';
import '../../nutrition/presentation/day_plan_providers.dart';
import '../../supplements/domain/supplement.dart';
import '../../supplements/presentation/supplement_providers.dart';
import '../../supplements/presentation/supplements_screen.dart';
import '../../../core/widgets/appear.dart';

/// On the summary of a workout: the protein since, with nutrition on, and
/// the supplements you take after one, to tick off where you already are
/// (DECISIONS 315). Nothing at all, no heading either, when there is neither.
class AfterWorkoutFood extends ConsumerWidget {
  const AfterWorkoutFood({
    super.key,
    required this.startedAt,
    required this.endedAt,
  });

  /// When the workout began and ended, in ms.
  final int startedAt;
  final int? endedAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ended = endedAt;
    final since = ended == null
        ? null
        : ref.watch(proteinSinceWorkoutProvider(startedAt, ended)).value;

    // Supplements only on the day of the workout itself.
    final day = trainingDay(DateTime.fromMillisecondsSinceEpoch(startedAt));
    final groups = day == ref.watch(currentDayProvider)
        ? ref.watch(todayDosesProvider).value ?? const <DoseGroup>[]
        : const <DoseGroup>[];
    final doses = groups.where((g) => g.afterWorkout).firstOrNull?.doses;

    if (since == null && doses == null) return const Reveal(child: null);
    return Reveal(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            since == null
                ? 'Supplementen'
                : doses == null
                ? 'Eten'
                : 'Eten en supplementen',
            padding: const EdgeInsets.fromLTRB(
              kPageInset,
              AppSpacing.xl,
              kPageInset,
              AppSpacing.sm,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: AppCard(
              padding: EdgeInsets.zero,
              child: RowList(
                inset: AppSpacing.lg,
                children: [
                  if (since != null)
                    LooseRow(
                      title: 'Eiwit',
                      subtitle: 'Sinds je training',
                      inset: AppSpacing.lg,
                      // A lower bound is rounded down, so it never says more
                      // than is known.
                      value: since.missing > 0
                          ? '≥ ${gramsNumber(since.protein.floorToDouble())} g'
                          : '${gramsNumber(since.protein)} g',
                    ),
                  for (final dose in doses ?? const <DueDose>[])
                    DoseRow(dose: dose),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
