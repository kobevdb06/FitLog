import 'package:drift/drift.dart';

import '../../../core/calc/schedule.dart';
import '../../../core/calc/streak.dart';
import '../../../core/db/database.dart';
import '../../progress/data/main_lifts_loader.dart';
import 'moment_facts.dart';

/// A year as the year overview shows it (DECISIONS 374): its totals next to
/// those of the year before, the days you trained, and what stood out.
class YearNumbers {
  const YearNumbers({
    required this.year,
    required this.totals,
    required this.previous,
    required this.began,
    required this.trained,
    required this.perMonth,
    required this.lifts,
    this.busiest,
    this.streak,
    this.heaviest,
    this.mostDone,
  });

  final int year;
  final MonthNumbers totals;
  final MonthNumbers previous;

  /// The training day of your first workout ever; null without one.
  final DateTime? began;

  /// Every training day of the year with a workout on it.
  final Set<DateTime> trained;

  /// Workouts per month, January first.
  final List<int> perMonth;
  final List<MainLift> lifts;

  /// The month with the most workouts, once there are two to choose from.
  final ({int month, int workouts})? busiest;

  /// The longest run of weeks trained in, from its first day; two at least.
  final ({int weeks, DateTime since})? streak;
  final ({String name, DateTime day, double volumeKg})? heaviest;
  final ({String name, int workouts})? mostDone;

  /// The year FitLog came into: there is nothing before it.
  bool get isFirst => began == null || began!.year >= year;

  /// The first month there is something to say about.
  int get firstMonth => began != null && began!.year == year ? began!.month : 1;

  /// Whether the year before is a whole one to hold this one against: not
  /// the year you began somewhere in, and not an empty one.
  bool get comparable =>
      previous.workouts > 0 &&
      !began!.isAfter(DateTime(year - 1, DateTime.january, 31));
}

/// The training day of your first workout ever; null without one.
Future<DateTime?> firstTrainingDay(AppDatabase db) async {
  final first = await db
      .customSelect(
        'SELECT started_at FROM workouts WHERE ended_at IS NOT NULL '
        'ORDER BY started_at LIMIT 1',
      )
      .getSingleOrNull();
  return first == null ? null : _dayOf(first);
}

DateTime _dayOf(QueryRow row) => trainingDay(
  DateTime.fromMillisecondsSinceEpoch(row.read<int>('started_at')),
);

Future<YearNumbers> yearNumbers(
  AppDatabase db,
  int year, {
  required DateTime now,
  required bool health,
}) async {
  final from = DateTime(year);
  final to = DateTime(year + 1);
  final start = trainingDayStart(from);
  final end = trainingDayStart(to);
  final trainedIn = [
    Variable.withInt(start.millisecondsSinceEpoch),
    Variable.withInt(end.millisecondsSinceEpoch),
  ];
  final workouts = await db
      .customSelect(
        'SELECT name, started_at, total_volume_kg AS kg FROM workouts '
        'WHERE ended_at IS NOT NULL AND started_at >= ? AND started_at < ? '
        'ORDER BY started_at',
        variables: trainedIn,
      )
      .get();
  final mostDone = await db
      .customSelect(
        'SELECT e.name AS name, COUNT(DISTINCT w.id) AS n '
        'FROM workout_sets ws '
        'JOIN workout_exercises we ON we.id = ws.workout_exercise_id '
        'JOIN workouts w ON w.id = we.workout_id '
        'JOIN exercises e ON e.id = we.exercise_id '
        'WHERE w.ended_at IS NOT NULL AND ws.is_completed = 1 '
        'AND ws.set_type != ? AND w.started_at >= ? AND w.started_at < ? '
        'GROUP BY e.id ORDER BY n DESC, MAX(w.started_at) DESC, e.id LIMIT 1',
        variables: [Variable.withString(SetType.warmup.wire), ...trainedIn],
      )
      .getSingleOrNull();

  final perMonth = List.filled(12, 0);
  final days = <DateTime>{};
  QueryRow? heaviest;
  for (final row in workouts) {
    final day = _dayOf(row);
    perMonth[day.month - 1]++;
    days.add(day);
    if (row.read<double>('kg') > (heaviest?.read<double>('kg') ?? 0)) {
      heaviest = row;
    }
  }
  var top = 0;
  for (var month = 1; month < 12; month++) {
    if (perMonth[month] > perMonth[top]) top = month;
  }
  final streak = longestStreak(days);

  return YearNumbers(
    year: year,
    totals: await monthNumbers(db, from, to, health: health),
    previous: await monthNumbers(db, DateTime(year - 1), from, health: health),
    began: await firstTrainingDay(db),
    trained: days,
    perMonth: perMonth,
    lifts: await mainLiftsOf(
      db,
      await db.workoutsDao.progressSetsBetween(start, end),
      at: now.isBefore(end) ? now : end,
    ),
    busiest: perMonth.where((n) => n > 0).length < 2
        ? null
        : (month: top + 1, workouts: perMonth[top]),
    streak: (streak?.weeks ?? 0) < 2 ? null : streak,
    heaviest: heaviest == null
        ? null
        : (
            name: heaviest.read<String>('name'),
            day: _dayOf(heaviest),
            volumeKg: heaviest.read<double>('kg'),
          ),
    mostDone: switch (mostDone?.read<int>('n')) {
      final n? when n > 1 => (
        name: mostDone!.read<String>('name'),
        workouts: n,
      ),
      _ => null,
    },
  );
}

/// The numbers of [year] for the coach, next to the year before it where that
/// was a whole one; null without a workout in it.
Future<Map<String, Object?>?> yearFacts(
  AppDatabase db,
  int year, {
  required bool health,
  required DateTime now,
}) async {
  final n = await yearNumbers(db, year, now: now, health: health);
  if (n.totals.workouts == 0) return null;
  double one(double value) => (value * 10).round() / 10;
  return {
    'year': year,
    ...n.totals.toJson(),
    if (n.isFirst) 'first_workout': MomentSubject.day(n.began!),
    'workouts_per_month': {
      for (var month = n.firstMonth; month <= 12; month++)
        '$month': n.perMonth[month - 1],
    },
    'main_lifts': [
      for (final lift in n.lifts)
        {
          'name': lift.exercise.name,
          'measure': lift.trend.measure.name,
          'start': ?switch (lift.trend.earliest) {
            final from? => one(from),
            null => null,
          },
          'end': one(lift.trend.latest),
        },
    ],
    if (n.streak case final streak?) 'longest_streak_weeks': streak.weeks,
    if (n.comparable) 'previous': n.previous.toJson(),
  };
}
