import 'dart:async';

import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:flutter/foundation.dart';

import '../../../core/calc/plan_weeks.dart';
import '../../../core/calc/routine_time.dart';
import '../../../core/calc/schedule.dart';
import '../../../core/db/database.dart';
import '../../../core/util/home_widgets.dart';
import '../domain/today_plan.dart';
import '../domain/today_widget_plan.dart';

/// How long it waits for more changes before it draws the widget again: a
/// workout that starts writes dozens of rows.
const Duration kTodayWidgetDelay = Duration(milliseconds: 400);

/// Keeps the training widget on the home screen in step with the logbook
/// (DECISIONS 377).
///
/// The widget never opens the logbook, which is encrypted and shut while
/// FitLog is locked. It draws from the plan it was handed last.
class TodayWidgetSync {
  TodayWidgetSync({
    required this.db,
    required this.sink,
    required this.hasPin,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AppDatabase db;
  final TodayWidgetSink sink;
  final Future<bool> Function() hasPin;
  final DateTime Function() _clock;

  StreamSubscription<void>? _changes;
  Timer? _soon;
  Future<void>? _running;
  bool _again = false;
  bool _stopped = false;
  String? _last;

  /// Follows every change that can show on it, until [stop].
  void start() {
    _changes = db
        .tableUpdates(
          TableUpdateQuery.onAllTables([
            db.workoutsTable,
            db.workoutExercisesTable,
            db.workoutSetsTable,
            db.exercisesTable,
            db.routinesTable,
            db.routineExercisesTable,
            db.routineSetsTable,
            db.trainingPlansTable,
            db.appSettingsTable,
          ]),
        )
        .listen((_) => soon());
    soon();
  }

  void stop() {
    _stopped = true;
    _soon?.cancel();
    unawaited(_changes?.cancel());
  }

  void soon() {
    if (_stopped) return;
    _soon?.cancel();
    _soon = Timer(kTodayWidgetDelay, () => unawaited(sync()));
  }

  /// Hands the widget its plan now. A call while one runs waits for it and
  /// runs once more after, so the last change always counts.
  Future<void> sync() {
    if (_running != null) {
      _again = true;
      return _running!;
    }
    return _running = _loop().whenComplete(() => _running = null);
  }

  Future<void> _loop() async {
    do {
      _again = false;
      if (_stopped) return;
      try {
        final plan = await _plan();
        if (_stopped) return;
        if (plan == _last) continue;
        await sink.push(plan);
        _last = plan;
      } on Object catch (error) {
        // A logbook that closed halfway, or a phone without widgets.
        debugPrint('FitLog: trainingswidget niet bijgewerkt ($error)');
      }
    } while (_again);
  }

  Future<String> _plan() async {
    final today = trainingDay(_clock());
    final days = [
      // At noon, so every way of asking which day it is agrees.
      for (var i = 0; i < kTodayWidgetDays; i++)
        DateTime(today.year, today.month, today.day + i, 12),
    ];
    final scheduled = await db.routinesDao.scheduledRoutines();
    final favourites = await db.routinesDao.favouritesByUse(
      limit: kHomeFavourites,
    );
    final suggested = await db.routinesDao.suggestedRoutine();

    final schema = await db.plansDao.running();
    final sessions = schema == null
        ? const <RoutineRow>[]
        : await db.plansDao.sessions(schema.id);
    final week = schema?.weekAt(days.first) ?? 0;
    final start = schema?.from;
    final done = start == null || week < 1
        ? const <String>{}
        : await db.plansDao.doneBetween(
            [for (final session in sessions) session.id],
            planWeekStart(start, week),
            planWeekStart(start, week + 1),
          );

    TodayPlan planOn(DateTime day) {
      final at = schema?.weekAt(day) ?? 0;
      return buildTodayPlan(
        scheduled: scheduled,
        favourites: favourites,
        suggested: suggested,
        now: day,
        schema: schema == null || at < 1 || schema.isOverAt(day)
            ? null
            : PlanToday(
                name: schema.name,
                week: at,
                weeks: schema.weeks ?? schema.planWeeks.length,
                sessions: sessions,
                done: at == week ? done : const {},
              ),
      );
    }

    // This week: how often you trained, and what you did today.
    final monday = _monday(days.first);
    final workouts = await db.workoutsDao.workoutsBetween(
      DateTime(monday.year, monday.month, monday.day, kDayStartHour),
      DateTime(monday.year, monday.month, monday.day + 7, kDayStartHour),
    );
    final running = await db.workoutsDao.getActiveWorkoutRow();
    return todayWidgetPlan(
      days: days,
      pin: await hasPin(),
      planOn: planOn,
      routines: await _routines([
        for (final day in days)
          for (final plan in [planOn(day)]) ...[
            ?plan.lead?.routine.id,
            ...plan.nextRoutines.take(1).map((r) => r.id),
          ],
      ]),
      trainedInWeekOf: (day) => _monday(day) == monday ? workouts.length : 0,
      running: running == null
          ? null
          : await db.workoutsDao.getWorkoutDetail(running.id),
      doneToday: workouts
          .where(
            (w) =>
                trainingDay(DateTime.fromMillisecondsSinceEpoch(w.startedAt)) ==
                today,
          )
          .lastOrNull,
      last: await db.workoutsDao.lastFinished(),
    );
  }

  Future<Map<String, WidgetRoutine>> _routines(List<String> ids) async {
    final rest = (await db.settingsDao.getSettings()).defaultRestSeconds;
    final found = <String, WidgetRoutine>{};
    for (final id in ids.toSet()) {
      final detail = await db.routinesDao.getRoutineDetail(id);
      if (detail == null) continue;
      found[id] = WidgetRoutine(
        exercises: [for (final e in detail.exercises) e.exercise.name],
        minutes: estimatedRoutineMinutes([
          for (final (i, exercise) in detail.exercises.indexed)
            for (final set in exercise.sets)
              PlannedSetTime(
                exercise: i,
                restSeconds: exercise.routineExercise.restSeconds,
                durationSeconds: set.targetDurationSeconds,
              ),
        ], defaultRestSeconds: rest),
      );
    }
    return found;
  }

  static DateTime _monday(DateTime day) =>
      DateTime(day.year, day.month, day.day - (day.weekday - DateTime.monday));
}
