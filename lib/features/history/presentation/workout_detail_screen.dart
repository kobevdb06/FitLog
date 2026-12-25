import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/calc/set_numbering.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/drop_line.dart';
import '../../../core/widgets/exercise_avatar.dart';
import '../../../core/widgets/keypad_sheet.dart';
import '../../../core/widgets/keypad_value.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../../../core/widgets/rows.dart';
import '../../../routing/routes.dart';
import '../../deload/presentation/deload_widgets.dart';
import '../../exercises/presentation/machines.dart';
import '../../prompts/presentation/moment_answer_card.dart';
import '../../workout/domain/set_columns.dart';
import '../../workout/presentation/pr_attempt_card.dart';
import '../../workout/presentation/workout_providers.dart';
import 'history_providers.dart';
import 'history_screen.dart';
import '../../../core/widgets/appear.dart';
import '../../../core/theme/app_motion.dart';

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
            popUpAnimationStyle: AppMotion.popup,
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
      body: Arriving(
        child: detail.when(
          loading: () => const PageLoading(),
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

            final theme = Theme.of(context);
            final row = workout.workout;
            final muted = theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            );
            final notes = row.notes?.trim() ?? '';
            final facts = [
              if (row.avgHeartRate case final average?)
                LooseRow(
                  title: 'Hartslag',
                  subtitle: switch (row.maxHeartRate) {
                    final highest? => 'Gemiddeld, hoogste $highest',
                    null => 'Gemiddeld',
                  },
                  value: '$average',
                ),
              if (notes.isNotEmpty) LooseRow(title: 'Notitie', subtitle: notes),
            ];

            return ListView(
              padding: EdgeInsets.only(
                bottom: AppSpacing.xxl + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: kPageInset),
                  child: Text(_when(row.startedAt), style: muted),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    kPageInset,
                    AppSpacing.lg,
                    kPageInset,
                    AppSpacing.lg,
                  ),
                  child: StatRow(
                    children: [
                      StatTile(
                        value: Formatters.durationWords(row.durationSeconds),
                        label: 'Duur',
                      ),
                      StatTile(
                        value: formatters.volume(row.totalVolumeKg),
                        label: 'Volume',
                      ),
                      StatTile(value: '${row.totalSets}', label: 'Sets'),
                    ],
                  ),
                ),
                if (facts.isNotEmpty) RowList(lineAbove: true, children: facts),
                const SizedBox(height: AppSpacing.sm),
                MomentAnswerCard(
                  moment: CoachMoment.workout,
                  subject: workoutId,
                  about: 'mijn workout "${row.name}"',
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    0,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                ),
                for (final exercise in workout.exercises)
                  _ExerciseBlock(
                    workoutId: workoutId,
                    detail: exercise,
                    formatters: formatters.onPulley(exercise.pulley),
                    recordSetIds: recordSetIds,
                  ),
                // Said once, instead of a pencil on every line.
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    kPageInset,
                    AppSpacing.xs,
                    kPageInset,
                    0,
                  ),
                  child: Text(
                    'Tik op een set om ze te verbeteren, houd vast om ze te '
                    'verwijderen.'
                    '${workout.exercises.any((e) => e.hasAttempt) ? ' Bij een '
                              'poging kies je daar gehaald of niet gehaald.' : ''}'
                    '${row.avgHeartRate == null ? '' : ' Je hartslag is gemeten '
                              'door je horloge, via Health Connect.'}',
                    style: muted,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// `Donderdag 17 december, 18:04`, with the year when it is not this one.
  static String _when(int millis) {
    final at = DateTime.fromMillisecondsSinceEpoch(millis);
    final day = Formatters.capitalised(Formatters.weekdayDayMonth(at));
    final year = at.year == DateTime.now().year ? '' : ' ${at.year}';
    return '$day$year, ${Formatters.time(at)}';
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

    final labels = labelsOf(detail.sets);
    final notes = detail.workoutExercise.notes?.trim() ?? '';

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: AppCard(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: () =>
                  context.push(Routes.exerciseDetail(detail.exercise.id)),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  children: [
                    ExerciseAvatar(exercise: detail.exercise, size: 40),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            detail.exercise.name,
                            style: theme.textTheme.titleMedium,
                          ),
                          if (machineOf(detail.machine, detail.pulley)
                              case final machine?)
                            Text(
                              machine,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (notes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.xs,
                ),
                child: Text(
                  notes,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            for (var i = 0; i < detail.sets.length; i++)
              _EditableSetRow(
                row: detail.sets[i],
                label: labels[i],
                formatters: formatters,
                isRecord: recordSetIds.contains(detail.sets[i].id),
                onEdit: () => detail.sets[i].isAttempt
                    ? _editAttempt(context, ref, actions, detail, i)
                    : _editSet(context, ref, actions, detail, i),
                onDelete: () async {
                  final ok = await confirm(
                    context,
                    title: detail.sets[i].isDrop
                        ? 'Drop verwijderen?'
                        : 'Set verwijderen?',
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

  /// How an attempt went, or what was on the bar.
  Future<void> _editAttempt(
    BuildContext context,
    WidgetRef ref,
    HistoryActions actions,
    WorkoutExerciseDetail exercise,
    int index,
  ) async {
    final row = exercise.sets[index];
    final choice = await askAttempt(
      context,
      ref,
      row,
      finished: true,
      pulley: exercise.pulley,
    );
    if (choice == null) return;
    if (choice.answer case final answer?) {
      await actions.answerAttempt(workoutId, row.id, answer);
    } else if (context.mounted) {
      await _editSet(
        context,
        ref,
        actions,
        exercise,
        index,
        only: KeypadFieldKind.weight,
      );
    }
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
    int index, {
    KeypadFieldKind? only,
  }) async {
    final row = exercise.sets[index];
    final columns = only != null
        ? [only]
        : setColumnsFor(
            exercise.category,
            exercise.sets.map(setValues),
            trackRpe: ref.read(settingsProvider).value?.trackRpe ?? false,
          );
    // To failure is a ten, and a drop has none (DECISIONS 383).
    if (row.isDrop || row.setType == SetType.failure.wire) {
      columns.remove(KeypadFieldKind.rpe);
    }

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
    required this.label,
    required this.formatters,
    required this.isRecord,
    required this.onEdit,
    required this.onDelete,
  });

  final WorkoutSetRow row;
  final SetLabel label;
  final Formatters formatters;
  final bool isRecord;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final better = AppColors.successOf(context);

    return Semantics(
      button: true,
      label: setName(label),
      child: InkWell(
        onTap: onEdit,
        onLongPress: onDelete,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSpacing.minTouch),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.xs,
            ),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: SizedBox(
                    width: MediaQuery.textScalerOf(context).scale(30),
                    child: label.isDrop
                        ? SizedBox(
                            height: AppSpacing.minTouch,
                            child: DropLine(
                              first: label.dropIndex == 0,
                              rowHeight: AppSpacing.minTouch,
                              stem: 5,
                            ),
                          )
                        : label.isAttempt
                        ? Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Icon(
                              Icons.emoji_events_outlined,
                              size: 18,
                              color: muted,
                            ),
                          )
                        : Text(
                            label.text,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: muted,
                            ),
                          ),
                  ),
                ),
                if (label.isDrop)
                  Padding(
                    padding: const EdgeInsets.only(left: 6, right: 8),
                    child: Text(
                      'Drop',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: AppColors.accentOf(context),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                Expanded(
                  child: Text(
                    label.isAttempt && row.weightKg != null
                        ? formatters.weight(row.weightKg)
                        : formatters.setSummary(
                            weightKg: row.weightKg,
                            reps: row.reps,
                            durationSeconds: row.durationSeconds,
                            distanceM: row.distanceM,
                            rpe: row.rpe,
                          ),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: isRecord
                          ? better
                          : row.isDone
                          ? null
                          : muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (isRecord)
                  Text(
                    'Record',
                    style: theme.textTheme.bodySmall?.copyWith(color: better),
                  )
                else if (label.isAttempt && row.isDone)
                  Text(
                    row.attemptAnswer.label,
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  )
                else if (!row.isCompleted)
                  Text(
                    row.isSkipped
                        ? 'Overgeslagen'
                        : label.isAttempt
                        ? 'Niet gedaan'
                        : 'Niet afgevinkt',
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  )
                else if (formatters.pulley != 1 && row.weightKg != null)
                  Text(
                    'telt als ${formatters.onPulley(1).weight(row.weightKg)}',
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
