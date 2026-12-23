import 'package:drift/drift.dart' show QueryRow, Variable;

import '../../../core/calc/deload.dart';
import '../../../core/calc/muscle_sets.dart';
import '../../../core/calc/nutrition.dart';
import '../../../core/calc/pr.dart';
import '../../../core/calc/recovery.dart';
import '../../../core/calc/schedule.dart';
import '../../../core/calc/sleep_score.dart';
import '../../../core/db/database.dart';
import '../../progress/data/plateau_loader.dart';
import '../../progress/data/recovery_loader.dart';
import '../../supplements/data/supplement_reminders.dart'
    show assembleSupplements;
import '../../supplements/domain/supplement.dart';
import '../domain/week_facts.dart';

/// How many weeks before make up "usual".
const int kReviewUsualWeeks = 4;

/// Which record of an exercise a week mentions, when it got several: the one
/// that says most about getting stronger.
const List<String> _recordOrder = [
  'est_1rm',
  'max_weight',
  'max_reps',
  'max_set_volume',
  'max_duration',
  'max_distance',
];

/// The week from [start], a Monday at midnight, as of [now].
///
/// A week still running is read up to [now]: a planned day only counts as
/// missed once it is over, and today is not over yet.
///
/// Without [healthConnect], the week as the coach may see it when Health
/// Connect is not shared with it: only the nights you filled in yourself,
/// and no readings or steps (DECISIONS 212).
Future<WeekFacts> buildWeekFacts(
  AppDatabase db,
  DateTime start, {
  DateTime? now,
  bool healthConnect = true,
}) async {
  final at = now ?? DateTime.now();
  final end = DateTime(start.year, start.month, start.day + 7);
  final today = trainingDay(at);
  final before = DateTime(
    start.year,
    start.month,
    start.day - 7 * kReviewUsualWeeks,
  );
  int ms(DateTime d) => d.millisecondsSinceEpoch;

  // A session begun before four in the morning belongs to the day before, as
  // on Start: training is read from four to four, nights and the watch by the
  // calendar (DECISIONS 368).
  final from = trainingDayStart(start);
  final until = trainingDayStart(end);
  final upTo = at.isBefore(until) ? at : until;

  // --- Sessions, and the plan they were measured against -------------------

  final workouts = await db
      .customSelect(
        'SELECT routine_id, total_volume_kg FROM workouts '
        'WHERE ended_at IS NOT NULL AND started_at >= ? AND started_at < ?',
        variables: [Variable.withInt(ms(from)), Variable.withInt(ms(until))],
      )
      .get();
  final doneByRoutine = <String, int>{};
  for (final row in workouts) {
    final routine = row.read<String?>('routine_id');
    if (routine != null) {
      doneByRoutine[routine] = (doneByRoutine[routine] ?? 0) + 1;
    }
  }

  final scheduled = await db
      .customSelect(
        'SELECT id, name, scheduled_days FROM routines '
        'WHERE scheduled_days != 0 ORDER BY sort_order',
      )
      .get();
  int? planned;
  var plannedDone = 0;
  final missed = <MissedRoutine>[];
  final ahead = <PlannedAhead>[];
  for (final row in scheduled) {
    final days = WeekdaySet(row.read<int>('scheduled_days')).weekdays;
    if (days.isEmpty) continue;
    final done = doneByRoutine[row.read<String>('id')] ?? 0;
    planned = (planned ?? 0) + days.length;
    plannedDone += done < days.length ? done : days.length;

    // A day is only missed once it is over.
    final over = [
      for (final d in days)
        if (DateTime(
          start.year,
          start.month,
          start.day + d - 1,
        ).isBefore(today))
          d,
    ];
    // What is not done yet and still can be, the last days first.
    final open = [
      for (final d in days)
        if (!over.contains(d)) d,
    ];
    final left = days.length - done;
    for (final d in open.skip(
      left >= open.length ? 0 : open.length - (left < 0 ? 0 : left),
    )) {
      ahead.add((name: row.read<String>('name'), weekday: d));
    }
    final short = over.length - done;
    if (short > 0) {
      missed.add(
        MissedRoutine(
          name: row.read<String>('name'),
          times: short,
          weekdays: done == 0 ? over : const [],
        ),
      );
    }
  }

  // --- Sets, per muscle against the weeks before ---------------------------

  // A deload is lighter on purpose. In the week itself its sets count -
  // they were done - but no muscle lags behind; in the weeks before, its
  // sessions and its weeks are left out of what is usual.
  final deloads = await db.deloadDao.all();
  bool restedIn(DateTime weekStart) {
    final weekEnd = DateTime(
      weekStart.year,
      weekStart.month,
      weekStart.day + 7,
    );
    return deloads.any(
      (d) => d.from.isBefore(weekEnd) && d.until.isAfter(weekStart),
    );
  }

  var deloadDays = 0;
  for (var d = 0; d < 7; d++) {
    final day = DateTime(start.year, start.month, start.day + d);
    final noon = DateTime(day.year, day.month, day.day, 12);
    if (deloads.any((row) => row.isOnAt(noon))) deloadDays++;
  }
  final usualWeeks = [
    for (var w = 1; w <= kReviewUsualWeeks; w++)
      weekOf(DateTime(start.year, start.month, start.day - 7 * w)),
  ].where((week) => !restedIn(week)).length;

  final perMuscle = await db
      .customSelect(
        'SELECT e.primary_muscle AS muscle, '
        'CASE WHEN w.started_at >= ? THEN 1 ELSE 0 END AS this_week, '
        '$kMuscleSetsSql AS sets, COUNT(*) AS done '
        'FROM workout_sets ws '
        'JOIN workout_exercises we ON we.id = ws.workout_exercise_id '
        'JOIN workouts w ON w.id = we.workout_id '
        'JOIN exercises e ON e.id = we.exercise_id '
        "WHERE ws.is_completed = 1 AND ws.set_type != 'warmup' "
        'AND w.ended_at IS NOT NULL AND w.started_at >= ? '
        'AND w.started_at < ? '
        // The weeks before: only ordinary sessions.
        'AND (w.started_at >= ? OR w.is_deload = 0) '
        'GROUP BY e.primary_muscle, this_week',
        variables: [
          Variable.withInt(ms(from)),
          Variable.withInt(ms(trainingDayStart(before))),
          Variable.withInt(ms(until)),
          Variable.withInt(ms(from)),
        ],
      )
      .get();
  // Every set in the total, left and right both; per muscle they are one.
  var done = 0;
  final thisWeek = <String, double>{};
  final earlier = <String, double>{};
  for (final row in perMuscle) {
    final ours = row.read<int>('this_week') == 1;
    if (ours) done += row.read<int>('done');
    final target = ours ? thisWeek : earlier;
    target[row.read<String>('muscle')] = row.read<double>('sets');
  }
  final muscles =
      [
        for (final muscle in {...thisWeek.keys, ...earlier.keys})
          MuscleWeek(
            muscle: muscle,
            sets: (thisWeek[muscle] ?? 0).round(),
            usual: usualWeeks == 0 ? 0 : (earlier[muscle] ?? 0) / usualWeeks,
            deload: deloadDays > 0,
          ),
      ]..sort((a, b) {
        final bySets = b.sets.compareTo(a.sets);
        return bySets != 0 ? bySets : b.usual.compareTo(a.usual);
      });

  // --- Records -------------------------------------------------------------

  final recordRows = await db
      .customSelect(
        'SELECT e.name AS name, pr.record_type AS type, pr.value AS value, '
        'pr.exercise_id AS exercise_id, pr.achieved_at AS achieved_at, '
        'pr.workout_set_id AS set_id '
        'FROM personal_records pr JOIN exercises e ON e.id = pr.exercise_id '
        'WHERE pr.achieved_at >= ? AND pr.achieved_at < ?',
        variables: [Variable.withInt(ms(from)), Variable.withInt(ms(until))],
      )
      .get();
  final best = <String, WeekRecord>{};
  final rowOf = <String, QueryRow>{};
  int rank(String type) {
    final i = _recordOrder.indexOf(type);
    return i < 0 ? _recordOrder.length : i;
  }

  for (final row in recordRows) {
    final record = WeekRecord(
      exercise: row.read<String>('name'),
      type: row.read<String>('type'),
      value: row.read<double>('value'),
    );
    final known = best[record.exercise];
    if (known == null || rank(record.type) < rank(known.type)) {
      best[record.exercise] = record;
      rowOf[record.exercise] = row;
    }
  }
  final records = [
    for (final record in best.values)
      await _withSets(db, record, rowOf[record.exercise]!),
  ];

  // --- Standing still, and moving again ------------------------------------

  final atEnd = await loadPlateaus(db, now: upTo, healthConnect: healthConnect);
  final atStart = await loadPlateaus(
    db,
    now: from,
    healthConnect: healthConnect,
  );
  final doneThisWeek = {
    for (final row
        in await db
            .customSelect(
              'SELECT DISTINCT we.exercise_id AS id FROM workout_sets ws '
              'JOIN workout_exercises we ON we.id = ws.workout_exercise_id '
              'JOIN workouts w ON w.id = we.workout_id '
              'WHERE ws.is_completed = 1 AND w.ended_at IS NOT NULL '
              'AND w.started_at >= ? AND w.started_at < ?',
              variables: [
                Variable.withInt(ms(from)),
                Variable.withInt(ms(until)),
              ],
            )
            .get())
      row.read<String>('id'),
  };
  final stillAtEnd = {
    for (final p in atEnd) p.exercise.id,
    if (atStart.isNotEmpty)
      ...await stillStalled(
        db,
        from: from,
        now: upTo,
        healthConnect: healthConnect,
      ),
  };

  // --- Nights and the watch ------------------------------------------------

  final nights = [
    for (final row in await db.recoveryDao.sleepSince(before))
      if (healthConnect || row.source == null) row,
  ];
  final vitals = [
    if (healthConnect)
      for (final row in await db.healthDao.vitalsSince(
        before.subtract(kVitalsBaselineWindow),
      ))
        vitalsDayOf(row),
  ];
  bool inWeek(DateTime d) => !d.isBefore(start) && d.isBefore(end);
  bool inUsual(DateTime d) => !d.isBefore(before) && d.isBefore(start);

  int? averageMinutes(Iterable<SleepEntryRow> rows) {
    final list = rows.toList();
    if (list.isEmpty) return null;
    final total = list.fold<int>(
      0,
      (sum, r) => sum + (r.wokeAt - r.fellAsleepAt),
    );
    return (total / list.length / 60000).round();
  }

  final weekNights = [
    for (final n in nights)
      if (inWeek(DateTime.fromMillisecondsSinceEpoch(n.wokeAt))) n,
  ];
  final scores = [
    for (final n in weekNights)
      () {
        final woke = DateTime.fromMillisecondsSinceEpoch(n.wokeAt);
        final morning = morningAgainstUsual(woke, vitals);
        return sleepScore(
          asleep: Duration(milliseconds: n.wokeAt - n.fellAsleepAt),
          deepMinutes: n.deepMinutes,
          remMinutes: n.remMinutes,
          hrvDrop: morning.hrvDrop,
          restingHrRise: morning.restingHrRise,
        ).value;
      }(),
  ];

  double? mean(Iterable<double> values) {
    final list = values.toList();
    if (list.isEmpty) return null;
    return list.reduce((a, b) => a + b) / list.length;
  }

  double? median(Iterable<double> values) {
    final list = values.toList()..sort();
    if (list.length < kVitalsForBaseline) return null;
    final mid = list.length ~/ 2;
    return list.length.isOdd ? list[mid] : (list[mid - 1] + list[mid]) / 2;
  }

  double? oneDecimal(double? v) => v == null ? null : (v * 10).round() / 10;

  final weekVitals = [
    for (final v in vitals)
      if (inWeek(v.day)) v,
  ];
  final usualVitals = [
    for (final v in vitals)
      if (inUsual(v.day)) v,
  ];
  final steps = healthConnect
      ? await db
            .customSelect(
              'SELECT AVG(steps) AS steps FROM daily_vitals '
              'WHERE steps IS NOT NULL AND day >= ? AND day < ?',
              variables: [
                Variable.withInt(ms(start)),
                Variable.withInt(ms(end)),
              ],
            )
            .getSingle()
      : null;

  // Supplements go with what the coach may see of your health: built
  // without it, the week has none (DECISIONS 317).
  final supplements = healthConnect
      ? await _weekSupplements(db, start, at)
      : const <WeekSupplement>[];

  // What you ate, for yourself with nutrition on; whether the coach gets it
  // is forCoach's to say (DECISIONS 325).
  final settings = await db.settingsDao.getSettings();
  WeekNutrition? nutrition;
  if (settings.trackNutrition) {
    final first = start.year * 10000 + start.month * 100 + start.day;
    final last = end.subtract(const Duration(hours: 12));
    final rows = await db.nutritionDao.entries(
      from: first,
      to: last.year * 10000 + last.month * 100 + last.day,
    );
    final byDay = <int, List<FoodEntryRow>>{};
    for (final row in rows) {
      (byDay[row.day] ??= []).add(row);
    }
    final average = DailyAverage.of({
      for (final MapEntry(:key, :value) in byDay.entries)
        key: NutritionTotals.of(value.map((e) => e.macros)),
    });
    if (average != null) {
      nutrition = WeekNutrition(
        days: average.days,
        kcal: average.kcal,
        protein: average.protein.known,
        proteinMissing: average.protein.missing,
      );
    }
  }

  return WeekFacts(
    supplements: supplements,
    nutrition: nutrition,
    start: start,
    workouts: workouts.length,
    planned: planned,
    plannedDone: plannedDone,
    missed: missed,
    ahead: ahead..sort((a, b) => a.weekday.compareTo(b.weekday)),
    sets: done,
    volumeKg: workouts.fold<double>(
      0,
      (sum, row) => sum + row.read<double>('total_volume_kg'),
    ),
    records: records,
    muscles: muscles.take(10).toList(),
    stalled: [
      for (final p in atEnd)
        StalledExercise(
          exercise: p.exercise.name,
          exerciseId: p.exercise.id,
          weeks: p.plateau.weeksAt(upTo),
          falling: p.plateau.isFalling,
        ),
    ],
    movingAgain: [
      for (final p in atStart)
        if (!stillAtEnd.contains(p.exercise.id) &&
            doneThisWeek.contains(p.exercise.id))
          p.exercise.name,
    ],
    sleepMinutes: averageMinutes(weekNights),
    usualSleepMinutes: averageMinutes([
      for (final n in nights)
        if (inUsual(DateTime.fromMillisecondsSinceEpoch(n.wokeAt))) n,
    ]),
    sleepScore: scores.isEmpty
        ? null
        : (scores.reduce((a, b) => a + b) / scores.length).round(),
    hrvMs: oneDecimal(mean([for (final v in weekVitals) ?v.hrvMs])),
    usualHrvMs: oneDecimal(median([for (final v in usualVitals) ?v.hrvMs])),
    restingHr: oneDecimal(mean([for (final v in weekVitals) ?v.restingHr])),
    usualRestingHr: oneDecimal(
      median([for (final v in usualVitals) ?v.restingHr]),
    ),
    steps: steps?.read<double?>('steps')?.round(),
    deloadDays: deloadDays == 0 ? null : deloadDays,
  );
}

