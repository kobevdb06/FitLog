import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/rows.dart';
import 'pr_attempt_providers.dart';

/// The size of the round mark in front of an attempt, and of the room the
/// icons under it stand in.
const double _kMark = 36;

/// How an attempt went, as a round mark: a green tick, a quiet cross, or an
/// empty ring while it is still to do.
class AttemptMark extends StatelessWidget {
  const AttemptMark(this.answer, {super.key, this.size = _kMark});

  final AttemptAnswer answer;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final made = answer == AttemptAnswer.made;
    final open = answer == AttemptAnswer.open;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: open
            ? null
            : made
            ? AppColors.successOf(context)
            : theme.colorScheme.surfaceContainerHighest,
        border: open
            ? Border.all(color: AppColors.edgeOf(context), width: 2)
            : null,
      ),
      child: open
          ? null
          : Icon(
              made ? Icons.check : Icons.close,
              size: size * 0.6,
              color: made
                  ? AppColors.onSuccessOf(context)
                  : theme.colorScheme.onSurface,
            ),
    );
  }
}

/// The warm-ups of an attempt, once they are all behind you: one row that
/// opens them again.
class WarmupFold extends StatefulWidget {
  const WarmupFold({super.key, required this.sets, required this.child});

  final List<WorkoutSetRow> sets;

  /// The rows themselves.
  final Widget child;

  @override
  State<WarmupFold> createState() => _WarmupFoldState();
}

class _WarmupFoldState extends State<WarmupFold> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = widget.sets.where((s) => s.isCompleted).length;
    final total = widget.sets.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: _open,
          child: InkWell(
            onTap: () => setState(() => _open = !_open),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppSpacing.minTouch),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          text: 'Opwarmen',
                          children: [
                            TextSpan(
                              text: done == total
                                  ? ', ${Formatters.amount(total, 'set', 'sets')} gedaan'
                                  : ', $done van $total sets gedaan',
                              style: TextStyle(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        style: theme.textTheme.bodyLarge,
                      ),
                    ),
                    AnimatedRotation(
                      turns: _open ? 0.5 : 0,
                      duration: AppMotion.of(context, AppMotion.move),
                      child: Icon(
                        Icons.expand_more,
                        size: 22,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: AppMotion.of(context, AppMotion.move),
          curve: AppMotion.moveCurve,
          alignment: Alignment.topCenter,
          child: _open ? widget.child : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// An attempt still to be lifted.
///
/// While you are warming up it is one row, to see what you are working
/// towards; a tap opens it for whoever skips the rest of the ladder. After the
/// last warm-up it is what the card is about: the weight, and two buttons that
/// say how it went. There is no box to tick, because ticking off a lift you
/// missed made it a record (DECISIONS 365).
class OpenAttempt extends ConsumerStatefulWidget {
  const OpenAttempt({
    super.key,
    required this.row,
    required this.warmupsLeft,
    required this.formatters,
    required this.editing,
    required this.onWeight,
    required this.onAnswer,
  });

  final WorkoutSetRow row;

  /// Warm-ups in front of it that are still open.
  final int warmupsLeft;

  final Formatters formatters;

  /// Whether the pad is typing its weight.
  final bool editing;
  final VoidCallback onWeight;
  final ValueChanged<AttemptAnswer> onAnswer;

  @override
  ConsumerState<OpenAttempt> createState() => _OpenAttemptState();
}

class _OpenAttemptState extends ConsumerState<OpenAttempt> {
  bool _opened = false;

  /// One answer: a second tap while the first is being written is not a
  /// second attempt.
  bool _answered = false;

  void _answer(AttemptAnswer answer) {
    if (_answered) return;
    _answered = true;
    widget.onAnswer(answer);
  }

  @override
  void didUpdateWidget(OpenAttempt oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.row != widget.row) _answered = false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final kg = widget.row.weightKg;
    final weight = kg == null ? '-' : widget.formatters.weight(kg);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    if (widget.warmupsLeft > 0 && !_opened) {
      return AttemptLine(
        leading: Icon(
          Icons.emoji_events_outlined,
          size: 24,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        title: weight,
        subtitle:
            'Je poging, na nog '
            '${Formatters.amount(widget.warmupsLeft, 'opwarmset', 'opwarmsets')}',
        onTap: () => setState(() => _opened = true),
      );
    }

    final record = ref.watch(attemptRecordProvider(widget.row.id)).value;
    final ready = kg != null && kg > 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('Poging', style: muted),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  record == null
                      ? ''
                      : 'Record ${widget.formatters.weight(record)}',
                  textAlign: TextAlign.end,
                  style: muted,
                ),
              ),
            ],
          ),
          Semantics(
            button: true,
            label: 'Gewicht van je poging, $weight',
            excludeSemantics: true,
            child: InkWell(
              onTap: widget.onWeight,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppSpacing.minTouch,
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text.rich(
                      TextSpan(
                        text: kg == null
                            ? '-'
                            : widget.formatters.weightValue(kg),
                        children: [
                          TextSpan(
                            text: ' ${widget.formatters.weightUnitLabel} × 1',
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      style: theme.textTheme.displaySmall?.copyWith(
                        color: widget.editing
                            ? theme.colorScheme.primary
                            : null,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            spacing: AppSpacing.sm,
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, AppSpacing.mainButton),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                  ),
                  onPressed: ready ? () => _answer(AttemptAnswer.missed) : null,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(AttemptAnswer.missed.label),
                  ),
                ),
              ),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                  ),
                  onPressed: ready ? () => _answer(AttemptAnswer.made) : null,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(AttemptAnswer.made.label),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// An attempt you answered: how it went, and a way to change that.
class AnsweredAttempt extends StatelessWidget {
  const AnsweredAttempt({
    super.key,
    required this.row,
    required this.isRecord,
    required this.formatters,
    required this.onChange,
  });

  final WorkoutSetRow row;
  final bool isRecord;
  final Formatters formatters;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final made = row.isCompleted;
    return AttemptLine(
      leading: AttemptMark(row.attemptAnswer),
      title: row.weightKg == null ? '-' : formatters.weight(row.weightKg),
      subtitle: row.isSkipped
          ? 'Overgeslagen'
          : made && isRecord
          ? 'Gehaald, nieuw record'
          : row.attemptAnswer.label,
      subtitleColor: made ? AppColors.successOf(context) : null,
      trailing: TextButton(onPressed: onChange, child: const Text('Wijzig')),
    );
  }
}

/// What can come after an attempt: another one, or ordinary sets.
class AfterAttempt extends StatelessWidget {
  const AfterAttempt({
    super.key,
    required this.proposedKg,
    required this.formatters,
    required this.onAnother,
    required this.onSets,
  });

  /// The next weight to try, or null after a miss: whether to go lighter or
  /// try the same again is yours to say.
  final double? proposedKg;
  final Formatters formatters;
  final VoidCallback onAnother;
  final VoidCallback onSets;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AttemptLine(
          leading: Icon(Icons.emoji_events_outlined, size: 24, color: accent),
          title: 'Nog een poging',
          subtitle: proposedKg == null
              ? 'Kies zelf het gewicht'
              : 'Voorstel: ${formatters.weight(proposedKg)}',
          trailing: const RowArrow(),
          onTap: onAnother,
        ),
        const Divider(height: 1),
        AttemptLine(
          leading: Icon(Icons.add, size: 24, color: accent),
          title: 'Sets voor reps',
          subtitle: 'Gewone sets, onder je poging',
          trailing: const RowArrow(),
          onTap: onSets,
        ),
      ],
    );
  }
}

