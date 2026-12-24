import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/calc/calendar.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/week_navigator.dart';
import '../../../routing/routes.dart';
import '../../health/presentation/health_providers.dart';
import '../../health/presentation/steps_week_screen.dart';
import '../../nutrition/domain/nutrition_format.dart';
import '../../nutrition/presentation/nutrition_providers.dart';
import '../../prompts/presentation/year_card.dart';
import '../../supplements/presentation/supplement_providers.dart';

/// The rest of your day under what today is for: what you ate, what you
/// still take and how far you walked. Each only for who uses it.
class StartRows extends ConsumerWidget {
  const StartRows({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final supplements = ref.watch(supplementsProvider).value ?? const [];
    return RowList(
      // The card of the year is an edge of its own.
      lineAbove: ref.watch(yearOnStartProvider) == null,
      children: [
        if (ref.watch(nutritionEnabledProvider)) const _NutritionRow(),
        if (supplements.isNotEmpty) const _SupplementsRow(),
        if (ref.watch(healthConnectEnabledProvider)) const _StepsRow(),
      ],
    );
  }
}

class _NutritionRow extends ConsumerWidget {
  const _NutritionRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totals = ref.watch(
      dayTotalsProvider(ref.watch(nutritionTodayProvider)),
    );
    final target = ref.watch(nutritionTargetsProvider).kcal;
    final left = target == null ? null : target - totals.kcal;
    return LooseRow(
      title: 'Voeding',
      subtitle: totals.entries == 0
          ? 'Nog niets vandaag'
          : left == null
          ? '${macroLabel(totals.protein)} eiwit'
          : left.round() == 0
          ? 'Precies je doel'
          : left > 0
          ? 'Nog ${kcalLabel(left)}'
          : '${kcalLabel(-left)} boven je doel',
      value: kcalLabel(totals.kcal),
      tooltip: 'Toont je voeding',
      onTap: () => context.push(Routes.nutrition),
    );
  }
}

class _SupplementsRow extends ConsumerWidget {
  const _SupplementsRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(todayDosesProvider).value ?? const [];
    final doses = [for (final group in groups) ...group.doses];
    final open = {
      for (final dose in doses)
        if (!dose.settled) dose.supplement.name,
    }.toList();
    return LooseRow(
      title: 'Supplementen',
      subtitle: doses.isEmpty
          ? 'Vandaag niets te nemen'
          : open.isEmpty
          ? 'Alles afgevinkt'
          : 'Nog ${_names(open)}',
      value: doses.isEmpty
          ? null
          : '${doses.where((d) => d.taken).length} van ${doses.length}',
      tooltip: 'Toont je supplementen, om af te vinken',
      onTap: () => context.push(Routes.supplements),
    );
  }

  static String _names(List<String> names) => switch (names) {
    [final one] => _inSentence(one),
    [final one, final two] => '${_inSentence(one)} en ${_inSentence(two)}',
    [final first, ...final others] =>
      '${_inSentence(first)} en ${others.length} andere',
    [] => '',
  };

  /// `Magnesium` as it reads in a sentence. A name with more capitals or a
  /// number in it (`D3`, `EAA`) stays as you wrote it.
  static String _inSentence(String name) {
    if (name.isEmpty) return name;
    final rest = name.substring(1);
    return rest != rest.toLowerCase() || rest.contains(RegExp('[0-9]'))
        ? name
        : name.toLowerCase();
  }
}

class _StepsRow extends ConsumerWidget {
  const _StepsRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final read = ref.watch(stepsInWeekProvider(weekStartOf(now)));
    // Nothing is said about a week that is not read yet.
    final known = read.hasValue || read.hasError;
    final week = read.value ?? const [];
    int? today;
    final counted = <int>[];
    for (final row in week) {
      final steps = row.steps;
      if (steps == null) continue;
      counted.add(steps);
      if (calendarDays(DateTime.fromMillisecondsSinceEpoch(row.day), now) ==
          0) {
        today = steps;
      }
    }
    final average = counted.isEmpty
        ? null
        : counted.reduce((a, b) => a + b) ~/ counted.length;
    return LooseRow(
      title: 'Stappen',
      subtitle: !known
          ? ' '
          : average == null
          ? 'Nog niets deze week'
          : 'Gemiddeld ${formatSteps(average)} deze week',
      value: today != null
          ? formatSteps(today)
          : known
          ? '-'
          : '',
      tooltip: 'Toont je stappen per week',
      onTap: () => context.push(Routes.stepsWeeks),
    );
  }
}
