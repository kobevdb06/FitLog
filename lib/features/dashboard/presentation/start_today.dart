import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/calc/routine_time.dart';
import '../../../core/calc/schedule.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/rows.dart';
import '../../../routing/routes.dart';
import '../../chat/presentation/chat_providers.dart';
import '../../plans/presentation/plan_providers.dart';
import '../../progress/presentation/recovery_providers.dart';
import '../../progress/presentation/recovery_view.dart';
import '../../prompts/data/moment_facts.dart';
import '../../prompts/presentation/moment_answer_card.dart';
import '../../prompts/presentation/prompt_providers.dart';
import '../../readiness/domain/training_check.dart';
import '../../readiness/presentation/check_providers.dart';
import '../../readiness/presentation/check_sheet.dart';
import '../../routines/presentation/routine_providers.dart';
import '../../routines/presentation/routine_start.dart';
import '../../workout/domain/workout_notice.dart';
import '../../workout/presentation/workout_providers.dart';
import '../domain/today_plan.dart';
import 'today_providers.dart';
import '../../../core/widgets/appear.dart';

/// What today is for: the session you have open, the one that is next, or
/// a day off.
///
/// It says no more than it knows - [buildTodayPlan] tells which rung of the
/// ladder is talking.
class StartToday extends ConsumerWidget {
  const StartToday({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activeWorkoutProvider).value;
    if (active != null) {
      return Swap(
        shown: 'running',
        child: _Running(active: active),
      );
    }

    final plan = ref.watch(todayPlanProvider);
    return Swap(
      shown: plan.kind,
      child: switch (plan.kind) {
        TodayPlanKind.none => const _NoRoutines(),
        TodayPlanKind.rest => _Rest(plan: plan),
        TodayPlanKind.planWeekDone => _PlanWeekDone(plan: plan),
        _ => _Session(plan: plan),
      },
    );
  }
}

/// The large line of the page.
class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: kPageInset),
    child: PageTitle(text),
  );
}

/// The quiet lines under it.
class _Said extends StatelessWidget {
  const _Said(this.text, {this.onTap, this.check});

  final String text;

  /// What the check has against it, on a line of its own above.
  final TrainingCheck? check;

  /// Opens the check.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (text.isEmpty && check == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final body = Container(
      width: double.infinity,
      constraints: BoxConstraints(
        minHeight: onTap == null ? 0 : AppSpacing.minTouch,
      ),
      padding: const EdgeInsets.fromLTRB(
        kPageInset,
        AppSpacing.sm,
        kPageInset,
        AppSpacing.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (check case final check?) ...[
            CheckLine(check: check, onTap: onTap!, maxLines: 3),
            const SizedBox(height: AppSpacing.xs),
          ],
          Text(
            text,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return body;
    return Semantics(
      button: true,
      hint: 'Toont de check',
      child: InkWell(onTap: onTap, child: body),
    );
  }
}

/// What is about the session on the left, the one big button on the right.
class _StartRow extends StatelessWidget {
  const _StartRow({
    required this.title,
    required this.subtitle,
    required this.button,
    this.onTap,
    this.tooltip,
  });

  final String title;
  final String? subtitle;
  final Widget button;
  final VoidCallback? onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    // Side by side until the letters leave no room for both.
    final under = MediaQuery.textScalerOf(context).scale(1) > 1.5;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LooseRow(
            title: title,
            subtitle: subtitle,
            onTap: onTap,
            tooltip: tooltip,
            trailing: under ? null : button,
          ),
          if (under)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                kPageInset,
                0,
                kPageInset,
                AppSpacing.md,
              ),
              child: button,
            ),
        ],
      ),
    );
  }
}

/// The one main action, or the same in grey where doing nothing is just as
/// good.
class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.onPressed,
    this.icon,
    this.quiet = false,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final icon = this.icon == null ? null : Icon(this.icon, size: 22);
    final text = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(label, maxLines: 1, softWrap: false),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.mainButton),
      child: quiet
          ? OutlinedButton.icon(onPressed: onPressed, icon: icon, label: text)
          : FilledButton.icon(onPressed: onPressed, icon: icon, label: text),
    );
  }
}

/// One or more routines to start, whichever rung of the ladder they came
/// from.
class _Session extends ConsumerWidget {
  const _Session({required this.plan});

  final TodayPlan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lead = plan.lead!;
    final check = ref.watch(todayCheckProvider);
    if (check != null && check.lead.verdict == CheckVerdict.wait) {
      return _Wait(check: check);
    }
    final routine = lead.routine;
    final lift = ref.watch(todayLiftProvider(routine.id)).value;
    final formatters = ref.watch(formattersProvider);
    void sheet() => showCheckSheet(context, ref, check!);

