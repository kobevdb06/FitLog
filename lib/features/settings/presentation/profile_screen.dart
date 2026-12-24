import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/milestones.dart';
import '../../../core/calc/streak.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/keypad_sheet.dart';
import '../../../core/widgets/keypad_value.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/settings_list.dart';
import '../../../routing/routes.dart';
import '../../measurements/presentation/measurements_screen.dart';
import '../../history/presentation/history_providers.dart';
import '../../progress/presentation/progress_providers.dart';
import '../../prompts/data/moment_facts.dart';
import '../../prompts/presentation/moment_answer_card.dart';
import '../../prompts/presentation/prompt_providers.dart';
import '../../nutrition/domain/nutrition_format.dart';
import '../../nutrition/presentation/nutrition_providers.dart';
import '../../supplements/presentation/supplement_providers.dart';
import '../../../core/widgets/appear.dart';

/// The Profiel tab: who you are, what you have lifted, and the way into
/// settings.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider).value;
    final stats = ref.watch(lifetimeStatsProvider).value;
    final streak = ref.watch(streakProvider).value;
    final formatters = ref.watch(formattersProvider);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyLarge?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final records =
        ref.watch(latestRecordsProvider(limit: 1)).value ??
        const <RecordWithExercise>[];

    return Scaffold(
      appBar: TabHeader(
        title: 'Profiel',
        actions: [
          IconButton(
            tooltip: 'Instellingen',
            onPressed: () => context.push(Routes.settings),
            icon: const Icon(Icons.tune),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.only(
          bottom: AppSpacing.xxl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              kPageInset,
              AppSpacing.md,
              kPageInset,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (streak != null)
                  Text(
                    streak.isActive
                        ? 'Je traint ${Formatters.amount(streak.weeks, 'week', 'weken')} op rij.'
                        : 'Nog geen reeks',
                    style: muted,
                  ),
                const SizedBox(height: AppSpacing.lg),
                _Totals(stats: stats),
                Reveal(
                  child: switch (stats) {
                    final stats? when stats.sets > 0 => Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          '${formatters.count(stats.sets)} sets in totaal'
                          '${stats.busiestWeekday == null ? '.' : ', en ${Formatters.weekdayName(stats.busiestWeekday!)} is je drukste dag.'}',
                          style: muted,
                        ),
                      ],
                    ),
                    _ => null,
                  },
                ),
              ],
            ),
          ),
          // Your records, your weight and what you take: what else is about
          // you, each with how it stands. The photos are under Voortgang.
          const SectionHeader('Meer van jou'),
          SettingsCard(
            children: [
              ValueRow(
                title: 'Records',
                value: records.firstOrNull?.exercise.name ?? 'Nog geen',
                spoken: records.isEmpty
                    ? null
                    : 'laatste: ${records.first.exercise.name}',
                onTap: () => context.push(Routes.records),
              ),
              const _WeightTile(),
              if (ref.watch(nutritionEnabledProvider)) const _NutritionTile(),
              const _SupplementsTile(),
            ],
          ),
          const SectionHeader('Gegevens'),
          SettingsCard(
            children: [
              ValueRow(
                title: 'Naam',
                value: _filled(profile?.displayName),
                onTap: () async {
                  final name = await promptForText(
                    context,
                    title: 'Naam',
                    initialValue: profile?.displayName,
                  );
                  if (name == null) return;
                  await ref
                      .read(databaseProvider)
                      .settingsDao
                      .upsertProfile(
                        displayName: Value(
                          name.trim().isEmpty ? null : name.trim(),
                        ),
                      );
                },
              ),
              ValueRow(
                title: 'Geboortedatum',
                value: profile?.birthDate == null
                    ? 'Niet ingevuld'
                    : Formatters.date(
                        DateTime.fromMillisecondsSinceEpoch(
                          profile!.birthDate!,
                        ),
                      ),
                onTap: () async {
                  final now = DateTime.now();
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: profile?.birthDate == null
                        ? DateTime(now.year - 30)
                        : DateTime.fromMillisecondsSinceEpoch(
                            profile!.birthDate!,
                          ),
                    firstDate: DateTime(now.year - 100),
                    lastDate: now,
                  );
                  if (picked == null) return;
                  await ref
                      .read(databaseProvider)
                      .settingsDao
                      .upsertProfile(
                        birthDate: Value(picked.millisecondsSinceEpoch),
                      );
                },
              ),
              ValueRow(
                title: 'Geslacht',
                value: Sex.fromWire(profile?.sex)?.label ?? 'Niet ingevuld',
                onTap: () async {
                  final sex = await showAppSheet<Sex>(
                    context: context,
                    title: 'Geslacht',
                    builder: (context) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final s in Sex.values)
                          ListTile(
                            title: Text(s.label),
                            selected: profile?.sex == s.wire,
                            onTap: () => Navigator.of(context).pop(s),
                          ),
                      ],
                    ),
                  );
                  if (sex == null) return;
                  await ref
                      .read(databaseProvider)
                      .settingsDao
                      .upsertProfile(sex: Value(sex.wire));
                },
              ),
              ValueRow(
                title: 'Lengte',
                value: profile?.heightCm == null
                    ? 'Niet ingevuld'
                    : formatters.length(profile!.heightCm),
                onTap: () async {
                  final result = await showKeypadSheet(
                    context: context,
                    kind: KeypadFieldKind.distance,
                    initialValue: KeypadValue.fromNumber(
                      profile?.heightCm == null
                          ? null
                          : formatters.toDisplayLength(profile!.heightCm!),
                    ),
                    unitLabel: formatters.lengthUnitLabel,
                    title: 'Lengte',
                    steps: const [1, 5],
                  );
                  final value = result?.number;
                  if (value == null) return;
                  await ref
                      .read(databaseProvider)
                      .settingsDao
                      .upsertProfile(
                        heightCm: Value(formatters.fromDisplayLength(value)),
                      );
                },
              ),
              const _GymTile(),
            ],
          ),
          const SectionHeader('Mijlpalen'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: _Milestones(stats: stats),
          ),
          if (ref.watch(latestMomentAnswerProvider(CoachMoment.milestone)).value
              case final last?)
            MomentAnswerCard(
              moment: CoachMoment.milestone,
              subject: last.subject,
              onlyAnswered: true,
              title: 'Mijlpaal: ${milestoneLabel(last.subject)}',
              about: 'mijn mijlpaal, ${milestoneLabel(last.subject)}',
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                0,
              ),
            ),
        ],
      ),
    );
  }
}

