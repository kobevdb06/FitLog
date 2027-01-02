import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/database.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/appear.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/messages.dart';
import '../../../routing/routes.dart';
import '../../workout/presentation/workout_providers.dart';
import '../data/ai_client.dart';
import '../domain/coach_proposal.dart';
import 'chat_providers.dart';

/// Exercises and sets the coach offers for the workout that is running, line
/// by line as they would be. Nothing is written until Toepassen, and ticking
/// off stays yours (DECISIONS 399).
class WorkoutProposalCard extends ConsumerStatefulWidget {
  const WorkoutProposalCard({
    super.key,
    required this.message,
    required this.index,
    required this.proposal,
  });

  final ChatMessageRow message;
  final int index;
  final CoachProposal proposal;

  @override
  ConsumerState<WorkoutProposalCard> createState() =>
      _WorkoutProposalCardState();
}

class _WorkoutProposalCardState extends ConsumerState<WorkoutProposalCard> {
  bool _busy = false;

  Future<void> _accept() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final id = await ref
          .read(coachControllerProvider.notifier)
          .accept(message: widget.message, index: widget.index);
      if (id == null || !mounted) return;
      showMessage(context, MessageKind.done, 'In je training gezet.');
    } on CoachException catch (error) {
      if (mounted) showMessage(context, MessageKind.failed, error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final proposal = widget.proposal;
    final change = proposal.workout!;
    final formatters = ref.watch(formattersProvider);
    final active = ref.watch(activeWorkoutProvider);
    final running = active.value?.workout.id == change.workoutId;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const CardLabel('Voorstel: je training'),
            if (change.reason case final why?) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(why, style: theme.textTheme.bodyMedium),
            ],
            for (final exercise in change.exercises)
              ProposedExercise(
                exercise: exercise,
                formatters: formatters.onPulley(exercise.pulley),
              ),
            const SizedBox(height: AppSpacing.md),
            Swap(
              shown: proposal.isApplied,
              child: proposal.isApplied
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.check_circle,
                              size: 18,
                              color: AppColors.successOf(context),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            const Expanded(child: Text('Toegepast')),
                            if (running)
                              TextButton(
                                onPressed: () => context.push(Routes.workout),
                                child: const Text('Bekijken'),
                              ),
                          ],
                        ),
                        if (change.left > 0)
                          Text(
                            '${Formatters.amount(change.left, 'set was', 'sets waren')} '
                            'al klaar of weg en bleven zoals ze waren.',
                            style: muted,
                          ),
                      ],
                    )
                  : active.hasValue && !running
                  ? Text('Deze training is afgelopen.', style: muted)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: _busy ? null : _accept,
                            child: const Text('Toepassen'),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text('Afvinken doe je zelf.', style: muted),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One exercise of a proposal, with its sets as they would be and as they
/// were.
class ProposedExercise extends StatelessWidget {
  const ProposedExercise({
    super.key,
    required this.exercise,
    required this.formatters,
  });

  final ProposedWorkoutExercise exercise;
  final Formatters formatters;

  String _values(SetNumbers n) => formatters.setSummary(
    weightKg: n.weightKg,
    reps: n.reps,
    durationSeconds: n.seconds,
    distanceM: n.distanceM,
    rpe: n.rpe,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(exercise.name, style: theme.textTheme.titleSmall),
          if (exercise.isNew) Text('Nieuwe oefening', style: muted),
          for (final set in exercise.sets)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      // A new exercise is new as a whole.
                      set.isNew && !exercise.isNew
                          ? '${set.label}, nieuw'
                          : set.label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          set.numbers.isEmpty && set.isNew
                              ? 'Nog in te vullen'
                              : _values(set.numbers.over(set.before)),
                          textAlign: TextAlign.end,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (!set.before.isEmpty)
                          Text(
                            'was ${_values(set.before)}',
                            textAlign: TextAlign.end,
                            style: muted,
                          ),
                      ],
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