    final ready = check?.lead.verdict == CheckVerdict.ready;
    final last = lift?.lastBestKg;
    final said = [
      if (ready) _readyLine(check!.lead),
      ..._about(lead),
      if (!lead.doneToday)
        if (last != null)
          'Vorige keer deed je ${Formatters.unbroken(formatters.weight(last))} '
              'op de ${lift!.exercise.name}.'
        else
          _lastDone(lead),
    ].join(' ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(
          lead.doneToday
              ? '${routine.name} is gedaan'
              : ready
              ? 'Klaar voor ${routine.name}'
              : routine.name,
        ),
        // One sign against it: go, and know it.
        _Said(
          said,
          check: ready ? null : check?.lead,
          onTap: check == null ? null : sheet,
        ),
        if (lift != null && !lead.doneToday) _LiftLine(lift: lift),
        _RoutineRow(
          routineId: routine.id,
          button: _Pill(
            label: lead.doneToday ? 'Nog een keer' : 'Start',
            icon: lead.doneToday ? null : Icons.play_arrow_rounded,
            quiet: lead.doneToday,
            onPressed: () => startSession(context, ref, routineId: routine.id),
          ),
        ),
        if (plan.rest.isNotEmpty) ...[
          SectionHeader(switch (plan.kind) {
            TodayPlanKind.favourites => 'Of een van deze',
            TodayPlanKind.plan => 'Nog deze week',
            _ => 'Ook vandaag',
          }, padding: _headingPadding),
          RowList(
            children: [
              for (final other in plan.rest)
                LooseRow(
                  title: other.routine.name,
                  subtitle: other.doneToday ? 'Gedaan' : null,
                  subtitleColor: AppColors.successOf(context),
                  onTap: () =>
                      context.push(Routes.routineDetail(other.routine.id)),
                  tooltip: 'Bekijk de routine',
                  trailing: other.doneToday
                      ? Icon(Icons.check, color: AppColors.successOf(context))
                      : _PlayButton(
                          onPressed: () => startSession(
                            context,
                            ref,
                            routineId: other.routine.id,
                          ),
                        ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      ],
    );
  }

  /// What the page knows about why this one is here.
  List<String> _about(PlannedRoutine lead) => switch (plan.kind) {
    TodayPlanKind.plan => [
      '${plan.schema!.name}, week ${plan.schema!.week} van '
          '${plan.schema!.weeks}, ${plan.schema!.done.length} van '
          '${plan.schema!.sessions.length} gedaan.',
    ],
    TodayPlanKind.allDone => ['Alles van vandaag is gedaan.'],
    _ when lead.doneToday => ['Vandaag al gedaan.'],
    TodayPlanKind.favourites => ['Een van je favorieten.'],
    TodayPlanKind.scheduled => const [],
    // Nothing planned and nothing starred, so it says what is really going
    // on rather than suggesting today had anything to do with it.
    _ => ['Hier was je het langst niet mee bezig.'],
  };

  static String _lastDone(PlannedRoutine lead) {
    final last = lead.routine.lastPerformedAt;
    if (last == null) return 'Nog nooit gedaan.';
    final at = DateTime.fromMillisecondsSinceEpoch(last);
    return 'Laatst gedaan ${Formatters.trainedDay(at).toLowerCase()}.';
  }

  /// `Je borst en schouders zijn hersteld en je sliep 7 u 40.`
  static String _readyLine(TrainingCheck check) {
    final muscles = [for (final m in check.muscles.take(2)) m.muscle];
    final slept = check.body.slept;
    final nearly = check.muscles.any((m) => m.left > Duration.zero);
    final sleep = slept == null ? null : 'je sliep ${checkHours(slept)}';
    if (muscles.isEmpty) {
      return sleep == null ? '' : '${Formatters.capitalised(sleep)}.';
    }
    return 'Je ${muscleWords(muscles)} ${nearly ? 'bijna ' : ''}hersteld'
        '${sleep == null ? '' : ' en $sleep'}.';
  }
}

const _headingPadding = EdgeInsets.fromLTRB(
  kPageInset,
  AppSpacing.lg,
  kPageInset,
  AppSpacing.xs,
);

/// `borst is`, `schouders zijn`, `borst en schouders zijn`: muscles as the
/// subject of a sentence.
String muscleWords(List<String> muscles) {
  if (muscles.length > 1) {
    return '${muscles.sublist(0, muscles.length - 1).join(', ')} en '
        '${muscles.last} zijn';
  }
  final one = muscles.single;
  // Biceps and quadriceps are one muscle, shoulders and calves are two.
  final many =
      !one.endsWith('ceps') && (one.endsWith('s') || one.endsWith('en'));
  return '$one ${many ? 'zijn' : 'is'}';
}

/// How many exercises, about how long, and what to do with it.
class _RoutineRow extends ConsumerWidget {
  const _RoutineRow({
    required this.routineId,
    required this.button,
    this.title,
  });

  final String routineId;
  final Widget button;

  /// In place of the number of exercises, which then goes on the line under.
  final String? title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(routineDetailProvider(routineId)).value;
    final minutes = detail == null
        ? 0
        : estimatedRoutineMinutes(
            [
              for (final (i, exercise) in detail.exercises.indexed)
                for (final set in exercise.sets)
                  PlannedSetTime(
                    exercise: i,
                    restSeconds: exercise.routineExercise.restSeconds,
                    durationSeconds: set.targetDurationSeconds,
                  ),
            ],
            defaultRestSeconds:
                ref.watch(settingsProvider).value?.defaultRestSeconds ?? 90,
          );
    final exercises = detail == null
        ? ''
        : Formatters.amount(detail.exercises.length, 'oefening', 'oefeningen');
    return _StartRow(
      title: title ?? exercises,
      subtitle: title == null
          ? (minutes == 0 ? null : 'Ongeveer $minutes minuten')
          : [exercises, if (minutes > 0) '$minutes min'].join(', '),
      onTap: () => context.push(Routes.routineDetail(routineId)),
      tooltip: 'Bekijk de routine',
      button: button,
    );
  }
}

/// The main exercise of the session: where it stands and how it got there.
class _LiftLine extends ConsumerWidget {
  const _LiftLine({required this.lift});

