import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/recovery.dart';
import '../../../core/db/database.dart';
import '../data/recovery_loader.dart';

part 'recovery_providers.g.dart';

/// What you said about your muscles over the stretch the estimate looks at.
@riverpod
Stream<List<SorenessCheck>> sorenessChecks(Ref ref) {
  final since = DateTime.now().subtract(kRecoveryHistoryWindow);
  return ref
      .watch(databaseProvider)
      .recoveryDao
      .watchSorenessSince(since)
      .map((rows) => [for (final row in rows) ?sorenessCheckOf(row)]);
}

/// The nights you filled in over the stretch the estimate looks at, oldest
/// first - as stored, stages and all, for the screen that shows them.
@riverpod
Stream<List<SleepEntryRow>> sleepEntries(Ref ref) {
  final since = DateTime.now().subtract(kRecoveryHistoryWindow);
  return ref.watch(databaseProvider).recoveryDao.watchSleepSince(since);
}

/// The days you drank on, over the stretch the estimate looks at.
@riverpod
Stream<List<DrinkDayRow>> drinkDays(Ref ref) {
  final since = DateTime.now().subtract(kRecoveryHistoryWindow);
  return ref.watch(databaseProvider).recoveryDao.watchDrinksSince(since);
}

/// What a watch reported about HRV and resting heart rate, over the stretch
/// the estimate looks at and the four weeks before it that make up your
/// usual. Empty without Health Connect.
@riverpod
Stream<List<VitalsDay>> vitalsDays(Ref ref) {
  final since = DateTime.now().subtract(
    kRecoveryHistoryWindow + kVitalsBaselineWindow,
  );
  return ref
      .watch(databaseProvider)
      .healthDao
      .watchVitalsSince(since)
      .map((rows) => [for (final row in rows) vitalsDayOf(row)]);
}

/// The runs and rides, on a machine or recorded by another app, over the
/// stretch the estimate looks at.
@riverpod
Stream<List<CardioSession>> cardioSessions(Ref ref) {
  final since = DateTime.now().subtract(kRecoveryHistoryWindow);
  final db = ref.watch(databaseProvider);
  final own = ref.watch(_ownCardioProvider);
  if (!own.hasValue) return const Stream.empty();
  return db.healthDao
      .watchCardioSince(since)
      .map((rows) => cardioThatCounts(own.value!, rows));
}

@riverpod
Stream<List<CardioDetail>> _ownCardio(Ref ref) => ref
    .watch(databaseProvider)
    .cardioDao
    .watchSessions(from: DateTime.now().subtract(kRecoveryHistoryWindow));

/// The nights of the week from [start], newest first.
@riverpod
Stream<List<SleepEntryRow>> nightsInWeek(Ref ref, DateTime start) => ref
    .watch(databaseProvider)
    .recoveryDao
    .watchSleepBetween(start, DateTime(start.year, start.month, start.day + 7));

/// The readings a night's score in the week from [start] needs: that week
/// and the four weeks before it, which make up your usual.
@riverpod
Stream<List<VitalsDay>> vitalsForWeek(Ref ref, DateTime start) => ref
    .watch(databaseProvider)
    .healthDao
    .watchVitalsSince(start.subtract(kVitalsBaselineWindow))
    .map((rows) => [for (final row in rows) vitalsDayOf(row)]);

/// The finished sets the estimate counts from, with the body weight that
/// stands in for bodyweight work. Absent, a stand-in figure does.
@riverpod
Stream<({List<RecoverySet> sets, double? bodyWeightKg})> trainedSets(Ref ref) {
  final db = ref.watch(databaseProvider);
  final since = DateTime.now().subtract(kRecoveryHistoryWindow);
  return db.workoutsDao
      .watchRecoverySets(since: since)
      .asyncMap(
        (sets) async => (
          sets: sets,
          bodyWeightKg: (await db.recordsDao.weightNearest(DateTime.now()))
              ?.value,
        ),
      );
}

