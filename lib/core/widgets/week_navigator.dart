import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../calc/calendar.dart';
import '../formatting/formatters.dart';
import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';
import 'settled.dart';

/// Monday at midnight of the week [day] falls in. Weeks run Monday to
/// Sunday, as calendars do in Belgium.
///
/// From the calendar, not by subtracting days of 24 hours, so the week the
/// clocks change still starts at midnight.
DateTime weekStartOf(DateTime day) =>
    DateTime(day.year, day.month, day.day - (day.weekday - DateTime.monday));

/// The Monday after [start]: where the week ends, exclusive.
DateTime weekEndOf(DateTime start) =>
    DateTime(start.year, start.month, start.day + 7);

/// `28/9 – 4/10`.
String weekLabel(DateTime start) {
  final last = DateTime(start.year, start.month, start.day + 6);
  return '${start.day}/${start.month} – ${last.day}/${last.month}';
}

/// `14 tot 20 december`, or `28 september tot 4 oktober`; with the year when
/// it is not that of [now].
String weekWords(DateTime start, {DateTime? now}) {
  final last = DateTime(start.year, start.month, start.day + 6);
  final from = start.month == last.month
      ? '${start.day}'
      : Formatters.dayMonthWords(start);
  final year = last.year == (now ?? DateTime.now()).year ? '' : ' ${last.year}';
  return '$from tot ${Formatters.dayMonthWords(last)}$year';
}

/// Which stretch of time a page is about, with the arrows to the one before
/// and after it.
class PeriodHeader extends StatelessWidget {
  const PeriodHeader({
    super.key,
    required this.title,
    this.subtitle,
    required this.previous,
    required this.next,
    required this.onPrevious,
    required this.onNext,
    this.onTitle,
  });

  final String title;
  final String? subtitle;

  /// What a tap on the title does, such as going to a year far away.
  final VoidCallback? onTitle;

  /// What the arrows say to who does not see them.
  final String previous;
  final String next;

  /// Null where there is nothing before it.
  final VoidCallback? onPrevious;

  /// Null where there is nothing after it yet.
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.xl, 0, AppSpacing.md, 0),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (onTitle == null)
                    Text(
                      Formatters.capitalised(title),
                      style: theme.textTheme.titleMedium,
                    )
                  else
                    InkWell(
                      onTap: onTitle,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: AppSpacing.minTouch,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                Formatters.capitalised(title),
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            const Icon(Icons.expand_more, size: 20),
                          ],
                        ),
                      ),
                    ),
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
          ),
          IconButton(
            tooltip: previous,
            onPressed: onPrevious,
            icon: const Icon(Icons.chevron_left),
          ),
          IconButton(
            tooltip: next,
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }
}

/// Lets a swipe over [child] do what the arrows do: to the right for the
/// stretch before, to the left for the one after (DECISIONS 368).
///
/// What you hold gives a little under your finger, and hardly where there is
/// nothing further on. The arrows stay: not everyone can swipe. A row that is
/// itself swiped away keeps its own gesture.
class PeriodSwipe extends StatefulWidget {
  const PeriodSwipe({
    super.key,
    required this.onPrevious,
    required this.onNext,
    required this.child,
  });

  /// Null where there is nothing before it.
  final VoidCallback? onPrevious;

  /// Null where there is nothing after it yet.
  final VoidCallback? onNext;
  final Widget child;

  @override
  State<PeriodSwipe> createState() => _PeriodSwipeState();
}

