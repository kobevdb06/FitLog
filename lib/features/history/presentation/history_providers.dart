import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/schedule.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/db/past_workout.dart';
import '../../health/presentation/health_providers.dart';
import '../../workout/presentation/workout_providers.dart';
import '../domain/history_search.dart';

part 'history_providers.g.dart';

@riverpod
Stream<List<WorkoutSummary>> workoutHistory(Ref ref, {int? limit}) =>
    ref.watch(databaseProvider).workoutsDao.watchFinishedWorkouts(limit: limit);

@riverpod
Stream<Map<String, List<LoggedExerciseText>>> loggedExerciseTexts(Ref ref) =>
    ref.watch(databaseProvider).workoutsDao.watchLoggedExerciseTexts();

/// Every session that holds [query] in its name, an exercise or a note,
/// newest first. The sessions themselves are read once for all queries.
@riverpod
AsyncValue<List<HistoryHit>> historySearch(Ref ref, String query) {
  final workouts = ref.watch(workoutHistoryProvider());
  final exercises = ref.watch(loggedExerciseTextsProvider);
  if (workouts.error ?? exercises.error case final error?) {
    return AsyncError(
      error,
      workouts.stackTrace ?? exercises.stackTrace ?? StackTrace.empty,
    );
  }
  final (all, texts) = (workouts.value, exercises.value);
  if (all == null || texts == null) return const AsyncLoading();
  return AsyncData(searchHistory(query, workouts: all, exercises: texts));
}

@riverpod
Stream<WorkoutDetail?> workoutDetail(Ref ref, String workoutId) =>
    ref.watch(databaseProvider).workoutsDao.watchWorkoutDetail(workoutId);

/// Every finished workout of the training days of one month, for the
/// calendar.
@riverpod
Stream<List<WorkoutRow>> workoutsInMonth(Ref ref, int year, int month) {
  final from = trainingDayStart(DateTime(year, month));
  final to = trainingDayStart(DateTime(year, month + 1));
  return ref.watch(databaseProvider).workoutsDao.watchWorkoutsBetween(from, to);
}

/// The training day of every finished workout, used by the streak.
@riverpod
Stream<List<DateTime>> finishedWorkoutDates(Ref ref) =>
    ref.watch(databaseProvider).workoutsDao.watchFinishedWorkoutDates();

// Kept alive on purpose. These objects hold a `Ref` and every one of their
// callers uses them across an async gap: a confirmation dialog, the photo
// picker, the PR configuration screen. An auto-disposing provider is torn down
// while that gap is open, and the next call throws on a dead `Ref`.
@Riverpod(keepAlive: true)
HistoryActions historyActions(Ref ref) => HistoryActions(ref);

/// Editing a session after the fact.
class HistoryActions {
  const HistoryActions(this.ref);

  final Ref ref;

  AppDatabase get _db => ref.read(databaseProvider);

  /// Removes a workout, its children, the records it set and the routine stamp
  /// it left behind, all in one transaction.
  ///
  /// When the deleted session was the running one, the in-memory session state
  /// is torn down too; otherwise the rest timer keeps ticking for a workout
  /// that no longer exists.
  Future<void> deleteWorkout(String workoutId) async {
    final deleted = await _db.workoutsDao.deleteWorkoutCompletely(workoutId);
    if (!deleted.existed) return;

    if (deleted.wasRunning) {
      await ref.read(restTimerProvider.notifier).skip();
    }
    // Gone here, so gone from the other health apps too.
    if (deleted.healthConnectId case final id?) {
      await ref.read(healthSyncProvider.notifier).forgetWorkout(id);
    }
  }

