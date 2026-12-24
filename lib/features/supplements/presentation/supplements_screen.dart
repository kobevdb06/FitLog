import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/tick_box.dart';
import '../../../routing/routes.dart';
import '../domain/supplement.dart';
import 'supplement_providers.dart';
import '../../../core/widgets/appear.dart';

/// Your supplements: what is due today, to tick off, and every one you take
/// with how faithfully and for how long still (DECISIONS 314).
class SupplementsScreen extends ConsumerWidget {
  const SupplementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final supplements = ref.watch(supplementsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Supplementen'),
        actions: [
          if (supplements.value?.isNotEmpty ?? false)
            IconButton(
              tooltip: 'Supplement toevoegen',
              onPressed: () => context.push(Routes.supplementNew),
              icon: const Icon(Icons.add),
            ),
        ],
      ),
      body: Arriving(
        child: supplements.when(
          skipLoadingOnReload: true,
          loading: () => const PageLoading(),
          error: (error, _) => ErrorState(
            error: error,
            onRetry: () => ref.invalidate(supplementsProvider),
          ),
          data: (all) => all.isEmpty
              ? EmptyState(
                  icon: Icons.medication_outlined,
                  title: 'Houd je supplementen bij',
                  message:
                      'Wat je neemt, wanneer en hoeveel. FitLog herinnert je '
                      'eraan, en je vinkt af wat je nam.',
                  actionLabel: 'Supplement toevoegen',
                  onAction: () => context.push(Routes.supplementNew),
                )
              : _SupplementsList(all: all),
        ),
      ),
    );
  }
}

class _SupplementsList extends ConsumerWidget {
  const _SupplementsList({required this.all});

  final List<Supplement> all;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(todayDosesProvider).value ?? const [];
    final perWeek = ref.watch(workoutsPerWeekProvider).value ?? 0;
    final doses = [for (final g in groups) ...g.doses];
    final taken = doses.where((d) => d.taken).length;

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
      children: [
        SectionHeader(
          doses.isEmpty ? 'Vandaag' : 'Vandaag, $taken van ${doses.length}',
        ),
        if (groups.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: AppCard(
              child: Text(
                'Vandaag niets te nemen.',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        for (final group in groups)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: DoseGroupCard(group: group),
          ),
        const SectionHeader('Je supplementen'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, supplement) in all.indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  _SupplementTile(supplement: supplement, perWeek: perWeek),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// One supplement in the list: its dose and when, how faithfully, and how
/// long the stock lasts.
class _SupplementTile extends ConsumerWidget {
  const _SupplementTile({required this.supplement, required this.perWeek});

  final Supplement supplement;
  final double perWeek;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final faith = ref.watch(faithfulnessProvider(supplement.id)).value;
    final left = daysLeft(supplement, workoutsPerWeek: perWeek);
    final parts = [
      supplement.summary,
      if (supplement.row.paused) 'gepauzeerd',
      if (!supplement.row.paused)
        if (faith?.percent case final percent?) '$percent% genomen',
    ];
    return ListTile(
      title: Text(supplement.name),
      subtitle: Text(parts.join(', ')),
      trailing: left == null
          ? const RowArrow()
          : Text(
              'nog $left d',
              style: theme.textTheme.bodySmall?.copyWith(
                color: left <= kLowStockDays
                    ? AppColors.recordOf(context)
                    : theme.colorScheme.onSurfaceVariant,
                fontWeight: left <= kLowStockDays ? FontWeight.w600 : null,
              ),
            ),
      onTap: () => context.push(Routes.supplementDetail(supplement.id)),
    );
  }
}

/// The doses of one moment of today, under its heading.
class DoseGroupCard extends ConsumerWidget {
  const DoseGroupCard({super.key, required this.group});

  final DoseGroup group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final food = group.withFood;
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.xs,
              AppSpacing.lg,
              0,
            ),
            child: Text(
              food == WithFood.any
                  ? group.title
                  : '${group.title}, ${food.note}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          for (final dose in group.doses) DoseRow(dose: dose),
        ],
      ),
    );
  }
}

