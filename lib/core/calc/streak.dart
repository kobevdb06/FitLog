/// Training streak, counted in calendar weeks.
///
/// A streak is the number of consecutive weeks that contain at least one
/// finished workout. It only breaks after a *full* calendar week without one,
/// so an empty current week does not immediately reset the counter.
library;

import 'calendar.dart';
import 'schedule.dart';

class StreakResult {
  const StreakResult({required this.weeks, required this.daysSinceLast});

  const StreakResult.none() : weeks = 0, daysSinceLast = null;

  final int weeks;

  /// Whole days between the last workout and today, or null if there is none.
  final int? daysSinceLast;

  bool get isActive => weeks > 0;
}

/// Midnight of the Monday that starts the week containing [date]: on the
/// calendar, not 24 hours a day back (DECISIONS 268).
DateTime startOfWeek(DateTime date) => DateTime(
  date.year,
  date.month,
  date.day - (date.weekday - DateTime.monday),
);

DateTime _startOfDay(DateTime date) =>
    DateTime(date.year, date.month, date.day);

/// [workoutDates] are training days, in any order and with several entries
/// per day where there were; [now] is the training day it is, today's when
/// left out.
StreakResult computeStreak(Iterable<DateTime> workoutDates, {DateTime? now}) {
  final today = _startOfDay(now ?? trainingDay(DateTime.now()));
  final dates = workoutDates.toList();
  if (dates.isEmpty) return const StreakResult.none();

  final weeks = dates.map(startOfWeek).toSet();

  var cursor = startOfWeek(today);
  var count = 0;

  // The current week may legitimately still be empty; the streak survives
  // until a whole week has passed without a workout.
  if (!weeks.contains(cursor)) {
    cursor = startOfWeek(cursor.subtract(const Duration(days: 1)));
  }

  while (weeks.contains(cursor)) {
    count++;
    cursor = startOfWeek(cursor.subtract(const Duration(days: 1)));
  }

  final last = dates.reduce((a, b) => a.isAfter(b) ? a : b);
  final daysSinceLast = calendarDays(last, today);

  return StreakResult(weeks: count, daysSinceLast: daysSinceLast);
}

/// The most weeks in a row you ever trained in, current streak or not.
///
/// What a milestone counts: a streak of twelve weeks you once had stays
/// yours after it ends, where [computeStreak] only knows the one running now.
int longestStreakWeeks(Iterable<DateTime> workoutDates) =>
    longestStreak(workoutDates)?.weeks ?? 0;

/// The longest run of weeks with a workout in it, and the first day trained
/// in it; the first of them where two are as long. Null without a workout.
({int weeks, DateTime since})? longestStreak(Iterable<DateTime> workoutDates) {
  final firstOf = <DateTime, DateTime>{};
  for (final date in workoutDates) {
    final day = _startOfDay(date);
    firstOf.update(
      startOfWeek(day),
      (known) => day.isBefore(known) ? day : known,
      ifAbsent: () => day,
    );
  }
  ({int weeks, DateTime since})? longest;
  var run = 0;
  DateTime? previous;
  late DateTime since;
  for (final week in firstOf.keys.toList()..sort()) {
    // The Monday before this one: a week earlier, whatever the clocks did.
    final before = startOfWeek(week.subtract(const Duration(days: 1)));
    if (previous == before) {
      run++;
    } else {
      run = 1;
      since = firstOf[week]!;
    }
    if (run > (longest?.weeks ?? 0)) longest = (weeks: run, since: since);
    previous = week;
  }
  return longest;
}
