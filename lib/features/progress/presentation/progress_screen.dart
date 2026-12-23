import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/calc/schedule.dart';
import '../../../core/calc/plateau.dart';
import '../../../core/calc/progress_period.dart';
import '../../../core/calc/main_lifts.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/muscle_bars.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/settled.dart';
import '../../../routing/routes.dart';
import '../../history/presentation/history_providers.dart';
import '../../photos/presentation/photo_providers.dart';
import 'plateau_card.dart';
import 'progress_providers.dart';
import 'recovery_providers.dart';

/// The Voortgang tab: over the period you choose whether your main exercises
/// went up, what has stalled and what you did, and the way in to everything
/// else that tracks progress - your weight among it.
class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(progressPeriodChoiceProvider);

    return Scaffold(
      appBar: const TabHeader(title: 'Voortgang'),
      // A column that is always built, not a list that builds what is in
      // view: scrolled out of sight, a section let go of its numbers, came
      // back empty while they loaded again, and the page jumped to the top
      // on the way back up.
      body: SingleChildScrollView(
        // Clear of the system's bar at the bottom (DECISIONS 293).
        padding: EdgeInsets.only(
          bottom: 32 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _PeriodPicker(),
            // The pill goes at once; the page under it changes in one go,
            // when the numbers of the new period are all there.
            Settled<ProgressPeriod>(
              wanted: period,
              needs: (ref, period) => [
                ref.watch(mainLiftsProvider(period)),
                ref.watch(trainingBucketsProvider(period)),
                ref.watch(muscleSetsProvider(period)),
              ],
              builder: (context, _, period) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SmoothHeight(child: _MainLifts(period: period)),
                  // What went up, then what did not: only there while
                  // something has stalled.
                  const PlateauSection(),
                  const SizedBox(height: AppSpacing.xl),
                  SmoothHeight(child: _Training(period: period)),
                  const SizedBox(height: AppSpacing.sm + 2),
                  SmoothHeight(child: _MuscleSets(period: period)),
                  const _NutritionProgress(),
                  _More(period: period),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The period for the training charts.
class _PeriodPicker extends ConsumerWidget {
  const _PeriodPicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(progressPeriodChoiceProvider);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        kPageInset,
        AppSpacing.sm,
        kPageInset,
        0,
      ),
      child: ChoiceBar(
        values: ProgressPeriod.values,
        selected: period,
        label: (value) => value.label,
        onChanged: ref.read(progressPeriodChoiceProvider.notifier).choose,
      ),
    );
  }
}

/// Whether the exercises you do most went up over the period.
///
/// First after the choice, because it is the question the tab is for: the
/// rest says how much you did, this says what came of it.
class _MainLifts extends ConsumerWidget {
  const _MainLifts({required this.period});

  final ProgressPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final lifts = ref.watch(mainLiftsProvider(period)).value;
    // Nothing until the first answer, rather than the empty text flashing
    // by.
    if (lifts == null) return const SizedBox.shrink();

    if (lifts.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          kPageInset,
          AppSpacing.xl,
          kPageInset,
          0,
        ),
        child: Text(
          'Doe een oefening twee keer in deze periode, en hier staat of ze '
          'vooruitgaat.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_said(lifts, ref.watch(formattersProvider)) case final said?)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              kPageInset,
              AppSpacing.xl,
              kPageInset,
              0,
            ),
            child: PageTitle(said, style: theme.textTheme.headlineSmall),
          ),
        SectionHeader(
          'Hoofdoefeningen',
          // What the kilos are, once for all of them. Repetitions and a time
          // say what they are by their unit.
          note:
              lifts.any(
                (l) =>
                    l.trend.measure == ProgressMeasure.oneRm ||
                    l.trend.measure == ProgressMeasure.loadedOneRm,
              )
              ? 'geschatte 1RM'
              : null,
          padding: const EdgeInsets.fromLTRB(
            kPageInset,
            AppSpacing.xl,
            kPageInset,
            AppSpacing.xs,
          ),
        ),
        RowList(children: [for (final lift in lifts) _LiftRow(lift: lift)]),
      ],
    );
  }

  /// The answer in a sentence, over the ones with two ends to compare.
  String? _said(List<MainLift> lifts, Formatters formatters) {
    final changes = [
      for (final lift in lifts) ?_shownChange(lift.trend, formatters),
    ];
    if (changes.isEmpty) return null;
    final up = changes.where((c) => c > 0).length;
    final all = changes.length;
    if (up == 0) return 'Nog niet sterker in ${period.label}';
    if (all == 1) return 'Je werd sterker op je hoofdoefening';
    if (up == all) return 'Je werd sterker op al je hoofdoefeningen';
    return 'Je werd sterker op $up van je $all hoofdoefeningen';
  }
}

