import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/calc/plates.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart' show ExercisePulley;
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/messages.dart';
import '../../../core/widgets/keypad_sheet.dart';
import '../../../core/widgets/keypad_value.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/step_page.dart';
import '../domain/pr_ramp.dart';
import 'pr_attempt_providers.dart';
import '../../../core/widgets/appear.dart';

/// Setting up a one-rep-max attempt.
///
/// Everything on this screen feeds the ladder underneath it, and the ladder is
/// rebuilt on every change so what you see is what you will lift.
class PrAttemptScreen extends ConsumerStatefulWidget {
  const PrAttemptScreen({
    super.key,
    required this.exercise,
    this.workoutExerciseId,
    this.pulley,
  });

  /// Opens the configuration and returns true when an attempt was started.
  static Future<bool> open(
    BuildContext context, {
    required ExerciseRow exercise,
    String? workoutExerciseId,
    double? pulley,
  }) async {
    final started = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => PrAttemptScreen(
          exercise: exercise,
          workoutExerciseId: workoutExerciseId,
          pulley: pulley,
        ),
      ),
    );
    return started ?? false;
  }

  final ExerciseRow exercise;

  /// Set when converting an exercise that is already in the session.
  final String? workoutExerciseId;

  /// The pulley of the machine it is on now; null for the usual one.
  final double? pulley;

  @override
  ConsumerState<PrAttemptScreen> createState() => _PrAttemptScreenState();
}

class _PrAttemptScreenState extends ConsumerState<PrAttemptScreen> {
  PrAttemptConfig? _config;
  bool _busy = false;

  double get _pulley => widget.pulley ?? widget.exercise.usualPulley;

