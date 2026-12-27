import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/calc/schedule.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/number_columns.dart';
import '../../../core/widgets/rows.dart';
import '../../../routing/routes.dart';
import '../../chat/presentation/chat_providers.dart';
import '../../chat/presentation/coach_session.dart';
import '../../readiness/domain/training_check.dart';
import '../../readiness/presentation/check_providers.dart';
import '../../readiness/presentation/check_sheet.dart';
import '../../routines/presentation/routine_providers.dart';
import '../../routines/presentation/routine_start.dart';
import '../data/plan_actions.dart';
import 'plan_panel.dart';
import 'plan_start_sheet.dart';
import '../../prompts/presentation/moment_answer_card.dart';
import 'plan_providers.dart';
import '../../../core/widgets/appear.dart';
import '../../../core/theme/app_motion.dart';

/// Opens the conversation of [planId] in the Chat tab: where it was made,
/// and where the coach says what it would change.
Future<void> openPlanConversation(
  BuildContext context,
  WidgetRef ref,
  String planId,
) async {
  final thread = await ref.read(databaseProvider).chatDao.threadForPlan(planId);
  if (thread == null || !context.mounted) return;
  ref.read(coachSessionControllerProvider.notifier).show(thread.id);
  context.go(Routes.chat);
}

/// The Schema's half of Trainen: the one being followed and this week of
/// it, the ones still talked over, and the ones that were.
class PlansView extends ConsumerWidget {
  const PlansView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plans = ref.watch(plansProvider);
    return Arriving(
      child: plans.when(
        loading: () => const PageLoading(),
        error: (error, _) => ErrorState(
          error: error,
          onRetry: () => ref.invalidate(plansProvider),
        ),
        data: (all) {
          if (all.isEmpty) {
            return EmptyState(
              icon: Icons.calendar_month_outlined,
              title: 'Nog geen schema',
              message:
                  'Vertel de coach wat je wil bereiken. Hij maakt een schema '
                  'van een paar weken en past het onderweg aan.',
              actionLabel: 'Nieuw schema',
              onAction: () => context.push(Routes.planNew),
            );
          }
          final running = all
              .where((p) => p.state == PlanStatus.running)
              .firstOrNull;
          final drafts = [
            for (final plan in all)
              if (plan.state == PlanStatus.draft) plan,
          ];
          final done = [
            for (final plan in all)
              if (plan.state == PlanStatus.done) plan,
          ];
          if (running != null) {
            // No button floats over it: a new schema is under ⋮ while one is
            // followed, and the others are a line each below it.
            return ListView(
              padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
              children: [
                _RunningPlan(plan: running, drafts: drafts, earlier: done),
              ],
            );
          }
          return ListView(
            padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
            children: [
              if (drafts.isNotEmpty) ...[
                const SectionHeader('In voorbereiding', padding: _heading),
                RowList(
                  children: [for (final plan in drafts) _DraftTile(plan: plan)],
                ),
              ],
              if (done.isNotEmpty) ...[
                const SectionHeader("Eerdere schema's", padding: _heading),
                RowList(
                  children: [
                    for (final plan in done)
                      _EarlierTile(plan: plan, last: plan == lastDone(done)),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

const _heading = EdgeInsets.fromLTRB(
  kPageInset,
  AppSpacing.xl,
  kPageInset,
  AppSpacing.xs,
);

/// A schema that was: how long, and when it ended - and what the coach said
/// about it, asked by itself for the one that ended last.
class _EarlierTile extends ConsumerWidget {
  const _EarlierTile({required this.plan, this.last = false});

  final TrainingPlanRow plan;

  /// The schema that ended last: the one that just is done.
  final bool last;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _earlier(context, ref),
      if (plan.startDay != null)
        MomentAnswerCard(
          moment: CoachMoment.planDone,
          subject: plan.id,
          askNow: last,
          onlyAnswered: !last,
          about: 'mijn schema "${plan.name}"',
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.sm,
          ),
        ),
    ],
  );

  Widget _earlier(BuildContext context, WidgetRef ref) {
    final coach = ref.watch(coachEnabledProvider);
    return LooseRow(
      title: plan.name,
      subtitle: [
        if (plan.weeks case final weeks?)
          Formatters.amount(weeks, 'week', 'weken'),
        if (plan.endedAt case final at?)
          'afgerond ${Formatters.dayMonth(DateTime.fromMillisecondsSinceEpoch(at))}',
      ].join(', '),
      trailing: coach ? const RowArrow() : null,
      onTap: coach ? () => openPlanConversation(context, ref, plan.id) : null,
    );
  }
}

/// Of [done], the schema that ended last.
TrainingPlanRow? lastDone(List<TrainingPlanRow> done) {
  TrainingPlanRow? last;
  for (final plan in done) {
    if ((plan.endedAt ?? 0) > (last?.endedAt ?? -1)) last = plan;
  }
  return last;
}

/// A schema still being built: how far, and Start schema once it is whole.
class _DraftTile extends ConsumerWidget {
  const _DraftTile({required this.plan});

  final TrainingPlanRow plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(planSessionsProvider(plan.id)).value ?? const [];
    final complete = planComplete(plan, sessions);
    final coach = ref.watch(coachEnabledProvider);
    return LooseRow(
      title: plan.name,
      subtitle: planProgress(plan, sessions),
      trailing: complete
          ? OutlinedButton(
              onPressed: () async {
                final started = await showPlanStartSheet(context, ref, plan);
                if (started && context.mounted) {
                  await sayPlanStarted(context, ref, plan.id);
                }
              },
              child: const Text('Start'),
            )
          : coach
          ? const RowArrow()
          : null,
      onTap: coach ? () => openPlanConversation(context, ref, plan.id) : null,
    );
  }
}

/// How far a schema being built is: `Opzet wacht op akkoord`, `2 van 5
/// sessies goedgekeurd`, `Klaar om te starten`.
String planProgress(TrainingPlanRow plan, List<RoutineRow> sessions) {
  if (sessions.isEmpty) return 'De coach maakt de opzet';
  if (!plan.outlineApproved) return 'Opzet wacht op je akkoord';
  if (planComplete(plan, sessions)) return 'Klaar om te starten';
  final approved = sessions
      .where((s) => s.sessionState == PlanSessionState.approved)
      .length;
  return '$approved van ${sessions.length} sessies goedgekeurd';
}

/// Asks, and stops [plan]: it joins the earlier schema's.
Future<void> stopPlan(
  BuildContext context,
  WidgetRef ref,
  TrainingPlanRow plan,
) async {
  final ok = await confirm(
    context,
    title: 'Schema stoppen?',
    message:
        '"${plan.name}" komt bij je eerdere schema\'s, met wat je erin '
        'deed. Opnieuw starten kan niet.',
    confirmLabel: 'Stoppen',
  );
  if (!ok) return;
  await PlanActions.stop(ref.read(databaseProvider), plan.id);
}

enum _PlanMenu { newPlan, about, stop }

/// The bar of Schema's while a schema is followed: its conversation - with
/// a dot when the coach proposes something - and under ⋮ a new schema,
/// what this one is, and stopping it. Nothing without one: then the button
/// at the bottom makes a schema.
class PlanShelfActions extends ConsumerWidget {
  const PlanShelfActions({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(runningPlanProvider).value;
    if (plan == null) return const SizedBox.shrink();
    final waiting = ref.watch(planOpenChangesProvider(plan.id)).value ?? 0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (ref.watch(coachEnabledProvider))
          IconButton(
            tooltip: 'Gesprek met de coach',
            onPressed: () => openPlanConversation(context, ref, plan.id),
            icon: Badge(
              isLabelVisible: waiting > 0,
              child: const Icon(Icons.chat_bubble_outline),
            ),
          ),
        PopupMenuButton<_PlanMenu>(
          popUpAnimationStyle: AppMotion.popup,
          tooltip: 'Meer',
          onSelected: (item) => switch (item) {
            _PlanMenu.newPlan => context.push(Routes.planNew),
            _PlanMenu.about => showAppSheet<void>(
              context: context,
              title: plan.name,
              builder: (context) => _AboutPlan(plan: plan),
            ),
            _PlanMenu.stop => stopPlan(context, ref, plan),
          },
          itemBuilder: (context) => [
            menuItem(
              value: _PlanMenu.newPlan,
              icon: Icons.add,
              label: 'Nieuw schema',
            ),
            menuItem(
              value: _PlanMenu.about,
              icon: Icons.info_outline,
              label: 'Over dit schema',
            ),
            menuItem(
              value: _PlanMenu.stop,
              icon: Icons.stop_circle_outlined,
              label: 'Stoppen',
            ),
          ],
        ),
      ],
    );
  }
}

/// What a schema is, beyond this week: its split, who sets the numbers,
/// since when, and every week with what it is about.
class _AboutPlan extends StatelessWidget {
  const _AboutPlan({required this.plan});

  final TrainingPlanRow plan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final current = plan.weekAt(DateTime.now());

    // The label as wide as it is, the value the rest and against the right
    // edge: shared halves broke "De coach zet ze elke week" over two lines
    // and left a short value standing in the middle.
    Widget fact(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(label, style: theme.textTheme.bodyLarge),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // A value, not a sentence: no capital, as the split is said.
          fact('Split', switch (plan.splitKind) {
            PlanSplit.custom => 'eigen split',
            PlanSplit.coach => 'gekozen door de coach',
            final split => split.label.toLowerCase(),
          }),
          fact('Cijfers', switch (plan.progressionKind) {
            PlanProgression.app => 'FitLog stelt ze bij',
            PlanProgression.coach => 'De coach zet ze elke week',
          }),
          if (plan.from case final from?)
            fact(
              current >= 1 ? 'Begonnen' : 'Begint',
              Formatters.weekdayDayMonthShort(from),
            ),
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.md,
              bottom: AppSpacing.xs,
            ),
            child: Text(
              'Weken',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          for (final (i, week) in plan.planWeeks.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 32,
                    child: Text(
                      '${i + 1}',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: i + 1 == current ? FontWeight.w600 : null,
                        color: i + 1 == current
                            ? theme.colorScheme.primary
                            : null,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      week.isDeload
                          ? 'Deload: elke sessie lichter'
                          : week.note == null
                          ? '-'
                          : _capital(week.note!),
                      style: week.isDeload
                          ? theme.textTheme.bodyMedium?.copyWith(
                              color: AppColors.recordOf(context),
                            )
                          : week.note == null
                          ? muted
                          : theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

String _capital(String text) =>
    text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';

/// The schema being followed: how far it is, this week of it as a list, and
/// what it is set to.
///
/// Each thing once: the weeks are the bars, and what is left of this one the
/// line above them. The split, every week, stopping and a new schema are
/// under ⋮ in the bar, the conversation is the icon beside it.
class _RunningPlan extends ConsumerStatefulWidget {
  const _RunningPlan({
    required this.plan,
    required this.drafts,
    required this.earlier,
  });

  final TrainingPlanRow plan;
  final List<TrainingPlanRow> drafts;
  final List<TrainingPlanRow> earlier;

  @override
  ConsumerState<_RunningPlan> createState() => _RunningPlanState();
}

class _RunningPlanState extends ConsumerState<_RunningPlan> {
  /// The session tapped open: what is in it, and starting it lighter.
  String? _tapped;

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final now = DateTime.now();
    final week = plan.weekAt(now);
    final over = plan.isOverAt(now);
    final current = week >= 1 && !over;
    final sessions = ref.watch(planSessionsProvider(plan.id)).value ?? const [];
    final standing = ref.watch(planThisWeekProvider(plan.id)).value;
    final done = standing?.done ?? const <String>{};
    final coach = ref.watch(coachEnabledProvider);
    final thisWeek = plan.weekPlan(week);
    final waiting = ref.watch(planOpenChangesProvider(plan.id)).value ?? 0;
    // Open is where Start goes: the session that was next, or when that one
    // had better wait, the readiest of the week - unless you opened another.
    final start = current
        ? ref.watch(todayCheckProvider)?.start.routineId ?? standing?.next
        : null;
    final tapped = _tapped;
    final open = current && !done.contains(tapped) ? tapped : null;
    final left = sessions.where((s) => !done.contains(s.id)).length;

    final count = plan.planWeeks.isEmpty
        ? plan.weeks ?? 0
        : plan.planWeeks.length;
    final line = over
        ? 'Alle weken voorbij'
        : week == 0
        ? 'Begint ${Formatters.weekdayDayMonthShort(plan.from!)}'
        : 'Week $week van $count. '
              '${sessions.isNotEmpty && left == 0 ? 'Alles van deze week is gedaan.' : 'Nog ${Formatters.amount(left, 'sessie', 'sessies')} deze week.'}';
    final about = !current
        ? null
        : thisWeek.isDeload
        ? 'Deloadweek: elke sessie lichter'
        : thisWeek.note == null
        ? null
        : _capital(thisWeek.note!);

    void openSettings() => unawaited(
      showPlanPanel(
        context,
        planId: plan.id,
        initialTab: planSettingsTab,
        onStart: (id) => startSession(context, ref, routineId: id),
        onOpen: (id) => context.push(Routes.routineDetail(id)),
        onDiscuss: (_) => openPlanConversation(context, ref, plan.id),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            kPageInset,
            AppSpacing.xl,
            kPageInset,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageTitle(plan.name, style: theme.textTheme.headlineSmall),
              const SizedBox(height: AppSpacing.xs),
              Text(
                line,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              _WeekBars(
                plan: plan,
                week: week,
                over: over,
                part: sessions.isEmpty ? 0 : 1 - left / sessions.length,
              ),
              if (about != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  about,
                  style: thisWeek.isDeload
                      ? muted?.copyWith(color: AppColors.recordOf(context))
                      : muted,
                ),
              ],
            ],
          ),
        ),
        Reveal(
          child: coach && waiting > 0
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.md,
                    0,
                  ),
                  child: Material(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
                    clipBehavior: Clip.antiAlias,
                    child: LooseRow(
                      inset: AppSpacing.lg,
                      title: waiting == 1
                          ? 'De coach stelt iets voor'
                          : 'De coach stelt $waiting dingen voor',
                      subtitle: 'Aanvaarden of houden',
                      subtitleColor: theme.colorScheme.onPrimaryContainer,
                      trailing: Icon(
                        Icons.chevron_right,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                      onTap: () => openPlanConversation(context, ref, plan.id),
                    ),
                  ),
                )
              : null,
        ),
        if (over)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              kPageInset,
              AppSpacing.lg,
              kPageInset,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Rond het schema af, of laat de coach een volgend maken.',
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => PlanActions.stop(
                          ref.read(databaseProvider),
                          plan.id,
                        ),
                        child: const Text('Afronden'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => context.push(Routes.planNew),
                        child: const Text('Nieuw schema'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          )
        else ...[
          SectionHeader(
            current ? 'Deze week' : 'Sessies',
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
                inset: 0,
                children: [
                  for (final session in sessions)
                    _SessionRow(
                      session: session,
                      done: done.contains(session.id),
                      checked: current,
                      next: session.id == start,
                      open: session.id == open,
                      onOpen: current && !done.contains(session.id)
                          ? () => setState(
                              () => _tapped = session.id == open
                                  ? null
                                  : session.id,
                            )
                          : null,
                    ),
                ],
              ),
            ),
          ),
        ],
        const SectionHeader('Over dit schema', padding: _heading),
        RowList(
          children: [
            LooseRow(
              title: 'Doel',
              subtitle: plan.goal,
              trailing: const RowArrow(),
              onTap: openSettings,
            ),
            LooseRow(
              title: 'Trainingsdagen',
              subtitle: Formatters.capitalised(
                WeekdaySet(plan.days).weekdays
                    .map(Formatters.weekdayShort)
                    .join(', '),
              ),
              trailing: const RowArrow(),
              onTap: openSettings,
            ),
            LooseRow(
              title: 'Cijfers',
              subtitle: switch (plan.progressionKind) {
                PlanProgression.app => 'FitLog stelt ze bij',
                PlanProgression.coach => 'De coach zet ze elke week',
              },
              trailing: const RowArrow(),
              onTap: openSettings,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (widget.drafts.isNotEmpty)
          _Shelf(
            title: 'In voorbereiding',
            children: [
              for (final draft in widget.drafts) _DraftTile(plan: draft),
            ],
          ),
        if (widget.earlier.isNotEmpty)
          _Shelf(
            title: "Eerdere schema's",
            children: [
              for (final plan in widget.earlier)
                _EarlierTile(
                  plan: plan,
                  last: plan == lastDone(widget.earlier),
                ),
            ],
          ),
      ],
    );
  }
}

/// The weeks of a schema, a bar each: the ones behind you full, this one as
/// far as you are in it, a deload in its own colour.
class _WeekBars extends StatelessWidget {
  const _WeekBars({
    required this.plan,
    required this.week,
    required this.over,
    required this.part,
  });

  final TrainingPlanRow plan;
  final int week;
  final bool over;

  /// How much of this week is done, 0 to 1.
  final double part;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weeks = plan.planWeeks;
    final count = weeks.isEmpty ? plan.weeks ?? 0 : weeks.length;
    return Semantics(
      label: over
          ? 'Alle weken voorbij'
          : week == 0
          ? 'Nog niet begonnen, $count weken'
          : 'Week $week van $count',
      excludeSemantics: true,
      child: Row(
        children: [
          for (var n = 1; n <= count; n++) ...[
            if (n > 1) const SizedBox(width: 6),
            Expanded(
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: MovingBar(
                      value: over || n < week
                          ? 1
                          : n == week
                          ? part
                          : 0,
                      minHeight: 6,
                      backgroundColor: AppColors.trackOf(context),
                      color: n <= weeks.length && weeks[n - 1].isDeload
                          // The record amber of the theme: on white the
                          // bright one was 2:1 (DECISIONS 305).
                          ? theme.colorScheme.tertiary
                          : theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '$n',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: n == week && !over
                            ? theme.colorScheme.onSurface
                            : n <= weeks.length && weeks[n - 1].isDeload
                            ? theme.colorScheme.tertiary
                            : theme.colorScheme.onSurfaceVariant,
                        fontWeight: n == week && !over ? FontWeight.w600 : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// What a session holds: every exercise on a row, with how many sets and how
/// often, or how long.
class _SessionTable extends StatelessWidget {
  const _SessionTable({required this.detail});

  final RoutineDetail detail;

  static const double _numberWidth = 44;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rows = [
      for (final exercise in detail.exercises)
        (
          name: exercise.exercise.name,
          sets: [
            for (final set in exercise.sets)
              if (SetType.fromWire(set.setType).isOwnSet) set,
          ],
        ),
    ];
    final timed = rows.any(
      (r) => r.sets.firstOrNull?.targetDurationSeconds != null,
    );
    final counted =
        !timed || rows.any((r) => r.sets.firstOrNull?.targetReps != null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColumnNames(
          ['Sets', if (counted) 'Keer', if (timed) 'Tijd'],
          lead: 'Oefening',
          numberWidth: _numberWidth,
        ),
        for (final (:name, :sets) in rows)
          ColumnNumbers(
            [
              '${sets.length}',
              if (counted) '${sets.firstOrNull?.targetReps ?? '-'}',
              if (timed)
                switch (sets.firstOrNull?.targetDurationSeconds) {
                  final seconds? => Formatters.duration(seconds),
                  null => '-',
                },
            ],
            said: [
              name,
              Formatters.amount(sets.length, 'set', 'sets'),
              if (sets.firstOrNull?.targetReps case final reps?) '$reps keer',
              if (sets.firstOrNull?.targetDurationSeconds case final seconds?)
                Formatters.duration(seconds),
            ].join(', '),
            lead: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Text(name, style: theme.textTheme.bodyMedium),
            ),
            numberWidth: _numberWidth,
          ),
      ],
    );
  }
}

/// A session of this week: done, the next one with Start, or an arrow. A tap
/// on one still to do shows what is in it, with starting it lighter; a done
/// one, or one before the schema began, opens its routine.
class _SessionRow extends ConsumerWidget {
  const _SessionRow({
    required this.session,
    required this.done,
    this.checked = false,
    this.next = false,
    this.open = false,
    this.onOpen,
  });

  final RoutineRow session;
  final bool done;

  /// Whether the session is checked: in a week of the schema, not done yet.
  final bool checked;

  /// The one Start is for.
  final bool next;
  final bool open;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final check = checked && !done
        ? ref.watch(trainingCheckProvider(session.id))
        : null;
    final detail = ref.watch(routineDetailProvider(session.id)).value;
    // Ready is what you expect; only the other two are worth a word.
    final chip =
        check != null && check.informed && check.verdict != CheckVerdict.ready
        ? _CheckChip(check: check)
        : null;
    final scaler = MediaQuery.textScalerOf(context);
    void start({bool lighter = false}) =>
        startSession(context, ref, routineId: session.id, lighter: lighter);

    final row = LooseRow(
      inset: AppSpacing.lg,
      leading: SizedBox(
        width: scaler.scale(26),
        child: Text(switch (session.planWeekday) {
          final weekday? => Formatters.weekdayShort(weekday),
          null => '',
        }, style: muted?.copyWith(fontSize: 15)),
      ),
      title: session.name,
      subtitle: detail == null
          ? ''
          : detail.exercises.isEmpty
          ? 'Nog geen oefeningen'
          : Formatters.amount(
              detail.exercises.length,
              'oefening',
              'oefeningen',
            ),
      onTap: onOpen ?? () => context.push(Routes.routineDetail(session.id)),
      trailing: done
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.check,
                  size: 20,
                  color: AppColors.successOf(context),
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  'Gedaan',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.successOf(context),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            )
          : next && !open
          ? FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, AppSpacing.minTouch),
              ),
              onPressed: start,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Start'),
            )
          : chip ??
                (open
                    ? Icon(
                        Icons.expand_less,
                        size: 22,
                        color: theme.colorScheme.onSurfaceVariant,
                      )
                    : const RowArrow()),
    );
    if (!open) return row;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (detail != null && detail.exercises.isNotEmpty)
                InkWell(
                  onTap: () => context.push(Routes.routineDetail(session.id)),
                  child: Padding(
                    // Under the name of the session, past its day.
                    padding: EdgeInsets.only(
                      left: scaler.scale(26) + AppSpacing.md,
                      bottom: AppSpacing.xs,
                    ),
                    child: _SessionTable(detail: detail),
                  ),
                ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => start(lighter: true),
                      child: const Text('Lichter'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, AppSpacing.minTouch),
                      ),
                      onPressed: start,
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Start'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// What the check says of a session, with a tap for where it comes from.
class _CheckChip extends ConsumerWidget {
  const _CheckChip({required this.check});

  final TrainingCheck check;

  @override
  Widget build(BuildContext context, WidgetRef ref) => InkWell(
    onTap: () => showCheckSheet(context, ref, TodayCheck(lead: check)),
    borderRadius: BorderRadius.circular(8),
    child: _Chip(
      text: switch (check.verdict) {
        CheckVerdict.ready => 'klaar',
        CheckVerdict.note => 'let op',
        CheckVerdict.wait => 'beter wachten',
      },
      color: checkColor(context, check.verdict),
    ),
  );
}

/// Schema's besides the one followed, one line per kind, open on a tap.
class _Shelf extends StatelessWidget {
  const _Shelf({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ExpansionTile(
      shape: const Border(),
      collapsedShape: const Border(),
      tilePadding: const EdgeInsets.symmetric(horizontal: kPageInset),
      childrenPadding: EdgeInsets.zero,
      title: Row(
        children: [
          Expanded(child: Text(title)),
          Text(
            '${children.length}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      children: children,
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      text,
      style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color),
    ),
  );
}
