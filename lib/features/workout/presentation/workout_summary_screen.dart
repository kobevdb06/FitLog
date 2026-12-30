import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/recovery.dart';
import '../../../core/calc/calendar.dart';
import '../../../core/calc/volume.dart';
import '../../../core/db/database.dart';
import '../../../core/db/enums.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/messages.dart';
import '../../../core/widgets/muscle_map.dart';
import '../../../core/widgets/rows.dart';
import '../../../routing/routes.dart';
import '../../progress/presentation/recovery_providers.dart';
import '../../prompts/data/moment_facts.dart';
import '../../prompts/presentation/moment_answer_card.dart';
import '../../prompts/presentation/prompt_providers.dart';
import '../../progress/presentation/recovery_view.dart';
import 'workout_providers.dart';
import 'after_workout_food.dart';
import '../../../core/widgets/appear.dart';

part 'workout_summary_screen.g.dart';

@riverpod
Future<WorkoutDetail?> finishedWorkout(Ref ref, String workoutId) =>
    ref.watch(databaseProvider).workoutsDao.getWorkoutDetail(workoutId);

@riverpod
Future<List<BeatenRecord>> beatenRecords(Ref ref, String workoutId) =>
    ref.watch(databaseProvider).recordsDao.beatenRecords(workoutId);

/// Share of the workout's volume per muscle group, used by the silhouette.
Map<String, double> muscleIntensity(WorkoutDetail detail) {
  final totals = <String, double>{};
  var overall = 0.0;

  for (final exercise in detail.exercises) {
    final volume = workoutVolumeKg(
      exercise.sets.map(
        (s) => SetVolumeInput(
          weightKg: s.weightKg,
          reps: s.reps,
          isCompleted: s.isCompleted,
          setType: SetType.fromWire(s.setType),
        ),
      ),
    );
    // Bodyweight work has no volume but still trains the muscle, so a
    // completed set is worth a nominal share.
    final weight = volume > 0 ? volume : exercise.completedSets * 10.0;
    if (weight <= 0) continue;

    totals.update(
      exercise.exercise.primaryMuscle,
      (v) => v + weight,
      ifAbsent: () => weight,
    );
    overall += weight;

    for (final secondary in decodeMuscleList(
      exercise.exercise.secondaryMuscles,
    )) {
      final share = weight * kSecondaryMuscleShare;
      totals.update(secondary, (v) => v + share, ifAbsent: () => share);
      overall += share;
    }
  }

  if (overall <= 0) return const {};
  final max = totals.values.reduce((a, b) => a > b ? a : b);
  return {for (final e in totals.entries) e.key: e.value / max};
}

/// Sets done per muscle, the most first: warming up is not training it, and
/// left and right are one set for each arm (DECISIONS 368).
List<MapEntry<String, int>> setsPerMuscle(WorkoutDetail detail) {
  final sets = <String, double>{};
  for (final exercise in detail.exercises) {
    final done = exercise.sets
        .where((s) => s.isCompleted && SetType.fromWire(s.setType).isOwnSet)
        .fold<double>(0, (sum, s) => sum + (s.side == null ? 1 : 0.5));
    if (done == 0) continue;
    sets.update(
      exercise.exercise.primaryMuscle,
      (n) => n + done,
      ifAbsent: () => done,
    );
  }
  return [
    for (final MapEntry(:key, :value) in sets.entries)
      MapEntry(key, value.round()),
  ]..sort((a, b) => b.value.compareTo(a.value));
}

/// What you see the moment a session is over: what it came to, and what is
/// still worth saying about it.
class WorkoutSummaryScreen extends ConsumerWidget {
  const WorkoutSummaryScreen({super.key, required this.workoutId});

  final String workoutId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(finishedWorkoutProvider(workoutId));

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Arriving(
          child: detail.when(
            loading: () => const PageLoading(),
            error: (error, _) => ErrorState(
              error: error,
              onRetry: () => ref.invalidate(finishedWorkoutProvider(workoutId)),
            ),
            data: (workout) => workout == null
                ? const EmptyState(
                    icon: Icons.help_outline,
                    title: 'Workout niet gevonden',
                    message: 'Deze sessie bestaat niet meer.',
                  )
                : _Summary(workout: workout),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: FilledButton(
            onPressed: () => context.go(Routes.dashboard),
            child: const Text('Klaar'),
          ),
        ),
      ),
    );
  }
}

