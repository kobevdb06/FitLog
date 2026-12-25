import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import '../util/feedback_service.dart';
import 'keypad_value.dart';

/// Which cell of a set row the keypad is editing.
enum KeypadFieldKind {
  weight(label: 'Gewicht', decimals: 2, steps: [1.25, 2.5, 5]),
  reps(label: 'Reps', decimals: 0, steps: [1, 5]),
  duration(label: 'Tijd (s)', decimals: 0, steps: [5, 15, 30]),
  distance(label: 'Afstand', decimals: 2, steps: [0.1, 0.5, 1]),
  rpe(label: 'RPE', decimals: 1, steps: [0.5, 1]);

  const KeypadFieldKind({
    required this.label,
    required this.decimals,
    required this.steps,
  });

  final String label;
  final int decimals;
  final List<double> steps;

  bool get allowsDecimal => decimals > 0;
}

/// The custom numeric pad.
///
/// This is the single biggest usability decision in the app: logging a set
/// never opens the system keyboard. The pad is thumb-sized, has plus/minus
/// steps for the increments people actually load, and a "next" key that walks
/// from weight to reps to the next set.
class NumericKeypad extends StatelessWidget {
  const NumericKeypad({
    super.key,
    required this.value,
    required this.kind,
    required this.onChanged,
    required this.onDone,
    this.onNext,
    this.unitLabel,
    this.title,
    this.subtitle,
    this.steps,
    this.onPlates,
    this.feedback = const FeedbackService(),
  });

  final KeypadValue value;
  final KeypadFieldKind kind;
  final ValueChanged<KeypadValue> onChanged;
  final VoidCallback onDone;

  /// Moves to the next field. Hidden when there is nothing to move to.
  final VoidCallback? onNext;

  final String? unitLabel;
  final String? title;

  /// Where the number goes, under what it is: "Set 4 · Bench Press".
  final String? subtitle;

  /// Overrides the default steps, so pounds can use 5/10 instead of 2.5/5.
  final List<double>? steps;

  final FeedbackService feedback;

  /// Opens the plate calculator with whatever is typed, when there is a bar to
  /// load. Null everywhere else - on a dumbbell or a machine the calculator
  /// would subtract a bar that is not there.
  final VoidCallback? onPlates;

  List<double> get _steps => steps ?? kind.steps;

