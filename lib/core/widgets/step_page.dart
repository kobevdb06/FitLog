import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import 'rows.dart';

/// One step of a few: where you are, a title and a few words, what it is
/// about, and at the bottom of the screen the button that goes on.
class StepPage extends StatelessWidget {
  const StepPage({
    super.key,
    required this.title,
    required this.text,
    this.children = const [],
    this.buttons = const [],
    this.step,
    this.of = 3,
    this.above,
  });

  /// Counted from 1. Null for a page that is not one of the steps.
  final int? step;
  final int of;
  final Widget? above;
  final String title;
  final String text;
  final List<Widget> children;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.lg,
            ),
            children: [
              Loose(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (step case final step?) StepBars(step: step, of: of),
                    ?above,
                    const SizedBox(height: AppSpacing.lg),
                    PageTitle(title),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      text,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              ...children,
            ],
          ),
        ),
        if (buttons.isNotEmpty) BottomButtons(children: buttons),
      ],
    );
  }
}

/// What a page is for, always in reach at the bottom of the screen.
class BottomButtons extends StatelessWidget {
  const BottomButtons({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    ),
  );
}
