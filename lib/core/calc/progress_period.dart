/// The stretch of time Voortgang looks back over, and how it is cut up.
///
/// Pure Dart on purpose: no Flutter import anywhere in `lib/core/calc/`.
library;

import 'schedule.dart';
import 'streak.dart';

/// How far back Voortgang looks. Every chart on the tab follows the one
/// choice.
enum ProgressPeriod {
  fourWeeks('4 weken'),
  threeMonths('3 maanden'),
  year('1 jaar');

  const ProgressPeriod(this.label);

  final String label;

  /// Whether the bars are months rather than weeks. Fifty-two bars of a
  /// year do not fit on a phone, and twelve say the same.
  bool get byMonth => this == year;

  /// How many bars the period has, the newest holding today.
  int get bucketCount => switch (this) {
    fourWeeks => 4,
    threeMonths => 13,
    year => 12,
  };

  /// The first day of every bar, oldest first; the last one holds the
  /// training day of [now].
  ///
  /// Built from calendar dates rather than by subtracting days, so a change
  /// to or from summer time cannot put a bar an hour off midnight.
  List<DateTime> bucketStarts(DateTime now) {
    final today = trainingDay(now);
    if (byMonth) {
      return [
        for (var i = bucketCount - 1; i >= 0; i--)
          DateTime(today.year, today.month - i),
      ];
    }
    final week = startOfWeek(today);
    return [
      for (var i = bucketCount - 1; i >= 0; i--)
        DateTime(week.year, week.month, week.day - 7 * i),
    ];
  }

  /// The first day of the period: that of its first bar.
  DateTime start(DateTime now) => bucketStarts(now).first;

  /// The moment the period begins, for what happened at a time of day: four
  /// in the morning of its first day.
  DateTime since(DateTime now) => trainingDayStart(start(now));

  /// The first day of the bar a workout begun at [at] belongs to.
  DateTime bucketOf(DateTime at) {
    final day = trainingDay(at);
    return byMonth ? DateTime(day.year, day.month) : startOfWeek(day);
  }

  /// The weeks from [since] to [now], counting the part of this week that
  /// has gone: what a number per week is divided by.
  double weeksUpTo(DateTime now) =>
      now.difference(since(now)).inMinutes / Duration.minutesPerDay / 7;
}
