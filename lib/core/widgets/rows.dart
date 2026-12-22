import 'dart:math';

import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';

/// How far loose text stands from the edge of the screen. A card stands at
/// [AppSpacing.md], so what is in it lines up with what is not.
const double kPageInset = AppSpacing.xl;

/// The title of a page, set large.
///
/// Wraps to a second line where it has to, and gets smaller only when one
/// word is wider than the screen: a name broken in the middle is unreadable.
class PageTitle extends StatelessWidget {
  const PageTitle(this.text, {super.key, this.style, this.maxLines = 3});

  final String text;

  /// The large title of a tab when null.
  final TextStyle? style;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final style = this.style ?? Theme.of(context).textTheme.headlineMedium!;
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        var widest = 0.0;
        for (final word in text.split(' ')) {
          final painter = TextPainter(
            text: TextSpan(text: word, style: style),
            textDirection: TextDirection.ltr,
            textScaler: scaler,
          )..layout();
          widest = max(widest, painter.width);
          painter.dispose();
        }
        // A hair smaller than exactly fitting: rounding would break it.
        final fits = widest <= constraints.maxWidth
            ? 1.0
            : max(constraints.maxWidth / widest * 0.98, 0.4);
        return Semantics(
          header: true,
          child: Text(
            text,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: style.copyWith(
              fontSize: style.fontSize! * fits,
              letterSpacing: (style.letterSpacing ?? 0) * fits,
            ),
          ),
        );
      },
    );
  }
}

/// A row that stands on the page itself, not in a card: a name with a quiet
/// line under it, and on the right what it comes to.
class LooseRow extends StatelessWidget {
  const LooseRow({
    super.key,
    required this.title,
    this.subtitle,
    this.value,
    this.valueColor,
    this.leading,
    this.trailing,
    this.onTap,
    this.inset = kPageInset,
    this.titleStyle,
    this.subtitleColor,
    this.tooltip,
  });

  final String title;
  final String? subtitle;

  /// The number the row is about, in the large style of numbers.
  final String? value;
  final Color? valueColor;
  final Widget? leading;

  /// In place of [value], or after it: a button, a switch, an arrow.
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Room left and right: less inside a card.
  final double inset;
  final TextStyle? titleStyle;
  final Color? subtitleColor;

  /// What a tap does, for a screen reader.
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 58),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: inset,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          children: [
            if (leading case final leading?) ...[
              leading,
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: titleStyle ?? theme.textTheme.bodyLarge,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (subtitle case final subtitle?)
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color:
                            subtitleColor ?? theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            if (value case final value?) ...[
              const SizedBox(width: AppSpacing.md),
              ConstrainedBox(
                // The name keeps half the row, however long the number.
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * 0.45,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    value,
                    style: rowValueStyle(context)?.copyWith(color: valueColor),
                  ),
                ),
              ),
            ],
            if (trailing case final trailing?) ...[
              const SizedBox(width: AppSpacing.md),
              trailing,
            ],
          ],
        ),
      ),
    );
    if (onTap == null) return row;
    return Semantics(
      button: true,
      hint: tooltip,
      child: InkWell(onTap: onTap, child: row),
    );
  }
}

/// The number a row is about.
TextStyle? rowValueStyle(BuildContext context) =>
    Theme.of(context).textTheme.titleMedium?.copyWith(
      fontSize: 18,
      fontWeight: FontWeight.w500,
      letterSpacing: -0.2,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

/// Rows under each other with a thin line between them.
class RowList extends StatelessWidget {
  const RowList({
    super.key,
    required this.children,
    this.inset = kPageInset,
    this.lineAbove = false,
  });

  final List<Widget> children;

  /// How far the lines stay from the edges: as far as the text does.
  final double inset;

  /// A line above the first row too, where something stands above it.
  final bool lineAbove;

  @override
  Widget build(BuildContext context) {
    final line = Divider(indent: inset, endIndent: inset, height: 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0 || lineAbove) line,
          child,
        ],
      ],
    );
  }
}

/// The arrow at the end of a row that opens something.
class RowArrow extends StatelessWidget {
  const RowArrow({super.key});

  @override
  Widget build(BuildContext context) => Icon(
    Icons.chevron_right,
    size: 22,
    color: Theme.of(context).colorScheme.onSurfaceVariant,
  );
}

/// A choice out of a few: a track with a pill in it for the one that is
/// chosen.
class ChoiceBar<T> extends StatelessWidget {
  const ChoiceBar({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.onChanged,
    this.icon,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) label;

  /// Null where the choice stands but cannot be changed.
  final ValueChanged<T>? onChanged;
  final IconData Function(T value)? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colours = theme.colorScheme;
    final style = theme.textTheme.labelLarge!.copyWith(fontSize: 14);
    final scaler = MediaQuery.textScalerOf(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        // One size for all of them, the largest at which the longest word
        // fits: shrunk one by one they were four sizes next to each other.
        final room =
            constraints.maxWidth / values.length -
            2 * AppSpacing.sm -
            (icon == null ? 0 : 18 + AppSpacing.xs);
        var widest = 1.0;
        for (final value in values) {
          final painter = TextPainter(
            text: TextSpan(text: label(value), style: style),
            textDirection: TextDirection.ltr,
            textScaler: scaler,
          )..layout();
          widest = max(widest, painter.width);
          painter.dispose();
        }
        final fits = widest <= room ? 1.0 : max(room / widest * 0.98, 0.4);

        return Material(
          color: colours.surfaceContainerHighest,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: Row(
            children: [
              for (final value in values)
                Expanded(
                  child: Semantics(
                    inMutuallyExclusiveGroup: true,
                    selected: value == selected,
                    button: true,
                    child: InkWell(
                      customBorder: const StadiumBorder(),
                      onTap: onChanged == null || value == selected
                          ? null
                          : () => onChanged!(value),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: AppSpacing.minTouch,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.xs),
                          child: DecoratedBox(
                            decoration: ShapeDecoration(
                              color: value == selected
                                  ? colours.onSurface
                                  : null,
                              shape: const StadiumBorder(),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: AppSpacing.sm + 2,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (icon case final icon?) ...[
                                    Icon(
                                      icon(value),
                                      size: 18,
                                      color: value == selected
                                          ? colours.surface
                                          : colours.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                  ],
                                  Text(
                                    label(value),
                                    maxLines: 1,
                                    softWrap: false,
                                    style: style.copyWith(
                                      fontSize: style.fontSize! * fits,
                                      color: value == selected
                                          ? colours.surface
                                          : onChanged == null
                                          ? colours.onSurfaceVariant
                                          : colours.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
