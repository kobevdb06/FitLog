import 'package:flutter/material.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/tour_spot.dart';
import '../../review/presentation/week_review_screen.dart';
import 'month_review_screen.dart';
import 'year_review.dart';

enum OverviewPeriod {
  week('Week'),
  month('Maand'),
  year('Jaar');

  const OverviewPeriod(this.label);

  final String label;
}

/// Voortgang → Overzicht: what a week, a month or a year came to, one page
/// with the choice at the top (DECISIONS 374).
class OverviewScreen extends StatefulWidget {
  const OverviewScreen({
    super.key,
    this.period = OverviewPeriod.week,
    this.initial,
    this.now,
  });

  /// What it opens on: what a notification of the coach was about.
  final OverviewPeriod period;

  /// A day in the week, month or year to open on.
  final DateTime? initial;

  /// Fixed in tests; the real clock otherwise.
  final DateTime? now;

  @override
  State<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends State<OverviewScreen> {
  late OverviewPeriod _period = widget.period;

  /// What was looked at. Those stay as you left them; the others are not
  /// worked out until you ask for them.
  late final Set<OverviewPeriod> _opened = {widget.period};

  void _choose(OverviewPeriod period) => setState(() {
    _period = period;
    _opened.add(period);
  });

  Widget _page(OverviewPeriod period) {
    final initial = period == widget.period ? widget.initial : null;
    return switch (period) {
      OverviewPeriod.week => WeekReviewPage(initial: initial, now: widget.now),
      OverviewPeriod.month => MonthReviewPage(
        initial: initial,
        now: widget.now,
      ),
      OverviewPeriod.year => YearReviewPage(initial: initial, now: widget.now),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Overzicht')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              kPageInset,
              AppSpacing.sm,
              kPageInset,
              AppSpacing.sm,
            ),
            child: TourSpot(
              id: 'overzicht-periode',
              radius: 100,
              child: ChoiceBar(
                values: OverviewPeriod.values,
                selected: _period,
                label: (period) => period.label,
                onChanged: _choose,
              ),
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _period.index,
              sizing: StackFit.expand,
              children: [
                for (final period in OverviewPeriod.values)
                  _opened.contains(period)
                      ? _page(period)
                      : const SizedBox.shrink(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
