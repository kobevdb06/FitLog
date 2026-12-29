import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'fields.dart';

/// How heavy a button weighs in an [AskSheet].
enum AskWeight {
  /// What most people came to do.
  main,

  /// The same, when it throws something away.
  danger,

  /// Another way to go on.
  quiet,

  /// Only words: going back.
  plain,

  /// Only words, when it throws something away.
  plainDanger,
}

/// One of the answers under a question, across the whole width.
class AskButton extends StatelessWidget {
  const AskButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.weight = AskWeight.main,
  });

  final String label;
  final VoidCallback? onPressed;
  final AskWeight weight;

  @override
  Widget build(BuildContext context) {
    const size = Size(double.infinity, AppSpacing.mainButton);
    final words = Text(label, textAlign: TextAlign.center);
    return switch (weight) {
      AskWeight.main => FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(minimumSize: size),
        child: words,
      ),
      AskWeight.danger => FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          minimumSize: size,
          backgroundColor: AppColors.dangerFill,
          foregroundColor: Colors.white,
        ),
        child: words,
      ),
      AskWeight.quiet => OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(minimumSize: size),
        child: words,
      ),
      AskWeight.plain || AskWeight.plainDanger => TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          minimumSize: size,
          foregroundColor: weight == AskWeight.plain
              ? Theme.of(context).colorScheme.onSurface
              : AppColors.dangerOf(context),
        ),
        child: words,
      ),
    };
  }
}

/// A question from the bottom of the screen, with its answers in full
/// sentences under each other, where your thumb is (DECISIONS 359).
class AskSheet extends StatelessWidget {
  const AskSheet({
    super.key,
    required this.title,
    this.message,
    this.child,
    required this.answers,
  });

  final String title;
  final String? message;

  /// More than words: a box to tick, something to type.
  final Widget? child;

  /// What you most likely came for first, going back last.
  final List<Widget> answers;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // A long explanation scrolls; the answers under it stay in sight.
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(title, style: theme.textTheme.headlineSmall),
                  ),
                  if (message case final message?) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      message,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (child case final child?) ...[
                    const SizedBox(height: AppSpacing.sm),
                    child,
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Column(
              spacing: AppSpacing.sm,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: answers,
            ),
          ),
          // Clear of the bar Android draws over the bottom of the screen.
          SizedBox(
            height: AppSpacing.md + MediaQuery.paddingOf(context).bottom,
          ),
        ],
      ),
    );
  }
}

/// Shows an [AskSheet] over everything, the tabs included. Null when it was
/// swiped or tapped away, which never means yes.
Future<T?> ask<T>(BuildContext context, {required WidgetBuilder builder}) =>
    showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => RaisedFields(child: Builder(builder: builder)),
    );
