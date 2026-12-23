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
int longestStreakWeeks(Iterable<DateTime> workoutDates) {
  final weeks = workoutDates.map(startOfWeek).toSet().toList()..sort();
  var longest = 0;
  var run = 0;
  DateTime? previous;
  for (final week in weeks) {
    // The Monday before this one: a week earlier, whatever the clocks did.
    final before = startOfWeek(week.subtract(const Duration(days: 1)));
    run = previous == before ? run + 1 : 1;
    if (run > longest) longest = run;
    previous = week;
  }
  return longest;
}
