import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/recovery.dart' show bodyLoadKg;
import '../../../core/calc/schedule.dart' show trainingDay;
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/widgets/app_hero.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/messages.dart';
import '../../../core/widgets/exercise_image.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../../../core/widgets/rows.dart';
import '../../../routing/routes.dart';
import '../../progress/presentation/plateau_card.dart';
import '../../progress/presentation/progress_providers.dart';
import '../../prompts/data/moment_facts.dart';
import '../../prompts/presentation/moment_answer_card.dart';
import '../../workout/domain/set_columns.dart';
import '../../workout/presentation/pr_attempt_screen.dart';
import '../../workout/presentation/set_table.dart';
import '../../workout/presentation/workout_providers.dart' show setValues;
import 'custom_exercise_screen.dart';
import 'exercise_providers.dart';
import 'machines.dart';
import '../../../core/widgets/appear.dart';

/// The eight the app comes with, for the moment the list of your own has not
/// arrived yet.
final _builtInCategories = [
  for (final category in ExerciseCategory.values) CategoryChoice(category),
];

/// The padding of every tab: room at the bottom to scroll the last of it
/// out from under the PR button, which floats over all four.
const _underButton = EdgeInsets.fromLTRB(
  kPageInset,
  AppSpacing.lg,
  kPageInset,
  96,
);

/// The same for a tab of cards, or of rows that reach both edges.
const _underButtonWide = EdgeInsets.only(top: AppSpacing.sm, bottom: 96);

/// Info, history, charts and records for one exercise.
class ExerciseDetailScreen extends ConsumerWidget {
  const ExerciseDetailScreen({
    super.key,
    required this.exerciseId,
    this.initialTab = 0,
  });

  final String exerciseId;

  /// The tab it opens on: [chartsTab] when it was opened for its progress.
  final int initialTab;

  static const int chartsTab = 2;

  /// Changes how this exercise is done, and with it what a set asks for.
  ///
  /// Works on catalogue exercises too. The bundled types are not always right -
  /// the plank came typed as a body-weight exercise, counted in repetitions -
  /// and being able to put that right in ten seconds beats waiting for a new
  /// version of the app.
  Future<void> _changeCategory(
    BuildContext context,
    WidgetRef ref,
    ExerciseRow row,
  ) async {
    final current = row.categoryChoice;
    final picked = await pickExerciseCategory(
      context,
      current: current,
      options: ref.read(categoryOptionsProvider).value ?? _builtInCategories,
    );
    if (picked == null || picked == current) return;

    await ref.read(databaseProvider).exercisesDao.setCategory(row.id, picked);
    if (!context.mounted) return;
    showMessage(
      context,
      MessageKind.info,
      '${row.name} wordt nu gelogd in '
      '${exerciseCategoryDescription(picked.base).toLowerCase()}',
    );
  }