/// One estimate per muscle group, newest session first.
///
/// A stream rather than a future: finishing a workout, editing a set and
/// rating a session all change the answer. So does saying how a muscle feels:
/// the answers are watched here, and a new one makes the estimate again.
///
/// It waits for all of them. Each that came in by itself had the sets of
/// weeks read again, six times over when the app opened (DECISIONS 379).
@riverpod
Stream<List<RecoveryEstimate>> recoveryEstimates(Ref ref) {
  final trained = ref.watch(trainedSetsProvider);
  final checks = ref.watch(sorenessChecksProvider);
  final nights = ref.watch(sleepEntriesProvider);
  final drinks = ref.watch(drinkDaysProvider);
  final vitals = ref.watch(vitalsDaysProvider);
  final cardio = ref.watch(cardioSessionsProvider);

  if (trained case AsyncError(:final error, :final stackTrace)
      when !trained.hasValue) {
    return Stream.error(error, stackTrace);
  }
  if ([
    trained,
    checks,
    nights,
    drinks,
    vitals,
    cardio,
  ].any((answer) => !answer.hasValue && !answer.hasError)) {
    return Completer<List<RecoveryEstimate>>().future.asStream();
  }

  final (:sets, :bodyWeightKg) = trained.requireValue;
  return Stream.value(
    estimateRecovery(
      muscleSessions(sets, bodyWeightKg: bodyWeightKg),
      checks: checks.value ?? const [],
      nights: [for (final row in nights.value ?? const []) sleepNightOf(row)],
      drinks: [for (final row in drinks.value ?? const []) drinkDayOf(row)],
      vitals: vitals.value ?? const [],
      cardio: cardio.value ?? const [],
      bodyWeightKg: bodyWeightKg,
    ),
  );
}

/// The muscles one particular session left behind.
///
/// Filtered out of the whole picture rather than computed separately: a muscle
/// belongs to this workout's card exactly when this workout is the last thing
/// that trained it.
///
/// Null while the estimate is still being read, which is what tells the card
/// to wait rather than to say there is nothing.
@riverpod
List<RecoveryEstimate>? workoutRecovery(Ref ref, String workoutId) {
  final estimates = ref.watch(recoveryEstimatesProvider).value;
  if (estimates == null) return null;
  return [
    for (final estimate in estimates)
      if (estimate.workoutId == workoutId) estimate,
  ];
}

/// Writes how heavy the session felt.
@Riverpod(keepAlive: true)
RecoveryActions recoveryActions(Ref ref) => RecoveryActions(ref);

class RecoveryActions {
  const RecoveryActions(this.ref);

  final Ref ref;

  Future<void> rate(String workoutId, PerceivedEffort? effort) => ref
      .read(databaseProvider)
      .workoutsDao
      .setPerceivedEffort(workoutId, effort);

  /// Says how [muscle] feels now. Said again today, it replaces the answer.
  Future<void> feel(String muscle, SorenessLevel level, {DateTime? at}) => ref
      .read(databaseProvider)
      .recoveryDao
      .setSoreness(muscle, level, at: at ?? DateTime.now());

  /// Stores one night; filling in the same morning again corrects it.
  Future<void> sleep({
    required DateTime fellAsleepAt,
    required DateTime wokeAt,
    int? lightMinutes,
    int? remMinutes,
    int? deepMinutes,
  }) => ref
      .read(databaseProvider)
      .recoveryDao
      .setSleep(
        fellAsleepAt: fellAsleepAt,
        wokeAt: wokeAt,
        lightMinutes: lightMinutes,
        remMinutes: remMinutes,
        deepMinutes: deepMinutes,
      );

  Future<void> forgetNight(DateTime wokeAt) =>
      ref.read(databaseProvider).recoveryDao.clearSleep(wokeAt);

  /// Sets how many standard drinks there were on the day of [day].
  Future<void> drank(DateTime day, int drinks) =>
      ref.read(databaseProvider).recoveryDao.setDrinks(day, drinks);

  /// Takes back today's answer for [muscle].
  Future<void> unfeel(String muscle, {DateTime? at}) => ref
      .read(databaseProvider)
      .recoveryDao
      .clearSoreness(muscle, at: at ?? DateTime.now());
}