  @override
  Widget build(BuildContext context) {
    final formatters = ref.watch(formattersProvider).onPulley(_pulley);
    final settings = ref.watch(settingsProvider).value;
    final setup = ref.watch(barbellSetupProvider);
    final baseline = ref
        .watch(prBaselineProvider(widget.exercise.id, pulley: _pulley))
        .value;

    if (settings == null || baseline == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('PR-poging')),
        body: const PageLoading(),
      );
    }

    final config = _config ??= initialPrConfig(
      baseline: baseline,
      settings: settings,
      setup: setup,
      pulley: _pulley,
      category: ExerciseCategory.fromWire(widget.exercise.category),
    );
    final ramp = config.ramp;

    return Scaffold(
      appBar: AppBar(title: const Text('PR-poging')),
      body: ListView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.lg,
        ),
        children: [
          Loose(child: PageTitle(widget.exercise.name)),
          const SizedBox(height: AppSpacing.lg),

          _TargetField(
            config: config,
            formatters: formatters,
            onChanged: (value) =>
                setState(() => _config = config.copyWith(targetKg: value)),
          ),
          const SizedBox(height: AppSpacing.sm),
          Loose(
            child: _BaselineLine(baseline: baseline, formatters: formatters),
          ),

          if (baseline.hasEstimate &&
              jumpOverEstimate(
                    targetKg: config.targetKg,
                    estimatedOneRmKg: baseline.estimatedOneRmKg!,
                  ) >
                  kBigJumpThreshold) ...[
            const SizedBox(height: AppSpacing.md),
            InfoBanner(
              icon: Icons.trending_up,
              color: AppColors.recordOf(context),
              message:
                  'Dat is ${((config.targetKg / baseline.estimatedOneRmKg! - 1) * 100).round()}% '
                  'boven je geschatte 1RM. Een grote sprong; kleiner mikken '
                  'lukt vaker.',
            ),
          ],

          if (baseline.trainedRecently) ...[
            const SizedBox(height: AppSpacing.md),
            InfoBanner(
              icon: Icons.history,
              message:
                  'Je deed deze oefening in de laatste 48 uur nog '
                  '${formatters.volume(baseline.recentVolumeKg)} aan volume. '
                  'Vermoeidheid speelt mee in wat er vandaag uit komt.',
            ),
          ],

          const SectionHeader(
            'Opbouw',
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xl,
              AppSpacing.md,
              AppSpacing.sm,
            ),
          ),
          AppCard(
            padding: EdgeInsets.zero,
            child: RowList(
              inset: AppSpacing.lg,
              children: [
                _Stepper(
                  label: 'Opwarmsets',
                  value: config.warmupSets,
                  min: kMinPrWarmupSets,
                  max: kMaxPrWarmupSets,
                  onChanged: (value) => setState(
                    () => _config = config.copyWith(warmupSets: value),
                  ),
                ),
              ],
            ),
          ),

          Reveal(
            child: config.stepKg == null
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SectionHeader(
                        'Stang en schijven',
                        padding: EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          AppSpacing.xl,
                          AppSpacing.md,
                          AppSpacing.sm,
                        ),
                      ),
                      AppCard(
                        padding: EdgeInsets.zero,
                        child: ListTile(
                          title: const Text('Gewicht van de stang'),
                          subtitle: const Text('Alleen voor deze poging'),
                          trailing: Text(
                            formatters.weight(config.barKg),
                            style: rowValueStyle(context),
                          ),
                          onTap: () async {
                            final result = await showKeypadSheet(
                              context: context,
                              kind: KeypadFieldKind.weight,
                              initialValue: KeypadValue.fromNumber(
                                formatters.toDisplayWeight(config.barKg),
                              ),
                              unitLabel: formatters.weightUnitLabel,
                              title: 'Gewicht van de stang',
                            );
                            final value = result?.number;
                            if (value == null) return;
                            setState(
                              () => _config = config.copyWith(
                                barKg: formatters.fromDisplayWeight(value),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          for (final plate in kDefaultPlatesKg)
                            FilterChip(
                              label: Text(formatters.weight(plate)),
                              selected: config.platesKg.contains(plate),
                              onSelected: (selected) {
                                final next = [...config.platesKg];
                                selected ? next.add(plate) : next.remove(plate);
                                if (next.isEmpty) return;
                                setState(
                                  () =>
                                      _config = config.copyWith(platesKg: next),
                                );
                              },
                            ),
                        ],
                      ),
                    ],
                  )
                : null,
          ),

          const SectionHeader(
            'Zo ziet je poging eruit',
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xl,
              AppSpacing.md,
              AppSpacing.sm,
            ),
          ),
          if (ramp == null)
            InfoBanner(
              icon: Icons.error_outline,
              color: AppColors.dangerOf(context),
              message: config.stepKg != null
                  ? 'Kies een gewicht boven nul.'
                  : 'Dit doelgewicht ligt onder het gewicht van de lege '
                        'stang. Kies iets zwaarders.',
            )
          else
            PrRampPreview(ramp: ramp, formatters: formatters),
        ],
      ),
      bottomNavigationBar: BottomButtons(
        children: [
          FilledButton(
            onPressed: ramp == null || _busy ? null : () => _start(ramp),
            child: Text(
              ramp == null
                  ? 'Kies een haalbaar doel'
                  : 'Start poging op ${formatters.weight(ramp.achievedTargetKg)}',
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _start(PrRamp ramp) async {
    setState(() => _busy = true);
    try {
      await ref
          .read(prAttemptActionsProvider)
          .start(
            exerciseId: widget.exercise.id,
            config: _config!,
            existingWorkoutExerciseId: widget.workoutExerciseId,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on StateError {
      // The one thing that stands in the way: cardio is going on.
      if (mounted) {
        setState(() => _busy = false);
        showMessage(
          context,
          MessageKind.info,
          'Er loopt al een sessie. Rond die eerst af.',
        );
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() => _busy = false);
        showMessage(
          context,
          MessageKind.failed,
          'Poging starten lukte niet',
          detail: '$error',
          retry: () => _start(ramp),
        );
      }
    }
  }
}

class _TargetField extends StatelessWidget {
  const _TargetField({
    required this.config,
    required this.formatters,
    required this.onChanged,
  });

  final PrAttemptConfig config;
  final Formatters formatters;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () async {
        final result = await showKeypadSheet(
          context: context,
          kind: KeypadFieldKind.weight,
          initialValue: KeypadValue.fromNumber(
            formatters.toDisplayWeight(config.targetKg),
          ),
          unitLabel: formatters.weightUnitLabel,
          title: 'Doelgewicht',
        );
        final value = result?.number;
        if (value != null) onChanged(formatters.fromDisplayWeight(value));
      },
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: InputDecorator(
        decoration: const InputDecoration(labelText: 'Doelgewicht'),
        child: Text(
          formatters.weight(config.targetKg),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
      ),
    );
  }
}

class _BaselineLine extends StatelessWidget {
  const _BaselineLine({required this.baseline, required this.formatters});

  final PrBaseline baseline;
  final Formatters formatters;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    if (!baseline.hasEstimate) {
      return Text(
        'Je hebt deze oefening nog niet gelogd, dus er is geen schatting om '
        'op te bouwen. Mik voorzichtig.',
        style: style,
      );
    }

    return Text(
      'Je geschatte 1RM is ${formatters.workedOut(baseline.estimatedOneRmKg!)} '
      '(Epley, uit ${formatters.weight(baseline.sourceWeightKg!)} × '
      '${baseline.sourceReps} op '
      '${Formatters.dayMonth(baseline.sourceDate!)})',
      style: style,
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.xs,
      ),
      title: Text(label),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: '$label minder',
            onPressed: value > min ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove),
          ),
          SizedBox(
            width: 28,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton(
            tooltip: '$label meer',
            onPressed: value < max ? () => onChanged(value + 1) : null,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}

/// The live preview of the ladder, with the plates for each rung on a bar.
class PrRampPreview extends StatelessWidget {
  const PrRampPreview({
    super.key,
    required this.ramp,
    required this.formatters,
  });

  final PrRamp ramp;
  final Formatters formatters;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        children: [
          for (var i = 0; i < ramp.sets.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 40,
                    child: Text(
                      ramp.sets[i].isAttempt ? 'PR' : 'W${i + 1}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: ramp.sets[i].isAttempt
                            ? AppColors.recordOf(context)
                            : theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 42,
                    child: Text(
                      '${(ramp.sets[i].percentage * 100).round()}%',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${formatters.weight(ramp.sets[i].weightKg)} × '
                          '${ramp.sets[i].reps}',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: ramp.sets[i].isAttempt
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                        if (ramp.stepKg == null)
                          Text(
                            _platesLabel(ramp.sets[i].plates, formatters),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    '${ramp.sets[i].restSeconds}s',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static String _platesLabel(PlateSolution solution, Formatters formatters) {
    if (solution.perSide.isEmpty) return 'lege stang';
    final parts = solution.perSide
        .map(
          (stack) =>
              '${stack.count}× ${formatters.weightValue(stack.weightKg)}',
        )
        .join(' + ');
    return 'per zijde: $parts';
  }
}