/// [record] with the set that made it and the best one before that, read off
/// the logbook: the record table keeps only the one that stands.
Future<WeekRecord> _withSets(
  AppDatabase db,
  WeekRecord record,
  QueryRow row,
) async {
  final setId = row.read<String?>('set_id');
  if (setId == null) return record;
  final type = PrType.fromWire(record.type);
  final sets = await db
      .customSelect(
        'SELECT ws.id AS id, ws.weight_kg AS kg, ws.reps AS reps, '
        'ws.duration_seconds AS seconds, ws.distance_m AS metres, '
        'ws.set_type AS set_type '
        'FROM workout_sets ws '
        'JOIN workout_exercises we ON we.id = ws.workout_exercise_id '
        'JOIN workouts w ON w.id = we.workout_id '
        'WHERE we.exercise_id = ? AND ws.is_completed = 1 '
        'AND ws.side IS NULL '
        'AND (ws.id = ? OR COALESCE(ws.completed_at, w.started_at) < ?)',
        variables: [
          Variable.withString(row.read<String>('exercise_id')),
          Variable.withString(setId),
          Variable.withInt(row.read<int>('achieved_at')),
        ],
      )
      .get();
  RecordSet? made;
  RecordSet? before;
  var bestBefore = double.negativeInfinity;
  for (final set in sets) {
    final RecordSet values = (
      weightKg: set.read<double?>('kg'),
      reps: set.read<int?>('reps'),
      durationSeconds: set.read<int?>('seconds'),
      distanceM: set.read<double?>('metres'),
    );
    if (set.read<String>('id') == setId) {
      made = values;
      continue;
    }
    final candidates = prCandidatesForSet(
      setType: SetType.fromWire(set.read<String>('set_type')),
      isCompleted: true,
      weightKg: values.weightKg,
      reps: values.reps,
      durationSeconds: values.durationSeconds,
      distanceM: values.distanceM,
    );
    for (final c in candidates) {
      if (c.type == type && c.value > bestBefore) {
        bestBefore = c.value;
        before = values;
      }
    }
  }
  return WeekRecord(
    exercise: record.exercise,
    type: record.type,
    value: record.value,
    set: made,
    before: before,
  );
}