class _PeriodSwipeState extends State<PeriodSwipe>
    with SingleTickerProviderStateMixin {
  /// How far a slow drag has to go, and how fast a flick, to count.
  static const double _distance = 72;
  static const double _speed = 400;

  /// How far [PeriodSwipe.child] stands from its place.
  late final _shift = AnimationController.unbounded(vsync: this);
  double _dragged = 0;

  @override
  void dispose() {
    _shift.dispose();
    super.dispose();
  }

  void _update(DragUpdateDetails details) {
    _dragged += details.delta.dx;
    if (AppMotion.reduced(context)) return;
    final open = (_dragged > 0 ? widget.onPrevious : widget.onNext) != null;
    _shift.value = _dragged * (open ? 0.35 : 0.1);
  }

  void _release(double speed) {
    final flicked = speed.abs() > _speed;
    final to = flicked ? speed : _dragged;
    if (flicked || _dragged.abs() > _distance) {
      if (to > 0) {
        widget.onPrevious?.call();
      } else {
        widget.onNext?.call();
      }
    }
    _dragged = 0;
    _shift.animateTo(
      0,
      duration: AppMotion.of(context, AppMotion.move),
      curve: AppMotion.enterCurve,
    );
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    // The arrows say it to a screen reader.
    excludeFromSemantics: true,
    onHorizontalDragStart: (_) {
      _shift.stop();
      _dragged = 0;
    },
    onHorizontalDragUpdate: _update,
    onHorizontalDragEnd: (details) => _release(details.primaryVelocity ?? 0),
    child: AnimatedBuilder(
      animation: _shift,
      builder: (context, child) =>
          Transform.translate(offset: Offset(_shift.value, 0), child: child),
      child: widget.child,
    ),
  );
}

/// One week at a time, with arrows or a swipe to the one before and after -
/// never past the week of [now].
///
/// Opens on the current week, or on [initial] when given. Used wherever
/// there is a log that keeps growing - nights, reports, sessions - so the
/// screen stays as long as one week, whatever the history.
class WeekPager extends StatefulWidget {
  const WeekPager({
    super.key,
    required this.needs,
    required this.builder,
    this.now,
    this.initial,
  });

  /// What the week from [start] is drawn from. The week before stays up
  /// until all of it is there (DECISIONS 367).
  final List<AsyncValue<Object?>> Function(WidgetRef ref, DateTime start) needs;

  /// What is shown for the week from [start] up to [end], exclusive.
  final Widget Function(BuildContext context, DateTime start, DateTime end)
  builder;

  /// Fixed in tests; the real clock otherwise.
  final DateTime? now;

  /// A day in the week to open on. Never past the current week.
  final DateTime? initial;

  @override
  State<WeekPager> createState() => _WeekPagerState();
}

class _WeekPagerState extends State<WeekPager> {
  late DateTime _start = () {
    final current = weekStartOf(widget.now ?? DateTime.now());
    final asked = widget.initial;
    if (asked == null) return current;
    final week = weekStartOf(asked);
    return week.isAfter(current) ? current : week;
  }();

  DateTime get _current => weekStartOf(widget.now ?? DateTime.now());

  void _move(int weeks) => setState(
    () => _start = DateTime(_start.year, _start.month, _start.day + 7 * weeks),
  );

  @override
  Widget build(BuildContext context) {
    final isCurrent = !_start.isBefore(_current);
    final back = calendarDays(_start, _current) ~/ 7;

    final onNext = isCurrent ? null : () => _move(1);
    final pages = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PeriodHeader(
          title: weekWords(_start, now: widget.now),
          subtitle: switch (back) {
            0 => 'Deze week',
            1 => 'Vorige week',
            _ => '$back weken geleden',
          },
          previous: 'Vorige week',
          next: 'Volgende week',
          onPrevious: () => _move(-1),
          // No weeks from the future: there is nothing in them yet.
          onNext: onNext,
        ),
        Expanded(
          child: Settled<DateTime>(
            wanted: _start,
            needs: widget.needs,
            // Another week is another page: from the top, and nothing of
            // the one before in it.
            builder: (context, _, shown) => KeyedSubtree(
              key: ValueKey(shown),
              child: widget.builder(context, shown, weekEndOf(shown)),
            ),
          ),
        ),
      ],
    );
    return PeriodSwipe(
      onPrevious: () => _move(-1),
      onNext: onNext,
      child: pages,
    );
  }
}
