import 'package:flutter/material.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/month_calendar.dart';
import '../../../core/widgets/settled.dart';
import 'nutrition_providers.dart';

/// A month to pick a day from, the days you logged something filled in. A
/// tap on a day opens it; null when you back out (DECISIONS 328, 368).
Future<int?> showDayCalendar(
  BuildContext context, {
  required int day,
  required int today,
}) => showModalBottomSheet<int>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => _CalendarSheet(day: day, today: today),
);

class _CalendarSheet extends StatefulWidget {
  const _CalendarSheet({required this.day, required this.today});

  final int day;
  final int today;

  @override
  State<_CalendarSheet> createState() => _CalendarSheetState();
}

class _CalendarSheetState extends State<_CalendarSheet> {
  /// The first of the month shown.
  late DateTime _month = DateTime(widget.day ~/ 10000, widget.day ~/ 100 % 100);

  static int _key(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

  static DateTime _date(int key) =>
      DateTime(key ~/ 10000, key ~/ 100 % 100, key % 100);

  void _move(int months) =>
      setState(() => _month = DateTime(_month.year, _month.month + months));

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.only(bottom: AppSpacing.lg),
    child: Settled<DateTime>(
      wanted: _month,
      needs: (ref, month) => [ref.watch(loggedDaysProvider(_key(month)))],
      builder: (context, ref, month) => MonthCalendar(
        month: month,
        today: _date(widget.today),
        selected: _date(widget.day),
        marks: {
          for (final key
              in ref.watch(loggedDaysProvider(_key(month))).value ??
                  const <int>{})
            key % 100: null,
        },
        markLabel: 'ingevuld',
        everyDay: true,
        sixWeeks: true,
        onSelect: (day) => Navigator.of(context).pop(_key(day)),
        onPrevious: () => _move(-1),
        onNext: () => _move(1),
      ),
    ),
  );
}
