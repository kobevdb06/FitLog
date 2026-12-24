import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/database.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/rows.dart';
import '../../../routing/routes.dart';
import '../domain/supplement.dart';
import 'supplement_providers.dart';
import '../../../core/widgets/appear.dart';
import '../../../core/theme/app_motion.dart';

/// One supplement followed up: the last thirty days, how faithfully, how
/// long the stock lasts, and when you took it (DECISIONS 316).
class SupplementDetailScreen extends ConsumerWidget {
  const SupplementDetailScreen({super.key, required this.supplementId});

  final String supplementId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(supplementProvider(supplementId));
    final supplement = async.value;
    return Scaffold(
      appBar: AppBar(
        title: Text(supplement?.name ?? 'Supplement'),
        actions: [
          if (supplement != null) ...[
            IconButton(
              tooltip: 'Bewerken',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () =>
                  context.push(Routes.supplementEdit(supplementId)),
            ),
            PopupMenuButton<String>(
              popUpAnimationStyle: AppMotion.popup,
              onSelected: (value) => _menu(context, ref, supplement, value),
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'pause',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      supplement.row.paused
                          ? Icons.play_arrow_outlined
                          : Icons.pause_outlined,
                    ),
                    title: Text(
                      supplement.row.paused ? 'Weer nemen' : 'Pauzeren',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
      body: Arriving(
        child: async.when(
          skipLoadingOnReload: true,
          loading: () => const PageLoading(),
          error: (error, _) => ErrorState(
            error: error,
            onRetry: () => ref.invalidate(supplementProvider(supplementId)),
          ),
          data: (supplement) => supplement == null
              ? const EmptyState(
                  icon: Icons.help_outline,
                  title: 'Supplement niet gevonden',
                  message: 'Het bestaat niet meer.',
                )
              : _Body(supplement: supplement),
        ),
      ),
    );
  }

  Future<void> _menu(
    BuildContext context,
    WidgetRef ref,
    Supplement supplement,
    String value,
  ) async {
    if (value == 'pause') {
      await ref
          .read(supplementActionsProvider)
          .setPaused(supplement.id, paused: !supplement.row.paused);
    }
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.supplement});

  final Supplement supplement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final note = supplement.row.note;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.xxl,
      ),
      children: [
        Loose(
          child: Text(
            [
              supplement.summary,
              if (supplement.row.lastDay case final last?)
                'tot ${_date(dayOf(last))}',
            ].join(', '),
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          ),
        ),
        Reveal(
          child: supplement.row.paused
              ? Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.md),
                  child: InfoBanner(
                    icon: Icons.pause_circle_outline,
                    message:
                        'Gepauzeerd. Het staat niet bij Vandaag en er komt geen '
                        'melding, tot je het weer neemt.',
                  ),
                )
              : null,
        ),
        if (note != null && note.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Loose(child: Text(note, style: theme.textTheme.bodyMedium)),
          ),
        const SectionHeader(
          'Laatste 30 dagen',
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xl,
            AppSpacing.md,
            AppSpacing.sm,
          ),
        ),
        _FaithCard(supplement: supplement),
        const SectionHeader(
          'Voorraad',
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xl,
            AppSpacing.md,
            AppSpacing.sm,
          ),
        ),
        _StockCard(supplement: supplement),
        const SectionHeader(
          'Geschiedenis',
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xl,
            AppSpacing.md,
            AppSpacing.sm,
          ),
        ),
        _History(supplement: supplement),
      ],
    );
  }
}

/// The thirty days as dots, how many with every dose taken, and the streak.
class _FaithCard extends ConsumerWidget {
  const _FaithCard({required this.supplement});