  final TodayLift lift;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formatters = ref.watch(formattersProvider);
    final values = [for (final point in lift.points) point.value];
    final now = formatters.workedOut(values.last);
    return InkWell(
      onTap: () => context.push(Routes.exerciseCharts(lift.exercise.id)),
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Flexible(
                    child: Text(
                      lift.exercise.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(now, style: theme.textTheme.titleSmall),
                ],
              ),
            ),
            EdgeLineChart(
              values: values,
              said:
                  'Geschatte 1RM van ${lift.exercise.name}: van '
                  '${formatters.workedOut(values.first)} op '
                  '${Formatters.dayMonth(lift.points.first.at)} naar $now',
            ),
          ],
        ),
      ),
    );
  }
}

/// What the check has against today, with where it comes from behind it.
class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.check, required this.onTap});

  final TrainingCheck check;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTouch),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: kPageInset),
        child: Align(
          alignment: Alignment.centerLeft,
          heightFactor: 1,
          child: CheckLine(check: check, onTap: onTap, maxLines: 3),
        ),
      ),
    ),
  );
}

/// The small round button that starts one of several.
class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Starten',
    onPressed: onPressed,
    style: IconButton.styleFrom(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      foregroundColor: Theme.of(context).colorScheme.onSurface,
      fixedSize: const Size.square(44),
    ),
    icon: const Icon(Icons.play_arrow_rounded, size: 22),
  );
}

/// The session had better wait: why, and what instead - the readiest
/// session of the week, or the same one lighter, or it anyway.
class _Wait extends ConsumerWidget {
  const _Wait({required this.check});

  final TodayCheck check;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lead = check.lead;
    final instead = check.instead;
    final subject = MomentSubject.wait(DateTime.now(), lead.routineId);
    void sheet() => showCheckSheet(context, ref, check);
    void start(String id, {bool lighter = false}) =>
        startSession(context, ref, routineId: id, lighter: lighter);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title('${lead.routineName} kan beter wachten'),
        // Asked once it shows; the answer is in a line below, and whole
        // behind the check.
        MomentAsker(moment: CoachMoment.wait, subject: subject),
        const SizedBox(height: AppSpacing.sm),
        _CheckRow(check: lead, onTap: sheet),
        _WaitCoachLine(subject: subject, onTap: sheet),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            kPageInset,
            AppSpacing.md,
            kPageInset,
            AppSpacing.md,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSpacing.mainButton),
            child: FilledButton.icon(
              onPressed: () => instead == null
                  ? start(lead.routineId, lighter: true)
                  : start(instead.routineId),
              icon: const Icon(Icons.play_arrow_rounded, size: 22),
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  instead == null
                      ? '${lead.routineName}, lichter'
                      : 'Doe vandaag ${instead.routineName}',
                ),
              ),
            ),
          ),
        ),
        RowList(
          lineAbove: true,
          children: [
            if (instead != null)
              LooseRow(
                title: '${lead.routineName}, lichter',
                onTap: () => start(lead.routineId, lighter: true),
                trailing: _PlayButton(
                  onPressed: () => start(lead.routineId, lighter: true),
                ),
              ),
            LooseRow(
              title: 'Toch ${lead.routineName}',
              onTap: () => start(lead.routineId),
              trailing: _PlayButton(onPressed: () => start(lead.routineId)),
            ),
          ],
        ),
      ],
    );
  }
}

