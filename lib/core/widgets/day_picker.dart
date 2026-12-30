import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../formatting/formatters.dart';
import '../theme/app_spacing.dart';
import 'dialogs.dart';
import 'month_calendar.dart';
import 'week_navigator.dart';

/// A day, from the bottom, on the calendar of the app: one tap is the answer.
/// Null when you back out (DECISIONS 398).
///
/// The name of the month leads to the years and the months. A birthday starts
/// there ([fromYear]): it is hundreds of months away.
Future<DateTime?> showDayPicker(
  BuildContext context, {
  required String title,
  required DateTime? chosen,
  required DateTime first,
  required DateTime last,

  /// Where it opens when nothing is [chosen] yet.
  DateTime? opensAt,
  bool fromYear = false,

  /// What it says to leave it without a day, with what that does.
  (String, VoidCallback)? none,
}) => showAppSheet<DateTime>(
  context: context,
  title: title,
  large: true,
  builder: (context) => _DayPicker(
    chosen: chosen == null ? null : DateUtils.dateOnly(chosen),
    opensAt: opensAt ?? chosen ?? last,
    first: DateUtils.dateOnly(first),
    last: DateUtils.dateOnly(last),
    fromYear: fromYear,
    none: none,
  ),
);

enum _Step { year, month, day }

class _DayPicker extends StatefulWidget {
  const _DayPicker({
    required this.chosen,
    required this.opensAt,
    required this.first,
    required this.last,
    required this.fromYear,
    required this.none,
  });

  final DateTime? chosen;
  final DateTime opensAt;
  final DateTime first;
  final DateTime last;
  final bool fromYear;
  final (String, VoidCallback)? none;

  @override
  State<_DayPicker> createState() => _DayPickerState();
}

class _DayPickerState extends State<_DayPicker> {
  late _Step _step = widget.fromYear ? _Step.year : _Step.day;

  /// The first of the month shown.
  late DateTime _month = () {
    final day = widget.opensAt.isBefore(widget.first)
        ? widget.first
        : widget.opensAt.isAfter(widget.last)
        ? widget.last
        : widget.opensAt;
    return DateTime(day.year, day.month);
  }();

  bool _hasMonth(DateTime month) =>
      !DateTime(month.year, month.month + 1, 0).isBefore(widget.first) &&
      !month.isAfter(widget.last);

  VoidCallback? _to(DateTime month) =>
      _hasMonth(month) ? () => setState(() => _month = month) : null;

  /// Another year, on the nearest month that can be had.
  VoidCallback? _toYear(int year) {
    if (year < widget.first.year || year > widget.last.year) return null;
    return () => setState(() {
      var month = DateTime(year, _month.month);
      if (month.isAfter(widget.last)) {
        month = DateTime(widget.last.year, widget.last.month);
      }
      final first = DateTime(widget.first.year, widget.first.month);
      _month = month.isBefore(first) ? first : month;
    });
  }

  void _go(_Step step) => setState(() => _step = step);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          0,
          AppSpacing.xl,
          AppSpacing.md,
        ),
        child: Text(
          switch (_step) {
            _Step.year => 'Eerst het jaar, dan de maand en de dag.',
            _Step.month => 'Welke maand?',
            _Step.day => 'Tik op een dag.',
          },
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ),
      switch (_step) {
        _Step.year => _years(context),
        _Step.month => _months(),
        _Step.day => _days(context),
      },
      if (widget.none case (final label, final leave)?)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            0,
          ),
          child: TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              leave();
            },
            child: Text(label),
          ),
        ),
    ],
  );

  Widget _years(BuildContext context) => _YearGrid(
    first: widget.first.year,
    last: widget.last.year,
    chosen: widget.chosen?.year,
    shown: _month.year,
    onSelect: (year) {
      _toYear(year)!();
      _go(_Step.month);
    },
  );

  Widget _months() {
    final chosen = widget.chosen;
    return Column(
      children: [
        PeriodHeader(
          title: '${_month.year}',
          previous: 'Vorig jaar',
          next: 'Volgend jaar',
          onTitle: () => _go(_Step.year),
          onPrevious: _toYear(_month.year - 1),
          onNext: _toYear(_month.year + 1),
        ),
        const SizedBox(height: AppSpacing.sm),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Column(
            spacing: AppSpacing.sm,
            children: [
              for (var row = 0; row < 4; row++)
                Row(
                  spacing: AppSpacing.sm,
                  children: [
                    for (var month = row * 3 + 1; month <= row * 3 + 3; month++)
                      Expanded(
                        child: _Cell(
                          label: Formatters.month(DateTime(2000, month)),
                          selected:
                              chosen != null &&
                              chosen.year == _month.year &&
                              chosen.month == month,
                          onTap: _hasMonth(DateTime(_month.year, month))
                              ? () {
                                  _month = DateTime(_month.year, month);
                                  _go(_Step.day);
                                }
                              : null,
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _days(BuildContext context) => MonthCalendar(
    month: _month,
    today: DateTime.now(),
    selected: widget.chosen,
    marks: const {},
    markLabel: '',
    everyDay: true,
    first: widget.first,
    last: widget.last,
    // As high in every month: the arrows stay under your finger.
    sixWeeks: true,
    onSelect: (day) => Navigator.of(context).pop(day),
    onTitle: () => _go(_Step.year),
    onPrevious: _to(DateTime(_month.year, _month.month - 1)),
    onNext: _to(DateTime(_month.year, _month.month + 1)),
  );
}

/// The years, four on a row, opened where the chosen one is.
class _YearGrid extends StatefulWidget {
  const _YearGrid({
    required this.first,
    required this.last,
    required this.chosen,
    required this.shown,
    required this.onSelect,
  });

  final int first;
  final int last;
  final int? chosen;
  final int shown;
  final ValueChanged<int> onSelect;

  @override
  State<_YearGrid> createState() => _YearGridState();
}

class _YearGridState extends State<_YearGrid> {
  static const double _row = _Cell.height + AppSpacing.sm;

  int get _rows => (widget.last - widget.first) ~/ 4 + 1;

  /// As many as go in most of the screen, with the title above them.
  double get _height =>
      math.min(
        _rows,
        math.max(3, MediaQuery.sizeOf(context).height * 0.6 ~/ _row),
      ) *
      _row;

  ScrollController? _scroll;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scroll ??= ScrollController(
      initialScrollOffset:
          (((widget.shown - widget.first) ~/ 4) * _row - _height / 2 + _row)
              .clamp(0, math.max(0, _rows * _row - _height)),
    );
  }

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: _height,
    child: GridView.builder(
      controller: _scroll,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisExtent: _row,
        crossAxisSpacing: AppSpacing.sm,
      ),
      itemCount: widget.last - widget.first + 1,
      itemBuilder: (context, i) {
        final year = widget.first + i;
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: _Cell(
            label: '$year',
            selected: year == widget.chosen,
            onTap: () => widget.onSelect(year),
          ),
        );
      },
    ),
  );
}

/// A year or a month to tap.
class _Cell extends StatelessWidget {
  const _Cell({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  static const double height = 52;

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      child: SizedBox(
        height: height,
        child: Material(
          color: selected ? scheme.onSurface : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: selected
                        ? theme.scaffoldBackgroundColor
                        : onTap == null
                        ? scheme.onSurface.withValues(alpha: 0.35)
                        : scheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
