import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/exercise_avatar.dart';
import '../../../core/widgets/keypad_sheet.dart';
import '../../../core/widgets/keypad_value.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../../../core/widgets/rows.dart';
import '../../../routing/routes.dart';
import '../../deload/presentation/deload_widgets.dart';
import '../../prompts/presentation/moment_answer_card.dart';
import '../../workout/domain/set_columns.dart';
import '../../workout/presentation/workout_providers.dart';
import 'history_providers.dart';
import 'history_screen.dart';

/// A finished session, with the sets still editable.
class WorkoutDetailScreen extends ConsumerWidget {
  const WorkoutDetailScreen({super.key, required this.workoutId});

  final String workoutId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(workoutDetailProvider(workoutId));
    final formatters = ref.watch(formattersProvider);
    final recordSetIds =
        ref.watch(workoutRecordSetIdsProvider(workoutId)).value ??
        const <String>{};

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Flexible(
              child: Text(
                detail.value?.workout.name ?? 'Workout',
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (detail.value?.workout.isDeload ?? false) ...[
              const SizedBox(width: 8),
              DeloadTag(light: detail.value!.workout.isLight),
            ],
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) => _onMenu(context, ref, value),
            itemBuilder: (context) => [
              menuItem(
                value: 'repeat',
                icon: Icons.replay,
                label: 'Opnieuw doen',
              ),
              menuItem(
                value: 'edit',
                icon: Icons.edit_calendar_outlined,
                label: 'Bewerken',
              ),
              menuItem(
                value: 'rename',
                icon: Icons.edit_outlined,
                label: 'Naam wijzigen',
              ),
              menuLine(context),
              menuItem(
                value: 'delete',
                icon: Icons.delete_outline,
                label: 'Verwijderen',
                destructive: true,
              ),
            ],
          ),
        ],
      ),
      body: detail.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ErrorState(
          error: error,
          onRetry: () => ref.invalidate(workoutDetailProvider(workoutId)),
        ),
        data: (workout) {
          if (workout == null) {
            return const EmptyState(
              icon: Icons.help_outline,
              title: 'Workout niet gevonden',
              message: 'Deze sessie is verwijderd.',
            );
          }

          return ListView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.lg,
            ),
            children: [
              Loose(
                child: Text(
                  Formatters.relativeDayTime(
                    DateTime.fromMillisecondsSinceEpoch(
                      workout.workout.startedAt,
                    ),
                  ),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Loose(
                child: Row(
                  children: [
                    Expanded(
                      child: StatTile(
                        value: Formatters.durationWords(
                          workout.workout.durationSeconds,
                        ),
                        label: 'Duur',
                      ),
                    ),
                    Expanded(
                      child: StatTile(
                        value: formatters.volume(workout.workout.totalVolumeKg),
                        label: 'Volume',
                      ),
                    ),
                    Expanded(
                      child: StatTile(
                        value: '${workout.workout.totalSets}',
                        label: 'Sets',
                      ),
                    ),
                  ],
                ),
              ),
              if (workout.workout.avgHeartRate case final average?) ...[
                const SizedBox(height: AppSpacing.md),
                Loose(
                  child: Row(
                    children: [
                      Expanded(
                        child: StatTile(
                          value: '$average bpm',
                          label: 'Gem. hartslag',
                        ),
                      ),
                      Expanded(
                        child: StatTile(
                          value:
                              '${workout.workout.maxHeartRate ?? average} bpm',
                          label: 'Max. hartslag',
                        ),
                      ),
                      const Expanded(child: SizedBox.shrink()),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Loose(
                  child: Text(
                    'Gemeten door je horloge, via Health Connect.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
              if (workout.workout.notes != null &&
                  workout.workout.notes!.trim().isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                InfoBanner(
                  icon: Icons.sticky_note_2_outlined,
                  message: workout.workout.notes!,
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              MomentAnswerCard(
                moment: CoachMoment.workout,
                subject: workoutId,
                about: 'mijn workout "${workout.workout.name}"',
                padding: const EdgeInsets.only(bottom: AppSpacing.lg),
              ),
              for (final exercise in workout.exercises)
                _ExerciseBlock(
                  workoutId: workoutId,
                  detail: exercise,
                  formatters: formatters,
                  recordSetIds: recordSetIds,
                ),
              // Said once, instead of a pencil on every line.
              Loose(
                child: Text(
                  'Tik op een set om ze te verbeteren, houd vast om ze te '
                  'verwijderen.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _onMenu(
    BuildContext context,
    WidgetRef ref,
    String value,
  ) async {
    final actions = ref.read(historyActionsProvider);
    switch (value) {
      case 'repeat':
        await repeatWorkout(context, ref, workoutId);
      case 'edit':
        await context.push(Routes.workoutEdit(workoutId));
      case 'rename':
        final name = await promptForText(
          context,
          title: 'Naam van de workout',
          initialValue: ref
              .read(workoutDetailProvider(workoutId))
              .value
              ?.workout
              .name,
        );
        if (name != null && name.trim().isNotEmpty) {
          await actions.rename(workoutId, name.trim());
        }
      case 'delete':
        final workout = ref.read(workoutDetailProvider(workoutId)).value;
        if (workout == null) return;
        if (!await confirmWorkoutDeletion(context)) return;
        if (!context.mounted) return;
        // Leave first, then schedule: the snackbar lives at app level, so the
        // undo stays reachable from the list we land on.
        context.pop();
        deleteWorkoutWithUndo(context, ref, workout.workout);
    }
  }
}

class _ExerciseBlock extends ConsumerWidget {
  const _ExerciseBlock({
    required this.workoutId,
    required this.detail,
    required this.formatters,
    required this.recordSetIds,
  });

  final String workoutId;
  final WorkoutExerciseDetail detail;
  final Formatters formatters;
  final Set<String> recordSetIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final actions = ref.read(historyActionsProvider);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () =>
                  context.push(Routes.exerciseDetail(detail.exercise.id)),
              child: Row(
                children: [
                  ExerciseAvatar(exercise: detail.exercise, size: 32),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      detail.exercise.name,
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                ],
              ),
            ),
            if (detail.workoutExercise.notes != null &&
                detail.workoutExercise.notes!.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                detail.workoutExercise.notes!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            for (var i = 0; i < detail.sets.length; i++)
              _EditableSetRow(
                row: detail.sets[i],
                number: i + 1,
                formatters: formatters,
                isRecord: recordSetIds.contains(detail.sets[i].id),
                onEdit: () => _editSet(context, ref, actions, detail, i),
                onDelete: () async {
                  final ok = await confirm(
                    context,
                    title: 'Set verwijderen?',
                    message:
                        'Het volume en je records worden opnieuw berekend.',
                    confirmLabel: 'Verwijderen',
                    destructive: true,
                  );
                  if (ok) {
                    await actions.deleteSet(workoutId, detail.sets[i].id);
                  }
                },
              ),
          ],
        ),
      ),
    );
  }

  /// Correcting a logged set, asking for what the exercise is actually
  /// measured in.
  ///
  /// It used to ask for kilograms and repetitions whatever the exercise, so
  /// there was no way at all to fix the time of a plank - and typing anything
  /// into those two questions hid the time that was logged behind a weight
  /// that means nothing.
  Future<void> _editSet(
    BuildContext context,
    WidgetRef ref,
    HistoryActions actions,
    WorkoutExerciseDetail exercise,
    int index,
  ) async {
    final row = exercise.sets[index];
    final columns = setColumnsFor(
      exercise.category,
      exercise.sets.map(setValues),
      trackRpe: ref.read(settingsProvider).value?.trackRpe ?? false,
    );

    var weightKg = const Value<double?>.absent();
    var reps = const Value<int?>.absent();
    var durationSeconds = const Value<int?>.absent();
    var distanceM = const Value<double?>.absent();
    var rpe = const Value<double?>.absent();

    for (final kind in columns) {
      if (!context.mounted) return;

      // The RPE is chosen the same way it was logged, not typed on a pad.
      if (kind == KeypadFieldKind.rpe) {
        final picked = await pickRpe(context, current: row.rpe);
        if (picked == null) return;
        rpe = Value(picked == kRpeCleared ? null : picked);
        continue;
      }

      final result = await showKeypadSheet(
        context: context,
        kind: kind,
        initialValue: switch (kind) {
          KeypadFieldKind.weight => KeypadValue.fromNumber(
            row.weightKg == null
                ? null
                : formatters.toDisplayWeight(row.weightKg!),
          ),
          KeypadFieldKind.reps => KeypadValue.fromNumber(row.reps, decimals: 0),
          KeypadFieldKind.duration => KeypadValue.fromNumber(
            row.durationSeconds,
            decimals: 0,
          ),
          KeypadFieldKind.distance => KeypadValue.fromNumber(
            row.distanceM == null
                ? null
                : formatters.toDisplayDistance(row.distanceM!),
          ),
          KeypadFieldKind.rpe => KeypadValue.fromNumber(row.rpe, decimals: 1),
        },
        unitLabel: switch (kind) {
          KeypadFieldKind.weight => formatters.weightUnitLabel,
          KeypadFieldKind.distance => formatters.distanceUnitLabel,
          KeypadFieldKind.duration => 'sec',
          _ => null,
        },
        title: switch (kind) {
          KeypadFieldKind.weight => 'Gewicht',
          KeypadFieldKind.reps => 'Reps',
          KeypadFieldKind.duration => 'Tijd',
          KeypadFieldKind.distance => 'Afstand',
          KeypadFieldKind.rpe => 'RPE',
        },
      );
      // Backing out of one question leaves the whole set as it was; a half
      // finished correction is worse than none.
      if (result == null) return;

      switch (kind) {
        case KeypadFieldKind.weight:
          weightKg = Value(
            result.number == null
                ? null
                : formatters.fromDisplayWeight(result.number!),
          );
        case KeypadFieldKind.reps:
          reps = Value(result.intValue);
        case KeypadFieldKind.duration:
          durationSeconds = Value(result.intValue);
        case KeypadFieldKind.distance:
          distanceM = Value(
            result.number == null
                ? null
                : formatters.fromDisplayDistance(result.number!),
          );
        case KeypadFieldKind.rpe:
          // Handled above, before the pad is ever opened.
          break;
      }
    }

    await actions.updateSet(
      workoutId,
      row.id,
      weightKg: weightKg,
      reps: reps,
      durationSeconds: durationSeconds,
      distanceM: distanceM,
      rpe: rpe,
    );
  }
}

class _EditableSetRow extends StatelessWidget {
  const _EditableSetRow({
    required this.row,
    required this.number,
    required this.formatters,
    required this.isRecord,
    required this.onEdit,
    required this.onDelete,
  });

  final WorkoutSetRow row;
  final int number;
  final Formatters formatters;
  final bool isRecord;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final setType = SetType.fromWire(row.setType);

    return InkWell(
      onTap: onEdit,
      onLongPress: onDelete,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: [
            SizedBox(
              width: 28,
              child: Text(
                setType.marker ?? '$number',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: setType == SetType.warmup
                      ? AppColors.recordOf(context)
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            Expanded(
              child: Text(
                formatters.setSummary(
                  weightKg: row.weightKg,
                  reps: row.reps,
                  durationSeconds: row.durationSeconds,
                  distanceM: row.distanceM,
                  rpe: row.rpe,
                ),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: row.isCompleted
                      ? null
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            if (isRecord) const PrBadge(compact: true),
            if (!row.isCompleted)
              Text(
                row.isSkipped ? 'overgeslagen' : 'niet afgevinkt',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
