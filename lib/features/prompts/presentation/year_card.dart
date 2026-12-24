import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/rows.dart';
import '../../../routing/routes.dart';
import '../data/moment_facts.dart';
import '../../../core/widgets/appear.dart';

/// Up to which day of January Start points at the year that ended.
const int kYearCardDays = 14;

/// The year Start points at on training day [today], when [seen] is the last
/// one whose overview was opened; null outside the first days of January and
/// once it was looked at.
int? yearForStart(DateTime today, {required int? seen}) {
  if (today.month != DateTime.january || today.day > kYearCardDays) return null;
  final year = today.year - 1;
  return seen != null && seen >= year ? null : year;
}

final _yearTotalsProvider = FutureProvider.autoDispose
    .family<MonthNumbers, int>(
      (ref, year) => monthNumbers(
        ref.watch(databaseProvider),
        DateTime(year),
        DateTime(year + 1),
        health: false,
      ),
    );

/// The year on Start with its totals; null where there is no card.
final yearOnStartProvider =
    Provider.autoDispose<({int year, MonthNumbers totals})?>((ref) {
      final settings = ref.watch(settingsProvider).value;
      if (settings == null) return null;
      final year = yearForStart(
        ref.watch(currentDayProvider),
        seen: settings.yearSeen,
      );
      if (year == null) return null;
      final totals = ref.watch(_yearTotalsProvider(year)).value;
      return totals == null || totals.workouts == 0
          ? null
          : (year: year, totals: totals);
    });

/// `Je jaar 2026`, on Start in the first days of January, until you opened
/// it. Nothing at all otherwise, or without a workout in that year.
class YearCard extends ConsumerWidget {
  const YearCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = ref.watch(yearOnStartProvider);
    if (shown == null) return const Reveal(child: null);
    final (:year, :totals) = shown;

    final workouts = Formatters.amount(
      totals.workouts,
      'training',
      'trainingen',
    );
    return Reveal(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.sm,
        ),
        child: AppCard(
          padding: EdgeInsets.zero,
          child: LooseRow(
            inset: kCardInset,
            title: 'Je jaar $year',
            subtitle: totals.records == 0
                ? workouts
                : '$workouts en '
                      '${Formatters.amount(totals.records, 'record', 'records')}',
            trailing: const RowArrow(),
            onTap: () => context.push(Routes.yearReviewOf(year)),
          ),
        ),
      ),
    );
  }
}
