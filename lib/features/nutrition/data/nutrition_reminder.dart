import 'dart:async';

import 'package:drift/drift.dart' show Variable;

import '../../../core/calc/nutrition.dart';
import '../../../core/calc/schedule.dart';
import '../../../core/db/database.dart';
import '../../../core/util/notification_service.dart';

/// How many training days ahead the reminder is planned: without opening
/// FitLog it stops after these (DECISIONS 333).
const int kNutritionReminderDays = 7;

/// One planned reminder.
typedef PlannedNutritionReminder = ({int id, DateTime at});

/// The reminders from [now] on: one a training day for
/// [kNutritionReminderDays] days, at [minute] after midnight - before 04:00
/// is the night after, still the same training day. None for a day in
/// [loggedDays] (`yyyymmdd`) - today or one filled in ahead - and none in
/// the past.
List<PlannedNutritionReminder> planNutritionReminders({
  required DateTime now,
  required int minute,
  required Set<int> loggedDays,
}) {
  final today = trainingDay(now);
  final m = minute.clamp(0, 1439);
  final night = m < kDayStartHour * 60;
  return [
    for (var i = 0; i < kNutritionReminderDays; i++)
      if (!loggedDays.contains(
        nutritionDay(DateTime(today.year, today.month, today.day + i, 12)),
      ))
        if (DateTime(
              today.year,
              today.month,
              today.day + i + (night ? 1 : 0),
              m ~/ 60,
              m % 60,
            )
            case final at when at.isAfter(now))
          (
            id: NotificationService.nutritionNotificationId(
              DateTime(today.year, today.month, today.day + i),
            ),
            at: at,
          ),
  ];
}

/// What the reminders are shown with: the notification service in the app,
/// a recorder in the tests.
abstract interface class NutritionNotices {
  Future<void> cancelAll({required bool shown});

  Future<void> plan(PlannedNutritionReminder reminder);
}

class NotificationNutritionNotices implements NutritionNotices {
  const NotificationNutritionNotices();

  @override
  Future<void> cancelAll({required bool shown}) =>
      NotificationService.instance.cancelNutritionReminders(shown: shown);

  @override
  Future<void> plan(PlannedNutritionReminder reminder) => NotificationService
      .instance
      .scheduleNutritionReminder(id: reminder.id, at: reminder.at);
}

/// Keeps the reminder in step: planned anew on opening, at the day turn,
/// when a setting changes and when today's entries do (DECISIONS 333).
class NutritionReminders {
  NutritionReminders({
    required this.db,
    required this.notices,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AppDatabase db;
  final NutritionNotices notices;
  final DateTime Function() _clock;

  Future<void>? _running;
  bool _again = false;

  /// Plans them anew; a call while one runs makes it run once more after.
  Future<void> sync() {
    if (_running != null) {
      _again = true;
      return _running!;
    }
    final run = _loop();
    _running = run;
    return run.whenComplete(() => _running = null);
  }

  Future<void> _loop() async {
    do {
      _again = false;
      await _once();
    } while (_again);
  }

  Future<void> _once() async {
    final now = _clock();
    final settings = await db.settingsDao.getSettings();
    final on = settings.trackNutrition && settings.nutritionReminder;
    final today = nutritionDay(now);
    final logged = on ? await reminderLoggedDays(db, now) : const <int>{};
    // One already in the shade goes once it is answered or switched off.
    await notices.cancelAll(shown: !on || logged.contains(today));
    if (!on) return;
    for (final reminder in planNutritionReminders(
      now: now,
      minute: settings.nutritionReminderMinute,
      loggedDays: logged,
    )) {
      await notices.plan(reminder);
    }
  }
}

/// The training days from the one [now] is in, for as far as the reminder
/// is planned, that have an entry.
Future<Set<int>> reminderLoggedDays(AppDatabase db, DateTime now) async {
  final (from, to) = reminderWindow(now);
  final rows = await db
      .customSelect(
        'SELECT DISTINCT day FROM food_entries WHERE day BETWEEN ? AND ?',
        variables: [Variable.withInt(from), Variable.withInt(to)],
        readsFrom: {db.foodEntriesTable},
      )
      .get();
  return {for (final r in rows) r.read<int>('day')};
}

/// The first and last training day the reminder is planned for, `yyyymmdd`.
(int, int) reminderWindow(DateTime now) {
  final today = trainingDay(now);
  return (
    nutritionDay(DateTime(today.year, today.month, today.day, 12)),
    nutritionDay(
      DateTime(
        today.year,
        today.month,
        today.day + kNutritionReminderDays - 1,
        12,
      ),
    ),
  );
}
