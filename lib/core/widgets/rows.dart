import 'dart:math';

import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';

import '../formatting/formatters.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';
import 'option_row.dart';
import 'common.dart';
import 'tab_press.dart';

/// How far loose text stands from the edge of the screen. A card stands at
/// [AppSpacing.md], so what is in it lines up with what is not.
const double kPageInset = AppSpacing.xl;

/// Words on a page whose cards stand at [AppSpacing.md]: as far in as what
/// is in the cards.
class Loose extends StatelessWidget {
  const Loose({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
    child: child,
  );
}

/// The title in a bar beside a button: whole, and smaller where the button
/// leaves too little room. "Nieuw supp..." says less than small letters do.
class BarTitle extends StatelessWidget {
  const BarTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: Text(text, maxLines: 1),
  );
}

/// `Opslaan` at the top of a form: dark, and with room beside it. Grey while
/// something is missing, but a tap still says what ([ready]).
class SaveButton extends StatelessWidget {
  const SaveButton({super.key, required this.onPressed, this.ready = true});

  final VoidCallback? onPressed;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.md),
      child: FilledButton(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, AppSpacing.minTouch),
          backgroundColor: ready ? null : scheme.surfaceContainerHighest,
          foregroundColor: ready ? null : scheme.onSurfaceVariant,
        ),
        onPressed: onPressed,
        child: const Text('Opslaan'),
      ),
    );
  }
}

/// The title of a page, set large.
///
/// Wraps to a second line where it has to, and gets smaller only when one
/// word is wider than the screen: a name broken in the middle is unreadable.
class PageTitle extends StatelessWidget {
  const PageTitle(this.text, {super.key, this.style, this.maxLines = 3});

  final String text;

  /// The title of a page when null: the same size on every page.
  final TextStyle? style;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final style = this.style ?? Theme.of(context).textTheme.headlineMedium!;
    // A bar holds its title at 1.34 times. On a page itself it stops there
    // too, or the same title is larger on one page than on the other.
    final scaler = this.style == null
        ? MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.34)
        : MediaQuery.textScalerOf(context);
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
            textScaler: scaler,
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

/// Rows in a card: [LooseRow]s with [kCardInset], a line from edge to edge
/// between them.
class CardRows extends StatelessWidget {
  const CardRows({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
    child: AppCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: RowList(inset: 0, children: children),
      ),
    ),
  );
}

/// Rows in one card, built as they come into sight.
class SliverCard extends StatelessWidget {
  const SliverCard({super.key, required this.count, required this.row});

  final int count;
  final Widget Function(int index) row;

  @override
  Widget build(BuildContext context) {
    const corner = Radius.circular(AppSpacing.radiusLg);
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      sliver: DecoratedSliver(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: const BorderRadius.all(corner),
          boxShadow: AppColors.cardShadowOf(context),
        ),
        sliver: SliverList.separated(
          itemCount: count,
          separatorBuilder: (_, _) => const Divider(height: 1),
          // The touch of a row stays inside the round corners.
          itemBuilder: (_, index) => Material(
            type: MaterialType.transparency,
            clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.vertical(
              top: index == 0 ? corner : Radius.zero,
              bottom: index == count - 1 ? corner : Radius.zero,
            ),
            child: row(index),
          ),
        ),
      ),
    );
  }
}

/// How far words in a card stand from its edge.
const double kCardInset = AppSpacing.lg;

