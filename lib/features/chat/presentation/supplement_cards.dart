import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/database.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../routing/routes.dart';
import '../../supplements/domain/supplement.dart';
import '../domain/coach_proposal.dart';
import 'chat_providers.dart';

/// A supplement the coach offers, a change to one, or a dose it ticked off
/// because you said so (DECISIONS 317).
class SupplementProposalCard extends ConsumerStatefulWidget {
  const SupplementProposalCard({
    super.key,
    required this.message,
    required this.index,
    required this.proposal,
  });

  final ChatMessageRow message;
  final int index;
  final CoachProposal proposal;

  @override
  ConsumerState<SupplementProposalCard> createState() =>
      _SupplementProposalCardState();
}

class _SupplementProposalCardState
    extends ConsumerState<SupplementProposalCard> {
  bool _busy = false;

  CoachController get _coach => ref.read(coachControllerProvider.notifier);

  Future<void> _run(Future<void> Function() action) async {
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
      widget.proposal.kind == ProposalKind.supplement
          ? 'Supplement toegevoegd.'
          : 'Supplement aangepast.',
    );
  });

  /// Aanpassen: the edit screen, filled in with what the coach proposed.
  /// What is saved there is what the card keeps.
  Future<void> _adjust() async {
    final proposal = widget.proposal.supplement! as SupplementProposal;
    final id = await context.push<String>(
      Routes.supplementNew,
      extra: proposal.draft,
    );
    if (id == null || !mounted) return;
    await _coach.noteSupplementAdded(
      message: widget.message,
      index: widget.index,
      id: id,
    );
  }

  Future<void> _undo() => _run(
    () =>
        _coach.undoSupplementLog(message: widget.message, index: widget.index),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final proposal = widget.proposal;
    final card = proposal.supplement!;
    final applied = proposal.appliedId;

    final (label, icon) = switch (card) {
      SupplementProposal() => (
        'Voorstel: supplement',
        Icons.medication_outlined,
      ),
      SupplementChangeProposal() => (
        'Voorstel: supplement aanpassen',
        Icons.edit_outlined,
      ),
      SupplementLog(skipped: true) => (
        'Overgeslagen',
        Icons.remove_circle_outline,
      ),
      SupplementLog() => ('Afgevinkt', Icons.check_circle_outline),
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
            ...switch (card) {
              SupplementProposal() => _lines(context, card),
              SupplementChangeProposal() => [
                Text(
                  'Nu: ${card.before}',
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
                const SizedBox(height: 2),
                Text(
                  'Wordt: ${card.after.summary}'
                  '${card.paused == true
                      ? ' · gepauzeerd'
                      : card.paused == false
                      ? ' · weer nemen'
                      : ''}',
                  style: theme.textTheme.bodyMedium,
                ),
                ..._extras(context, card.after),
                if (card.reason case final why?) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(why, style: theme.textTheme.bodySmall),
                ],
              ],
              SupplementLog() => [
                Text(
                  card.undone ? '${card.text} · ongedaan gemaakt' : card.text,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: card.undone ? muted : null,
                    decoration: card.undone ? TextDecoration.lineThrough : null,
                  ),
                ),
              ],
            },
            const SizedBox(height: AppSpacing.sm),
            switch (card) {
              SupplementLog() =>
                card.undone
                    ? const SizedBox.shrink()
                    : Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          onPressed: _busy ? null : _undo,
                          icon: const Icon(Icons.undo, size: 18),
                          label: const Text('Ongedaan maken'),
                        ),
                      ),
              _ when applied != null => Row(
                children: [
                  Icon(
                    Icons.check_circle,
                    size: 18,
                    color: AppColors.successOf(context),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      card is SupplementProposal ? 'Toegevoegd' : 'Toegepast',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        context.push(Routes.supplementDetail(applied)),
                    child: const Text('Bekijken'),
                  ),
                ],
              ),
              SupplementProposal() => Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: _busy ? null : _accept,
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Toevoegen'),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: _busy ? null : _adjust,
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Aanpassen'),
                      ),
                    ),
                  ),
                ],
              ),
              SupplementChangeProposal() => SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: _busy ? null : _accept,
                  child: const Text('Toepassen'),
                ),
              ),
            },
          ],
        ),
      ),
    );
  }

  List<Widget> _lines(BuildContext context, SupplementProposal card) {
    final theme = Theme.of(context);
    return [
      Text(card.summary, style: theme.textTheme.bodyMedium),
      ..._extras(context, card),
      if (card.reason case final why?) ...[
        const SizedBox(height: AppSpacing.xs),
        Text(why, style: theme.textTheme.bodySmall),
      ],
    ];
  }

  List<Widget> _extras(BuildContext context, SupplementProposal card) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return [
      if (card.stock case final stock?)
        Text('Voorraad: ${card.unit.amount(stock)}', style: muted),
      if (card.lastDay case final last?)
        Text('Tot ${_date(dayOf(last))}', style: muted),
    ];
  }

  static String _date(DateTime day) {
    const months = [
      'januari',
      'februari',
      'maart',
      'april',
      'mei',
      'juni',
      'juli',
      'augustus',
      'september',
      'oktober',
      'november',
      'december',
    ];
    return '${day.day} ${months[day.month - 1]} ${day.year}';
  }
}
