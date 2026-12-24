import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/formatting/formatters.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/rows.dart';
import '../../prompts/presentation/moment_answer_card.dart';
import '../../../routing/routes.dart';
import '../../chat/presentation/chat_providers.dart';
import '../../readiness/domain/training_check.dart';
import '../data/morning_reporter.dart';
import 'morning_providers.dart';
import '../../../core/widgets/appear.dart';

/// Today's report at the top of the recovery screen, or the button that makes
/// one - in words: the night and its score have their own line on Herstel,
/// and are not said twice.
class MorningReportCard extends ConsumerWidget {
  const MorningReportCard({super.key, this.now});

  /// Fixed in tests; the real clock otherwise.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final moment = now ?? DateTime.now();
    final reports = ref.watch(morningReportsProvider).value ?? const [];
    final state = ref.watch(morningControllerProvider);
    final today = DateTime(moment.year, moment.month, moment.day);
    final report = reports.isNotEmpty && reports.first.facts.day == today
        ? reports.first
        : null;

    final busy = state.busy
        ? const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : null;
    void make() => ref.read(morningControllerProvider.notifier).makeNow();

    return CardRows(
      children: [
        Padding(
          padding: const EdgeInsets.all(kCardInset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const CoachMark(),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      'Ochtendrapport',
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  if (report != null)
                    Text(
                      Formatters.time(report.createdAt),
                      style: _muted(context),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              if (report == null) ...[
                Text(
                  'Nog geen rapport van vandaag',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Align(
                  alignment: Alignment.centerLeft,
                  child: busy == null
                      ? OutlinedButton(
                          onPressed: make,
                          child: const Text('Rapport opstellen'),
                        )
                      : OutlinedButton.icon(
                          onPressed: null,
                          icon: busy,
                          label: const Text('Rapport opstellen'),
                        ),
                ),
              ] else ...[
                _TodayReport(report: report),
                const SizedBox(height: AppSpacing.xs),
                // Side by side where they fit, the one under the other where
                // they do not: on a narrow phone with large text the row ran
                // off the screen.
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      report.coachText != null
                          ? 'Door de coach'
                          : 'Door FitLog',
                      style: _muted(context),
                    ),
                    TextButton.icon(
                      onPressed: state.busy ? null : make,
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        foregroundColor: theme.colorScheme.onSurface,
                      ),
                      icon: busy,
                      label: const Text('Opnieuw opstellen'),
                    ),
                  ],
                ),
              ],
              Reveal(
                child: switch (state.error) {
                  final error? => Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: InfoBanner(
                      message: error,
                      icon: Icons.error_outline,
                      color: theme.colorScheme.error,
                    ),
                  ),
                  _ => null,
                },
              ),
            ],
          ),
        ),
        // Every report is on its own screen, a week at a time: this card
        // stays one report long however many mornings there have been.
        if (reports.isNotEmpty)
          CardLink(
            'Alle rapporten',
            onTap: () => context.push(Routes.reportWeeks),
          ),
      ],
    );
  }
}

TextStyle? _muted(BuildContext context) =>
    Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

/// One report on the screen that lists a week of them: the day, the score,
/// the words, what the check said that morning, and who wrote them.
class ReportBody extends ConsumerWidget {
  const ReportBody({super.key, required this.report});

  final MorningReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final facts = report.facts;
    final muted = _muted(context);
    final coachOn = ref.watch(coachEnabledProvider);
    final state = [
      if (facts.check case final check?)
        switch (check.verdict) {
          CheckVerdict.ready => 'klaar voor ${check.session}',
          CheckVerdict.note => '${check.session}: let op',
          CheckVerdict.wait => 'beter wachten met ${check.session}',
        },
      switch (facts.recovering.length) {
        0 => 'niets in herstel',
        1 => '1 spier in herstel',
        final n => '$n spieren in herstel',
      },
      if (facts.ready.isNotEmpty) '${facts.ready.length} hersteld',
    ].join(', ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    Formatters.longDayInList(report.createdAt),
                    style: theme.textTheme.titleSmall,
                  ),
                  Text(Formatters.time(report.createdAt), style: muted),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (facts.score case final score?)
                  Text('$score', style: rowValueStyle(context)),
                Text(
                  facts.score == null ? 'geen nacht' : 'slaapscore',
                  style: muted,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Text(report.text, style: theme.textTheme.bodyMedium),
        // The coach's words replace FitLog's own, and the coach may not have
        // been told what you ate: the line stays, in FitLog's words
        // (DECISIONS 325).
        if (report.coachText != null)
          Reveal(
            child: switch (report.facts.nutrition) {
              final n? => Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(n.sentence, style: theme.textTheme.bodyMedium),
              ),
              _ => null,
            },
          ),
        const SizedBox(height: AppSpacing.md),
        Text(Formatters.capitalised(state), style: muted),
        const SizedBox(height: AppSpacing.xs),
        Text(
          report.coachText != null
              ? 'Geschreven door de coach, uit de cijfers van FitLog.'
              : report.coachError ??
                    (coachOn
                        ? 'Opgesteld door FitLog.'
                        : 'Opgesteld door FitLog. Met de AI-coach aan schrijft '
                              'de coach het in zijn woorden.'),
          style: muted,
        ),
        Reveal(
          child: switch (report.importError) {
            final error? => Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                error,
                style: muted?.copyWith(color: theme.colorScheme.error),
              ),
            ),
            _ => null,
          },
        ),
      ],
    );
  }
}

/// Today's report on Herstel: what it says, and what went wrong with it.
class _TodayReport extends StatelessWidget {
  const _TodayReport({required this.report});

  final MorningReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = _muted(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(report.text, style: theme.textTheme.bodyMedium),
        if (report.coachError case final error?) Text(error, style: muted),
        Reveal(
          child: switch (report.importError) {
            final error? => Text(
              error,
              style: muted?.copyWith(color: theme.colorScheme.error),
            ),
            _ => null,
          },
        ),
      ],
    );
  }
}