/// The last row of a card: a few words that open everything behind it.
class CardLink extends StatelessWidget {
  const CardLink(this.label, {super.key, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => LooseRow(
    title: label,
    titleStyle: Theme.of(context).textTheme.titleSmall,
    inset: kCardInset,
    trailing: const RowArrow(),
    onTap: onTap,
  );
}

/// What a page comes to, in one sentence at the top of it, with a quiet line
/// under it that says a little more.
class OpeningSentence extends StatelessWidget {
  const OpeningSentence(this.text, {super.key, this.more});

  final String text;
  final String? more;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        kPageInset,
        AppSpacing.md,
        kPageInset,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageTitle(
            text,
            maxLines: 5,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontSize: 26,
              height: 1.2,
              letterSpacing: -0.6,
            ),
          ),
          if (more case final more?)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Text(
                more,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 14,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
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
///
/// One pill, that slides to what you choose, by a tap or by dragging it
/// along the track (DECISIONS 367). Drawn per option it jumped.
class ChoiceBar<T> extends StatefulWidget {
  const ChoiceBar({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.onChanged,
    this.icon,
    this.onCard = false,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) label;

  /// Null where the choice stands but cannot be changed.
  final ValueChanged<T>? onChanged;
  final IconData Function(T value)? icon;

  /// On a card rather than on the page: the track takes the other one's
  /// colour, or it would not be there to see.
  final bool onCard;

  @override
  State<ChoiceBar<T>> createState() => _ChoiceBarState<T>();
}

class _ChoiceBarState<T> extends State<ChoiceBar<T>> {
  /// Where the pill is under your finger, in options from the left; null
  /// while nothing is dragged.
  double? _dragged;

  /// The option a finger is on, and where it went down. Its word lights up
  /// at once, as that of a tab does (DECISIONS 404).
  int? _pressed;
  Offset? _down;

  void _press(int index, Offset at) {
    _down = at;
    setState(() => _pressed = index);
  }

  void _release() {
    if (_pressed != null) setState(() => _pressed = null);
  }

  int get _selected => widget.values.indexOf(widget.selected);

  void _start() {
    if (_selected >= 0) setState(() => _dragged = _selected.toDouble());
  }

  void _drag(double options) {
    final from = _dragged;
    if (from == null) return;
    setState(
      () => _dragged = (from + options).clamp(0.0, widget.values.length - 1.0),
    );
  }

  /// Let go: the option it is over is the one you chose. Only now, so what
  /// it changes is not worked out for every option on the way.
  void _drop() {
    final at = _dragged;
    if (at == null) return;
    setState(() => _dragged = null);
    final value = widget.values[at.round()];
    if (value != widget.selected) widget.onChanged?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final values = widget.values;
    final label = widget.label;
    final icon = widget.icon;
    final onChanged = widget.onChanged;
    final theme = Theme.of(context);
    final colours = theme.colorScheme;
    final style = theme.textTheme.labelLarge!.copyWith(fontSize: 14);
    final scaler = MediaQuery.textScalerOf(context);
    final dark = theme.brightness == Brightness.dark;
    final track = !dark
        ? colours.surfaceContainerHighest
        : widget.onCard
        ? theme.scaffoldBackgroundColor
        : colours.surface;
    final pill = dark ? colours.surfaceContainerHighest : colours.surface;
    final at = _dragged ?? _selected.toDouble();
    // The word the pill is over, while it is dragged too.
    final lit = at.round();
    final moving = AppMotion.of(context, AppMotion.move);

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

        Widget option(int index, T value) {
          final pressed = index == _pressed;
          final colour = index == lit || pressed
              ? colours.onSurface
              : colours.onSurfaceVariant;
          return Semantics(
            inMutuallyExclusiveGroup: true,
            selected: value == widget.selected,
            button: true,
            child: Listener(
              onPointerDown: onChanged == null
                  ? null
                  : (event) => _press(index, event.position),
              // Dragging the pill, or scrolling the page, is no press.
              onPointerMove: (event) {
                if (_down case final from?
                    when (event.position - from).distance > kTouchSlop) {
                  _release();
                }
              },
              onPointerUp: (_) => _release(),
              onPointerCancel: (_) => _release(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                overlayColor: tabOverlay(colours.onSurface),
                splashFactory: NoSplash.splashFactory,
                onTap: onChanged == null || value == widget.selected
                    ? null
                    : () => onChanged(value),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppSpacing.minTouch,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.xs + AppSpacing.sm + 2,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (icon != null) ...[
                          Icon(icon(value), size: 18, color: colour),
                          const SizedBox(width: AppSpacing.xs),
                        ],
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: AnimatedDefaultTextStyle(
                              duration: pressed ? Duration.zero : moving,
                              curve: AppMotion.moveCurve,
                              style: style.copyWith(
                                fontSize: style.fontSize! * fits,
                                fontWeight: index == lit
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: colour,
                              ),
                              child: Text(
                                label(value),
                                maxLines: 1,
                                softWrap: false,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        return GestureDetector(
          // The options say what they are; a scroll in between would only
          // be in the way of a screen reader.
          excludeFromSemantics: true,
          onHorizontalDragStart: onChanged == null ? null : (_) => _start(),
          onHorizontalDragUpdate: onChanged == null
              ? null
              : (details) => _drag(
                  details.delta.dx / (constraints.maxWidth / values.length),
                ),
          onHorizontalDragEnd: onChanged == null ? null : (_) => _drop(),
          child: Material(
            color: track,
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                if (at >= 0)
                  Positioned.fill(
                    child: AnimatedAlign(
                      // Under a finger it is where the finger is.
                      duration: _dragged == null ? moving : Duration.zero,
                      curve: AppMotion.moveCurve,
                      alignment: Alignment(
                        values.length < 2
                            ? 0
                            : 2 * at / (values.length - 1) - 1,
                        0,
                      ),
                      child: FractionallySizedBox(
                        widthFactor: 1 / values.length,
                        heightFactor: 1,
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.xs),
                          child: DecoratedBox(
                            decoration: ShapeDecoration(
                              color: pill,
                              shape: const StadiumBorder(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Row(
                  children: [
                    for (final (index, value) in values.indexed)
                      Expanded(child: option(index, value)),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The days of the week next to each other, always on one line, each on or
/// off.
class WeekdayChips extends StatelessWidget {
  const WeekdayChips({super.key, required this.isOn, required this.onToggle});

  /// Monday is 1.
  final bool Function(int day) isOn;

  /// Null where the days stand but cannot be changed.
  final ValueChanged<int>? onToggle;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var day = DateTime.monday; day <= DateTime.sunday; day++) ...[
        if (day > DateTime.monday) const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: FilterChip(
            showCheckmark: false,
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            labelPadding: EdgeInsets.zero,
            label: SizedBox(
              width: double.infinity,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(Formatters.weekdayShort(day)),
              ),
            ),
            selected: isOn(day),
            onSelected: onToggle == null ? null : (_) => onToggle!(day),
          ),
        ),
      ],
    ],
  );
}

/// The top of a tab: its name, large, with what you can do on the right.
class TabHeader extends StatelessWidget implements PreferredSizeWidget {
  const TabHeader({
    super.key,
    required this.title,
    this.actions = const [],
    this.bottom,
  });

  final String title;
  final List<Widget> actions;
  final PreferredSizeWidget? bottom;

  static const double _height = 64;

  @override
  Size get preferredSize =>
      Size.fromHeight(_height + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) => AppBar(
    automaticallyImplyLeading: false,
    toolbarHeight: _height,
    titleSpacing: kPageInset,
    title: PageTitle(title, maxLines: 1),
    actions: [
      ...actions,
      const SizedBox(width: AppSpacing.sm),
    ],
    actionsPadding: EdgeInsets.zero,
    bottom: bottom,
  );
}

/// What is shown, and with a tap what could be: for a choice made now and
/// then, which does not need a row of buttons.
class QuietPicker<T> extends StatelessWidget {
  const QuietPicker({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.shown,
    required this.tooltip,
    required this.onChanged,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) label;

  /// The words on the page itself, which may say more than the menu.
  final String shown;
  final String tooltip;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colour = theme.colorScheme.onSurfaceVariant;
    return PopupMenuButton<T>(
      popUpAnimationStyle: AppMotion.popup,
      tooltip: tooltip,
      position: PopupMenuPosition.under,
      onSelected: onChanged,
      itemBuilder: (context) => [
        for (final value in values)
          checkedItem(
            context,
            value: value,
            label: label(value),
            checked: value == selected,
          ),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouch),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                shown,
                style: theme.textTheme.bodySmall?.copyWith(color: colour),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Icon(Icons.expand_more, size: 20, color: colour),
          ],
        ),
      ),
    );
  }
}

/// Tabs that share the width, all in the same size of letters: the largest at
/// which the longest name fits, rather than one name smaller than the others.
class EvenTabBar extends StatelessWidget implements PreferredSizeWidget {
  const EvenTabBar({super.key, required this.names});

  final List<String> names;

  @override
  Size get preferredSize => const Size.fromHeight(kTextTabBarHeight);

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelLarge!;
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final room = constraints.maxWidth / names.length - AppSpacing.md;
        var widest = 1.0;
        for (final name in names) {
          final painter = TextPainter(
            text: TextSpan(text: name, style: style),
            textDirection: TextDirection.ltr,
            textScaler: scaler,
          )..layout();
          widest = max(widest, painter.width);
          painter.dispose();
        }
        final fits = widest <= room ? 1.0 : max(room / widest * 0.98, 0.4);
        final size = style.fontSize! * fits;
        return TabPress(
          child: TabBar(
            labelPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            labelStyle: style.copyWith(fontSize: size),
            unselectedLabelStyle: style.copyWith(
              fontSize: size,
              fontWeight: FontWeight.w500,
            ),
            tabs: [
              for (final name in names)
                Tab(
                  child: TabWord(
                    name,
                    reach: constraints.maxWidth / names.length / 2,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// The one number a page is about, large, with its unit or a few words small
/// after it. Shrinks before it runs off the page.
class BigNumber extends StatelessWidget {
  const BigNumber(this.number, {super.key, this.after = '', this.size = 68});

  /// From one text, `107 kg`: what comes after the last space is the unit.
  factory BigNumber.of(String text) {
    final at = text.lastIndexOf(' ');
    return at < 0
        ? BigNumber(text)
        : BigNumber(text.substring(0, at), after: text.substring(at + 1));
  }

  final String number;
  final String after;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text.rich(
          TextSpan(
            text: number,
            children: [
              if (after.isNotEmpty)
                TextSpan(
                  text: ' $after',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontSize: size > 60 ? null : 18,
                    letterSpacing: 0,
                    fontWeight: FontWeight.w400,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          semanticsLabel: '$number $after'.trim(),
          style: theme.textTheme.displaySmall?.copyWith(
            fontSize: size,
            height: 1.05,
            fontWeight: FontWeight.w400,
            letterSpacing: -size / 23,
          ),
        ),
      ),
    );
  }
}

/// Where you are in a few steps: a bar for each, filled up to this one.
class StepBars extends StatelessWidget {
  const StepBars({super.key, required this.step, required this.of});

  /// Counted from 1.
  final int step;
  final int of;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Row(
            children: [
              for (var i = 1; i <= of; i++) ...[
                if (i > 1) const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: i <= step
                          ? theme.colorScheme.onSurface
                          : AppColors.trackOf(context),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Stap $step van $of',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