  /// Changing a logged set recomputes the workout totals and the records.
  ///
  /// Every value is optional and an omitted one is left as it was, so
  /// correcting the time of a plank cannot quietly put kilograms on it.
  Future<void> updateSet(
    String workoutId,
    String setId, {
    Value<double?> weightKg = const Value.absent(),
    Value<int?> reps = const Value.absent(),
    Value<int?> durationSeconds = const Value.absent(),
    Value<double?> distanceM = const Value.absent(),
    Value<double?> rpe = const Value.absent(),
    bool? isCompleted,
  }) => _db.transaction(() async {
    await _db.workoutsDao.updateSet(
      setId,
      weightKg: weightKg,
      reps: reps,
      durationSeconds: durationSeconds,
      distanceM: distanceM,
      rpe: rpe,
      isCompleted: isCompleted == null
          ? const Value.absent()
          : Value(isCompleted),
    );
    await _db.workoutsDao.recalculateTotals(workoutId);
    await _db.recordsDao.rebuildAllRecords();
  });

  /// Says afterwards how an attempt at a record went. The moment it was lifted
  /// stays as it was, and with it the date of a record it makes.
  Future<void> answerAttempt(
    String workoutId,
    String setId,
    AttemptAnswer answer,
  ) => _db.transaction(() async {
    await _db.workoutsDao.answerAttempt(setId, answer);
    await _db.workoutsDao.recalculateTotals(workoutId);
    await _db.recordsDao.rebuildAllRecords();
  });

  Future<void> deleteSet(String workoutId, String setId) =>
      _db.transaction(() async {
        await _db.workoutsDao.deleteSet(setId);
        await _db.workoutsDao.recalculateTotals(workoutId);
        await _db.recordsDao.rebuildAllRecords();
      });

  /// Saves a session added or corrected afterwards, and has Health Connect
  /// follow. False when it is saved but Health Connect kept the old one.
  Future<bool> savePast(PastWorkout draft) async {
    final settings = await _db.settingsDao.getSettings();
    final saved = await _db.workoutsDao.savePastWorkout(
      draft,
      defaultRestSeconds: settings.defaultRestSeconds,
    );
    final health = ref.read(healthSyncProvider.notifier);
    if (saved.movedInHealth case final old?) {
      return health.moveWorkout(saved.id, old: old);
    }
    if (draft.isNew) await health.writeWorkouts();
    return true;
  }

  Future<void> rename(String workoutId, String name) =>
      _db.workoutsDao.renameWorkout(workoutId, name);

  Future<void> setNotes(String workoutId, String? notes) =>
      _db.workoutsDao.setWorkoutNotes(workoutId, notes);
}

/// Workouts that are on their way out but can still be brought back.
///
/// Undo is implemented by delaying the delete, not by restoring a copy
/// afterwards: for five seconds the row is only hidden from the list, and
/// nothing has happened in the database yet.
@Riverpod(keepAlive: true)
class PendingWorkoutDeletions extends _$PendingWorkoutDeletions {
  static const Duration grace = Duration(seconds: 5);

  final Map<String, Timer> _timers = {};

  @override
  Set<String> build() {
    ref.onDispose(() {
      for (final timer in _timers.values) {
        timer.cancel();
      }
      _timers.clear();
    });
    return const {};
  }

  bool isPending(String workoutId) => state.contains(workoutId);

  /// Hides [workoutId] and deletes it once the grace period runs out.
  void schedule(String workoutId) {
    _timers.remove(workoutId)?.cancel();
    state = {...state, workoutId};
    _timers[workoutId] = Timer(grace, () => _commit(workoutId));
  }

  /// Brings the workout back. Nothing was ever removed.
  void undo(String workoutId) {
    _timers.remove(workoutId)?.cancel();
    state = {...state}..remove(workoutId);
  }

  /// Deletes right away instead of waiting out the grace period.
  Future<void> commitNow(String workoutId) async {
    if (!state.contains(workoutId)) return;
    _timers.remove(workoutId)?.cancel();
    await _commit(workoutId);
  }

  Future<void> _commit(String workoutId) async {
    _timers.remove(workoutId);
    try {
      await ref.read(historyActionsProvider).deleteWorkout(workoutId);
    } finally {
      // Failed or not, it is not pending any more: a failure kept it hidden
      // from the history for good (DECISIONS 286).
      state = {...state}..remove(workoutId);
    }
  }
}
