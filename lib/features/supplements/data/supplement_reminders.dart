import 'dart:async';

import '../../../core/calc/schedule.dart';
import '../../../core/db/database.dart';
import '../../../core/util/notification_service.dart';
import '../../../core/util/supplement_ticks.dart';
import '../domain/reminder_plan.dart';
import '../domain/supplement.dart';
import 'supplement_widget.dart';

/// What the reminders are shown with: the notification service in the app,
/// a recorder in the tests.
abstract interface class SupplementNotices {
  Future<void> cancelPlanned({
    bool Function(int id)? settled,
    bool Function(int id)? keepSnoozed,
  });

  Future<void> plan(PlannedReminder reminder, {required bool pin});

  Future<void> lowStock({
    required int id,
    required String title,
    required String body,
  });
}

class NotificationSupplementNotices implements SupplementNotices {
  const NotificationSupplementNotices();

  @override
  Future<void> cancelPlanned({
    bool Function(int id)? settled,
    bool Function(int id)? keepSnoozed,
  }) => NotificationService.instance.cancelSupplementReminders(
    settled: settled,
    keepSnoozed: keepSnoozed,
  );

  @override
  Future<void> plan(PlannedReminder reminder, {required bool pin}) =>
      NotificationService.instance.scheduleSupplementReminder(
        id: reminder.id,
        at: reminder.at,
        title: reminder.title,
        body: reminder.body,
        payload: reminder.payload(pin: pin),
        opensApp: pin,
      );

  @override
  Future<void> lowStock({
    required int id,
    required String title,
    required String body,
  }) => NotificationService.instance.showSupplementLowStock(
    id: id,
    title: title,
    body: body,
  );
}

/// Keeps the reminders in step with your supplements: planned again after
/// every change, and on every open (DECISIONS 315).
class SupplementReminders {
  SupplementReminders({
    required this.db,
    required this.notices,
    required this.ticks,
    required this.hasPin,
    this.widget,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// The widget on the home screen, handed the plan each time too.
  final SupplementWidgetSink? widget;

  final AppDatabase db;
  final SupplementNotices notices;
  final Future<PendingSupplementTicks> Function() ticks;
  final Future<bool> Function() hasPin;
  final DateTime Function() _clock;

  Future<void>? _running;
  bool _again = false;

  /// Plans them anew. A call while one runs waits for it and runs once more
  /// after, so the last change always counts.
  Future<void> sync() {
    if (_running != null) {
      _again = true;
      return _running!;
    }
    final run = _syncLoop();
    _running = run;
    return run.whenComplete(() => _running = null);
  }

  Future<void> _syncLoop() async {
    do {
      _again = false;
      await _syncOnce();
    } while (_again);
  }

  Future<void> _syncOnce() async {
    final now = _clock();
    final today = dayKey(trainingDay(now));
    final dao = db.supplementsDao;
    final supplements = _assemble(await dao.supplements(), await dao.moments());
    final intakes = await dao.intakes(from: today, to: today);
    final settings = await db.settingsDao.getSettings();

    final plan = settings.supplementReminders
        ? planReminders(now: now, supplements: supplements, intakes: intakes)
        : const <PlannedReminder>[];
    final open = {for (final reminder in plan) reminder.id};
    final todayIds = {
      for (final group in dosesOn(today, supplements, intakes, trained: false))
        if (!group.afterWorkout)
          NotificationService.supplementNotificationId(
            dayOf(today),
            group.minute,
          ): group.doses.every(
            (d) => d.settled,
          ),
    };
    await notices.cancelPlanned(
      // One in the shade goes when what it asked is done, or when the
      // reminders were switched off; one still waiting is kept.
      settled: (id) =>
          !settings.supplementReminders ||
          (todayIds[id] ?? false) && !open.contains(id),
      // Put off half an hour: it comes, unless it was taken meanwhile, the
      // supplement is gone or the reminders were switched off.
      keepSnoozed: (id) =>
          settings.supplementReminders && todayIds[id] == false,
    );
    final pin = plan.isNotEmpty || widget != null ? await hasPin() : false;
    for (final reminder in plan) {
      await notices.plan(reminder, pin: pin);
    }
    if (widget case final widget?) {
      final trainedToday = (await db.supplementsDao.workoutStarts(
        trainingDay(now),
      )).isNotEmpty;
      await widget.push(
        widgetPlan(
          today: today,
          supplements: supplements,
          todayIntakes: intakes,
          trainedToday: trainedToday,
          pin: pin,
        ),
      );
    }
    await _warnLowStock(supplements, now);
  }

  /// Once per purchase, the day it goes under a week.
  Future<void> _warnLowStock(List<Supplement> supplements, DateTime now) async {
    if (supplements.every((s) => s.row.stock == null)) return;
    final since = DateTime(now.year, now.month, now.day - 28);
    final today = dayKey(trainingDay(now));
    final trained = {
      for (final start in await db.supplementsDao.workoutStarts(since))
        dayKey(trainingDay(DateTime.fromMillisecondsSinceEpoch(start))),
    };
    final perWeek = trained.where((d) => d >= addDays(today, -27)).length / 4;
    for (final (index, supplement) in supplements.indexed) {
      if (supplement.row.stockWarnedAt != null) continue;
      final left = daysLeft(supplement, workoutsPerWeek: perWeek);
      if (left == null || left > kLowStockDays) continue;
      await notices.lowStock(
        id: NotificationService.supplementStockIdBase + index,
        title: '${supplement.name} is bijna op',
        body: left == 0
            ? 'Wat je nog hebt, is minder dan een dosis.'
            : 'Nog ongeveer ${left == 1 ? 'een dag' : '$left dagen'}. '
                  'Tik op Bijgekocht als je meer hebt.',
      );
      await db.supplementsDao.markStockWarned(supplement.id, now);
    }
  }

  /// Writes the doses ticked in a reminder into the logbook, and forgets
  /// them. True when there were any.
  Future<bool> applyPending() async {
    final store = await ticks();
    final pending = await store.read();
    if (pending.isEmpty) {
      // Nothing, or a file that could not be read: it goes either way.
      await store.clear();
      return false;
    }
    final dao = db.supplementsDao;
    final supplements = _assemble(await dao.supplements(), await dao.moments());
    for (final tick in pending) {
      final intakes = await dao.intakes(from: tick.day, to: tick.day);
      for (final group in dosesOn(
        tick.day,
        supplements,
        intakes,
        trained: false,
      )) {
        if (group.afterWorkout || group.minute != tick.minute) continue;
        for (final dose in group.doses) {
          if (dose.settled) continue;
          await dao.take(
            supplementId: dose.supplement.id,
            momentId: dose.moment.id,
            day: tick.day,
            amount: dose.moment.amount,
            at: tick.at,
          );
        }
      }
    }
    await store.clear();
    return true;
  }
}

/// Supplements with their moments, in your order.
List<Supplement> assembleSupplements(
  List<SupplementRow> rows,
  List<SupplementMomentRow> moments,
) => _assemble(rows, moments);

List<Supplement> _assemble(
  List<SupplementRow> rows,
  List<SupplementMomentRow> moments,
) {
  final byId = <String, List<SupplementMomentRow>>{};
  for (final moment in moments) {
    (byId[moment.supplementId] ??= []).add(moment);
  }
  return [for (final row in rows) Supplement(row, byId[row.id] ?? const [])];
}
