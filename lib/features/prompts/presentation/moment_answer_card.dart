import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/database.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../routing/routes.dart';
import '../../chat/presentation/chat_providers.dart';
import '../domain/coach_moments.dart';
import 'prompt_providers.dart';
import '../../../core/widgets/appear.dart';

/// What the coach said at a moment, asked in the user's words (Geplande
/// prompts), on the screen it is about.
///
/// Where the moment happens it asks by itself, once ([askNow]); elsewhere it
/// shows what was said, and asks on a tap. Nothing at all without a coach,
/// or with the prompt off and nothing asked.
class MomentAnswerCard extends ConsumerStatefulWidget {
  const MomentAnswerCard({
    super.key,
    required this.moment,
    required this.subject,
    this.askNow = false,
    this.padding = EdgeInsets.zero,
    this.actions = true,
    this.compact = false,
    this.about,
    this.title = 'Coach',
    this.onlyAnswered = false,
    this.waiting,
    this.icon = Icons.chat_bubble_outline,
    this.actionsOnTap = false,
  });

  final CoachMoment moment;

  /// What it is about, as the moment reads it: a workout's id, a month.
  final String subject;

  /// Ask if it is due, the moment the card is shown.
  final bool askNow;

  /// Around the card, and only when there is one: so a screen without it
  /// keeps no gap where it would be.
  final EdgeInsetsGeometry padding;

  /// Opnieuw and Verder vragen. Without them - where the settings try a
  /// prompt and have their own button - there is only an answer to show.
  final bool actions;

  /// Three lines until tapped open: at the top of a workout, where the sets
  /// are what the screen is for.
  final bool compact;

  /// What the answer was about, in the question put ready in the chat:
  /// `mijn workout "Push" van vandaag`. The moment's name when null.
  final String? about;

  final String title;

  /// Nothing until something was asked: for what is not the moment itself,
  /// like an older schema in a list.
  final bool onlyAnswered;

  /// When the coach writes it, in place of a question to ask now: shown while
  /// the prompt is on and there is nothing yet.
  final String? waiting;

  final IconData icon;

  /// The whole answer in sight, and what you can do with it after a tap: for
  /// a card beside another one of the coach.
  final bool actionsOnTap;

  @override
  ConsumerState<MomentAnswerCard> createState() => _MomentAnswerCardState();
}

class _MomentAnswerCardState extends ConsumerState<MomentAnswerCard>
    with AutomaticKeepAliveClientMixin {
  bool _open = false;

  /// Kept when a list scrolls it out of sight. Made anew it is empty until
  /// the answer is loaded, and scrolling back up the page jumped by its
  /// height.
  @override
  bool get wantKeepAlive => true;

  MomentAskProvider get _ask =>
      momentAskProvider(widget.moment, widget.subject);

  @override
  void initState() {
    super.initState();
    if (widget.askNow) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(_ask.notifier).askIfDue();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (!ref.watch(coachEnabledProvider)) return const Reveal(child: null);
    final answer = ref.watch(
      momentAnswerProvider(widget.moment, widget.subject),
    );
    final state = ref.watch(_ask);
    final prompt = ref.watch(momentPromptProvider(widget.moment));
    if (answer.isLoading || prompt == null) return const Reveal(child: null);
    final row = answer.value;
    final waits =
        row == null && !state.busy && prompt.enabled && widget.waiting != null;
    if (!waits &&
        row == null &&
        !state.busy &&
        (!prompt.enabled || !widget.actions || widget.onlyAnswered)) {
      return const Reveal(child: null);
    }

    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    void ask() => ref.read(_ask.notifier).ask();

    final folds = widget.compact || widget.actionsOnTap;
    final card = AppCard(
      onTap: folds ? () => setState(() => _open = !_open) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CoachMark(icon: widget.icon),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(widget.title, style: theme.textTheme.titleMedium),
              ),
              if (widget.compact && row?.coachText != null)
                Icon(
                  _open ? Icons.expand_less : Icons.expand_more,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          SmoothHeight(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (state.busy)
                  const Row(
                    children: [
                      SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: AppSpacing.sm),
                      Expanded(child: Text('De coach schrijft')),
                    ],
                  )
                else if (waits)
                  Text(widget.waiting!, style: muted)
                else if (row == null)
                  Text(
                    'Vraag de coach, met je eigen prompt. Dat is één vraag.',
                    style: muted,
                  )
                else ...[
                  if (row.coachText case final text?)
                    Text(
                      text,
                      style: theme.textTheme.bodyLarge,
                      maxLines: widget.compact && !_open ? 3 : null,
                      overflow: widget.compact && !_open
                          ? TextOverflow.ellipsis
                          : null,
                    )
                  else
                    Text(
                      row.coachError ?? 'De coach schreef niets.',
                      style: muted?.copyWith(color: theme.colorScheme.error),
                    ),
                  Reveal(
                    child: !folds || _open
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                'Jouw prompt: ${row.prompt}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: muted,
                              ),
                            ],
                          )
                        : null,
                  ),
                ],
              ],
            ),
          ),
          Reveal(
            child: switch (state.error) {
              final error? => Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  error,
                  style: muted?.copyWith(color: theme.colorScheme.error),
                ),
              ),
              _ => null,
            },
          ),
          if (!state.busy &&
              !waits &&
              widget.actions &&
              (!folds || _open || row == null))
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              // Side by side where they fit, the one under the other on a
              // narrow phone with large text.
              child: Wrap(
                spacing: AppSpacing.sm,
                children: [
                  if (row == null)
                    OutlinedButton(
                      onPressed: ask,
                      child: const Text('Vraag de coach'),
                    )
                  else ...[
                    if (row.coachText case final text?)
                      OutlinedButton(
                        onPressed: () => _askOn(text),
                        child: const Text('Verder vragen'),
                      ),
                    TextButton(
                      onPressed: ask,
                      style: TextButton.styleFrom(
                        foregroundColor: theme.colorScheme.onSurfaceVariant,
                        minimumSize: const Size(0, AppSpacing.minTouch),
                      ),
                      child: const Text('Opnieuw'),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
    return Reveal(
      child: Padding(padding: widget.padding, child: card),
    );
  }

  /// A new conversation with what the coach said ready in the field, for the
  /// user to ask on from. Not sent: a question costs money, so the user
  /// sends it.
  void _askOn(String text) {
    final about = widget.about ?? '"${widget.moment.title}"';
    ref
        .read(coachDraftProvider.notifier)
        .put('Over $about schreef je: "$text" ');
    context.go(Routes.chat);
  }
}

/// The coach's sign: a small round one in the colour of the accent.
class CoachMark extends StatelessWidget {
  const CoachMark({super.key, this.icon = Icons.chat_bubble_outline});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colours = Theme.of(context).colorScheme;
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: colours.primaryContainer,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 17, color: colours.onPrimaryContainer),
    );
  }
}

/// Asks at [moment] about [subject] once it is shown, if it is due, and
/// shows nothing: for a place with no room for the answer, which is then
/// read elsewhere.
class MomentAsker extends ConsumerStatefulWidget {
  const MomentAsker({super.key, required this.moment, required this.subject});

  final CoachMoment moment;
  final String subject;

  @override
  ConsumerState<MomentAsker> createState() => _MomentAskerState();
}

class _MomentAskerState extends ConsumerState<MomentAsker> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(momentAskProvider(widget.moment, widget.subject).notifier)
          .askIfDue();
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