/// How far a lift came, between the two ends as they are shown: the change is
/// what the numbers on screen add up to. Null without two ends to compare.
int? _shownChange(LiftTrend trend, Formatters formatters) =>
    switch (trend.earliest) {
      final from? =>
        _LiftRow._shown(formatters, trend.measure, trend.latest) -
            _LiftRow._shown(formatters, trend.measure, from),
      null => null,
    };

/// One exercise: its name, the line it made, and where it stands with how far
/// it came under it.
class _LiftRow extends ConsumerWidget {
  const _LiftRow({required this.lift});

  final MainLift lift;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formatters = ref.watch(formattersProvider);
    final trend = lift.trend;
    final goal = ref.watch(exerciseGoalsProvider).value?[lift.exercise.id];
    final what = switch (trend.measure) {
      ProgressMeasure.oneRm => 'Geschatte 1RM',
      ProgressMeasure.loadedOneRm => 'Geschatte 1RM met je lichaam',
      ProgressMeasure.reps => 'Meeste herhalingen',
      ProgressMeasure.hold => 'Langste tijd',
    };
    final sessions = Formatters.amount(
      trend.points.length,
      'sessie',
      'sessies',
    );
    final latest = _shown(formatters, trend.measure, trend.latest);
    final change = _shownChange(trend, formatters);
    final up = change != null && change > 0;
    final value = _value(formatters, trend.measure, latest);
    // Without two ends to compare, how often it was done.
    final moved = change == null
        ? sessions
        : _difference(formatters, trend.measure, change);

