import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import 'nutrition_providers.dart';

/// A month to pick a day from, with a dot under each day you logged
/// something; Bevestigen opens it. Null when you back out (DECISIONS 328).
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

class _CalendarSheet extends ConsumerStatefulWidget {
  const _CalendarSheet({required this.day, required this.today});

  final int day;
  final int today;

  @override
  ConsumerState<_CalendarSheet> createState() => _CalendarSheetState();
}

class _CalendarSheetState extends ConsumerState<_CalendarSheet> {
  late int _picked = widget.day;

  /// The first of the month shown.
  late DateTime _month = DateTime(widget.day ~/ 10000, widget.day ~/ 100 % 100);

  static int _key(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final logged =
        ref.watch(loggedDaysProvider(_key(_month))).value ?? const <int>{};
    final daysIn = DateUtils.getDaysInMonth(_month.year, _month.month);
    // Monday first: blanks before the 1st.
    final lead = _month.weekday - 1;
    const names = ['Ma', 'Di', 'Wo', 'Do', 'Vr', 'Za', 'Zo'];

    // Scrolls on a short screen, so Bevestigen is always in reach.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  DateFormat('MMMM y', 'nl').format(_month),
                  style: theme.textTheme.titleLarge,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_left),
                tooltip: 'Vorige maand',
                onPressed: () => setState(
                  () => _month = DateTime(_month.year, _month.month - 1),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                tooltip: 'Volgende maand',
                onPressed: () => setState(
                  () => _month = DateTime(_month.year, _month.month + 1),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              for (final n in names)
                Expanded(
                  child: Text(
                    n,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (var i = 0; i < lead; i++) const SizedBox.shrink(),
              for (var d = 1; d <= daysIn; d++)
                _DayCell(
                  number: d,
                  dayKey: _key(DateTime(_month.year, _month.month, d)),
                  picked: _picked,
                  today: widget.today,
                  logged: logged,
                  onTap: (k) => setState(() => _picked = k),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(_picked),
            child: const Text('Bevestigen'),
          ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.number,
    required this.dayKey,
    required this.picked,
    required this.today,
    required this.logged,
    required this.onTap,
  });

  final int number;
  final int dayKey;
  final int picked;
  final int today;
  final Set<int> logged;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isPicked = dayKey == picked;
    final isToday = dayKey == today;
    final accent = AppColors.successOf(context);
    return InkResponse(
      onTap: () => onTap(dayKey),
      child: FittedBox(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isPicked ? theme.colorScheme.primary : null,
                border: isToday && !isPicked
                    ? Border.all(color: theme.colorScheme.primary)
                    : null,
              ),
              child: FittedBox(
                child: Text(
                  '$number',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: isPicked ? theme.colorScheme.onPrimary : null,
                    fontWeight: isToday ? FontWeight.w600 : null,
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 6,
              child: logged.contains(dayKey)
                  ? Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: accent,
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
