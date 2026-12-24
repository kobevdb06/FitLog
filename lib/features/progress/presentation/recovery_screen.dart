import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/calc/calendar.dart';
import '../../../core/calc/recovery.dart';
import '../../../core/db/enums.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/widgets/rows.dart';
import '../../morning/presentation/morning_report_card.dart';
import '../../readiness/presentation/check_providers.dart';
import '../../readiness/presentation/check_sheet.dart';
import 'alcohol_section.dart';
import 'recovery_providers.dart';
import 'recovery_view.dart';
import 'sleep_section.dart';
import '../../../core/widgets/appear.dart';

/// Herstel: today. Whether the next session can go and this morning's
/// report, last night in a line, and how far each muscle is - a tap on one
/// says how it feels.
///
/// Gezondheid is the other half: the last 30 days. A night is said once
/// here, its trend there. What this screen is and how far to trust it is
/// behind the i in the bar, not in front of everything every time.
class RecoveryScreen extends ConsumerWidget {
  const RecoveryScreen({super.key});

  /// A muscle is worth asking about for as long as any session could still
  /// be keeping it busy.
  static const Duration askFor = Duration(hours: 96);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final estimates = ref.watch(recoveryEstimatesProvider).value ?? const [];
    final now = DateTime.now();
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    final recent = [
      for (final estimate in estimates)
        if (!estimate.isReadyAt(now) ||
            now.difference(estimate.trainedAt) < askFor)
          estimate,
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Herstel'),
        actions: [
          IconButton(
            tooltip: 'Over Herstel',
            onPressed: () => _about(context),
            icon: const Icon(Icons.info_outline),
          ),
        ],
      ),
      // A column that is always built, not a list that builds what is in
      // view: scrolled down the muscles, the card at the top let go of
      // today's report, came back without it while it loaded again, and the
      // page jumped on the way back up. A few cards are no list to save work
      // on.
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Verdict(estimates: estimates, now: now),
            const SizedBox(height: AppSpacing.sm),
            const MorningReportCard(),
            const SectionHeader('Per spiergroep'),
            Swap(
              shown: recent.isEmpty,
              child: recent.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: kPageInset,
                      ),
                      child: Text(
                        estimates.isEmpty
                            ? 'Nog niets om te herstellen. Na je eerste workout '
                                  'staat hier per spiergroep hoe ver je bent.'
                            : 'Alles hersteld volgens je logboek.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CardRows(
                          children: [
                            for (final (i, estimate) in recent.indexed)
                              _MuscleRow(
                                estimate: estimate,
                                now: now,
                                onTap: () => _showMuscles(context, [
                                  for (final e in recent) e.muscle,
                                ], i),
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
                            'Tik op een spier om te zeggen hoe ze voelt.',
                            style: muted,
                          ),
                        ),
                      ],
                    ),
            ),
            const SectionHeader('Afgelopen nacht'),
            const SleepSection(),
            // Only for whoever asked for it: a drinks counter is not
            // something to put in front of everyone who opens a training log.
            if (ref.watch(settingsProvider).value?.trackAlcohol ?? false) ...[
              const SectionHeader('Alcohol'),
              const AlcoholSection(),
            ],
          ],
        ),
      ),
    );
  }

  /// What Herstel is, and how far to trust it: said once, on request.
  Future<void> _about(BuildContext context) => showAppSheet<void>(
    context: context,
    title: 'Over Herstel',
    builder: (context) => const Padding(
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Hoe lang elke spiergroep nog nodig heeft, leidt FitLog af uit je '
            'logboek: hoe zwaar een sessie was tegenover wat je gewoon bent, '
            'en hoe je ze beoordeelde. Hoe je spieren voelen, is het enige '
            'wat het echt meet: tik op een spier om het te zeggen, en na een '
            'paar keer leert het hoe snel jij herstelt.',
          ),
          SizedBox(height: AppSpacing.md),
          RecoveryDisclaimer(),
        ],
      ),
    ),
  );
}

/// What Herstel comes to, first and in one sentence: whether the session
/// Vandaag leads with can go. A tap shows where that comes from. Without a
/// session to check, how far your muscles are; without those, nothing.
class _Verdict extends ConsumerWidget {
  const _Verdict({required this.estimates, required this.now});

  final List<RecoveryEstimate> estimates;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final check = ref.watch(todayCheckProvider);
    if (check == null) {
      if (estimates.isEmpty) return const SizedBox.shrink();
      final open = estimates.where((e) => !e.isReadyAt(now)).length;
      return OpeningSentence(switch (open) {
        0 => 'Je bent helemaal hersteld',
        1 => 'Nog één spiergroep in herstel',
        _ => 'Nog $open spiergroepen in herstel',
      });
    }
    return Semantics(
      button: true,
      hint: 'Toont de check',
      child: InkWell(
        onTap: () => showCheckSheet(context, ref, check),
        child: OpeningSentence(
          checkVerdictWords(check.lead),
          more: checkReasonWords(check.lead),
        ),
      ),
    );
  }
}

