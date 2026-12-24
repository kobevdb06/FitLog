import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import 'common.dart';
import 'rows.dart';
import '../theme/app_motion.dart';
import 'appear.dart';

/// A page of settings: headings on the page, and under each a card with its
/// rows.
///
/// [children] is flat, the way the page reads: a [SectionHeader] starts a
/// new card, and so does anything that stands on the page itself - a
/// [Padding], a [SizedBox], an [OnPage].
class SettingsList extends StatelessWidget {
  const SettingsList({super.key, required this.children, this.padding});

  final List<Widget> children;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => ListView(
    padding:
        padding ??
        EdgeInsets.only(
          top: AppSpacing.sm,
          bottom: AppSpacing.xxl + MediaQuery.paddingOf(context).bottom,
        ),
    children: settingsGroups(children),
  );
}

/// Something in a [SettingsList] that is not a row: on the page, as it is.
class OnPage extends StatelessWidget {
  const OnPage({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// A stretch of a [SettingsList] that is not always there: its headings and
/// cards grow open together, and close again.
///
/// Flat like the list itself, with cards of its own. Rows that belong to the
/// card above it go in a [Reveal] with a [SettingsRows] instead.
class SettingsPart extends OnPage {
  SettingsPart({super.key, required List<Widget>? children})
    : super(
        child: Reveal(
          child: children == null
              ? null
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: settingsGroups(children),
                ),
        ),
      );
}

/// Quiet words on the page of a [SettingsList]: what a group is about.
class SettingsNote extends OnPage {
  SettingsNote(String text, {super.key})
    : super(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            kPageInset,
            AppSpacing.sm,
            kPageInset,
            AppSpacing.sm,
          ),
          child: Builder(
            builder: (context) => Text(
              text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
}

/// [children] of a page of settings with the rows between two headings
/// gathered in a card.
List<Widget> settingsGroups(List<Widget> children) {
  final out = <Widget>[];
  var rows = <Widget>[];
  void close() {
    if (rows.isEmpty) return;
    out.add(SettingsCard(children: rows));
    rows = [];
  }

  for (final child in children) {
    if (child is SectionHeader ||
        child is Padding ||
        child is SizedBox ||
        child is OnPage) {
      close();
      out.add(child);
    } else {
      rows.add(child);
    }
  }
  close();
  return out;
}

/// A card of rows with a thin line between them.
class SettingsCard extends StatelessWidget {
  const SettingsCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.md,
      0,
      AppSpacing.md,
      AppSpacing.sm,
    ),
    child: AppCard(
      padding: EdgeInsets.zero,
      child: SettingsRows(children: children),
    ),
  );
}

/// Rows under each other with a thin line between them, for in a card.
class SettingsRows extends StatelessWidget {
  const SettingsRows({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, child) in children.indexed)
        LinedRow(index: i, child: child),
    ],
  );
}

/// The row at [index] of a card: a line above it, but for the first.
class LinedRow extends StatelessWidget {
  const LinedRow({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: index == 0
        ? null
        : _LineAbove(Theme.of(context).colorScheme.outlineVariant),
    child: child,
  );
}

/// The line above a row. None for a row that shows nothing: some settings
/// are only there on a phone that has them.
class _LineAbove extends CustomPainter {
  const _LineAbove(this.colour);

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.height < 1) return;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, 1),
      Paint()..color = colour,
    );
  }

  @override
  bool shouldRepaint(_LineAbove old) => old.colour != colour;
}

/// A setting with a few fixed values, on the right of its row: a pill that
/// opens the list.
class PickRow<T> extends StatelessWidget {
  const PickRow({
    super.key,
    required this.title,
    required this.values,
    required this.label,
    required this.selected,
    required this.onChanged,
    this.subtitle,
    this.other,
    this.onOther,
  });

  final String title;
  final String? subtitle;
  final List<T> values;
  final String Function(T value) label;
  final T selected;
  final ValueChanged<T>? onChanged;

  /// The last line of the list, for a value that is not in it.
  final String? other;
  final VoidCallback? onOther;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 64),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.sm,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: theme.textTheme.bodyLarge),
                  if (subtitle case final subtitle?)
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            PickPill<T>(
              tooltip: title,
              values: values,
              label: label,
              selected: selected,
              onChanged: onChanged,
              other: other,
              onOther: onOther,
            ),
          ],
        ),
      ),
    );
  }
}

/// What is chosen, in a pill with an arrow, and the list behind it.
class PickPill<T> extends StatelessWidget {
  const PickPill({
    super.key,
    required this.tooltip,
    required this.values,
    required this.label,
    required this.selected,
    required this.onChanged,
    this.other,
    this.onOther,
  });

  final String tooltip;
  final List<T> values;
  final String Function(T value) label;
  final T selected;
  final ValueChanged<T>? onChanged;
  final String? other;
  final VoidCallback? onOther;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colours = theme.colorScheme;
    return PopupMenuButton<int>(
      popUpAnimationStyle: AppMotion.popup,
      tooltip: tooltip,
      position: PopupMenuPosition.under,
      enabled: onChanged != null,
      onSelected: (i) => i < 0 ? onOther!() : onChanged!(values[i]),
      itemBuilder: (context) => [
        for (final (i, value) in values.indexed)
          PopupMenuItem(
            value: i,
            child: Semantics(
              selected: value == selected,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label(value),
                      style: value == selected
                          ? const TextStyle(fontWeight: FontWeight.w600)
                          : null,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.lg),
                  Icon(
                    Icons.check,
                    size: 20,
                    color: value == selected
                        ? colours.primary
                        : Colors.transparent,
                  ),
                ],
              ),
            ),
          ),
        if (other case final other?)
          PopupMenuItem(value: -1, child: Text(other)),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouch),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.sm,
        ),
        decoration: ShapeDecoration(
          color: colours.surfaceContainerHighest,
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label(selected),
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w500,
                color: onChanged == null ? colours.onSurfaceVariant : null,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Icon(Icons.expand_more, size: 20, color: colours.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

/// A row in a card that shows what something is, and opens it: the name on
/// the left, the value quiet on the right.
class ValueRow extends StatelessWidget {
  const ValueRow({
    super.key,
    required this.title,
    required this.onTap,
    this.value = '',
    this.spoken,
  });

  final String title;
  final String value;

  /// The value as a screen reader says it, where the short form is not
  /// enough.
  final String? spoken;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: LayoutBuilder(
              builder: (context, box) => Row(
                children: [
                  // The name first, but never so wide that nothing is left for
                  // what it is.
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: box.maxWidth * 0.62),
                    child: Text(title, style: theme.textTheme.bodyLarge),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, left) {
                        final style = theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        );
                        return Text(
                          value,
                          semanticsLabel: spoken,
                          textAlign: TextAlign.end,
                          // Two lines in large letters, unless a word would
                          // be broken in half to fill them.
                          maxLines:
                              MediaQuery.textScalerOf(context).scale(10) > 12 &&
                                  wordsFit(context, value, style, left.maxWidth)
                              ? 2
                              : 1,
                          overflow: TextOverflow.ellipsis,
                          style: style,
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  const RowArrow(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