/// One dose to tick off: a tap on the circle takes it, or opens it again;
/// holding the row gives the rest - skipped, another hour, another amount.
class DoseRow extends ConsumerWidget {
  const DoseRow({super.key, required this.dose});

  final DueDose dose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final day = dayKey(ref.watch(currentDayProvider));
    final actions = ref.read(supplementActionsProvider);
    final unit = dose.supplement.unit;
    final amount = dose.intake?.amount ?? dose.moment.amount;
    final muted = theme.colorScheme.onSurfaceVariant;
    final status = dose.taken
        ? 'genomen om ${_clock(dose.intake!.takenAt!)}'
        : dose.skipped
        ? 'overgeslagen'
        : null;
    // Under the name rather than beside it: with large text on a narrow
    // phone there was no room for both.
    final line = [unit.amount(amount), ?status].join(', ');

    return InkWell(
      onLongPress: () => _more(context, ref, day),
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.xs,
          AppSpacing.sm,
          AppSpacing.xs,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    dose.supplement.name,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: dose.settled ? muted : null,
                      decoration: dose.skipped
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  Text(
                    line,
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: dose.settled
                  ? '${dose.supplement.name}: niet genomen'
                  : '${dose.supplement.name}: genomen',
              onPressed: () => actions.toggle(dose, day: day),
              icon: TickBox(done: dose.taken, skipped: dose.skipped),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _more(BuildContext context, WidgetRef ref, int day) async {
    final actions = ref.read(supplementActionsProvider);
    final choice = await showAppSheet<String>(
      context: context,
      title: dose.supplement.name,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.schedule),
            title: const Text('Genomen om een ander uur'),
            onTap: () => Navigator.of(context).pop('time'),
          ),
          ListTile(
            leading: const Icon(Icons.scale_outlined),
            title: const Text('Een andere hoeveelheid'),
            onTap: () => Navigator.of(context).pop('amount'),
          ),
          if (!dose.skipped)
            ListTile(
              leading: const Icon(Icons.remove_circle_outline),
              title: const Text('Overgeslagen'),
              subtitle: const Text('Bewust niet genomen'),
              onTap: () => Navigator.of(context).pop('skip'),
            ),
          if (dose.settled)
            ListTile(
              leading: const Icon(Icons.undo),
              title: const Text('Nog niet genomen'),
              onTap: () => Navigator.of(context).pop('clear'),
            ),
        ],
      ),
    );
    if (!context.mounted || choice == null) return;
    switch (choice) {
      case 'time':
        final now = TimeOfDay.now();
        final picked = await showDayTimePicker(
          context: context,
          initialTime: now,
          helpText: 'Wanneer nam je het?',
        );
        if (picked == null) return;
        final date = dayOf(day);
        // An hour before the day turns is on the calendar day after.
        final next = picked.hour < 4 ? 1 : 0;
        await actions.take(
          dose,
          day: day,
          at: DateTime(
            date.year,
            date.month,
            date.day + next,
            picked.hour,
            picked.minute,
          ),
        );
      case 'amount':
        final text = await promptForText(
          context,
          title: 'Hoeveel nam je? (${dose.supplement.unit.many})',
          initialValue: formatSupplementNumber(
            dose.intake?.amount ?? dose.moment.amount,
          ),
          confirmLabel: 'Genomen',
        );
        final amount = text == null ? null : parseSupplementNumber(text);
        if (amount == null) return;
        await actions.take(
          dose,
          day: day,
          at: dose.intake?.takenAt == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(dose.intake!.takenAt!),
          amount: amount,
        );
      case 'skip':
        await actions.skip(dose, day: day);
      case 'clear':
        await actions.clear(dose, day: day);
    }
  }

  static String _clock(int millis) {
    final at = DateTime.fromMillisecondsSinceEpoch(millis);
    return clockLabel(at.hour * 60 + at.minute);
  }
}