/// The start of what the coach said about waiting; the whole of it is in the
/// sheet.
class _WaitCoachLine extends ConsumerWidget {
  const _WaitCoachLine({required this.subject, required this.onTap});

  final String subject;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(coachEnabledProvider)) return const Reveal(child: null);
    final text = ref
        .watch(momentAnswerProvider(CoachMoment.wait, subject))
        .value
        ?.coachText;
    if (text == null) return const Reveal(child: null);
    final theme = Theme.of(context);
    return Reveal(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: kPageInset,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.chat_bubble_outline,
                size: 18,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  text,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A day your own schedule leaves empty.
///
/// It says so rather than reaching for something to offer: a rest day is an
/// answer. What it adds is how far your muscles are and what comes next, and
/// it leaves the door open.
class _Rest extends ConsumerWidget {
  const _Rest({required this.plan});

  final TodayPlan plan;

  /// As many as fit without the page becoming the recovery screen.
  static const _most = 6;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final trained = ref
        .watch(startWeekProvider)
        .fold(0, (sum, day) => sum + day.workouts.length);
    final estimates = [
      ...ref.watch(recoveryEstimatesProvider).value ?? const [],
    ]..sort((a, b) => a.readyAt.compareTo(b.readyAt));
    // What still needs time matters most: with too many, the ones that are
    // long ready go first.
    final shown = estimates.length <= _most
        ? estimates
        : estimates.sublist(estimates.length - _most);
    final next = plan.nextRoutines.firstOrNull;
    final when = plan.nextWeekday == null
        ? null
        : Formatters.nextDayWords(plan.daysUntilNext!, plan.nextWeekday!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Title('Rustdag'),
        _Said(
          [
            if (trained > 0)
              'Je trainde al '
                  '${Formatters.amount(trained, 'keer', 'keer')} deze week.',
            if (next == null)
              'Er staat verder niets in je week.'
            else
              ?_readyBy(ref, next.id, next.name, when!, now),
          ].join(' '),
        ),
        Reveal(
          child: shown.isNotEmpty
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SectionHeader('Herstel', padding: _headingPadding),
                    InkWell(
                      onTap: () => context.push(Routes.muscleRecovery),
                      child: RowList(
                        children: [
                          for (final estimate in shown)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: kPageInset,
                                vertical: AppSpacing.sm,
                              ),
                              child: RecoveryRow(
                                estimate: estimate,
                                now: now,
                                dayOnly: true,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                )
              : null,
        ),
        const Divider(indent: kPageInset, endIndent: kPageInset),
        if (next == null)
          _StartRow(
            title: 'Zin om te trainen?',
            subtitle: null,
            button: _toTrain(context),
          )
        else
          _RoutineRow(
            routineId: next.id,
            title: '$when ${plan.nextRoutines.map((r) => r.name).join(' en ')}',
            button: _toTrain(context),
          ),
      ],
    );
  }

  Widget _toTrain(BuildContext context) => _Pill(
    label: 'Toch trainen',
    quiet: true,
    onPressed: () => context.go(Routes.train),
  );

  /// `Morgen zijn je borst en schouders klaar voor Boven.` - only when that
  /// is what the estimates say.
  String? _readyBy(
    WidgetRef ref,
    String routineId,
    String name,
    String when,
    DateTime now,
  ) {
    final check = ref.watch(trainingCheckProvider(routineId));
    if (check == null) return null;
    final waiting = [
      for (final muscle in check.muscles)
        if (muscle.left > Duration.zero) muscle,
    ];
    if (waiting.isEmpty) return null;
    // Around noon of that day.
    final day = trainingDay(now);
    final then = DateTime(
      day.year,
      day.month,
      day.day + plan.daysUntilNext!,
      12,
    );
    if (waiting.any((m) => now.add(m.left).isAfter(then))) return null;
    final words = muscleWords([for (final m in waiting.take(2)) m.muscle]);
    final verb = words.split(' ').last;
    final subject = words.substring(0, words.length - verb.length - 1);
    return '$when $verb je $subject klaar voor $name.';
  }
}

/// The schema's week is done: every session of it, on whatever days.
class _PlanWeekDone extends ConsumerWidget {
  const _PlanWeekDone({required this.plan});

  final TodayPlan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schema = plan.schema!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Title('Deze week is klaar'),
        _Said(
          schema.week < schema.weeks
              ? 'Alle sessies van deze week zijn gedaan. Maandag begint '
                    'week ${schema.week + 1}.'
              : 'Alle sessies zijn gedaan: dit was de laatste week.',
        ),
        _StartRow(
          title: schema.name,
          subtitle: 'Week ${schema.week} van ${schema.weeks}',
          button: _Pill(
            label: 'Bekijk',
            quiet: true,
            onPressed: () {
              ref
                  .read(trainShelfChoiceProvider.notifier)
                  .show(TrainShelf.plans);
              context.go(Routes.train);
            },
          ),
        ),
      ],
    );
  }
}