/// What you said about [estimate]'s muscle today, if anything.
SorenessLevel? _saidToday(RecoveryEstimate estimate, DateTime now) {
  final at = estimate.checkedAt;
  return at != null &&
          at.year == now.year &&
          at.month == now.month &&
          at.day == now.day
      ? estimate.check
      : null;
}

/// One muscle in a line: how far, how long still, and what you said about
/// it today. A tap opens the rest.
class _MuscleRow extends StatelessWidget {
  const _MuscleRow({
    required this.estimate,
    required this.now,
    required this.onTap,
  });

  final RecoveryEstimate estimate;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final said = _saidToday(estimate, now);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: kCardInset,
            vertical: AppSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              RecoveryRow(
                estimate: estimate,
                now: now,
                dayOnly: true,
                hoursWithinDay: true,
              ),
              if (said != null)
                Text(
                  'Vandaag ${said.label.toLowerCase()}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The muscles of the list in full, one at a time from [start]: why each
/// estimate is what it is, and how it feels.
///
/// An answer is kept and the sheet moves on to the next muscle, so going
/// down the list is a tap per muscle; after the last it closes. ‹ and ›
/// go back, or skip one without an answer.
Future<void> _showMuscles(
  BuildContext context,
  List<String> muscles,
  int start,
) => showModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => SingleChildScrollView(
    child: _MuscleSheet(muscles: muscles, start: start),
  ),
);

class _MuscleSheet extends ConsumerStatefulWidget {
  const _MuscleSheet({required this.muscles, required this.start});

  /// In the order of the list, as it was when the sheet opened: an answer
  /// changes the estimates, and the order must not move under a thumb.
  final List<String> muscles;
  final int start;

  @override
  ConsumerState<_MuscleSheet> createState() => _MuscleSheetState();
}

class _MuscleSheetState extends ConsumerState<_MuscleSheet> {
  late int _index = widget.start;

  /// What was just answered for the muscle before, said once on the next
  /// one: the sheet moves on, and the answer should be seen to have stuck.
  String? _kept;

  void _go(int index) => setState(() {
    _index = index;
    _kept = null;
  });

  void _answer(String muscle, SorenessLevel level, SorenessLevel? said) {
    final actions = ref.read(recoveryActionsProvider);
    // Tapping the answer you already gave takes it back, and stays.
    if (said == level) {
      actions.unfeel(muscle);
      setState(() => _kept = null);
      return;
    }
    actions.feel(muscle, level);
    if (_index == widget.muscles.length - 1) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _kept = '${Formatters.muscle(muscle)}: ${level.label.toLowerCase()}';
      _index++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final muscle = widget.muscles[_index];
    final count = widget.muscles.length;
    RecoveryEstimate? estimate;
    for (final e in ref.watch(recoveryEstimatesProvider).value ?? const []) {
      if (e.muscle == muscle) estimate = e;
    }
    final found = estimate;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // The name against the left edge like everything under it, ‹ and ›
        // at the right when there is more than one.
        Padding(
          padding: const EdgeInsets.fromLTRB(
            kPageInset,
            0,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      Formatters.muscle(muscle),
                      style: theme.textTheme.headlineSmall,
                    ),
                    if (count > 1)
                      Text('${_index + 1} van $count', style: muted),
                  ],
                ),
              ),
              if (count > 1) ...[
                IconButton(
                  tooltip: 'Vorige spiergroep',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: _index > 0 ? () => _go(_index - 1) : null,
                ),
                IconButton(
                  tooltip: 'Volgende spiergroep',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: _index < count - 1 ? () => _go(_index + 1) : null,
                ),
              ],
            ],
          ),
        ),
        Reveal(
          child: found != null
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: kPageInset),
                  child: _MuscleState(
                    estimate: found,
                    now: now,
                    kept: _kept,
                    onAnswer: (level) =>
                        _answer(muscle, level, _saidToday(found, now)),
                  ),
                )
              : null,
        ),
        SizedBox(height: AppSpacing.xl + MediaQuery.paddingOf(context).bottom),
      ],
    );
  }
}

/// One muscle: how far and how long, why, and the three answers.
class _MuscleState extends StatelessWidget {
  const _MuscleState({
    required this.estimate,
    required this.now,
    required this.onAnswer,
    this.kept,
  });

