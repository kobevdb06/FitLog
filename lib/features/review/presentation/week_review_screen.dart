import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/database.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/muscle_bars.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/week_navigator.dart';
import '../../../routing/routes.dart';
import '../../chat/presentation/chat_providers.dart';
import '../../health/presentation/steps_week_screen.dart';
import '../../progress/presentation/sleep_section.dart';
import '../../prompts/presentation/moment_answer_card.dart';
import '../../prompts/presentation/prompt_providers.dart';
import '../data/week_reviewer.dart';
import '../domain/week_facts.dart';
import 'review_providers.dart';
import '../../../core/widgets/appear.dart';

/// Overzicht → Week. Your week on one screen: what you planned and did, the sets per muscle
/// against the weeks before, the records, what stalled or moved again, and
/// how you slept and recovered. A week at a time, like the other week
/// screens.
class WeekReviewPage extends StatelessWidget {
  const WeekReviewPage({super.key, this.initial, this.now});

  /// The week to open on; the current one otherwise.
  final DateTime? initial;

  /// Fixed in tests; the real clock otherwise.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    return WeekPager(
      now: now,
      initial: initial,
      needs: (ref, start) => [
        ref.watch(weekFactsProvider(start)),
        ref.watch(weekReviewProvider(start)),
      ],
      builder: (context, start, end) =>
          _Week(start: start, now: now ?? DateTime.now()),
    );
  }
}

/// `Leg day van vrijdag niet gedaan`, or `Push 1× niet gedaan`.
String missedLine(MissedRoutine missed) {
  if (missed.weekdays.isEmpty) {
    return '${missed.name} ${missed.times}× niet gedaan';
  }
  final days = [for (final d in missed.weekdays) Formatters.weekdayName(d)];
  final list = days.length == 1
      ? days.single
      : '${days.sublist(0, days.length - 1).join(', ')} en ${days.last}';
  return '${missed.name} van $list niet gedaan';
}

/// What a record of the week says, in its own unit.
String recordValue(WeekRecord record, Formatters formatters) =>
    switch (record.type) {
      'est_1rm' => '1RM ${formatters.workedOut(record.value)}',
      'max_weight' => formatters.weight(record.value),
      'max_reps' => Formatters.amount(
        record.value.round(),
        'herhaling',
        'herhalingen',
      ),
      'max_set_volume' => formatters.volume(record.value),
      'max_duration' => Formatters.duration(record.value.round()),
      'max_distance' => formatters.distance(record.value),
      _ => formatters.decimal(record.value),
    };

/// `3 van je 4 trainingen gedaan`: what the week comes to, in one sentence.
/// [over] once nothing can change about it any more.
String weekSentence(WeekFacts week, {required bool over}) {
  final planned = week.planned;
  if (planned == null) {
    if (week.workouts == 0) {
      return over ? 'Niet getraind deze week' : 'Nog niet getraind deze week';
    }
    return '${Formatters.amount(week.workouts, 'training', 'trainingen')} '
        'gedaan';
  }
  final done = week.plannedDone;
  if (planned == 1) {
    if (done > 0) return 'Je training is gedaan';
    return over ? 'Je training niet gedaan' : 'Je training staat nog open';
  }
  if (done >= planned) return 'Al je $planned trainingen gedaan';
  if (done == 0) {
    return '${over ? 'Geen' : 'Nog geen'} van je $planned trainingen gedaan';
  }
  return '$done van je $planned trainingen gedaan';
}

/// `Boven staat zaterdag nog gepland.`
String? aheadLine(List<PlannedAhead> ahead, DateTime now) {
  if (ahead.isEmpty) return null;
  String day(int weekday) =>
      weekday == now.weekday ? 'vandaag' : Formatters.weekdayName(weekday);
  if (ahead.length == 1) {
    return '${ahead.single.name} staat ${day(ahead.single.weekday)} nog '
        'gepland.';
  }
  if (ahead.length > 3) {
    return 'Er staan nog ${ahead.length} trainingen gepland.';
  }
  final names = [for (final a in ahead) '${a.name} (${day(a.weekday)})'];
  return '${names.sublist(0, names.length - 1).join(', ')} en ${names.last} '
      'staan nog gepland.';
}