  void _emit(KeypadValue next) {
    if (next == value) return;
    feedback.tick();
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: theme.colorScheme.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.sm,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              KeypadHandle(onDismiss: onDone),
              _Header(
                title: title ?? kind.label,
                subtitle: subtitle,
                value: value,
                unitLabel: unitLabel,
                onClear: () => _emit(value.clear()),
                onPlates: onPlates,
              ),
              const SizedBox(height: AppSpacing.sm),
              _StepRow(
                steps: _steps,
                onStep: (delta) =>
                    _emit(value.step(delta, decimals: kind.decimals)),
              ),
              const SizedBox(height: AppSpacing.sm),
              _Digits(
                kind: kind,
                onDigit: (d) =>
                    _emit(value.appendDigit(d, maxDecimals: kind.decimals)),
                onDecimal: () => _emit(
                  value.appendDecimal(allowDecimal: kind.allowsDecimal),
                ),
                onBackspace: () => _emit(value.backspace()),
                onNext: onNext,
                onDone: onDone,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lets go of a pad that stands in the page itself, as you would expect: by a
/// swipe down anywhere on it, or a tap beside it.
///
/// The tap still does what it does there, and on another number it moves the
/// pad instead: [place] says whether it is still where it was when the finger
/// came down. A finger that scrolls is reading, and leaves it open.
class KeypadAway extends StatefulWidget {
  const KeypadAway({
    super.key,
    required this.place,
    required this.onDismiss,
    required this.child,
  });

  /// What the pad is on now. Asked again after a tap: another answer means
  /// the tap was on another number.
  final Object? Function() place;

  final VoidCallback onDismiss;
  final Widget child;

  @override
  State<KeypadAway> createState() => _KeypadAwayState();
}

class _KeypadAwayState extends State<KeypadAway> {
  /// Further than a thumb slips while it types.
  static const double _far = 48;

  PointerDownEvent? _down;
  Object? _place;
  double _dragged = 0;

  void _downOutside(PointerDownEvent event) {
    // What lies over the page, like the plates, is not beside the pad.
    final here = ModalRoute.isCurrentOf(context) ?? true;
    _down = here ? event : null;
    _place = widget.place();
  }

  void _upOutside(PointerUpEvent event) {
    final down = _down;
    _down = null;
    if (down == null || down.pointer != event.pointer) return;
    if ((event.position - down.position).distance >= kTouchSlop) return;
    // This comes before the tap itself: what is under the finger goes first.
    scheduleMicrotask(() {
      if (mounted && identical(widget.place(), _place)) widget.onDismiss();
    });
  }

  @override
  Widget build(BuildContext context) => TapRegion(
    onTapOutside: _downOutside,
    onTapUpOutside: _upOutside,
    child: GestureDetector(
      onVerticalDragStart: (_) => _dragged = 0,
      onVerticalDragUpdate: (details) => _dragged += details.delta.dy,
      onVerticalDragEnd: (details) {
        final flicked = _dragged > 0 && (details.primaryVelocity ?? 0) > 700;
        if (_dragged >= _far || flicked) widget.onDismiss();
      },
      child: widget.child,
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.unitLabel,
    required this.onClear,
    required this.onPlates,
  });

  final String title;
  final String? subtitle;
  final KeypadValue value;
  final String? unitLabel;
  final VoidCallback onClear;
  final VoidCallback? onPlates;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        // The title gives way: the value you are typing and the buttons
        // beside it are what the pad is for, and a long title on a narrow
        // phone with large text pushed them over the edge.
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          value.isEmpty ? '-' : value.text,
          style: theme.textTheme.headlineSmall,
        ),
        if (unitLabel != null) ...[
          const SizedBox(width: AppSpacing.xs),
          Text(
            unitLabel!,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(width: AppSpacing.sm),
        if (onPlates != null)
          IconButton(
            tooltip: 'Schijven berekenen',
            onPressed: onPlates,
            icon: const Icon(Icons.donut_large_outlined),
          ),
        // A cross, not the backspace icon: this empties the field, the key
        // in the grid takes off one digit, and with the same icon they read
        // as the same key twice.
        IconButton(
          tooltip: 'Leegmaken',
          onPressed: onClear,
          icon: const Icon(Icons.close),
        ),
      ],
    );
  }
}

/// The bar at the top of the pad: something to hold on to, and a way to push
/// the pad back down.
///
/// The same handle every bottom sheet in the app has, and the same gesture.
/// The tick in the corner does the same thing, but it is a small target in the
/// far corner and this one is a whole edge you do not have to aim at.
class KeypadHandle extends StatelessWidget {
  const KeypadHandle({super.key, required this.onDismiss});

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // Downwards only. Flicking up would mean nothing here - there is no
      // bigger pad to pull out - and acting on it would feel like a misfire.
      onVerticalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) > 120) onDismiss();
      },
      // It says it is a button that closes the pad: a tap does that now,
      // with TalkBack too (DECISIONS 292).
      onTap: onDismiss,
      child: Semantics(
        label: 'Toetsenblok sluiten',
        button: true,
        onTap: onDismiss,
        child: Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: Center(
            child: Container(
              width: 32,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.steps, required this.onStep});

  final List<double> steps;
  final ValueChanged<double> onStep;

  String _label(double v) {
    final text = v == v.roundToDouble()
        ? '${v.round()}'
        : v.toString().replaceAll('.', ',');
    return text;
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final step in steps.reversed) ...[
          Expanded(
            child: _StepButton(
              label: '−${_label(step)}',
              onTap: () => onStep(-step),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
        for (final step in steps) ...[
          Expanded(
            child: _StepButton(
              label: '+${_label(step)}',
              onTap: () => onStep(step),
              accent: true,
            ),
          ),
          if (step != steps.last) const SizedBox(width: AppSpacing.xs),
        ],
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.label,
    required this.onTap,
    this.accent = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: AppSpacing.minTouch,
      child: Material(
        color: accent
            ? theme.colorScheme.primaryContainer
            : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          child: Center(
            child: Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(
                color: accent
                    ? theme.colorScheme.onPrimaryContainer
                    : theme.colorScheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Digits extends StatelessWidget {
  const _Digits({
    required this.kind,
    required this.onDigit,
    required this.onDecimal,
    required this.onBackspace,
    required this.onNext,
    required this.onDone,
  });

  final KeypadFieldKind kind;
  final ValueChanged<String> onDigit;
  final VoidCallback onDecimal;
  final VoidCallback onBackspace;
  final VoidCallback? onNext;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    // Three columns of digits and a fourth of what you do with them. The tick
    // runs down the last two rows: it is the key you end on, and the corner
    // beside the 0 had nothing in it.
    return LayoutBuilder(
      builder: (context, constraints) {
        final column = (constraints.maxWidth - 3 * AppSpacing.xs) / 4;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                children: [
                  for (final row in const [
                    ['1', '2', '3'],
                    ['4', '5', '6'],
                    ['7', '8', '9'],
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: Row(
                        children: [
                          for (final d in row) ...[
                            Expanded(
                              child: _Key(label: d, onTap: () => onDigit(d)),
                            ),
                            if (d != row.last)
                              const SizedBox(width: AppSpacing.xs),
                          ],
                        ],
                      ),
                    ),
                  Row(
                    children: [
                      SizedBox(
                        width: column,
                        child: _Key(
                          label: kind.allowsDecimal ? kDecimalSeparator : '',
                          onTap: kind.allowsDecimal ? onDecimal : null,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: _Key(label: '0', onTap: () => onDigit('0')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            SizedBox(
              width: column,
              child: Column(
                children: [
                  _Key(
                    icon: Icons.backspace_outlined,
                    onTap: onBackspace,
                    semanticLabel: 'Wis cijfer',
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _Key(
                    icon: Icons.keyboard_tab,
                    onTap: onNext,
                    semanticLabel: 'Volgend veld',
                    tone: _KeyTone.neutral,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _Key(
                    icon: Icons.check,
                    onTap: onDone,
                    semanticLabel: 'Klaar',
                    tone: _KeyTone.accent,
                    height: 2 * _Key.rowHeight + AppSpacing.xs,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

enum _KeyTone { normal, neutral, accent }

class _Key extends StatelessWidget {
  const _Key({
    this.label,
    this.icon,
    required this.onTap,
    this.tone = _KeyTone.normal,
    this.semanticLabel,
    this.height = rowHeight,
  });

  /// One row of the grid: a thumb, with a little to spare.
  static const double rowHeight = 52;

  final String? label;
  final IconData? icon;
  final VoidCallback? onTap;
  final _KeyTone tone;
  final String? semanticLabel;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final background = switch (tone) {
      _KeyTone.accent => theme.colorScheme.onSurface,
      _KeyTone.neutral => theme.colorScheme.surfaceContainerHighest,
      _KeyTone.normal => theme.colorScheme.surfaceContainerHighest,
    };
    final foreground = switch (tone) {
      _KeyTone.accent => theme.scaffoldBackgroundColor,
      _ => theme.colorScheme.onSurface,
    };

    return Semantics(
      label: semanticLabel ?? label,
      button: true,
      child: SizedBox(
        height: height,
        child: Material(
          color: onTap == null ? Colors.transparent : background,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            child: Center(
              child: icon != null
                  ? Icon(icon, color: foreground)
                  : Text(
                      label ?? '',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