class _NoRoutines extends ConsumerWidget {
  const _NoRoutines();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Title('Nog geen routine'),
        const _Said(
          'Maak er een en plan hem op je trainingsdagen, of start meteen een '
          'lege workout.',
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            kPageInset,
            AppSpacing.md,
            kPageInset,
            AppSpacing.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Pill(
                label: 'Lege workout',
                onPressed: () => startSession(context, ref),
              ),
              const SizedBox(height: AppSpacing.sm),
              _Pill(
                label: 'Routine maken',
                quiet: true,
                onPressed: () => context.go(Routes.train),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The session you have open, in the place of today's plan.
///
/// The bar at the bottom already has its name and its clock. What this adds
/// is where you are: the exercise and the set you are on, how far along the
/// session is, and every exercise with its sets (DECISIONS 312).
class _Running extends StatelessWidget {
  const _Running({required this.active});

  final WorkoutDetail active;

  @override
  Widget build(BuildContext context) {
    void open() => context.push(Routes.workout);
    final total = active.totalSets;
    final settled = total - active.pendingSets;
    // The exercise you are on: the first with a set still to do.
    final current = active.exercises.indexWhere((e) => e.openSets > 0);
    final where = (workoutNoticeFor(active)?.body ?? '').replaceAll(
      ' · ',
      ', ',
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(active.workout.name),
        _Said('Je workout loopt.${where.isEmpty ? '' : ' $where.'}'),
        Reveal(
          child: total > 0
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(
                    kPageInset,
                    AppSpacing.lg,
                    kPageInset,
                    0,
                  ),
                  // "1 van 7 sets" below says it already.
                  child: ExcludeSemantics(
                    child: MovingBar(value: settled / total),
                  ),
                )
              : null,
        ),
        _StartRow(
          title: '$settled van $total sets',
          subtitle: null,
          button: _Pill(
            label: 'Ga verder',
            icon: Icons.play_arrow_rounded,
            onPressed: open,
          ),
        ),
        if (active.exercises.isNotEmpty)
          InkWell(
            onTap: open,
            child: RowList(
              lineAbove: true,
              children: [
                for (final (i, exercise) in active.exercises.indexed)
                  _RunningExercise(exercise: exercise, current: i == current),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.sm),
      ],
    );
  }
}

/// One exercise of the running session: its name and a dot for each set,
/// filled once done. The one you are on stands out.
class _RunningExercise extends StatelessWidget {
  const _RunningExercise({required this.exercise, required this.current});

  final WorkoutExerciseDetail exercise;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sets = exercise.ownSets.toList();
    final done = sets.isNotEmpty && exercise.openSets == 0;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTouch),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: kPageInset,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                exercise.exercise.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: current ? FontWeight.w600 : null,
                  color: done ? theme.colorScheme.onSurfaceVariant : null,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Semantics(
              label: '${exercise.doneSets} van ${sets.length} sets gedaan',
              child: ExcludeSemantics(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (i, set) in sets.indexed) ...[
                      if (i > 0) const SizedBox(width: 4),
                      _SetDot(done: set.isDone, skipped: set.isSkipped),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A set: green once done, a ring while still to do, and faint when you
/// skipped it.
class _SetDot extends StatelessWidget {
  const _SetDot({required this.done, required this.skipped});

  final bool done;
  final bool skipped;

  @override
  Widget build(BuildContext context) {
    final edge = AppColors.edgeOf(context);
    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done
            ? AppColors.successOf(context)
            : skipped
            ? edge.withValues(alpha: 0.35)
            : null,
        border: done || skipped ? null : Border.all(color: edge, width: 1.5),
      ),
    );
  }
}