/// Each supplement over the week from [start], up to today: the days
/// everything was taken, of the days something was due. Today counts once
/// it is done.
Future<List<WeekSupplement>> _weekSupplements(
  AppDatabase db,
  DateTime start,
  DateTime at,
) async {
  final dao = db.supplementsDao;
  final supplements = assembleSupplements(
    await dao.supplements(),
    await dao.moments(),
  );
  if (supplements.isEmpty) return const [];
  final first = dayKey(start);
  final today = dayKey(trainingDay(at));
  final last = addDays(first, 6) < today ? addDays(first, 6) : today;
  if (last < first) return const [];
  final intakes = await dao.intakes(from: first, to: last);
  final trained = {
    for (final started in await dao.workoutStarts(start))
      dayKey(trainingDay(DateTime.fromMillisecondsSinceEpoch(started))),
  };
  final result = <WeekSupplement>[];
  for (final supplement in supplements) {
    var taken = 0;
    var due = 0;
    for (var day = first; day <= last; day = addDays(day, 1)) {
      final state = dayState(
        supplement,
        day,
        today: today,
        intakes: intakes,
        trained: trained.contains(day),
      );
      if (state == DayState.taken) taken++;
      if (state == DayState.taken ||
          state == DayState.skipped ||
          state == DayState.missed) {
        due++;
      }
    }
    if (due > 0) {
      result.add(WeekSupplement(name: supplement.name, taken: taken, due: due));
    }
  }
  return result;
}