  final Supplement supplement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final faith = ref.watch(faithfulnessProvider(supplement.id)).value;
    if (faith == null) return const SizedBox(height: 120);
    final percent = faith.percent;
    final today = dayKey(ref.watch(currentDayProvider));

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            percent == null
                ? 'Nog niets te tellen'
                : '${faith.taken} van ${faith.counted} dagen, $percent%',
            style: theme.textTheme.titleLarge,
          ),
          Text(
            faith.streak == 0
                ? 'Geen reeks op dit moment'
                : faith.streak == 1
                ? '1 dag op rij'
                : '${faith.streak} dagen op rij',
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: AppSpacing.md),
          Semantics(
            label:
                'Laatste 30 dagen: ${faith.taken} genomen, '
                '${faith.states.where((s) => s == DayState.skipped).length} '
                'overgeslagen, '
                '${faith.states.where((s) => s == DayState.missed).length} '
                'niet genomen',
            child: ExcludeSemantics(
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (i, state) in faith.states.indexed)
                    Tooltip(
                      message: _dayLabel(
                        addDays(today, i - faith.states.length + 1),
                        state,
                      ),
                      child: _Dot(state: state),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            children: const [
              _Legend(state: DayState.taken, label: 'genomen'),
              _Legend(state: DayState.skipped, label: 'overgeslagen'),
              _Legend(state: DayState.missed, label: 'niet genomen'),
              _Legend(state: DayState.none, label: 'niets te nemen'),
            ],
          ),
        ],
      ),
    );
  }

  static String _dayLabel(int day, DayState state) {
    final date = _date(dayOf(day));
    return switch (state) {
      DayState.taken => '$date: genomen',
      DayState.skipped => '$date: overgeslagen',
      DayState.missed => '$date: niet genomen',
      DayState.open => '$date: nog te nemen',
      DayState.none => '$date: niets te nemen',
    };
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.state, this.size = 18});

  final DayState state;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = AppColors.accentOf(context);
    final danger = AppColors.dangerOf(context);
    final outline = theme.colorScheme.outline;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: switch (state) {
          DayState.taken => accent,
          DayState.skipped => theme.colorScheme.onSurfaceVariant.withValues(
            alpha: 0.35,
          ),
          _ => null,
        },
        border: switch (state) {
          DayState.missed => Border.all(color: danger, width: 1.5),
          DayState.open => Border.all(color: accent, width: 1.5),
          DayState.none => Border.all(color: outline),
          _ => null,
        },
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.state, required this.label});

  final DayState state;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Dot(state: state, size: 10),
        const SizedBox(width: AppSpacing.xs),
        Flexible(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

/// What is left, how many days that is, and when it runs out.
class _StockCard extends ConsumerWidget {
  const _StockCard({required this.supplement});

  final Supplement supplement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final stock = supplement.row.stock;
    final perWeek = ref.watch(workoutsPerWeekProvider).value ?? 0;
    final left = daysLeft(supplement, workoutsPerWeek: perWeek);
    final today = ref.watch(currentDayProvider);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Swap(
            shown: stock == null,
            child: stock == null
                ? Text(
                    'Je houdt geen voorraad bij. Vul in wat je in huis hebt, en '
                    'FitLog zegt wanneer het bijna op is.',
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        left == null
                            ? 'Nog ${supplement.unit.amount(stock)}'
                            : 'Nog ${supplement.unit.amount(stock)}, '
                                  '${left == 1 ? '1 dag' : '$left dagen'}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: left != null && left <= kLowStockDays
                              ? AppColors.recordOf(context)
                              : null,
                        ),
                      ),
                      if (left != null)
                        Text(
                          'Op rond ${_date(DateTime(today.year, today.month, today.day + left))}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: muted,
                          ),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _restock(context, ref),
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              icon: Icon(stock == null ? Icons.add : Icons.refresh),
              label: Text(stock == null ? 'Voorraad invullen' : 'Bijgekocht'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _restock(BuildContext context, WidgetRef ref) async {
    final text = await promptForText(
      context,
      title: 'Hoeveel heb je nu? (${supplement.unit.many})',
      initialValue: supplement.row.stock == null
          ? null
          : formatSupplementNumber(supplement.row.stock!),
      confirmLabel: 'Opslaan',
      problem: (value) => parseSupplementNumber(value) == null
          ? 'Dat is geen getal boven nul'
          : null,
    );
    if (text == null) return;
    final stock = parseSupplementNumber(text);
    if (stock == null) return;
    await ref.read(supplementActionsProvider).restock(supplement.id, stock);
  }
}

/// When you took it, the most recent first, and the days you did not.
class _History extends ConsumerWidget {
  const _History({required this.supplement});

  final Supplement supplement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final intakes =
        ref.watch(supplementHistoryProvider(supplement.id)).value ??
        const <SupplementIntakeRow>[];
    final faith = ref.watch(faithfulnessProvider(supplement.id)).value;
    final today = dayKey(ref.watch(currentDayProvider));

    // The intakes, and the days of the last thirty that had nothing at all.
    final entries = <(int, String, bool)>[
      for (final intake in intakes)
        (
          intake.day,
          intake.takenAt == null
              ? 'overgeslagen'
              : '${_clock(intake.takenAt!)}, ${supplement.unit.amount(intake.amount)}',
          intake.takenAt == null,
        ),
      if (faith != null)
        for (final (i, state) in faith.states.indexed)
          if (state == DayState.missed &&
              !intakes.any(
                (x) => x.day == addDays(today, i - faith.states.length + 1),
              ))
            (addDays(today, i - faith.states.length + 1), 'niet genomen', true),
    ]..sort((a, b) => b.$1.compareTo(a.$1));

    if (entries.isEmpty) {
      return Loose(
        child: Text(
          'Nog niets afgevinkt.',
          style: theme.textTheme.bodyMedium?.copyWith(color: muted),
        ),
      );
    }
    final shown = entries.take(30).toList();
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        children: [
          for (final (day, text, off) in shown)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Row(
                children: [
                  Expanded(child: Text(_dayName(day, today))),
                  Text(
                    text,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: off
                          ? (text == 'niet genomen'
                                ? AppColors.dangerOf(context)
                                : muted)
                          : muted,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static String _dayName(int day, int today) {
    if (day == today) return 'Vandaag';
    if (day == addDays(today, -1)) return 'Gisteren';
    const weekdays = ['ma', 'di', 'wo', 'do', 'vr', 'za', 'zo'];
    final date = dayOf(day);
    return '${weekdays[date.weekday - 1]} ${_date(date)}';
  }

  static String _clock(int millis) {
    final at = DateTime.fromMillisecondsSinceEpoch(millis);
    return clockLabel(at.hour * 60 + at.minute);
  }
}

String _date(DateTime day) {
  const months = [
    'jan',
    'feb',
    'mrt',
    'apr',
    'mei',
    'jun',
    'jul',
    'aug',
    'sep',
    'okt',
    'nov',
    'dec',
  ];
  return '${day.day} ${months[day.month - 1]}';
}