  /// Starts a run at this exercise's maximum, and steps into it if it begins.
  Future<void> _attemptPr(BuildContext context, ExerciseRow exercise) async {
    final started = await PrAttemptScreen.open(context, exercise: exercise);
    if (started && context.mounted) context.push(Routes.workout);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercise = ref.watch(exerciseByIdProvider(exerciseId));
    final row = exercise.value;
    final gone = exercise.hasError || (exercise.hasValue && row == null);

    return DefaultTabController(
      length: 4,
      initialIndex: initialTab,
      child: Scaffold(
        // Present from the first frame, including while the exercise is still
        // being read. The button you came from flies into this one, and a Hero
        // can only fly to something that is already on the arriving page: put
        // this behind the data and the page lands without it, so the button
        // pops in a frame later instead of moving.
        //
        // It only promises what it can do: until the exercise is there, there
        // is nothing to attempt a record on, so it is shown but not tappable.
        floatingActionButton: gone
            ? null
            : FloatingActionButton.extended(
                onPressed: row == null ? null : () => _attemptPr(context, row),
                icon: const Icon(Icons.emoji_events_outlined),
                label: const Text('PR-poging'),
              ),
        appBar: AppBar(
          // Two lines rather than half a name: what a grip or a stance is
          // stands at the end.
          title: Text(
            row?.name ?? 'Oefening',
            maxLines: 2,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontSize: (row?.name.length ?? 0) > 16 ? 17 : null,
              height: 1.2,
            ),
          ),
          actions: [
            if (row != null) ...[
              IconButton(
                tooltip: row.isFavourite
                    ? 'Uit je favorieten halen'
                    : 'Als favoriet bewaren',
                onPressed: () => ref
                    .read(exerciseEditorProvider)
                    .setFavourite(row.id, favourite: !row.isFavourite),
                icon: Icon(
                  row.isFavourite ? Icons.star : Icons.star_border,
                  color: row.isFavourite ? Colors.amber : null,
                ),
              ),
              if (row.isCustom)
                IconButton(
                  tooltip: 'Bewerken',
                  onPressed: () => CustomExerciseScreen.open(
                    context,
                    exerciseId: exerciseId,
                  ),
                  icon: const Icon(Icons.edit_outlined),
                ),
              PopupMenuButton<String>(
                popUpAnimationStyle: AppMotion.popup,
                onSelected: (value) {
                  if (value == 'category') _changeCategory(context, ref, row);
                },
                itemBuilder: (context) => [
                  menuItem(
                    value: 'category',
                    icon: Icons.tune,
                    label: 'Type wijzigen',
                  ),
                ],
              ),
            ],
          ],
          // All four in sight on a narrow phone with large letters: a name
          // gets smaller rather than fading out at the edge, as in the
          // schema's panel (DECISIONS 288).
          bottom: const EvenTabBar(
            names: ['Info', 'Geschiedenis', 'Grafieken', 'Records'],
          ),
        ),
        body: Arriving(
          child: exercise.when(
            loading: () => const PageLoading(),
            error: (error, _) => ErrorState(
              error: error,
              onRetry: () => ref.invalidate(exerciseByIdProvider(exerciseId)),
            ),
            data: (row) {
              if (row == null) {
                return const EmptyState(
                  icon: Icons.help_outline,
                  title: 'Oefening niet gevonden',
                  message: 'Deze oefening bestaat niet meer.',
                );
              }

              return TabBarView(
                children: [
                  _InfoTab(exercise: row),
                  _HistoryTab(exercise: row),
                  _ChartsTab(
                    exerciseId: exerciseId,
                    category: ExerciseCategory.fromWire(row.category),
                  ),
                  _RecordsTab(exercise: row),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _InfoTab extends ConsumerWidget {
  const _InfoTab({required this.exercise});

  final ExerciseRow exercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final secondary = decodeSecondaryMuscles(exercise.secondaryMuscles);
    final images = ref.watch(exerciseImagesProvider).value;
    final paths = ref.watch(appPathsProvider).value;

    return ListView(
      padding: _underButton,
      children: [
        // From the library's list it flies here (DECISIONS 311).
        AppHero(
          tag: exerciseHeroTag(exercise.id),
          child: ExerciseAnimation(
            exercise: exercise,
            manifest: images,
            paths: paths,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            ExerciseThumb(
              exercise: exercise,
              manifest: images,
              paths: paths,
              size: 56,
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(exercise.name, style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    exercise.categoryAndEquipment,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  _PlateauMark(exerciseId: exercise.id),
                  // Such a drawing looks like a photograph of a real machine
                  // and is regularly wrong about how one works. Nobody
                  // remembers months later which picture came from where, so
                  // the app remembers it for them.
                  if (exercise.imagesGenerated) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Icon(
                          Icons.auto_awesome,
                          size: 14,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            'Afbeelding getekend door AI, geen foto van de '
                            'uitvoering',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        _Machines(exercise: exercise),
        const SectionHeader(
          'Spiergroepen',
          padding: EdgeInsets.only(top: AppSpacing.xl, bottom: AppSpacing.sm),
        ),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            Chip(
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              avatar: CircleAvatar(
                backgroundColor: AppColors.forMuscle(exercise.primaryMuscle),
                radius: 6,
              ),
              label: Text(
                '${Formatters.muscle(exercise.primaryMuscle)} (primair)',
              ),
            ),
            for (final muscle in secondary)
              Chip(
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                avatar: CircleAvatar(
                  backgroundColor: AppColors.forMuscle(muscle),
                  radius: 6,
                ),
                label: Text(Formatters.muscle(muscle)),
              ),
          ],
        ),
        if (exercise.instructions != null &&
            exercise.instructions!.trim().isNotEmpty) ...[
          const SectionHeader(
            'Uitvoering',
            padding: EdgeInsets.only(top: AppSpacing.xl, bottom: AppSpacing.sm),
          ),
          Text(exercise.instructions!, style: theme.textTheme.bodyMedium),
        ],
      ],
    );
  }
}

/// A quiet line under the type while the exercise stands still, leading to
/// the card that says more about it.
class _PlateauMark extends ConsumerWidget {
  const _PlateauMark({required this.exerciseId});

  final String exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final found = ref.watch(exercisePlateauProvider(exerciseId));
    if (found == null) return const Reveal(child: null);
    final theme = Theme.of(context);
    final weeks = found.plateau.weeksAt(DateTime.now());
    final step = found.step;

    return Reveal(
      child: InkWell(
        onTap: () {
          final tabs = DefaultTabController.of(context);
          if (AppMotion.reduced(context)) {
            tabs.index = ExerciseDetailScreen.chartsTab;
          } else {
            tabs.animateTo(
              ExerciseDetailScreen.chartsTab,
              duration: AppMotion.move,
              curve: AppMotion.moveCurve,
            );
          }
        },
        child: Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: Row(
            children: [
              Icon(
                step != null
                    ? Icons.check
                    : found.plateau.isFalling
                    ? Icons.trending_down
                    : Icons.trending_flat,
                size: 14,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                step != null
                    ? 'Je pakt het aan'
                    : found.plateau.isFalling
                    ? 'Zakt al $weeks ${weeks == 1 ? 'week' : 'weken'}'
                    : 'Staat $weeks weken stil',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Icon(
                Icons.chevron_right,
                size: 14,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The machines you do it on, there for what stands in a gym.
class _Machines extends ConsumerWidget {
  const _Machines({required this.exercise});

  final ExerciseRow exercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final machines =
        ref.watch(exerciseMachinesProvider(exercise.id)).value ?? const [];
    if (machines.isEmpty && !exercise.isOnStack) {
      return const Reveal(child: null);
    }

    return Reveal(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(
            'Toestellen',
            padding: EdgeInsets.only(top: AppSpacing.xl, bottom: AppSpacing.sm),
          ),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final machine in machines)
                  LooseRow(
                    title: machine.name,
                    subtitle: machineSetup(machine, exercise),
                    trailing: const RowArrow(),
                    inset: AppSpacing.lg,
                    onTap: () => editMachine(
                      context,
                      ref,
                      exercise: exercise,
                      machine: machine,
                    ),
                  ),
                NewMachineRow(onTap: () => _add(context, ref)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final machine = await addMachine(context, ref, exercise: exercise);
    // The first is the one you are on; after that a session says which.
    if (machine == null || exercise.machineId != null || !context.mounted) {
      return;
    }
    await useMachine(context, ref, exercise: exercise, machine: machine);
  }
}

class _HistoryTab extends ConsumerWidget {
  const _HistoryTab({required this.exercise});

  final ExerciseRow exercise;

  /// Every month with a session in it, the newest first. A session after
  /// midnight belongs to the evening before.
  static List<(DateTime, List<ExerciseSession>)> _months(
    List<ExerciseSession> sessions,
  ) {
    final months = <(DateTime, List<ExerciseSession>)>[];
    for (final session in sessions) {
      final day = trainingDay(session.date);
      final month = DateTime(day.year, day.month);
      if (months.isEmpty || months.last.$1 != month) months.add((month, []));
      months.last.$2.add(session);
    }
    return months;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(exerciseSessionsProvider(exercise.id));
    final formatters = ref.watch(formattersProvider);
    final recordSetIds = {
      for (final record
          in ref.watch(exerciseRecordsProvider(exercise.id)).value ??
              const <PersonalRecordRow>[])
        ?record.workoutSetId,
    };

    return Arriving(
      child: sessions.when(
        loading: () => const PageLoading(),
        error: (error, _) => ErrorState(
          error: error,
          onRetry: () => ref.invalidate(exerciseSessionsProvider(exercise.id)),
        ),
        data: (list) {
          if (list.isEmpty) {
            return const EmptyState(
              icon: Icons.history,
              title: 'Nog niet gedaan',
              message: 'Zodra je deze oefening logt, zie je hier elke sessie.',
            );
          }

          final columns = filledColumns(
            list.expand((s) => s.sets).map(setValues),
          );
          // A heading per month, then its days: one flat list, so only what
          // is in sight is built.
          final items = <Object>[
            for (final month in _months(list)) ...[month, ...month.$2],
          ];

          return Column(
            children: [
              // Said once, and it stays while the days scroll under it.
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md + AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.md + AppSpacing.lg,
                  AppSpacing.xs,
                ),
                child: SetTableHeader(
                  columns: columns,
                  formatters: formatters,
                  addedWeight:
                      ExerciseCategory.fromWire(exercise.category) ==
                      ExerciseCategory.bodyweight,
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.only(bottom: 96),
                  itemCount: items.length,
                  itemBuilder: (context, index) => switch (items[index]) {
                    (final DateTime month, final List<ExerciseSession> days) =>
                      SectionHeader(
                        month.year == DateTime.now().year
                            ? Formatters.monthName(month)
                            : Formatters.monthYear(month),
                        note: '${days.length} keer',
                        padding: EdgeInsets.fromLTRB(
                          kPageInset,
                          index == 0 ? AppSpacing.sm : AppSpacing.lg,
                          kPageInset,
                          AppSpacing.sm,
                        ),
                      ),
                    final ExerciseSession session => _SessionCard(
                      session: session,
                      columns: columns,
                      formatters: formatters.onPulley(
                        session.workoutExercise.pulley,
                      ),
                      recordSetIds: recordSetIds,
                    ),
                    _ => const SizedBox.shrink(),
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// One day of this exercise: when, what it was done on, and its sets.
class _SessionCard extends StatelessWidget {
  const _SessionCard({
    required this.session,
    required this.columns,
    required this.formatters,
    required this.recordSetIds,
  });

  final ExerciseSession session;
  final List<KeypadFieldKind> columns;
  final Formatters formatters;
  final Set<String> recordSetIds;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final day = trainingDay(session.date);
    final labels = labelsOf(session.sets);
    final about = [
      ?machineOf(session.machine, session.workoutExercise.pulley),
      if (session.workoutExercise.notes?.trim() case final notes?
          when notes.isNotEmpty)
        notes,
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: AppCard(
        onTap: () => context.push(Routes.workoutLookBack(session.workout.id)),
        padding: const EdgeInsets.only(
          left: AppSpacing.sm,
          right: AppSpacing.lg,
          bottom: AppSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.sm,
                AppSpacing.md,
                0,
                AppSpacing.xs,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          Formatters.capitalised(
                            '${Formatters.weekday(day)} ${day.day}',
                          ),
                          style: theme.textTheme.titleSmall,
                        ),
                        for (final line in about)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              line,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: muted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, size: 20, color: muted),
                ],
              ),
            ),
            for (final (i, set) in session.sets.indexed)
              SetTableRow(
                row: set,
                label: labels[i],
                columns: columns,
                formatters: formatters,
                height: kReadSetHeight,
                isRecord: recordSetIds.contains(set.id),
              ),
          ],
        ),
      ),
    );
  }
}

class _ChartsTab extends ConsumerStatefulWidget {
  const _ChartsTab({required this.exerciseId, required this.category});

  final String exerciseId;
  final ExerciseCategory category;

  @override
  ConsumerState<_ChartsTab> createState() => _ChartsTabState();
}

class _ChartsTabState extends ConsumerState<_ChartsTab> {
  ExerciseMetric _metric = ExerciseMetric.oneRm;
  ChartRange _range = ChartRange.quarter;

  @override
  Widget build(BuildContext context) {
    final sessions = ref
        .watch(exerciseSessionsProvider(widget.exerciseId))
        .value;
    final formatters = ref.watch(formattersProvider);

    if (sessions == null) {
      return const PageLoading();
    }
    if (sessions.isEmpty) {
      return const EmptyState(
        icon: Icons.show_chart,
        title: 'Nog geen grafiek',
        message: 'Log deze oefening een paar keer om je lijn te zien.',
      );
    }

    // Which lines make sense here follows the exercise: a plank has no
    // one-rep max, a run has no volume in kilograms. If the exercise has since
    // been re-typed the chosen metric may no longer be on offer, so fall back
    // to the first rather than draw an empty chart.
    final metrics = ExerciseMetric.forSessions(widget.category, sessions);
    final metric = metrics.contains(_metric) ? _metric : metrics.first;

    final exercise = widget.category == ExerciseCategory.bodyweight
        ? ref.watch(exerciseByIdProvider(widget.exerciseId)).value
        : null;
    final points = buildExerciseSeries(
      sessions: sessions,
      metric: metric,
      range: _range,
      bodyLoadKg: exercise == null
          ? 0
          : bodyLoadKg(
              exercise.name,
              exercise.primaryMuscle,
              bodyWeightKg: ref
                  .watch(bodyWeightSeriesProvider)
                  .value
                  ?.lastOrNull
                  ?.value,
            ),
    );
    final plateau = ref.watch(exercisePlateauProvider(widget.exerciseId));

    final theme = Theme.of(context);
    final best = points.isEmpty
        ? null
        : points.reduce((a, b) => b.value > a.value ? b : a);

    return ListView(
      padding: _underButtonWide,
      children: [
        StallCard(exerciseId: widget.exerciseId),
        Reveal(
          child: plateau != null
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    MomentAnswerCard(
                      moment: CoachMoment.plateau,
                      subject: MomentSubject.plateau(
                        plateau.exercise.id,
                        plateau.plateau.since,
                      ),
                      // Once you chose what to do, the coach need not think it over.
                      askNow: plateau.step == null,
                      about:
                          'mijn ${plateau.exercise.name} die '
                          '${plateau.plateau.isFalling ? 'zakt' : 'stilstaat'}',
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        0,
                        AppSpacing.md,
                        AppSpacing.md,
                      ),
                    ),
                  ],
                )
              : null,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: kPageInset),
          child: Align(
            alignment: Alignment.centerLeft,
            child: QuietPicker(
              values: metrics,
              selected: metric,
              label: (value) => value.labelFor(widget.category),
              shown: metric.labelFor(widget.category),
              tooltip: 'Kies wat de lijn toont',
              onChanged: (value) => setState(() => _metric = value),
            ),
          ),
        ),
        if (points.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: kPageInset),
            child: BigNumber.of(_format(metric, points.last.value, formatters)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              kPageInset,
              AppSpacing.sm,
              kPageInset,
              0,
            ),
            child: Text.rich(
              _said(theme, metric, points, formatters),
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        TrendLineChart(
          points: points,
          height: 220,
          edgeToEdge: true,
          markAt: plateau?.plateau.fallingSince ?? plateau?.plateau.since,
          valueLabel: (value) =>
              formatExerciseMetric(metric, value, formatters),
          displayScale: switch (metric) {
            ExerciseMetric.oneRm ||
            ExerciseMetric.bestSet ||
            ExerciseMetric.rpeOneRm ||
            ExerciseMetric.volume => formatters.toDisplayWeight(1),
            ExerciseMetric.furthest ||
            ExerciseMetric.totalDistance => formatters.toDisplayDistance(1),
            _ => 1.0,
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            kPageInset,
            AppSpacing.md,
            kPageInset,
            AppSpacing.md,
          ),
          child: ChoiceBar(
            values: ChartRange.values,
            selected: _range,
            label: (range) => range.label,
            onChanged: (range) => setState(() => _range = range),
          ),
        ),
        Reveal(
          child: best != null
              ? RowList(
                  children: [
                    LooseRow(
                      title: 'Beste',
                      subtitle: Formatters.date(best.at),
                      value: _format(metric, best.value, formatters),
                    ),
                    LooseRow(
                      title: 'Keer gedaan',
                      subtitle: 'Sinds ${Formatters.date(points.first.at)}',
                      value: '${points.length}',
                    ),
                  ],
                )
              : null,
        ),
      ],
    );
  }

  /// What the number is, and how far it came since the first of the line.
  TextSpan _said(
    ThemeData theme,
    ExerciseMetric metric,
    List<ChartPoint> points,
    Formatters formatters,
  ) {
    final what = metric == ExerciseMetric.oneRm
        ? widget.category == ExerciseCategory.bodyweight
              ? 'Zoveel til je naar schatting één keer, je lichaam meegeteld.'
              : 'Zoveel til je naar schatting één keer.'
        : 'Je laatste keer, ${Formatters.trainedDay(points.last.at).toLowerCase()}.';
    if (points.length < 2) return TextSpan(text: what);
    final since =
        'op ${Formatters.unbroken(Formatters.dayMonth(points.first.at))}';
    final change = points.last.value - points.first.value;
    final size = _format(metric, change.abs(), formatters);
    // Compared as it is shown: a difference nobody can see is none.
    if (_format(metric, points.last.value, formatters) ==
        _format(metric, points.first.value, formatters)) {
      return TextSpan(text: '$what Dat is evenveel als $since.');
    }
    return TextSpan(
      text: '$what Dat is ',
      children: [
        TextSpan(
          text: Formatters.unbroken('$size ${change > 0 ? 'meer' : 'minder'}'),
          style: TextStyle(
            color: change > 0 ? AppColors.successOf(context) : null,
            fontWeight: FontWeight.w500,
          ),
        ),
        TextSpan(text: ' dan $since.'),
      ],
    );
  }

  String _format(ExerciseMetric metric, double value, Formatters formatters) =>
      formatExerciseMetric(metric, value, formatters, withUnit: true);
}

/// The number the page is about, with its unit small beside it.
class _RecordsTab extends ConsumerWidget {
  const _RecordsTab({required this.exercise});

  final ExerciseRow exercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = ref.watch(exerciseRecordsProvider(exercise.id));
    final formatters = ref.watch(formattersProvider);

    return Arriving(
      child: records.when(
        loading: () => const PageLoading(),
        error: (error, _) => ErrorState(
          error: error,
          onRetry: () => ref.invalidate(exerciseRecordsProvider(exercise.id)),
        ),
        data: (list) {
          if (list.isEmpty) {
            return const EmptyState(
              icon: Icons.emoji_events_outlined,
              title: 'Nog geen records',
              message:
                  'Je eerste afgevinkte set van deze oefening levert meteen '
                  'records op.',
            );
          }

          double? of(PrType type) =>
              list.where((r) => r.recordType == type.wire).firstOrNull?.value;
          final best = of(PrType.maxWeight);
          // With help, less weight is the progress: a goal to grow towards
          // says nothing there.
          final hasGoal =
              best != null &&
              ExerciseCategory.fromWire(exercise.category) !=
                  ExerciseCategory.assistedBodyweight;

          return ListView(
            padding: _underButtonWide,
            children: [
              if (hasGoal)
                _Goal(
                  exercise: exercise,
                  bestKg: best,
                  estimateKg: of(PrType.est1rm),
                ),
              RowList(
                lineAbove: hasGoal,
                children: [
                  for (final record in list)
                    LooseRow(
                      title: PrType.fromWire(record.recordType).label,
                      subtitle: Formatters.date(
                        DateTime.fromMillisecondsSinceEpoch(record.achievedAt),
                      ),
                      value: _value(record, formatters),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  String _value(PersonalRecordRow record, Formatters formatters) {
    switch (PrType.fromWire(record.recordType)) {
      case PrType.maxReps:
        return '${record.value.round()}';
      case PrType.maxSetVolume:
        return formatters.volume(record.value);
      case PrType.maxWeight:
        return formatters.weight(record.value);
      case PrType.est1rm:
        return formatters.estimate(record.value);
      case PrType.maxDuration:
        return Formatters.duration(record.value.round());
      case PrType.maxDistance:
        return formatters.distance(record.value);
    }
  }
}

/// The weight you work towards, and how far you are. A tap changes it.
class _Goal extends ConsumerWidget {
  const _Goal({
    required this.exercise,
    required this.bestKg,
    required this.estimateKg,
  });

  final ExerciseRow exercise;

  /// The heaviest you lifted, and what you could lift once by the estimate.
  final double bestKg;
  final double? estimateKg;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formatters = ref.watch(formattersProvider);
    final goal = exercise.goalKg;
    if (goal == null) {
      return LooseRow(
        title: 'Doel instellen',
        subtitle: 'Het gewicht waar je naartoe werkt',
        trailing: const RowArrow(),
        onTap: () => _change(context, ref, formatters),
      );
    }

    // Compared as they are shown: 100 kg typed in pounds is a hair off.
    final left =
        formatters.toDisplayWeight(goal) - formatters.toDisplayWeight(bestKg);
    final reached = left <= 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LooseRow(
          title: 'Doel',
          subtitle: reached
              ? 'Gehaald, je zwaarste is ${formatters.weight(bestKg)}'
              : 'Nog ${formatters.weight(formatters.fromDisplayWeight(left))}'
                    '${(estimateKg ?? 0) >= goal ? ', en je geschatte 1RM haalt het al' : ''}',
          subtitleColor: reached ? AppColors.successOf(context) : null,
          value: formatters.weight(goal),
          trailing: const RowArrow(),
          onTap: () => _change(context, ref, formatters),
        ),
        ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              kPageInset,
              AppSpacing.xs,
              kPageInset,
              AppSpacing.lg,
            ),
            child: MovingBar(
              value: (bestKg / goal).clamp(0.0, 1.0),
              minHeight: 4,
              borderRadius: BorderRadius.circular(2),
              color: reached ? AppColors.successOf(context) : null,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _change(
    BuildContext context,
    WidgetRef ref,
    Formatters formatters,
  ) async {
    final goal = exercise.goalKg;
    final answer = await promptForText(
      context,
      title: 'Doel in ${formatters.weightUnitLabel}',
      // Without a dot for the thousands, which would be read as a comma.
      initialValue: goal == null
          ? null
          : formatters
                .toDisplayWeight(goal)
                .toString()
                .replaceFirst(RegExp(r'\.0$'), '')
                .replaceFirst('.', ','),
      hintText: goal == null ? null : 'Leeg is geen doel',
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      problem: (text) {
        if (text.trim().isEmpty) {
          return goal == null ? 'Vul een gewicht in' : null;
        }
        final value = _number(text);
        return value == null || value <= 0 || value > 2000
            ? 'Vul een gewicht in, zoals 100 of 82,5'
            : null;
      },
    );
    if (answer == null) return;
    final value = _number(answer);
    await ref
        .read(exerciseEditorProvider)
        .setGoal(
          exercise.id,
          value == null ? null : formatters.fromDisplayWeight(value),
        );
  }

  static double? _number(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));
}