    return InkWell(
      onTap: () => context.push(Routes.exerciseCharts(lift.exercise.id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: kPageInset,
          vertical: AppSpacing.sm + 2,
        ),
        child: MergeSemantics(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lift.exercise.name,
                      style: theme.textTheme.bodyLarge,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (goal != null)
                      Text(
                        'Doel ${formatters.weight(goal)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              ExcludeSemantics(
                child: SizedBox(
                  // The name needs the room more, in large letters.
                  width: MediaQuery.textScalerOf(context).scale(1) > 1.2
                      ? 48
                      : 74,
                  child: Sparkline(
                    values: [for (final p in trend.points) p.value],
                    height: 28,
                  ),
                ),
              ),
              SizedBox(
                width: MediaQuery.textScalerOf(context).scale(80),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        value,
                        // The header says it once for the eye; a screen
                        // reader hears it with every number.
                        semanticsLabel: '$what $value',
                        style: rowValueStyle(context),
                      ),
                    ),
                    Text(
                      moved,
                      semanticsLabel: change == null
                          ? null
                          : '$moved sinds ${Formatters.dayMonth(trend.since)}',
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: up
                            ? AppColors.successOf(context)
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// [value] as it is shown, in the unit it is shown in: an estimate to the
  /// whole kilo or pound, repetitions and seconds whole.
  static int _shown(
    Formatters formatters,
    ProgressMeasure measure,
    double value,
  ) => switch (measure) {
    ProgressMeasure.oneRm ||
    ProgressMeasure.loadedOneRm => formatters.estimateValue(value),
    _ => value.round(),
  };

  /// A number from [_shown], with its unit.
  static String _value(
    Formatters formatters,
    ProgressMeasure measure,
    int shown,
  ) => switch (measure) {
    ProgressMeasure.oneRm || ProgressMeasure.loadedOneRm =>
      '${formatters.count(shown)} ${formatters.weightUnitLabel}',
    ProgressMeasure.reps => '$shown reps',
    ProgressMeasure.hold => Formatters.minutesSeconds(shown),
  };

  static String _difference(
    Formatters formatters,
    ProgressMeasure measure,
    int change,
  ) {
    if (change == 0) return 'Gelijk';
    final sign = change > 0 ? '+' : '-';
    return '$sign${_value(formatters, measure, change.abs())}';
  }
}

/// What you did over the period: the totals, then the bars of the one you
/// choose.
///
/// One chart with a choice rather than a chart for each: two charts of the
/// same weeks were most of a screen, and the second was read less.
class _Training extends ConsumerWidget {
  const _Training({required this.period});

  final ProgressPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formatters = ref.watch(formattersProvider);
    final measure = ref.watch(trainingMeasureChoiceProvider);
    final buckets = ref.watch(trainingBucketsProvider(period)).value;
    if (buckets == null) return const SizedBox.shrink();

    final labels = [
      for (final b in buckets)
        period.byMonth
            ? Formatters.month(b.start)
            : Formatters.dayMonth(b.start),
    ];
    // As many dates as fit under the bars on a phone with a large font.
    final labelEvery = switch (period) {
      ProgressPeriod.fourWeeks => 1,
      ProgressPeriod.threeMonths => 3,
      ProgressPeriod.year => 2,
    };

    var workouts = 0;
    var sets = 0;
    var volume = 0.0;
    for (final b in buckets) {
      workouts += b.workouts;
      sets += b.sets;
      volume += b.volumeKg;
    }

    final (values, valueLabel) = switch (measure) {
      TrainingMeasure.volume => (
        [for (final b in buckets) b.volumeKg],
        formatters.volume,
      ),
      TrainingMeasure.workouts => (
        [for (final b in buckets) b.workouts.toDouble()],
        (double v) => '${v.round()}',
      ),
      TrainingMeasure.sets => (
        [for (final b in buckets) b.sets.toDouble()],
        (double v) => formatters.count(v.round()),
      ),
    };

    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: AppSpacing.md,
              children: [
                Text('Training', style: _cardTitle(theme)),
                if (workouts > 0)
                  Text(
                    Formatters.amount(workouts, 'workout', 'workouts'),
                    style: rowValueStyle(context),
                  ),
              ],
            ),
            // Without a workout in the period, one line instead of a chart
            // with no bars: that was most of a screen of nothing.
            if (workouts == 0)
              Text('Nog geen workouts in deze periode.', style: muted)
            else ...[
              Text(
                '${Formatters.amount(sets, 'set', 'sets')}, '
                '${formatters.volume(volume)}',
                textAlign: TextAlign.end,
                style: muted,
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: QuietPicker(
                  values: TrainingMeasure.values,
                  selected: measure,
                  label: (value) => value.label,
                  shown:
                      '${measure.label} per ${period.byMonth ? 'maand' : 'week'}',
                  tooltip: 'Kies wat de balken tonen',
                  onChanged: ref
                      .read(trainingMeasureChoiceProvider.notifier)
                      .choose,
                ),
              ),
              SimpleBarChart(
                values: values,
                labels: labels,
                labelEvery: labelEvery,
                valueLabel: valueLabel,
                lastUnfinished: true,
                height: 140,
                barWidth: period == ProgressPeriod.fourWeeks ? 40 : 18,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

TextStyle? _cardTitle(ThemeData theme) =>
    theme.textTheme.titleMedium?.copyWith(fontSize: 18, letterSpacing: -0.2);

/// Where the sets of the period went, and which muscle has fallen behind
/// the stretch before it.
class _MuscleSets extends ConsumerWidget {
  const _MuscleSets({required this.period});

  final ProgressPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formatters = ref.watch(formattersProvider);
    final muscles = ref.watch(muscleSetsProvider(period)).value;
    if (muscles == null) return const SizedBox.shrink();
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    // To the half set: a tenth of a set a week says nothing.
    String perWeek(double sets) => formatters.decimal((sets * 2).round() / 2);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.md,
                    children: [
                      Text('Sets per spiergroep', style: _cardTitle(theme)),
                      Text('per week', style: muted),
                    ],
                  ),
                ),
                // How to read the marks, for whoever wants it once.
                IconButton(
                  tooltip: 'Over sets per spiergroep',
                  icon: const Icon(Icons.info_outline, size: 20),
                  onPressed: () => _explainMuscleSets(context),
                ),
              ],
            ),
            if (muscles.isEmpty)
              Text('Nog geen sets in deze periode.', style: muted)
            else
              MuscleBars(
                bars: [
                  for (final m in muscles)
                    MuscleBar(
                      muscle: m.muscle,
                      value: m.perWeek,
                      usual: m.usualPerWeek,
                      label: perWeek(m.perWeek),
                      lagging: m.lagging,
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// How to read the bars of [_MuscleSets], on request.
Future<void> _explainMuscleSets(BuildContext context) => showAppSheet<void>(
  context: context,
  title: 'Sets per spiergroep',
  builder: (context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
    child: Text(
      'Je werksets per week in deze periode, bij de spiergroep die de '
      'oefening vooral traint. Opwarmsets tellen niet mee, en een deloadweek '
      'ook niet. Het streepje is wat je per week deed in een even lange '
      'periode ervoor; wat daar duidelijk onder zakte, minder dan zeven '
      'tiende ervan, staat in het oranje.',
      style: Theme.of(context).textTheme.bodyMedium,
    ),
  ),
);

const _heading = EdgeInsets.fromLTRB(
  kPageInset,
  AppSpacing.xl,
  kPageInset,
  AppSpacing.sm,
);

class _NutritionProgress extends ConsumerWidget {
  const _NutritionProgress();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value;
    if (settings == null || !settings.trackNutrition) {
      return const SizedBox.shrink();
    }

    final intake = ref.watch(nutritionProgressIntakeProvider);
    final weights = ref.watch(nutritionProgressWeightsProvider);
    final formatters = ref.watch(formattersProvider);
    final theme = Theme.of(context);
    final hasTarget =
        settings.targetKcal != null || settings.targetProtein != null;
    final description = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    String kcal(double value) => '${formatters.count(value.round())} kcal';
    String protein(double value) => '${Formatters.number(value)} g';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('Voeding', padding: _heading),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'De laatste 28 trainingsdagen, van 4 uur tot 4 uur.'
                  '${hasTarget ? ' De stippellijn toont je huidige doel.' : ''}',
                  style: description,
                ),
                ...intake.when(
                  skipLoadingOnReload: true,
                  data: (days) {
                    final labels = [
                      for (final day in days) Formatters.dayMonth(day.date),
                    ];
                    return [
                      const SizedBox(height: AppSpacing.lg),
                      Text('Energie', style: theme.textTheme.titleSmall),
                      if (settings.targetKcal case final goal?)
                        Text('Doel ${kcal(goal)}', style: description),
                      SimpleBarChart(
                        values: [for (final day in days) day.kcal],
                        labels: labels,
                        valueLabel: kcal,
                        labelEvery: 7,
                        barWidth: 5,
                        target: settings.targetKcal,
                        color: AppColors.accentOf(context),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Text('Eiwit', style: theme.textTheme.titleSmall),
                      if (settings.targetProtein case final goal?)
                        Text('Doel ${protein(goal)}', style: description),
                      if (days.any(
                        (day) => day.protein != null && day.proteinIncomplete,
                      ))
                        Text(
                          '≥ betekent dat er eiwitwaarden ontbreken.',
                          style: description,
                        ),
                      SimpleBarChart(
                        values: [for (final day in days) day.protein],
                        labels: labels,
                        valueLabel: protein,
                        barLabel: (index, value) =>
                            days[index].proteinIncomplete
                            ? '≥ ${protein((value * 10).floor() / 10)}'
                            : protein(value),
                        labelEvery: 7,
                        barWidth: 5,
                        target: settings.targetProtein,
                        color: AppColors.accentOf(context),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'Gewicht (${formatters.weightUnitLabel})',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TrendLineChart(
                        points: weights,
                        dateRange: (
                          start: days.first.date,
                          end: days.last.date,
                        ),
                        valueLabel: formatters.weightValue,
                        displayScale: formatters.toDisplayWeight(1),
                        height: 160,
                        color: AppColors.accentOf(context),
                        emptyMessage: 'Nog geen wegingen in deze periode.',
                      ),
                    ];
                  },
                  loading: () => [Text('Voeding laden…', style: description)],
                  error: (_, _) => [
                    Text(
                      'Voeding kon niet geladen worden.',
                      style: description,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The way in to everything else that tracks progress, each saying in
/// passing how it stands, the way Herstel always did.
///
/// What you did comes first - every workout, then this week - then what is
/// about your body. Your records are on Profiel, with the rest of what is
/// about you.
class _More extends ConsumerWidget {
  const _More({required this.period});

  final ProgressPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dates = ref.watch(finishedWorkoutDatesProvider).value;
    final week = ref.watch(thisWeekStatsProvider).value;
    final photos = ref.watch(progressPhotosProvider).value;
    // The dates are training days already, so now has to be one too.
    String last(DateTime at, {DateTime? now}) =>
        'laatste ${Formatters.relativeDay(at, now: now).toLowerCase()}';

    // Until the numbers are in, an empty line rather than none: the rows
    // keep their height instead of jumping when they arrive.
    final history = switch (dates) {
      null => '',
      [] => 'Nog geen workouts',
      [..., final newest] =>
        '${Formatters.amount(dates.length, 'workout', 'workouts')}, '
            '${last(newest, now: trainingDay(DateTime.now()))}',
    };
    final thisWeek = switch (week?.workouts) {
      null => '',
      0 => 'Deze week nog geen workout',
      final count =>
        'Deze week ${Formatters.amount(count, 'workout', 'workouts')}',
    };
    final pictures = switch (photos) {
      null => '',
      [] => "Nog geen foto's",
      [final newest, ...] =>
        "${Formatters.amount(photos.length, 'foto', "foto's")}, "
            '${last(DateTime.fromMillisecondsSinceEpoch(newest.takenAt))}',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('Meer', padding: _heading),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: AppCard(
            padding: EdgeInsets.zero,
            child: RowList(
              inset: 0,
              children: [
                _MoreTile(
                  title: 'Geschiedenis',
                  subtitle: history,
                  onTap: () => context.push(Routes.history),
                ),
                _MoreTile(
                  title: 'Weekoverzicht',
                  subtitle: thisWeek,
                  onTap: () => context.push(Routes.weekReview),
                ),
                _MoreTile(
                  title: 'Maandoverzicht',
                  subtitle: 'Je maand naast de maand ervoor',
                  onTap: () => context.push(Routes.monthReview),
                ),
                const _RecoveryTile(),
                _MoreTile(
                  title: 'Gezondheid',
                  subtitle: 'Slaap, HRV, hartslag en lopen',
                  onTap: () => context.push(Routes.health),
                ),
                _WeightTile(period: period),
                _MoreTile(
                  title: "Voortgangsfoto's",
                  subtitle: pictures,
                  onTap: () => context.push(Routes.photos),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// One way in under Meer: what it is, and how it stands.
class _MoreTile extends StatelessWidget {
  const _MoreTile({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => LooseRow(
    title: title,
    subtitle: subtitle,
    inset: AppSpacing.lg,
    trailing: const RowArrow(),
    onTap: onTap,
  );
}

/// The way into Herstel, saying in passing how things stand.
class _RecoveryTile extends ConsumerWidget {
  const _RecoveryTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estimates = ref.watch(recoveryEstimatesProvider).value ?? const [];
    final now = DateTime.now();
    final recovering = estimates.where((e) => !e.isReadyAt(now)).length;

    return _MoreTile(
      title: 'Herstel',
      subtitle: recovering == 0
          ? 'Alles hersteld'
          : recovering == 1
          ? '1 spiergroep herstelt nog'
          : '$recovering spiergroepen herstellen nog',
      onTap: () => context.push(Routes.muscleRecovery),
    );
  }
}

/// The way into Gewicht en maten, with your latest weight and how far it
/// moved over the period - where a chart of it used to stand. The chart is
/// on Gewicht en maten, with the rest of your measurements.
class _WeightTile extends ConsumerWidget {
  const _WeightTile({required this.period});

  final ProgressPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formatters = ref.watch(formattersProvider);
    final all = ref.watch(bodyWeightSeriesProvider).value;
    final from = period.start(DateTime.now());

    String line(List<ChartPoint> all) {
      final latest = all.last;
      final inPeriod = [
        for (final point in all)
          if (!point.at.isBefore(from)) point,
      ];
      // With one weighing in the period there is nothing to compare; when it
      // was says how much the number still means.
      final weight = Formatters.unbroken(formatters.weight(latest.value));
      if (inPeriod.length < 2) {
        return '$weight, ${Formatters.relativeDay(latest.at).toLowerCase()}';
      }
      final moved = formatters.toDisplayWeight(
        inPeriod.last.value - inPeriod.first.value,
      );
      final since = Formatters.unbroken(Formatters.dayMonth(inPeriod.first.at));
      final change = moved == 0
          ? 'gelijk'
          : Formatters.unbroken(
              '${moved > 0 ? '+' : '-'}'
              '${formatters.weight(formatters.fromDisplayWeight(moved.abs()))}',
            );
      return '$weight, $change sinds $since';
    }

    return _MoreTile(
      title: 'Gewicht en maten',
      subtitle: switch (all) {
        null => '',
        [] => 'Nog niets gemeten',
        _ => line(all),
      },
      onTap: () => context.push(Routes.measurements),
    );
  }
}