String _filled(String? text) =>
    text == null || text.trim().isEmpty ? 'Niet ingevuld' : text.trim();

/// Everything you ever did, in four numbers.
class _Totals extends ConsumerWidget {
  const _Totals({required this.stats});

  final LifetimeStats? stats;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formatters = ref.watch(formattersProvider);
    final records = ref.watch(allRecordsProvider()).value?.length ?? 0;
    final seconds = stats?.durationSeconds ?? 0;

    Widget number(String value, String label) => MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
    Widget pair(Widget a, Widget b) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: a),
        const SizedBox(width: AppSpacing.lg),
        Expanded(child: b),
      ],
    );

    return Column(
      children: [
        pair(
          number(formatters.count(stats?.workouts ?? 0), 'workouts'),
          number(formatters.volume(stats?.volumeKg ?? 0), 'getild'),
        ),
        const SizedBox(height: AppSpacing.lg),
        pair(
          number(
            // Nothing yet is a dash - not "0 s"; hours are whole.
            seconds == 0
                ? '-'
                : seconds >= 3600
                ? '${formatters.count(seconds ~/ 3600)} uur'
                : Formatters.durationWords(seconds),
            'in de zaal',
          ),
          number(formatters.count(records), 'records'),
        ),
      ],
    );
  }
}

/// What you have reached, and how far the next step is.
///
/// Badges that were simply there or not said nothing about the road to the
/// next one, and the one for weeks in a row counted the streak running now:
/// it went again the week a streak ended. A milestone counts the longest
/// streak you ever had, and keeps what you reached.
class _Milestones extends ConsumerWidget {
  const _Milestones({required this.stats});

  final LifetimeStats? stats;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dates = ref.watch(finishedWorkoutDatesProvider).value ?? const [];
    final records = ref.watch(allRecordsProvider()).value?.length ?? 0;
    final formatters = ref.watch(formattersProvider);
    final milestones = milestonesFor(
      workouts: stats?.workouts ?? 0,
      longestStreakWeeks: longestStreakWeeks(dates),
      volumeKg: stats?.volumeKg ?? 0,
      records: records,
    );

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Column(
        children: [
          for (final (i, milestone) in milestones.indexed) ...[
            if (i > 0) const SizedBox(height: AppSpacing.lg),
            _MilestoneRow(milestone: milestone, formatters: formatters),
          ],
        ],
      ),
    );
  }
}

class _MilestoneRow extends StatelessWidget {
  const _MilestoneRow({required this.milestone, required this.formatters});

  final Milestone milestone;
  final Formatters formatters;

