import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/database.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../routing/routes.dart';
import '../domain/coach_proposal.dart';
import 'chat_providers.dart';

/// A line for your food log the coach offers, or daily targets
/// (DECISIONS 325). Nothing is stored until you tap.
class NutritionProposalCard extends ConsumerStatefulWidget {
  const NutritionProposalCard({
    super.key,
    required this.message,
    required this.index,
    required this.proposal,
  });

  final ChatMessageRow message;
  final int index;
  final CoachProposal proposal;

  @override
  ConsumerState<NutritionProposalCard> createState() =>
      _NutritionProposalCardState();
}

class _NutritionProposalCardState extends ConsumerState<NutritionProposalCard> {
  /// Set on the tap: a second tap writes nothing more.
  bool _busy = false;

  CoachController get _coach => ref.read(coachControllerProvider.notifier);

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on Object catch (error) {
      if (mounted) showSnack(context, '$error', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _accept() => _run(() async {
    final id = await _coach.accept(
      message: widget.message,
      index: widget.index,
    );
    if (id == null || !mounted) return;
    showSnack(
      context,
      widget.proposal.kind == ProposalKind.foodLog
          ? 'In je voeding gezet.'
          : 'Je doelen zijn aangepast.',
    );
  });

  Future<void> _undo() => _run(
    () => _coach.undoFoodLog(message: widget.message, index: widget.index),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final proposal = widget.proposal;
    final card = proposal.nutrition!;
    final applied = proposal.isApplied;

    final (label, icon, action, done) = switch (card) {
      FoodLogProposal() => (
        'Voorstel: voeding',
        Icons.restaurant_outlined,
        'Toevoegen',
        'Toegevoegd',
      ),
      TargetsProposal() => (
        'Voorstel: doelen',
        Icons.flag_outlined,
        'Overnemen',
        'Overgenomen',
      ),
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    label.toUpperCase(),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: muted,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(card.name, style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(switch (card) {
              FoodLogProposal() => card.summary,
              TargetsProposal() => card.summary,
            }, style: theme.textTheme.bodyMedium),
            if (card case TargetsProposal(:final reason?))
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(
                  reason,
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ),
            if (card is FoodLogProposal)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(
                  'Geschat door de coach',
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
            if (applied)
              Row(
                children: [
                  Icon(
                    Icons.check_circle,
                    size: 18,
                    color: AppColors.successOf(context),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(child: Text(done)),
                  if (card is FoodLogProposal)
                    TextButton(
                      onPressed: _busy ? null : _undo,
                      child: const Text('Ongedaan maken'),
                    ),
                ],
              )
            else
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  FilledButton(
                    onPressed: _busy ? null : _accept,
                    child: Text(action),
                  ),
                  // Your own numbers instead: the targets screen, where
                  // what you save is what counts.
                  if (card is TargetsProposal)
                    OutlinedButton(
                      onPressed: () => context.push(Routes.settingsNutrition),
                      child: const Text('Aanpassen'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