/// Above a heading, and between it and what it is about.
const _heading = EdgeInsets.fromLTRB(
  kPageInset,
  AppSpacing.xl,
  kPageInset,
  AppSpacing.sm,
);

/// Around a card, under another one.
const _card = EdgeInsets.fromLTRB(
  AppSpacing.md,
  0,
  AppSpacing.md,
  AppSpacing.md,
);

class _Summary extends ConsumerWidget {
  const _Summary({required this.workout});

  final WorkoutDetail workout;

  String get _id => workout.workout.id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final row = workout.workout;
    final formatters = ref.watch(formattersProvider);
    final records = ref.watch(beatenRecordsProvider(_id)).value ?? const [];
    // Better than before: a first time beats nothing.
    final stronger = records.where((r) => r.before != null).length;
    final muted = theme.colorScheme.onSurfaceVariant;

    // Not a ListView: that lets go of what is out of sight, and what loads for
    // itself - the coach, what you ate - came back empty. Scrolling back up,
    // the page then jumped to the top.
    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(
              left: kPageInset,
              right: AppSpacing.md,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${row.name}, ${Formatters.weekdayDayMonth(DateTime.fromMillisecondsSinceEpoch(row.startedAt))}',
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                ),
                IconButton(
                  tooltip: 'Delen als tekst',
                  onPressed: () => unawaited(_share(ref)),
                  icon: const Icon(Icons.ios_share),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              kPageInset,
              AppSpacing.md,
              kPageInset,
              AppSpacing.xl,
            ),
            child: PageTitle(
              stronger > 0
                  ? 'Sterker op ${Formatters.amount(stronger, 'oefening', 'oefeningen')}'
                  : 'Goed gedaan',
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: kPageInset),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SummaryFigure(
                  value: Formatters.durationWords(row.durationSeconds),
                  label: 'Duur',
                ),
                SummaryFigure(
                  value: formatters.volume(row.totalVolumeKg),
                  label: 'Volume',
                ),
                SummaryFigure(
                  value: '${row.totalSets}',
                  label: 'Sets',
                  flex: 2,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          // Right under the numbers: it is what this screen is read for when it
          // is on.
          MomentAnswerCard(
            moment: CoachMoment.workout,
            subject: _id,
            askNow: true,
            about: 'mijn workout "${row.name}"',
            padding: _card,
          ),
          if (ref.watch(milestoneReachedProvider(_id)).value
              case final milestone?)
            MomentAnswerCard(
              moment: CoachMoment.milestone,
              subject: milestone,
              askNow: true,
              icon: Icons.emoji_events_outlined,
              actionsOnTap: true,
              title: 'Mijlpaal: ${milestoneLabel(milestone)}',
              about: 'mijn mijlpaal, ${milestoneLabel(milestone)}',
              padding: _card,
            ),
          if (records.isNotEmpty) ...[
            const SectionHeader(
              'Nieuwe records',
              padding: EdgeInsets.fromLTRB(
                kPageInset,
                AppSpacing.sm,
                kPageInset,
                0,
              ),
            ),
            RowList(
              children: [
                for (final record in records)
                  LooseRow(
                    title: record.exercise.name,
                    subtitle: _before(record, formatters),
                    value: _worth(record, record.now, formatters),
                    valueColor: AppColors.successOf(context),
                    onTap: () => unawaited(
                      context.push(Routes.exerciseDetail(record.exercise.id)),
                    ),
                  ),
              ],
            ),
          ],
          const SectionHeader('Getrainde spieren', padding: _heading),
          Padding(
            padding: _card,
            child: _TrainedMuscles(workout: workout),
          ),
          // Not asked when you are already scoring sets. Both questions are
          // "how hard was that", and the per-set answer is the one the recovery
          // estimate listens to - see lib/core/calc/recovery.dart, where an RPE
          // replaces this rating rather than stacking with it. Asking anyway
          // would be asking twice and using one.
          if (!(ref.watch(settingsProvider).value?.trackRpe ?? false))
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: EffortSlider(
                initial: PerceivedEffort.fromWire(row.perceivedEffort),
                onRated: (effort) =>
                    ref.read(recoveryActionsProvider).rate(_id, effort),
              ),
            ),
          AfterWorkoutFood(startedAt: row.startedAt, endedAt: row.endedAt),
          const SizedBox(height: AppSpacing.lg),
          RowList(
            lineAbove: true,
            children: [
              SummaryRecovery(
                estimates: ref.watch(workoutRecoveryProvider(_id)),
              ),
              LooseRow(
                title: 'Notitie',
                subtitle: (row.notes ?? '').isEmpty
                    ? 'Hoe voelde het?'
                    : row.notes,
                trailing: const RowArrow(),
                onTap: () => unawaited(_note(context, ref)),
              ),
              LooseRow(
                title: 'Opslaan als routine',
                subtitle: 'Met de oefeningen van vandaag',
                trailing: const RowArrow(),
                onTap: () => unawaited(_saveAsRoutine(context, ref)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// "Vorige beste 87,5 kg × 5", and what kind of record it is when it is
  /// not simply the weight.
  String _before(BeatenRecord record, Formatters formatters) {
    final before = record.before;
    final kind = record.type == PrType.maxWeight ? null : record.type.label;
    if (before == null) {
      return kind == null ? 'Je eerste keer' : '$kind, je eerste keer';
    }
    final was = _worth(record, before, formatters);
    return kind == null ? 'Vorige beste $was' : '$kind, eerst $was';
  }

  String _worth(BeatenRecord record, RecordSet set, Formatters formatters) =>
      switch (record.type) {
        PrType.maxWeight => formatters.setSummary(
          weightKg: set.weightKg ?? set.value,
          reps: set.reps,
        ),
        PrType.maxReps => '${set.value.round()} reps',
        PrType.est1rm => formatters.estimate(set.value),
        PrType.maxSetVolume => formatters.volume(set.value),
        PrType.maxDuration => Formatters.duration(set.value.round()),
        PrType.maxDistance => formatters.distance(set.value),
      };

  Future<void> _share(WidgetRef ref) async {
    final text = await ref.read(workoutControllerProvider).shareText(_id);
    if (text.isEmpty) return;
    await SharePlus.instance.share(
      ShareParams(text: text, subject: workout.workout.name),
    );
  }

  Future<void> _note(BuildContext context, WidgetRef ref) async {
    final note = await promptForText(
      context,
      title: 'Notitie',
      initialValue: workout.workout.notes,
      hintText: 'Hoe voelde het?',
      maxLines: 4,
    );
    if (note == null) return;
    await ref
        .read(databaseProvider)
        .workoutsDao
        .setWorkoutNotes(_id, note.trim().isEmpty ? null : note.trim());
    ref.invalidate(finishedWorkoutProvider(_id));
  }

  Future<void> _saveAsRoutine(BuildContext context, WidgetRef ref) async {
    final name = await promptForText(
      context,
      title: 'Opslaan als routine',
      label: 'Naam',
      initialValue: workout.workout.name,
    );
    if (name == null || name.trim().isEmpty) return;
    await ref.read(workoutControllerProvider).saveAsRoutine(_id, name.trim());
    if (context.mounted) {
      showMessage(context, MessageKind.done, 'Routine opgeslagen');
    }
  }
}

/// One number of what a session came to, with its name under it.
class SummaryFigure extends StatelessWidget {
  const SummaryFigure({
    super.key,
    required this.value,
    required this.label,
    this.flex = 5,
  });

  final String value;
  final String label;
  final int flex;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.only(right: AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, style: theme.textTheme.titleLarge),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The body with what you trained filled in, and how many sets each got.
class _TrainedMuscles extends StatelessWidget {
  const _TrainedMuscles({required this.workout});

  final WorkoutDetail workout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final sets = setsPerMuscle(workout);
    final intensity = muscleIntensity(workout);
    final most = sets.isEmpty ? 1 : sets.first.value;
    final along = [
      for (final muscle in intensity.keys)
        if (!sets.any((e) => e.key == muscle)) Formatters.muscle(muscle),
    ]..sort();

    final list = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final MapEntry(key: muscle, value: count) in sets)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: Color.lerp(
                      theme.colorScheme.surfaceContainerHighest,
                      theme.colorScheme.primary,
                      0.35 + 0.65 * count / most,
                    ),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        Formatters.muscle(muscle),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.3,
                        ),
                      ),
                      Text(
                        Formatters.amount(count, 'set', 'sets'),
                        style: muted?.copyWith(height: 1.3),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.15;
    final map = MuscleMap(intensityByMuscle: intensity, height: 186);

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Under each other where a name no longer fits beside the body.
          if (MediaQuery.textScalerOf(context).scale(1) > 1.5) ...[
            map,
            const SizedBox(height: AppSpacing.md),
            list,
          ] else
            Row(
              children: [
                // Larger letters need more of the card for the names.
                Expanded(flex: large ? 50 : 58, child: map),
                const SizedBox(width: AppSpacing.md),
                Expanded(flex: large ? 50 : 42, child: list),
              ],
            ),
          if (along.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text('Ook mee: ${along.join(', ').toLowerCase()}', style: muted),
          ],
        ],
      ),
    );
  }
}