  /// A value of this milestone in words: `50 workouts`, `12 weken`, `100 t`.
  String amount(double value) => switch (milestone.kind) {
    MilestoneKind.workouts => Formatters.amount(
      value.round(),
      'workout',
      'workouts',
    ),
    MilestoneKind.streak => Formatters.amount(value.round(), 'week', 'weken'),
    MilestoneKind.volume => formatters.volume(value),
    MilestoneKind.records => Formatters.amount(
      value.round(),
      'record',
      'records',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final earned = milestone.reached > 0;
    final left = milestone.kind == MilestoneKind.volume
        ? formatters.volume(milestone.remaining)
        : '${milestone.remaining.round()}';
    final (title, icon) = switch (milestone.kind) {
      MilestoneKind.workouts => ('Workouts', Icons.flag_outlined),
      MilestoneKind.streak => (
        'Langste reeks',
        Icons.local_fire_department_outlined,
      ),
      MilestoneKind.volume => ('Getild', Icons.fitness_center),
      MilestoneKind.records => ('Records', Icons.emoji_events_outlined),
    };

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: earned ? AppColors.recordOf(context) : muted),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(title, style: theme.textTheme.titleSmall),
                  ),
                  Text(
                    '${milestone.reached} van ${milestone.steps.length}',
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: MovingBar(
                  value: milestone.progress,
                  minHeight: 6,
                  color: AppColors.recordOf(context),
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(switch (milestone.next) {
                null => 'Alles behaald: ${amount(milestone.value)}',
                final next when milestone.value == 0 =>
                  'Eerste stap: ${amount(next)}',
                final next =>
                  '${amount(milestone.value)}, nog $left tot ${amount(next)}',
              }, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Your weight as you last measured it, and the way to Gewicht en maten.
///
/// Your weight has one place, with your other measurements: this row only
/// says the latest and leads there. It used to add a weight itself, a
/// second way in beside the one under Meer van jou.
class _WeightTile extends ConsumerWidget {
  const _WeightTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final latest = ref
        .watch(latestMeasurementsProvider)
        .value?[MeasurementType.weight];
    final formatters = ref.watch(formattersProvider);

    return ValueRow(
      title: 'Gewicht en maten',
      value: latest == null
          ? 'Nog niets gemeten'
          : formatters.measurement(MeasurementType.weight, latest.value),
      onTap: () => context.push(Routes.measurements),
    );
  }
}

/// Your supplements: how today stands, and the way to all of them
/// (DECISIONS 314).
class _SupplementsTile extends ConsumerWidget {
  const _SupplementsTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final supplements = ref.watch(supplementsProvider).value ?? const [];
    final groups = ref.watch(todayDosesProvider).value ?? const [];
    final doses = [for (final g in groups) ...g.doses];
    final taken = doses.where((d) => d.taken).length;
    final String subtitle;
    if (supplements.isEmpty) {
      subtitle = '';
    } else if (doses.isEmpty) {
      subtitle = 'Niets vandaag';
    } else if (doses.every((d) => d.settled)) {
      subtitle = 'Alles afgevinkt';
    } else {
      subtitle = '$taken van ${doses.length}';
    }

    return ValueRow(
      title: 'Supplementen',
      value: subtitle,
      onTap: () => context.push(Routes.supplements),
    );
  }
}

/// What you ate today against your targets; only with nutrition on
/// (DECISIONS 320).
class _NutritionTile extends ConsumerWidget {
  const _NutritionTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(nutritionTodayProvider);
    final totals = ref.watch(dayTotalsProvider(today));
    return ValueRow(
      title: 'Voeding',
      value: totals.entries == 0 ? '' : kcalLabel(totals.kcal),
      onTap: () => context.push(Routes.nutrition),
    );
  }
}

/// Where you train, in your own words: what is there and what is not.
///
/// Part of who you are as a lifter, so it lives here; the coach reads it when
/// it picks exercises, if you share your profile with it.
class _GymTile extends ConsumerWidget {
  const _GymTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stored = ref.watch(settingsProvider).value?.coachGym;
    final gym = stored == null || stored.trim().isEmpty ? null : stored.trim();

    return ValueRow(
      title: 'Waar je traint',
      value: gym ?? 'Nog niet beschreven',
      onTap: () async {
        final text = await promptForText(
          context,
          title: 'Waar train je?',
          initialValue: gym,
          hintText:
              'bijvoorbeeld Basic-Fit Gent, geen smith machine, dumbbells '
              'tot 40 kg',
          maxLines: 4,
          maxLength: 300,
        );
        if (text == null) return;
        await ref
            .read(databaseProvider)
            .settingsDao
            .updateSettings(
              AppSettingsTableCompanion(
                coachGym: Value(text.trim().isEmpty ? null : text.trim()),
              ),
            );
      },
    );
  }
}
