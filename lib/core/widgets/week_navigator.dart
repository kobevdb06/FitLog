import 'package:flutter/material.dart';

import '../calc/calendar.dart';
import '../formatting/formatters.dart';
import '../theme/app_spacing.dart';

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
  });

  final String title;
  final String? subtitle;

  /// What the arrows say to who does not see them.
  final String previous;
  final String next;
  final VoidCallback onPrevious;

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
                  Text(
                    Formatters.capitalised(title),
                    style: theme.textTheme.titleMedium,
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

/// One week at a time, with arrows to the one before and after - never past
/// the week of [now].
///
/// Opens on the current week, or on [initial] when given. Used wherever
/// there is a log that keeps growing - nights, reports, sessions - so the
/// screen stays as long as one week, whatever the history.
class WeekPager extends StatefulWidget {
  const WeekPager({super.key, required this.builder, this.now, this.initial});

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

    return Column(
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
          onNext: isCurrent ? null : () => _move(1),
        ),
        Expanded(child: widget.builder(context, _start, weekEndOf(_start))),
      ],
    );
  }
}