/// How heavy it was, on five fixed stops, written away when you let go.
///
/// It keeps its own copy of the choice so the knob answers immediately; the
/// recovery row below re-reads the database on its own.
class EffortSlider extends StatefulWidget {
  const EffortSlider({super.key, required this.initial, required this.onRated});

  final PerceivedEffort? initial;
  final Future<void> Function(PerceivedEffort effort) onRated;

  @override
  State<EffortSlider> createState() => _EffortSliderState();
}

class _EffortSliderState extends State<EffortSlider> {
  late PerceivedEffort? _choice = widget.initial;

  void _show(double at) =>
      setState(() => _choice = PerceivedEffort.values[at.round()]);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    // Said nothing yet, it stands in the middle: that is also what the
    // recovery counts with then.
    final shown = _choice ?? PerceivedEffort.normal;
    return AppCard(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Hoe zwaar was het?',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                _choice?.label ?? 'Kies',
                style: rowValueStyle(context)?.copyWith(
                  color: _choice == null
                      ? theme.colorScheme.onSurfaceVariant
                      : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Slider(
            value: shown.index.toDouble(),
            max: (PerceivedEffort.values.length - 1).toDouble(),
            divisions: PerceivedEffort.values.length - 1,
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            semanticFormatterCallback: (at) =>
                PerceivedEffort.values[at.round()].label,
            onChanged: _show,
            // Also for a tap on where it already stands.
            onChangeEnd: (at) {
              _show(at);
              unawaited(widget.onRated(PerceivedEffort.values[at.round()]));
            },
          ),
          Row(
            children: [
              Expanded(
                child: Text(PerceivedEffort.values.first.label, style: muted),
              ),
              Expanded(
                child: Text(
                  PerceivedEffort.values.last.label,
                  textAlign: TextAlign.end,
                  style: muted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// When the muscles this session left behind are ready again, in a sentence;
/// each of them behind it.
class SummaryRecovery extends StatelessWidget {
  const SummaryRecovery({super.key, required this.estimates});

  /// Null while they are worked out.
  final List<RecoveryEstimate>? estimates;

  @override
  Widget build(BuildContext context) {
    final estimates = this.estimates;
    if (estimates == null || estimates.isEmpty) {
      return LooseRow(
        title: 'Herstel',
        subtitle: estimates == null
            ? 'Wordt berekend'
            : 'Te weinig belasting om iets op te schatten',
      );
    }
    return LooseRow(
      title: 'Herstel',
      subtitle: recoverySentence(estimates, DateTime.now()),
      trailing: const RowArrow(),
      onTap: () => unawaited(
        showAppSheet<void>(
          context: context,
          title: 'Herstel',
          builder: (context) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final estimate in estimates)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: RecoveryRow(estimate: estimate),
                  ),
                const RecoveryDisclaimer(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Borst en schouders zijn zaterdag klaar": the ones that take longest.
String recoverySentence(List<RecoveryEstimate> estimates, DateTime now) {
  final open = estimates.where((e) => !e.isReadyAt(now)).toList();
  if (open.isEmpty) return 'Alles is al hersteld';
  final last = open.map((e) => calendarDays(now, e.readyAt)).reduce(max);
  final slowest = [
    for (final e in open)
      if (calendarDays(now, e.readyAt) == last)
        Formatters.muscle(e.muscle).toLowerCase(),
  ];
  final day = switch (last) {
    <= 0 => 'vandaag',
    1 => 'morgen',
    < 7 => Formatters.weekdayName(now.add(Duration(days: last)).weekday),
    _ => 'over $last dagen',
  };
  if (slowest.length > 2) return 'Alles is $day hersteld';
  final who = Formatters.capitalised(slowest.join(' en '));
  return '$who ${slowest.length > 1 ? 'zijn' : 'is'} $day klaar';
}