class _Week extends ConsumerWidget {
  const _Week({required this.start, required this.now});

  final DateTime start;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final facts = ref.watch(weekFactsProvider(start));
    final formatters = ref.watch(formattersProvider);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Arriving(
      child: facts.when(
        loading: () => const PageLoading(),
        error: (error, _) => ErrorState(
          error: error,
          onRetry: () => ref.invalidate(weekFactsProvider(start)),
        ),
        data: (week) {
          final quiet =
              week.workouts == 0 &&
              week.sleepMinutes == null &&
              week.steps == null &&
              week.missed.isEmpty;
          if (quiet) {
            return const EmptyState(
              icon: Icons.calendar_view_week_outlined,
              title: 'Een lege week',
              message: 'Geen trainingen, nachten of stappen in deze week.',
            );
          }

          final over = !now.isBefore(weekEndOf(start));
          final more = [
            ?aheadLine(week.ahead, now),
            for (final m in week.missed) '${missedLine(m)}.',
            if (week.planned != null && week.extra > 0)
              week.extra == 1
                  ? 'Plus 1 training buiten je planning.'
                  : 'Plus ${week.extra} trainingen buiten je planning.',
          ];

          return ListView(
            padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
            children: [
              OpeningSentence(
                weekSentence(week, over: over),
                more: more.isEmpty ? null : more.join(' '),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: kPageInset,
                  vertical: AppSpacing.sm,
                ),
                child: StatRow(
                  children: [
                    StatTile(value: '${week.sets}', label: 'Sets'),
                    StatTile(
                      value: formatters.volume(week.volumeKg),
                      label: 'Volume',
                    ),
                    StatTile(value: '${week.records.length}', label: 'Records'),
                  ],
                ),
              ),
              if (week.deloadDays case final days?)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: RowList(
                    lineAbove: true,
                    children: [
                      LooseRow(
                        title: days >= 7 ? 'Deloadweek' : 'Deload',
                        subtitle: 'Minder was de bedoeling',
                        value: '$days ${days == 1 ? 'dag' : 'dagen'}',
                      ),
                    ],
                  ),
                ),
              _CoachCard(start: start, now: now),
              if (week.muscles.isNotEmpty)
                Padding(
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
                            for (final m in week.muscles)
                              MuscleBar(
                                muscle: m.muscle,
                                value: m.sets.toDouble(),
                                usual: m.usual,
                                label: '${m.sets}',
                                // A week that has only begun is behind on
                                // everything.
                                lagging: m.lagging && over,
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Het streepje is je gemiddelde van de 4 weken ervoor.',
                          style: muted,
                        ),
                      ],
                    ),
                  ),
                ),
              if (week.records.isNotEmpty) ...[
                const SectionHeader('Records'),
                RowList(
                  children: [
                    for (final record in week.records)
                      LooseRow(
                        title: record.exercise,
                        subtitle: switch (record.before) {
                          final before? =>
                            'Vorige beste ${_set(before, formatters)}',
                          null when record.set != null => 'Je eerste keer',
                          null => null,
                        },
                        value: switch (record.set) {
                          final set? => _set(set, formatters),
                          null => recordValue(record, formatters),
                        },
                        valueColor: AppColors.successOf(context),
                      ),
                  ],
                ),
              ],
              if (week.movingAgain.isNotEmpty) ...[
                const SectionHeader('Weer vooruit'),
                RowList(
                  children: [
                    for (final name in week.movingAgain)
                      LooseRow(
                        title: name,
                        subtitle: 'Stond stil toen de week begon',
                        trailing: Icon(
                          Icons.trending_up,
                          color: AppColors.successOf(context),
                        ),
                      ),
                  ],
                ),
              ],
              if (week.stalled.isNotEmpty) ...[
                const SectionHeader('Vraagt aandacht'),
                CardRows(
                  children: [
                    for (final s in week.stalled)
                      LooseRow(
                        title: s.exercise,
                        subtitle: s.falling
                            ? 'Zakt al '
                                  '${Formatters.amount(s.weeks, 'week', 'weken')}'
                            : 'Al ${Formatters.amount(s.weeks, 'week', 'weken')} '
                                  'even zwaar',
                        inset: kCardInset,
                        trailing: s.exerciseId == null
                            ? null
                            : const RowArrow(),
                        onTap: switch (s.exerciseId) {
                          final id? => () => context.push(
                            Routes.exerciseDetail(id),
                          ),
                          null => null,
                        },
                      ),
                  ],
                ),
              ],
              if (_hasRecovery(week)) ...[
                const SectionHeader('Herstel'),
                _Recovery(week: week),
              ],
              if (week.nutrition != null || week.supplements.isNotEmpty) ...[
                SectionHeader(
                  week.supplements.isEmpty
                      ? 'Voeding'
                      : week.nutrition == null
                      ? 'Supplementen'
                      : 'Voeding en supplementen',
                ),
                RowList(
                  children: [
                    if (week.nutrition case final n?) ...[
                      LooseRow(
                        title: 'Gemiddeld per dag',
                        subtitle: n.days >= 7
                            ? 'Elke dag ingevuld'
                            : '${n.days} van de 7 dagen ingevuld',
                        value: '${formatters.count(n.kcal.round())} kcal',
                      ),
                      LooseRow(
                        title: 'Eiwit',
                        subtitle: n.proteinMissing > 0
                            ? 'Gemiddeld per dag, minstens'
                            : 'Gemiddeld per dag',
                        value: '${n.protein.round()} g',
                      ),
                    ],
                    for (final s in week.supplements)
                      LooseRow(
                        title: s.name,
                        subtitle: s.taken == s.due
                            ? 'Elke dag genomen'
                            : '${Formatters.amount(s.due - s.taken, 'dag', 'dagen')} '
                                  'gemist',
                        value: s.taken == s.due
                            ? null
                            : '${s.taken} van ${s.due}',
                        trailing: s.taken == s.due
                            ? Icon(
                                Icons.check,
                                size: 22,
                                color: AppColors.successOf(context),
                              )
                            : null,
                      ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  static String _set(RecordSet set, Formatters formatters) =>
      formatters.setSummary(
        weightKg: set.weightKg,
        reps: set.reps,
        durationSeconds: set.durationSeconds,
        distanceM: set.distanceM,
      );

  bool _hasRecovery(WeekFacts w) =>
      w.sleepMinutes != null ||
      w.hrvMs != null ||
      w.restingHr != null ||
      w.steps != null;
}

/// The nights and the watch, against your usual where there is one.
class _Recovery extends ConsumerWidget {
  const _Recovery({required this.week});

  final WeekFacts week;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formatters = ref.watch(formattersProvider);
    String? usual(String? value) => value == null ? null : 'Gewoonlijk $value';

    return RowList(
      children: [
        if (week.sleepMinutes case final minutes?)
          LooseRow(
            title: 'Slaap per nacht',
            subtitle: usual(switch (week.usualSleepMinutes) {
              final u? => nightLength(Duration(minutes: u)),
              null => null,
            }),
            value: nightLength(Duration(minutes: minutes)),
          ),
        if (week.sleepScore case final score?)
          LooseRow(title: 'Slaapscore', subtitle: 'Gemiddeld', value: '$score'),
        if (week.hrvMs case final hrv?)
          LooseRow(
            title: 'HRV',
            subtitle: usual(switch (week.usualHrvMs) {
              final u? => '${formatters.decimal(u.roundToDouble())} ms',
              null => null,
            }),
            value: '${formatters.decimal(hrv.roundToDouble())} ms',
          ),
        if (week.restingHr case final hr?)
          LooseRow(
            title: 'Rusthartslag',
            subtitle: usual(switch (week.usualRestingHr) {
              final u? => '${u.round()}',
              null => null,
            }),
            value: '${hr.round()}',
          ),
        if (week.steps case final steps?)
          LooseRow(
            title: 'Stappen per dag',
            subtitle: 'Gemiddeld',
            value: formatSteps(steps),
          ),
      ],
    );
  }
}

/// When the coach may write about the week from [start]: once it is over,
/// or from eight on its Sunday evening.
bool weekReadyForCoach(DateTime start, DateTime now) =>
    !now.isBefore(DateTime(start.year, start.month, start.day + 6, 20));

/// What the coach wrote about the week, the way to have it written, and the
/// way to hand its suggestion to the coach in the chat.
///
/// Nothing at all without a coach, or with the question switched off and
/// nothing written: the numbers are the review then.
class _CoachCard extends ConsumerStatefulWidget {
  const _CoachCard({required this.start, required this.now});

  final DateTime start;
  final DateTime now;

  @override
  ConsumerState<_CoachCard> createState() => _CoachCardState();
}

class _CoachCardState extends ConsumerState<_CoachCard>
    with AutomaticKeepAliveClientMixin {
  /// Kept when it scrolls out of sight, as [MomentAnswerCard] is.
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final _CoachCard(:start, :now) = widget;
    if (!ref.watch(coachEnabledProvider)) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final review = ref.watch(weekReviewProvider(start)).value;
    final state = ref.watch(weekReviewControllerProvider);
    final on =
        ref.watch(momentPromptProvider(CoachMoment.week))?.enabled ?? true;
    if (!on && review?.coachText == null) return const SizedBox.shrink();
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    Future<void> write() =>
        ref.read(weekReviewControllerProvider.notifier).write(start, now: now);

    final Widget body;
    if (state.busy) {
      body = const Row(
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(width: AppSpacing.sm),
          Expanded(child: Text('De coach schrijft over je week')),
        ],
      );
    } else if (review?.coachText case final text?) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: theme.textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Geschreven '
            '${Formatters.relativeDayTime(review!.createdAt).toLowerCase()}',
            style: muted,
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              OutlinedButton(
                onPressed: () => _handToCoach(context, ref, review),
                child: const Text('Laat het aanpassen'),
              ),
              if (on)
                TextButton(
                  onPressed: write,
                  child: const Text('Opnieuw laten schrijven'),
                ),
            ],
          ),
        ],
      );
    } else if (!weekReadyForCoach(start, now)) {
      final sunday =
          ref.watch(settingsProvider).value?.weekReviewNotify ?? true;
      body = Text(
        sunday
            ? 'De coach schrijft zondag om 20:00 over deze week.'
            : 'De coach schrijft over deze week zodra ze voorbij is.',
        style: muted,
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Reveal(
            child: switch ((state.error ?? review?.coachError)) {
              final error? => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(error, style: muted),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ),
              _ => null,
            },
          ),
          OutlinedButton(
            onPressed: write,
            child: const Text('Laat de coach erover schrijven'),
          ),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        0,
      ),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const CoachMark(),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    'De coach over je week',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            body,
          ],
        ),
      ),
    );
  }

  /// Puts the suggestion ready in a new conversation. Changing a routine is
  /// for the coach in the chat to do, and sending the question for the user.
  void _handToCoach(BuildContext context, WidgetRef ref, WeekReview review) {
    ref
        .read(coachDraftProvider.notifier)
        .put(
          'In mijn weekoverzicht van ${weekLabel(widget.start)} schreef je: '
          '"${review.suggestion}" Pas mijn routines in de map Coach daarop '
          'aan.',
        );
    context.go(Routes.chat);
  }
}