/// A row of the attempt part of a card: a mark or an icon, what it is, and
/// what that comes to.
class AttemptLine extends StatelessWidget {
  const AttemptLine({
    super.key,
    required this.leading,
    required this.title,
    required this.subtitle,
    this.subtitleColor,
    this.trailing,
    this.onTap,
    this.inset = AppSpacing.lg,
  });

  final Widget leading;
  final String title;
  final String subtitle;
  final Color? subtitleColor;
  final Widget? trailing;
  final VoidCallback? onTap;
  final double inset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 64),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          inset,
          AppSpacing.sm,
          trailing is TextButton ? AppSpacing.xs : inset,
          AppSpacing.sm,
        ),
        child: Row(
          children: [
            SizedBox(
              width: _kMark,
              child: Center(child: leading),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color:
                          subtitleColor ?? theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
    if (onTap == null) return row;
    return Semantics(
      button: true,
      child: InkWell(onTap: onTap, child: row),
    );
  }
}

/// What the sheet of an attempt came back with: how it went, or null in it
/// for what was on the bar instead.
typedef AttemptChoice = ({AttemptAnswer? answer});

/// "Hoe ging 102,5 kg?": the answer to an attempt, to give again.
///
/// Null when it was swiped away. With [finished], the session is over: then
/// there is nothing to set open again, and the weight can be corrected too.
Future<AttemptChoice?> askAttempt(
  BuildContext context,
  WidgetRef ref,
  WorkoutSetRow row, {
  bool finished = false,
  double pulley = 1,
}) async {
  final formatters = ref.read(formattersProvider).onPulley(pulley);
  final record = await ref
      .read(databaseProvider)
      .workoutsDao
      .watchBestWithout(row.id)
      .first;
  if (!context.mounted) return null;

  final kg = row.weightKg;
  final stays = record == null
      ? null
      : 'record blijft ${formatters.weight(record)}';
  final beats = kg != null && (record == null || kg > record);

  return showAppSheet<AttemptChoice>(
    context: context,
    title: kg == null
        ? 'Hoe ging je poging?'
        : 'Hoe ging ${formatters.weight(kg)}?',
    large: true,
    builder: (context) {
      Widget option(AttemptAnswer answer, String subtitle) {
        final selected = !row.isSkipped && row.attemptAnswer == answer;
        return Semantics(
          selected: selected,
          child: Material(
            color: selected
                ? Theme.of(context).colorScheme.surfaceContainerHighest
                : Colors.transparent,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            clipBehavior: Clip.antiAlias,
            child: AttemptLine(
              leading: AttemptMark(answer),
              title: finished && answer == AttemptAnswer.open
                  ? 'Niet gedaan'
                  : answer.label,
              subtitle: subtitle,
              trailing: selected ? const Icon(Icons.check) : null,
              onTap: () => Navigator.of(context).pop((answer: answer)),
            ),
          ),
        );
      }

      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            option(
              AttemptAnswer.made,
              beats
                  ? 'Telt als record'
                  : stays == null
                  ? 'Telt mee'
                  : 'Telt mee, je $stays',
            ),
            option(
              AttemptAnswer.missed,
              stays == null ? 'Telt niet mee' : 'Je $stays',
            ),
            option(
              AttemptAnswer.open,
              finished ? 'Je kwam er niet aan toe' : 'Zet de poging weer open',
            ),
            if (finished)
              AttemptLine(
                leading: Icon(
                  Icons.edit_outlined,
                  size: 24,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: 'Gewicht verbeteren',
                subtitle: 'Er lag iets anders op de stang',
                trailing: const RowArrow(),
                onTap: () => Navigator.of(context).pop((answer: null)),
              ),
          ],
        ),
      );
    },
  );
}
