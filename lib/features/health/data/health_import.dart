import 'package:drift/drift.dart' show Value;

import '../../../core/db/database.dart';
import 'health_importer.dart';
import 'health_source.dart';

/// How far back the first import reaches. Health Connect itself only hands
/// an app the month before it was granted access, unless it asks for more.
const Duration kFirstImportReach = Duration(days: 30);

/// How far before the last import the next one starts again. A watch often
/// hands its night over hours later, when it next meets the phone.
const Duration kImportOverlap = Duration(days: 2);

/// Imports at most this often on their own. Pressing the button always does.
const Duration kImportInterval = Duration(minutes: 15);

/// How far back sessions are written when writing is switched on - the same
/// month the first import reaches. Older ones stay in FitLog only.
const Duration kWriteReach = Duration(days: 30);

/// How long one write may take before FitLog stops waiting. It runs right
/// after finishing a session, and must never hold that up.
const Duration kWriteTimeout = Duration(seconds: 5);

/// One import from Health Connect, and writing sessions back to it, with no
/// screen attached.
///
/// The screen's [HealthSync] drives this while the app is open; the morning
/// report drives it on its own, early, while nobody is looking.
class HealthImport {
  HealthImport(this.db, this.source);

  final AppDatabase db;
  final HealthSource source;

  /// The stretch the next import should ask for, or null when there is
  /// nothing to do: Health Connect was never connected, or - unless [force] -
  /// the last import was only minutes ago.
  Future<({DateTime from, DateTime to})?> due({
    required DateTime now,
    bool force = false,
  }) async {
    final settings = await db.settingsDao.getSettings();
    if (!settings.healthConnectEnabled) return null;

    final last = settings.healthConnectSyncedAt == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(settings.healthConnectSyncedAt!);
    if (!force && last != null && now.difference(last) < kImportInterval) {
      return null;
    }

    final earliest = now.subtract(kFirstImportReach);
    var from = last == null ? earliest : last.subtract(kImportOverlap);
    if (from.isBefore(earliest)) from = earliest;
    return (from: DateTime(from.year, from.month, from.day), to: now);
  }

  /// Reads that stretch, stores it, and remembers when.
  Future<ImportSummary> fetch({
    required DateTime from,
    required DateTime to,
  }) async {
    final snapshot = await source.read(from: from, to: to);
    final summary = await HealthImporter(db).apply(snapshot);
    final unread = <String>{...snapshot.unread};
    Future<int> read(Future<int> Function() step) async {
      try {
        return await step();
      } on HealthUnreadable catch (error) {
        unread.add(error.what);
        return 0;
      }
    }

    final hearts = await read(() => heartRates(from: from, to: to));
    final resting = await read(() => restingFromNights(from: from, to: to));
    final oxygen = await read(() => oxygenOfNights(from: from, to: to));
    final days = await read(() => stepsPerDay(from: from, to: to));
    // On only when everything came: what could not be read is asked again
    // from where it was, and not lost for good behind a moment that moved
    // on (DECISIONS 252).
    if (unread.isEmpty) {
      await db.settingsDao.updateSettings(
        AppSettingsTableCompanion(
          healthConnectSyncedAt: Value(to.millisecondsSinceEpoch),
        ),
      );
    }
    return summary.withReadings(
      heartRates: hearts,
      restingWorkedOut: resting,
      oxygenNights: oxygen,
      stepDays: days,
      unread: [...unread],
    );
  }

  /// Puts the blood oxygen of every night that ended in that stretch on its
  /// morning, and returns for how many nights it did.
  Future<int> oxygenOfNights({
    required DateTime from,
    required DateTime to,
  }) async {
    var found = 0;
    for (final night in await db.recoveryDao.sleepEndedBetween(from, to)) {
      final asleep = DateTime.fromMillisecondsSinceEpoch(night.fellAsleepAt);
      final woke = DateTime.fromMillisecondsSinceEpoch(night.wokeAt);
      final oxygen = oxygenFromNight(
        await source.oxygenSaturation(from: asleep, to: woke),
        from: asleep,
        to: woke,
      );
      if (oxygen == null) continue;
      await db.healthDao.setNightOxygen(
        woke,
        average: oxygen.average,
        lowest: oxygen.lowest,
      );
      found++;
    }
    return found;
  }

  /// Stores the steps of every day in that stretch - today's so far - and
  /// returns for how many days there were any.
  ///
  /// Asked again for every day the stretch covers: a watch hands its steps
  /// over in batches, and yesterday's total can still grow this morning.
  Future<int> stepsPerDay({
    required DateTime from,
    required DateTime to,
  }) async {
    var found = 0;
    var day = DateTime(from.year, from.month, from.day);
    while (day.isBefore(to)) {
      final next = DateTime(day.year, day.month, day.day + 1);
      final count = await source.steps(
        from: day,
        to: next.isAfter(to) ? to : next,
      );
      if (count != null) {
        await db.healthDao.setSteps(day, count);
        found++;
      }
      day = next;
    }
    return found;
  }

