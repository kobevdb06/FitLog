import 'package:flutter/material.dart';

import '../formatting/formatters.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'week_navigator.dart';

/// One month as a grid of days, Monday first: filled where something was
/// logged, a line under today, a ring around the day you picked. The arrows
/// or a swipe go to another month.
///
/// The one calendar of the app: Voeding and Geschiedenis each had their own,
/// with other names for the days and other marks (DECISIONS 368).
class MonthCalendar extends StatelessWidget {
  const MonthCalendar({
    super.key,
    required this.month,
    required this.today,
    required this.selected,
    required this.marks,
    required this.markLabel,
    required this.onSelect,
    required this.onPrevious,
    required this.onNext,
    this.everyDay = false,
    this.sixWeeks = false,
    this.first,
    this.last,
    this.onTitle,
  });

  /// The first of the month shown.
  final DateTime month;
  final DateTime today;
  final DateTime? selected;

  /// The days of the month with something on them, each with the colour it
  /// has of its own, or null for the accent.
  final Map<int, Color?> marks;

  /// What a marked day is to a screen reader: `getraind`, `ingevuld`.
  final String markLabel;

  final ValueChanged<DateTime> onSelect;

  /// Null where there is nothing further that way.
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  /// What a tap on the name of the month does.
  final VoidCallback? onTitle;

  /// The days that can be picked, where not all of them can. This is then a
  /// calendar to choose from, and [selected] is filled instead of ringed.
  final DateTime? first;
  final DateTime? last;

  bool get _choosing => last != null;

  /// Whether a day without anything can be picked too. Where it cannot, only
  /// the marked days respond: a tap that empties the list below is worse
  /// than one that does nothing.
  final bool everyDay;

  /// Always as high as the longest month, for where the arrows would go from
  /// under your finger.
  final bool sixWeeks;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lead = month.weekday - DateTime.monday;
    final days = DateTime(month.year, month.month + 1, 0).day;

    return PeriodSwipe(
      onPrevious: onPrevious,
      onNext: onNext,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PeriodHeader(
            title: Formatters.monthYear(month),
            previous: 'Vorige maand',
            next: 'Volgende maand',
            onPrevious: onPrevious,
            onNext: onNext,
            onTitle: onTitle,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Column(
              children: [
                Row(
                  children: [
                    for (var day = 1; day <= 7; day++)
                      Expanded(
                        child: Text(
                          Formatters.weekdayShort(day),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                GridView.builder(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: sixWeeks ? 42 : lead + days,
                  // Days 48 high: square they were 41 on a narrow phone,
                  // under what a finger needs (DECISIONS 292).
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisExtent: AppSpacing.minTouch,
                  ),
                  itemBuilder: (context, index) {
                    final day = index - lead + 1;
                    return day < 1 || day > days
                        ? const SizedBox.shrink()
                        : _cell(context, day);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _cell(BuildContext context, int day) {
    final theme = Theme.of(context);
    final date = DateTime(month.year, month.month, day);
    final marked = marks.containsKey(day);
    final isToday = DateUtils.isSameDay(date, today);
    final isSelected = DateUtils.isSameDay(date, selected);
    final open = !date.isBefore(first ?? date) && !date.isAfter(last ?? date);
    final solid = _choosing && isSelected;

    final cell = Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: solid
                ? theme.colorScheme.onSurface
                : marked
                ? AppColors.dayTintOf(
                    context,
                    marks[day] ?? AppColors.accentFill,
                  )
                : null,
            border: isSelected && !solid
                ? Border.all(color: theme.colorScheme.onSurface, width: 2)
                : null,
          ),
          // As large as it is set, but never wider than its day.
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$day',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: solid
                      ? theme.scaffoldBackgroundColor
                      : !open
                      ? theme.colorScheme.onSurface.withValues(alpha: 0.35)
                      : marked || _choosing
                      ? theme.colorScheme.onSurface
                      : theme.colorScheme.onSurfaceVariant,
                  fontWeight: marked || solid
                      ? FontWeight.w600
                      : FontWeight.w400,
                ),
              ),
            ),
          ),
        ),
        if (isToday)
          Positioned(
            bottom: 0,
            child: Container(
              width: 16,
              height: 3,
              decoration: BoxDecoration(
                color: theme.colorScheme.onSurface,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
      ],
    );

    final said =
        '$day ${Formatters.monthYear(month)}'
        '${isToday ? ', vandaag' : ''}'
        '${marked ? ', $markLabel' : ''}';
    if (!open || !marked && !everyDay) {
      return Semantics(label: said, excludeSemantics: true, child: cell);
    }
    return Semantics(
      label: said,
      button: true,
      selected: isSelected,
      excludeSemantics: true,
      onTap: () => onSelect(date),
      child: GestureDetector(
        onTap: () => onSelect(date),
        behavior: HitTestBehavior.opaque,
        child: cell,
      ),
    );
  }
}