  final RecoveryEstimate estimate;
  final DateTime now;
  final ValueChanged<SorenessLevel> onAnswer;
  final String? kept;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final found = estimate;
    final ready = found.isReadyAt(now);
    final said = _saidToday(found, now);
    final reasons = recoveryReasons(found, now: now);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Reveal(
          child: kept != null
              ? Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Row(
                    children: [
                      Icon(
                        Icons.check,
                        size: 16,
                        color: AppColors.successOf(context),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(child: Text('Bewaard: $kept', style: muted)),
                    ],
                  ),
                )
              : null,
        ),
        // The name is the sheet's title: here only how far, and how long.
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(
                '${(found.progressAt(now) * 100).round()}% hersteld',
                style: theme.textTheme.bodyLarge,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Text(
              ready
                  ? 'Klaar'
                  : Formatters.capitalised(
                      Formatters.remainingWords(found.remainingAt(now)),
                    ),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: ready
                    ? AppColors.successOf(context)
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        MovingBar(
          value: found.progressAt(now),
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
          color: ready
              ? AppColors.successOf(context)
              : theme.colorScheme.primary,
        ),
        if (found.provisional)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: Text(
              'Nog te weinig sessies voor deze spiergroep om met je eigen '
              'gemiddelde te vergelijken.',
              style: muted,
            ),
          ),
        if (reasons.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: Text(
              '${Formatters.capitalised(reasons.join(', '))}.',
              style: muted,
            ),
          ),
        const SizedBox(height: AppSpacing.xl),
        Text('Hoe voelt ze vandaag?', style: theme.textTheme.titleSmall),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            for (final (i, level) in SorenessLevel.values.indexed) ...[
              if (i > 0) const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: ChoiceChip(
                  showCheckmark: false,
                  labelPadding: EdgeInsets.zero,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.md,
                  ),
                  label: SizedBox(
                    width: double.infinity,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(level.label),
                    ),
                  ),
                  selected: said == level,
                  onSelected: (_) => onAnswer(level),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Wat je voelt, is het enige wat FitLog echt meet. Na een paar '
          'keer leert het hoe snel jij herstelt.',
          style: muted,
        ),
      ],
    );
  }
}

/// Why an estimate is longer or shorter than the plain table would say, in
/// the words the screen shows under it.
///
/// Only what actually moved it: an estimate that is simply the table gets no
/// explanation, because there is nothing to explain.
List<String> recoveryReasons(RecoveryEstimate estimate, {DateTime? now}) {
  final reasons = <String>[];

  final carried = estimate.carryover.inHours;
  if (carried > 0) reasons.add('+$carried u van je vorige sessie');

  if (estimate.alcoholFactor > 1) {
    reasons.add(
      'alcohol op je trainingsdag '
      '(${estimate.drinks == 1 ? '1 glas' : '${estimate.drinks} glazen'})',
    );
  }

  // Short nights and a watch's bad morning count once, as the larger of the
  // two; the screen names the one that counted.
  final byVitals = estimate.vitalsFactor > estimate.sleepFactor;
  if (!byVitals && estimate.sleepFactor > 1 && estimate.averageSleep != null) {
    reasons.add('korte nachten (${nightLength(estimate.averageSleep!)})');
  }
  if (byVitals && estimate.vitalsFactor > 1) {
    final drop = estimate.hrvDrop;
    if (drop != null && drop > kHrvDropNoEffect) {
      reasons.add('HRV ${(drop * 100).round()}% onder je gewone');
    }
    final rise = estimate.restingHrRise;
    if (rise != null && rise > kRestingHrRiseNoEffect) {
      reasons.add('rusthartslag ${rise.round()} slagen hoger');
    }
  }

  if (estimate.cardio case final run?) {
    final moment = now ?? DateTime.now();
    final days = calendarDays(run.end, moment);
    final when = days == 0
        ? 'vandaag'
        : days < 7
        ? Formatters.weekday(run.end)
        : Formatters.dayMonth(run.end);
    reasons.add(
      'je ${run.kind.label} van $when (${run.duration.inMinutes} min)',
    );
  }

  final factor = estimate.personalFactor;
  if (factor > 1.05) {
    reasons.add('jij herstelt hier trager dan gemiddeld');
  } else if (factor < 0.95) {
    reasons.add('jij herstelt hier sneller dan gemiddeld');
  }

  if (estimate.check case final level?) {
    final at = estimate.checkedAt!;
    final moment = now ?? DateTime.now();
    final sameDay =
        at.year == moment.year &&
        at.month == moment.month &&
        at.day == moment.day;
    reasons.add(
      sameDay
          ? 'vandaag ${level.label.toLowerCase()} aangeduid'
          : 'heeft ${level.label.toLowerCase()} aangeduid',
    );
  }
  return reasons;
}