  /// Works out a resting heart rate for every night that ended in that
  /// stretch, from the heart rate during it, and returns for how many
  /// mornings it did.
  ///
  /// Only where the watch handed over none of its own - the DAO keeps that
  /// rule. Every night counts, the ones you typed in too: the watch measured
  /// your heart all the same.
  Future<int> restingFromNights({
    required DateTime from,
    required DateTime to,
  }) async {
    var found = 0;
    final nights = await db.recoveryDao.sleepEndedBetween(from, to);
    for (final night in nights) {
      final asleep = DateTime.fromMillisecondsSinceEpoch(night.fellAsleepAt);
      final woke = DateTime.fromMillisecondsSinceEpoch(night.wokeAt);
      final resting = restingHeartRateFromNight(
        await source.heartRate(from: asleep, to: woke),
        from: asleep,
        to: woke,
      );
      if (resting == null) continue;
      if (await db.healthDao.setDerivedRestingHr(woke, resting)) found++;
    }
    return found;
  }

  /// Puts the heart rate a watch measured on every session that ended in
  /// that stretch, and returns on how many.
  ///
  /// One question per session, for exactly its minutes: a watch can store a
  /// sample a second while you train, and only these minutes matter here.
  /// Asked again every time the stretch comes round, because a watch often
  /// hands its readings over only when it next meets the phone.
  Future<int> heartRates({required DateTime from, required DateTime to}) async {
    var found = 0;
    for (final workout in await db.healthDao.workoutsEndedBetween(from, to)) {
      final start = DateTime.fromMillisecondsSinceEpoch(workout.startedAt);
      final end = DateTime.fromMillisecondsSinceEpoch(workout.endedAt!);
      final summary = summarizeHeartRate(
        await source.heartRate(from: start, to: end),
        from: start,
        to: end,
      );
      if (summary == null) continue;
      await db.healthDao.setWorkoutHeartRate(
        workout.id,
        average: summary.average,
        highest: summary.highest,
      );
      found++;
    }
    for (final session in await db.cardioDao.sessions(
      // A session does not last longer than a day.
      from: from.subtract(const Duration(days: 1)),
      to: to,
    )) {
      final end = session.endedAt!;
      if (end.isBefore(from) || !end.isAfter(session.startedAt)) continue;
      final summary = summarizeHeartRate(
        await source.heartRate(from: session.startedAt, to: end),
        from: session.startedAt,
        to: end,
      );
      if (summary == null) continue;
      await db.cardioDao.setHeartRate(
        session.id,
        average: summary.average,
        highest: summary.highest,
      );
      found++;
    }
    return found;
  }

  /// [due] and [fetch] in one go. Null when there was nothing to do.
  Future<ImportSummary?> run({
    required DateTime now,
    bool force = false,
  }) async {
    final window = await due(now: now, force: force);
    if (window == null) return null;
    return fetch(from: window.from, to: window.to);
  }

  /// Writes every finished session of the last month that is not in Health
  /// Connect yet, and returns how many it wrote. Nothing unless writing is
  /// switched on. Throws when Health Connect does.
  Future<int> writeWorkouts({required DateTime now}) async {
    final settings = await db.settingsDao.getSettings();
    if (!settings.healthConnectEnabled ||
        !settings.healthConnectWriteWorkouts) {
      return 0;
    }

    var written = 0;
    for (final workout in await db.healthDao.workoutsToWrite(
      now.subtract(kWriteReach),
    )) {
      final start = DateTime.fromMillisecondsSinceEpoch(workout.startedAt);
      final end = DateTime.fromMillisecondsSinceEpoch(workout.endedAt!);
      // The limit stops the waiting, not the write: one that timed out may
      // be in Health Connect all the same, and writing it again made two
      // (DECISIONS 254). What is there already is only marked.
      if (await source.findOwnWorkout(start: start, end: end) case final id?) {
        await db.healthDao.markWritten(workout.id, id);
        written++;
        continue;
      }
      final id = await source
          .writeWorkout(start: start, end: end, title: workout.name)
          .timeout(kWriteTimeout);
      if (id == null) continue;
      await db.healthDao.markWritten(workout.id, id);
      written++;
    }
    return written;
  }

  /// Takes a session whose time changed out of Health Connect at its [old]
  /// time and writes it at the new one, however long ago it was. False when
  /// the old one is still there: then nothing is written, or it would stand
  /// there twice (DECISIONS 343). Throws when Health Connect does.
  Future<bool> moveWorkout(
    String workoutId, {
    required ({String healthConnectId, DateTime start, DateTime end}) old,
  }) async {
    final settings = await db.settingsDao.getSettings();
    if (!settings.healthConnectEnabled ||
        !settings.healthConnectWriteWorkouts) {
      return true;
    }
    await source.deleteWorkout(old.healthConnectId).timeout(kWriteTimeout);
    // Health Connect can say no without an error: look.
    final left = await source
        .findOwnWorkout(start: old.start, end: old.end)
        .timeout(kWriteTimeout);
    if (left != null) return false;
    await db.healthDao.markUnwritten(workoutId);

    final workout = (await db.workoutsDao.getWorkoutDetail(workoutId))?.workout;
    final endedAt = workout?.endedAt;
    if (workout == null || endedAt == null) return true;
    final id = await source
        .writeWorkout(
          start: DateTime.fromMillisecondsSinceEpoch(workout.startedAt),
          end: DateTime.fromMillisecondsSinceEpoch(endedAt),
          title: workout.name,
        )
        .timeout(kWriteTimeout);
    if (id == null) return false;
    await db.healthDao.markWritten(workoutId, id);
    return true;
  }
}
