import 'dart:io';

import 'package:collection/collection.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/formatting/formatters.dart';
import '../../../core/app/app_controller.dart';
import '../../../core/calc/pr.dart';
import '../../../core/calc/progression.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../../../core/util/notification_service.dart';
import '../../deload/data/deload_standing.dart';
import '../../health/presentation/health_providers.dart';
import '../../deload/data/plan_deload.dart';
import '../../chat/domain/workout_proposal.dart';
import '../data/workout_notice_channel.dart';
import '../domain/next_set.dart';
import '../domain/pr_ramp.dart';
import '../../../core/widgets/set_columns.dart';
import '../domain/rest_timer.dart';

part 'workout_providers.g.dart';

/// The running session, or null. Everything on the active workout screen is
/// derived from this one stream, so a write to the database is the only way
/// the UI ever changes.
@Riverpod(keepAlive: true)
Stream<WorkoutDetail?> activeWorkout(Ref ref) =>
    ref.watch(databaseProvider).workoutsDao.watchActiveWorkout();

/// A stored set, as the column rule wants to see it.
SetValues setValues(WorkoutSetRow row) => (
  weightKg: row.weightKg,
  reps: row.reps,
  durationSeconds: row.durationSeconds,
  distanceM: row.distanceM,
  rpe: row.rpe,
);

/// What every exercise in the running session looked like last time.
///
/// One provider for the whole session rather than two per exercise per side.
/// The old pair each awaited the running workout itself while needing nothing
/// from it but the id, so every set you ticked off re-ran six queries about a
/// session that cannot have changed - and rebuilt the screen once per answer.
///
/// [lineUp] is what it is really keyed on: adding an exercise mid-session has
/// to bring its history along, and nothing else about the session can change
/// what came before it.
@riverpod
Future<PreviousSession> previousSession(
  Ref ref,
  String workoutId,
  String lineUp,
) {
  if (lineUp.isEmpty) return Future.value(PreviousSession.empty);
  return ref.watch(databaseProvider).workoutsDao.previousSessionFor(workoutId);
}

/// Which exercises are in a session and how each is being done.
///
/// The key the history is cached under. Two sessions of the same exercises in
/// the same order have the same history, so ticking off a set leaves it alone -
/// which is the whole point: nothing you do during a session can change what
/// the session before it looked like.
String lineUpOf(WorkoutDetail workout) => [
  for (final e in workout.exercises)
    '${e.exercise.id}:${e.workoutExercise.isUnilateral}:'
        '${e.pulley}:${e.exercise.pulley}:${e.workoutExercise.machineId}',
].join(',');

/// The set ids in this workout that produced a personal record.
@riverpod
Stream<Set<String>> workoutRecordSetIds(Ref ref, String workoutId) =>
    ref.watch(databaseProvider).recordsDao.watchRecordSetIds(workoutId);

/// The records achieved during one workout.
@riverpod
Future<List<RecordWithExercise>> workoutRecords(Ref ref, String workoutId) =>
    ref.watch(databaseProvider).recordsDao.recordsForWorkout(workoutId);

/// Where "Rust voorbij" goes when FitLog is out of sight. Overridden in
/// tests.
abstract interface class RestNotices {
  Future<void> schedule({
    required DateTime endsAt,
    required String exerciseName,
    required bool withSound,
  });
  Future<void> cancel();
}

class _SystemRestNotices implements RestNotices {
  const _SystemRestNotices();

  /// FitLog's own on Android, with the next set and Klaar (DECISIONS 388).
  static const _android = WorkoutNoticeChannel();

  @override
  Future<void> schedule({
    required DateTime endsAt,
    required String exerciseName,
    required bool withSound,
  }) => Platform.isAndroid
      ? _guarded(
          () => _android.scheduleRest(
            endsAt: endsAt,
            exerciseName: exerciseName,
            withSound: withSound,
          ),
        )
      : NotificationService.instance.scheduleRestFinished(
          endsAt: endsAt,
          exerciseName: exerciseName,
          withSound: withSound,
        );

  @override
  Future<void> cancel() => Platform.isAndroid
      ? _guarded(_android.cancelRest)
      : NotificationService.instance.cancelRestFinished();

  /// A set must never fail to be ticked off because of a notification.
  Future<void> _guarded(Future<void> Function() call) async {
    try {
      await call();
    } on Object catch (error) {
      debugPrint('FitLog: rustmelding niet gepland ($error)');
    }
  }
}

@Riverpod(keepAlive: true)
RestNotices restNotices(Ref ref) => const _SystemRestNotices();

/// Drives the rest timer. Kept alive so it survives navigation between the
/// workout screen and the full screen countdown.
///
/// The end of a rest is said once: in the app by [RestSignal] while FitLog
/// is in sight, by a notification while it is not. Both went off at once
/// (DECISIONS 285).
@Riverpod(keepAlive: true)
class RestTimer extends _$RestTimer {
  bool _outOfSight = false;
  bool _withSound = true;

  /// The set the rest follows, and a rest that was not counted down because
  /// it came after the last open set: see [RestAfter].
  String? _setId;
  RestTimerState? _held;

  @override
  RestTimerState build() => const RestTimerState.idle();

  /// What a set ticked off does to the rest: a new one, or - after a warm-up,
  /// between two exercises of a superset, after the last set - none. The one
  /// still running belongs to the set before, so it goes either way
  /// (DECISIONS 385).
  Future<void> after(RestAfter rest, {bool withSound = true}) async {
    if (rest.seconds > 0) {
      await start(
        seconds: rest.seconds,
        exerciseName: rest.exerciseName,
        withSound: withSound,
      );
    } else {
      await skip();
      _withSound = withSound;
      if (rest.heldSeconds > 0) {
        _held = RestTimerState.start(
          seconds: rest.heldSeconds,
          from: DateTime.now(),
        );
      }
    }
    _setId = rest.setId;
  }

  /// The rest held back after the last set, now that there is one more: what
  /// is left of it.
  Future<void> resumeHeld(String exerciseName) async {
    final held = _held;
    _held = null;
    if (held == null || held.hasElapsed()) return;
    state = held.copyWith(exerciseName: exerciseName);
    await _scheduleIfOutOfSight();
  }

  /// Whether there is a rest to take back, running or held.
  bool get isPending => state.isActive || _held != null;

  /// Whether the rest is the one after one of [setIds].
  bool follows(Set<String> setIds) => setIds.contains(_setId);

  Future<void> start({
    required int seconds,
    String? exerciseName,
    bool withSound = true,
  }) async {
    if (seconds <= 0) return;
    _held = null;
    _setId = null;
    _withSound = withSound;
    state = RestTimerState.start(
      seconds: seconds,
      from: DateTime.now(),
      exerciseName: exerciseName,
    );
    await _scheduleIfOutOfSight();
  }

  Future<void> adjust(int deltaSeconds, {bool withSound = true}) async {
    if (!state.isActive) return;
    _withSound = withSound;
    state = state.adjust(deltaSeconds);
    await _scheduleIfOutOfSight();
  }

  Future<void> skip() async {
    _held = null;
    _setId = null;
    state = const RestTimerState.idle();
    await ref.read(restNoticesProvider).cancel();
  }

  /// FitLog went out of sight: from here on the notification says it.
  Future<void> background() async {
    _outOfSight = true;
    await _scheduleIfOutOfSight();
  }

  /// Back in sight: the app says it, and the notification is not needed.
  Future<void> foreground() async {
    _outOfSight = false;
    await ref.read(restNoticesProvider).cancel();
  }

  Future<void> _scheduleIfOutOfSight() async {
    final endsAt = state.endsAt;
    if (!_outOfSight || endsAt == null || state.finishedHandled) return;
    if (!endsAt.isAfter(DateTime.now())) return;
    await ref
        .read(restNoticesProvider)
        .schedule(
          endsAt: endsAt,
          exerciseName: state.exerciseName ?? 'je volgende set',
          withSound: _withSound,
        );
  }

  /// Puts a rest that is over away, and leaves the notification that said
  /// so where it is: it is not wrong, only old.
  void dismiss() => state = const RestTimerState.idle();

  /// Marks the "rest is over" feedback as played so it only fires once.
  void markFinishedHandled() {
    if (state.finishedHandled) return;
    state = state.copyWith(finishedHandled: true);
  }
}

/// The rest that follows [setId]: how long, and before which exercise.
///
/// [heldSeconds] is the rest there would have been when it was the last open
/// set: nothing follows, so nothing is counted down - unless you add a set
/// after all (DECISIONS 385).
class RestAfter {
  const RestAfter({
    required this.setId,
    required this.exerciseName,
    this.seconds = 0,
    this.heldSeconds = 0,
  });

  final String setId;
  final String exerciseName;
  final int seconds;
  final int heldSeconds;
}

/// The result of checking a set off, so the UI knows whether to celebrate.
class SetCompletionResult {
  const SetCompletionResult({required this.records, required this.rest});

  final List<PrCandidate> records;
  final RestAfter rest;

  /// 0 when no rest should start (a warm-up set, or mid-superset).
  int get restSeconds => rest.seconds;
  String get exerciseName => rest.exerciseName;

  bool get hasRecord => records.isNotEmpty;
}

/// What answering an attempt at a record led to.
typedef AttemptOutcome = ({bool isRecord, RestAfter rest});

/// Every write the active workout screen performs.
///
/// There is no "save" button anywhere: each call lands in the database
/// immediately and the UI re-renders from [activeWorkoutProvider].
@Riverpod(keepAlive: true)
WorkoutController workoutController(Ref ref) => WorkoutController(ref);

class WorkoutController {
  const WorkoutController(this.ref);

  final Ref ref;

  AppDatabase get _db => ref.read(databaseProvider);

  Future<int> get _defaultRest async =>
      (await _db.settingsDao.getSettings()).defaultRestSeconds;

  /// [lighter] makes this one session lighter as a deload would, without
  /// starting one: what the check before it offers. In a deload it already
  /// is.
  Future<String> startFromRoutine(
    String routineId, {
    bool lighter = false,
  }) async {
    final rest = await _defaultRest;
    // The session and what this week or a deload makes of it, in one go: a
    // step that failed left a session running that was neither
    // (DECISIONS 287).
    final id = await _db.transaction(() async {
      final id = await _db.workoutsDao.startWorkout(
        routineId: routineId,
        defaultRestSeconds: rest,
      );
      await _planWeek(id, routineId);
      final deload = await _deloadIfOn(id);
      if (lighter && !deload) await _lighter(id);
      await _stallSteps(id);
      return id;
    });
    await _askAboutNotifications();
    return id;
  }

  Future<String> startEmpty({String? name}) async {
    final rest = await _defaultRest;
    final id = await _db.transaction(() async {
      final id = await _db.workoutsDao.startWorkout(
        name: name ?? 'Losse workout',
        defaultRestSeconds: rest,
      );
      await _deloadIfOn(id);
      return id;
    });
    await _askAboutNotifications();
    return id;
  }

  /// A session of the schema being followed is this week's: in a deload
  /// week the schema's deload, which [_deloadIfOn] then applies; otherwise
  /// what the week asks on top of the routine, and - while FitLog keeps the
  /// numbers - the weights of the hint. When the coach keeps them, the
  /// routine already is this week's.
  Future<void> _planWeek(String workoutId, String routineId) async {
    final routine = await _db.routinesDao.getRoutine(routineId);
    final planId = routine?.planId;
    if (planId == null) return;
    final plan = await _db.plansDao.plan(planId);
    final now = DateTime.now();
    if (plan == null || plan.state != PlanStatus.running) return;
    final week = plan.weekAt(now);
    if (week < 1 || plan.isOverAt(now)) return;

    final asked = plan.weekPlan(week);
    if (asked.isDeload) {
      await schedulePlanDeload(_db, plan, now: now);
      return;
    }
    if (plan.progressionKind != PlanProgression.app) return;
    final settings = await _db.settingsDao.getSettings();
    await _db.workoutsDao.makePlanWeek(
      workoutId,
      sets: asked.sets,
      reps: asked.reps,
      progress: true,
      platesKg: decodePlates(settings.availablePlatesKg),
      pounds: settings.unitWeight == WeightUnit.lb.wire,
    );
  }

  /// During a deload, every session started is one: lighter as the deload's
  /// own plan says, and marked so - an empty one only marked, there is
  /// nothing in it to make lighter yet. True when it was.
  Future<bool> _deloadIfOn(String workoutId) async {
    final deload = await _db.deloadDao.onAt(DateTime.now());
    if (deload == null) return false;
    final settings = await _db.settingsDao.getSettings();
    await _db.workoutsDao.makeDeload(
      workoutId,
      deload.plan,
      platesKg: decodePlates(settings.availablePlatesKg),
      pounds: settings.unitWeight == WeightUnit.lb.wire,
    );
    return true;
  }

  /// One session lighter, as your deload settings make a deload.
  Future<void> _lighter(String workoutId) async {
    final settings = await _db.settingsDao.getSettings();
    await _db.workoutsDao.makeDeload(
      workoutId,
      deloadPlanOf(settings),
      platesKg: decodePlates(settings.availablePlatesKg),
      pounds: settings.unitWeight == WeightUnit.lb.wire,
      light: true,
    );
  }

  /// A workout puts a notification up and schedules another when you rest, so
  /// this is where the permission is worth asking for. Never blocks the start:
  /// a refusal only costs the notifications.
  Future<void> _askAboutNotifications() async {
    await NotificationService.instance.ensurePermission();
  }

  /// Starts the same session again: same exercises, same sets, nothing
  /// filled in. Throws if a workout is already running.
  Future<String> repeat(String workoutId) async {
    final id = await _db.workoutsDao.startFromWorkout(
      workoutId,
      defaultRestSeconds: await _defaultRest,
    );
    await _deloadIfOn(id);
    await _stallSteps(id);
    await _askAboutNotifications();
    return id;
  }

  /// What you chose to do about an exercise that stands still, put ready in
  /// the session (DECISIONS 375). After a deload was applied: in one, not.
  Future<void> _stallSteps(String workoutId, {Set<String>? only}) async {
    final settings = await _db.settingsDao.getSettings();
    await _db.stallDao.prepare(
      workoutId,
      only: only,
      defaultStep: (exercise) => defaultWeightStep(
        exercise.category,
        platesKg: decodePlates(settings.availablePlatesKg),
        pounds: settings.unitWeight == WeightUnit.lb.wire,
        pulley: exercise.pulley,
      ),
    );
  }

  /// "Not today": what was put ready goes back to what the session had.
  Future<void> skipStallStep(String workoutExerciseId) async {
    await _db.stallDao.notToday(workoutExerciseId);
    await _recalculate();
  }

  Future<void> rename(String workoutId, String name) =>
      _db.workoutsDao.renameWorkout(workoutId, name);

  Future<void> addExercises(String workoutId, List<String> exerciseIds) async {
    final settings = await _db.settingsDao.getSettings();
    final created = await _db.workoutsDao.addExercises(
      workoutId,
      exerciseIds,
      defaultRestSeconds: settings.defaultRestSeconds,
      warmupSets: settings.defaultWarmupSets,
    );
    await _stallSteps(workoutId, only: created.toSet());
    await _restForAdded();
  }

  /// Takes an exercise out of the session, and with it whatever record its
  /// sets held; the totals follow at once rather than at the finish
  /// (DECISIONS 243).
  Future<void> removeExercise(String workoutExerciseId) async {
    final exercise = await _db.workoutsDao.exerciseOfWorkoutExercise(
      workoutExerciseId,
    );
    await _db.workoutsDao.removeExercise(workoutExerciseId);
    await _recalculate();
    await _rebuildRecords([?exercise]);
    await _dropRest();
  }

  /// Another exercise in its place: the sets ticked off belong to the new
  /// one now, so the records of both are worked out again.
  Future<void> replaceExercise(
    String workoutExerciseId,
    String exerciseId,
  ) async {
    final before = await _db.workoutsDao.exerciseOfWorkoutExercise(
      workoutExerciseId,
    );
    await _db.workoutsDao.replaceExercise(workoutExerciseId, exerciseId);
    await _recalculate();
    await _rebuildRecords([?before, exerciseId]);
  }

  /// The records of [exerciseIds], from every set ticked off - this
  /// session's included.
  Future<void> _rebuildRecords(Iterable<String> exerciseIds) =>
      _db.recordsDao.rebuildRecordsFor(exerciseIds);

  /// The same for the exercise of [setId], when the set was ticked off: a
  /// record may have come from it.
  Future<void> _rebuildRecordsOfSet(String setId, {bool always = false}) async {
    final row = await _db.workoutsDao.getSet(setId);
    if (row == null || !(always || row.isCompleted)) return;
    final exercise = await _db.workoutsDao.exerciseOfSet(setId);
    if (exercise != null) await _rebuildRecords([exercise]);
  }

  Future<void> reorderExercises(List<String> orderedIds) =>
      _db.workoutsDao.reorderExercises(orderedIds);

  Future<void> setExerciseNote(String workoutExerciseId, String? note) =>
      _db.workoutsDao.updateWorkoutExercise(
        workoutExerciseId,
        notes: Value(note == null || note.trim().isEmpty ? null : note.trim()),
      );

  Future<void> setExerciseRest(String workoutExerciseId, int seconds) => _db
      .workoutsDao
      .updateWorkoutExercise(workoutExerciseId, restSeconds: Value(seconds));

  Future<void> setSupersetGroup(String workoutExerciseId, int? group) => _db
      .workoutsDao
      .updateWorkoutExercise(workoutExerciseId, supersetGroup: Value(group));

  /// Returns the id of the new set, so callers can act on it right away.
  Future<String> addSet(String workoutExerciseId, {SetType? setType}) async {
    final id = await _db.workoutsDao.addSet(
      workoutExerciseId,
      setType: setType ?? SetType.normal,
    );
    await _restForAdded();
    return id;
  }

  /// What the coach proposed and you approved, put in the running workout:
  /// exercises and sets added, open sets filled in, nothing ticked off
  /// (DECISIONS 399). A set that was done or thrown away since is left as it
  /// is. Returns how many sets were written and how many left; null when
  /// that workout no longer runs.
  Future<({int written, int left})?> applyProposal(
    WorkoutProposal proposal,
  ) async {
    final result = await _db.transaction(() async {
      final workout = await _running();
      if (workout == null || workout.workout.id != proposal.workoutId) {
        return null;
      }
      final dao = _db.workoutsDao;
      final rest = await _defaultRest;
      var written = 0;
      var left = 0;

      Future<void> add(String exerciseId, ProposedWorkoutSet set) => dao.addSet(
        exerciseId,
        setType: set.type,
        side: set.side,
        weightKg: set.numbers.weightKg,
        reps: set.numbers.reps,
        durationSeconds: set.numbers.seconds,
        distanceM: set.numbers.distanceM,
        rpe: set.numbers.rpe ?? rpeOf(set.type.wire),
      );

      for (final exercise in proposal.exercises) {
        if (exercise.workoutExerciseId case final id?) {
          final owner = workout.exerciseById(id);
          if (owner == null) {
            left += exercise.sets.length;
            continue;
          }
          final warmups = <({double weightKg, int reps})>[];
          for (final set in exercise.sets) {
            final n = set.numbers;
            if (set.setId case final setId?) {
              final row = owner.sets.firstWhereOrNull((s) => s.id == setId);
              if (row == null || row.isSettled || row.isAttempt) {
                left++;
                continue;
              }
              await dao.updateSet(
                setId,
                weightKg: Value.absentIfNull(n.weightKg),
                reps: Value.absentIfNull(n.reps),
                durationSeconds: Value.absentIfNull(n.seconds),
                distanceM: Value.absentIfNull(n.distanceM),
                rpe: Value.absentIfNull(n.rpe),
              );
            } else if (set.type == SetType.warmup) {
              warmups.add((weightKg: n.weightKg ?? 0, reps: n.reps ?? 1));
            } else {
              await add(id, set);
            }
            written++;
          }
          // Before the first set, where the warm-ups of the app go too.
          if (warmups.isNotEmpty) await dao.prependWarmupSets(id, warmups);
          continue;
        }

        if (await _db.exercisesDao.getById(exercise.exerciseId) == null) {
          left += exercise.sets.length;
          continue;
        }
        final id = (await dao.addExercises(proposal.workoutId, [
          exercise.exerciseId,
        ], defaultRestSeconds: rest)).single;
        final added = (await _running())!.exerciseById(id)!;
        // The empty set every new exercise starts with: these are its sets.
        await dao.deleteSet(added.sets.single.id);
        for (final set in exercise.sets) {
          await add(id, set);
          written++;
        }
      }
      await _recalculate();
      return (written: written, left: left);
    });
    if (result != null && result.written > 0) await _restForAdded();
    return result;
  }

  /// Hangs a drop from [setId]: the same sets of last time stand in it in
  /// grey, and without those it starts a fifth lighter (DECISIONS 382). On a
  /// set you ticked off already it is done too: one tick, one set.
  Future<void> addDrop(String setId) => _db.transaction(() async {
    final running = await _db.workoutsDao.getActiveWorkoutRow();
    if (running == null) return;
    final workout = await _db.workoutsDao.getWorkoutDetail(running.id);
    final owner = workout?.exercises.firstWhereOrNull(
      (e) => e.sets.any((s) => s.id == setId),
    );
    if (workout == null || owner == null) return;
    final family = withDrops(owner.sets, setId);
    final parent = family.first;

    final id = await _db.workoutsDao.addDrop(setId);
    if (id == null) return;
    final sets = (await _db.workoutsDao.getWorkoutDetail(running.id))!
        .exerciseById(owner.workoutExercise.id)!;
    final row = sets.sets.firstWhere((s) => s.id == id);

    if (await _previousSetFor(sets, row, running.id) == null) {
      final above = family.last;
      final shown = await _previousSetFor(owner, above, running.id);
      final kg = above.weightKg ?? shown?.weightKg;
      final step =
          await _db.workoutsDao.learnedStepFor(
            owner.exercise.id,
            pulley: owner.pulley,
          ) ??
          defaultWeightStep(owner.category, pulley: owner.pulley);
      await _db.workoutsDao.updateSet(
        id,
        weightKg: Value(kg == null ? null : dropWeight(kg, step)),
        reps: Value(above.reps ?? shown?.reps),
      );
    }
    if (parent.isCompleted) {
      // Read again: the drop has its weight by now.
      final filled = (await _db.workoutsDao.getWorkoutDetail(running.id))!
          .exerciseById(owner.workoutExercise.id)!;
      await _settle(owner: filled, setId: id, runningId: running.id);
      await _recalculate();
    } else if (parent.isSkipped) {
      await _db.workoutsDao.updateSet(id, isSkipped: const Value(true));
    }
  });

  /// Returns what went - a set takes its drops along - for [restoreSets].
  Future<List<WorkoutSetRow>> deleteSet(String setId) async {
    final deleted = await _deleteSet(setId);
    await _dropRest({setId});
    return deleted;
  }

  Future<List<WorkoutSetRow>> _deleteSet(String setId) =>
      _db.transaction(() async {
        final row = await _db.workoutsDao.getSet(setId);
        final exercise = row != null && row.isCompleted
            ? await _db.workoutsDao.exerciseOfSet(setId)
            : null;
        final deleted = await _db.workoutsDao.deleteSet(setId);
        await _recalculate();
        // 1000 kg typed by mistake and swiped away stayed the record.
        await _rebuildRecords([?exercise]);
        return deleted;
      });

  /// "Ongedaan maken" after a swipe: the set back where it was with its
  /// drops, and what it counted for counted again (DECISIONS 280).
  Future<void> restoreSets(List<WorkoutSetRow> rows) =>
      _db.transaction(() async {
        for (final row in rows) {
          await _db.workoutsDao.restoreSet(row);
        }
        final done = rows.firstWhereOrNull((r) => r.isCompleted);
        final exercise = done == null
            ? null
            : await _db.workoutsDao.exerciseOfSet(done.id);
        await _recalculate();
        await _rebuildRecords([?exercise]);
      });

  Future<void> updateSetValues(
    String setId, {
    Value<double?> weightKg = const Value.absent(),
    Value<int?> reps = const Value.absent(),
    Value<int?> durationSeconds = const Value.absent(),
    Value<double?> distanceM = const Value.absent(),
    Value<double?> rpe = const Value.absent(),
  }) => _db.transaction(() async {
    await _db.workoutsDao.updateSet(
      setId,
      weightKg: weightKg,
      reps: reps,
      durationSeconds: durationSeconds,
      distanceM: distanceM,
      rpe: rpe,
    );
    await _recalculate();
    // A ticked-off set made lighter: the record it gave must come down too.
    await _rebuildRecordsOfSet(setId);
  });

  /// Puts what the hint says into the working sets that are still open.
  ///
  /// Fills, does not tick off, the same as taking over the sets above: what
  /// you then lift is yours to say. Returns how many were filled.
  Future<int> applyHint(String workoutExerciseId, ProgressionHint hint) =>
      _db.transaction(() async {
        final running = await _db.workoutsDao.getActiveWorkoutRow();
        if (running == null) return 0;
        final workout = await _db.workoutsDao.getWorkoutDetail(running.id);
        final owner = workout?.exerciseById(workoutExerciseId);
        if (owner == null) return 0;

        var filled = 0;
        for (final set in owner.sets) {
          if (set.isSettled ||
              set.isAttempt ||
              !SetType.fromWire(set.setType).isOwnSet) {
            continue;
          }
          await _db.workoutsDao.updateSet(
            set.id,
            weightKg: hint.weightKg == null
                ? const Value.absent()
                : Value(hint.weightKg),
            reps: hint.reps == null ? const Value.absent() : Value(hint.reps),
            durationSeconds: hint.seconds == null
                ? const Value.absent()
                : Value(hint.seconds),
          );
          filled++;
        }

        if (filled > 0) await _recalculate();
        return filled;
      });

  /// Copies the last completed set's numbers into the working sets after it.
  ///
  /// Fills, does not tick off: four sets of the same weight still means four
  /// sets you have to do, and the app has no business deciding you did them.
  /// Returns how many were filled, so the caller can say so.
  Future<int> fillRemainingSets(String workoutExerciseId) => _db.transaction(
    () async {
      final running = await _db.workoutsDao.getActiveWorkoutRow();
      if (running == null) return 0;
      final workout = await _db.workoutsDao.getWorkoutDetail(running.id);
      if (workout == null) return 0;

      WorkoutExerciseDetail? owner;
      for (final exercise in workout.exercises) {
        if (exercise.workoutExercise.id == workoutExerciseId) owner = exercise;
      }
      if (owner == null) return 0;

      // An attempt at a record is one heavy single: nothing to take over from
      // it, and nothing to fill in there.
      bool isWorking(WorkoutSetRow s) =>
          !s.isAttempt && SetType.fromWire(s.setType).isOwnSet;

      final sourceIndex = owner.sets.lastIndexWhere(
        (s) => s.isCompleted && isWorking(s),
      );
      if (sourceIndex < 0) return 0;
      final source = owner.sets[sourceIndex];

      var filled = 0;
      for (var i = sourceIndex + 1; i < owner.sets.length; i++) {
        final target = owner.sets[i];
        // A skipped set was left out on purpose; filling it in would undo
        // that silently.
        if (target.isCompleted || target.isSkipped || !isWorking(target)) {
          continue;
        }
        await _db.workoutsDao.updateSet(
          target.id,
          weightKg: Value(source.weightKg),
          reps: Value(source.reps),
          durationSeconds: Value(source.durationSeconds),
          distanceM: Value(source.distanceM),
        );
        filled++;
      }

      if (filled > 0) await _recalculate();
      return filled;
    },
  );

  /// Switches an exercise between both hands and one at a time.
  ///
  /// The sets are rebuilt around what is still open; anything already ticked
  /// off stays as it was logged.
  Future<void> setUnilateral(
    String workoutExerciseId, {
    required bool unilateral,
  }) async {
    await _db.workoutsDao.setUnilateral(
      workoutExerciseId,
      unilateral: unilateral,
    );
    await _recalculate();
  }

  /// To failure is a ten, so that fills itself in, and goes again when it
  /// was not to failure after all (DECISIONS 383). Nothing hangs from a
  /// warm-up: its drops become sets of their own.
  Future<void> setSetType(String setId, SetType type) =>
      _db.transaction(() async {
        final family = await _db.workoutsDao.setWithDrops(setId);
        if (family.isEmpty) return;
        final wasFailure = family.first.setType == SetType.failure.wire;
        if (type == SetType.warmup) {
          for (final drop in family.skip(1)) {
            await _db.workoutsDao.updateSet(
              drop.id,
              setType: Value(SetType.normal.wire),
            );
          }
        }
        await _db.workoutsDao.updateSet(
          setId,
          setType: Value(type.wire),
          rpe: type == SetType.failure || wasFailure
              ? Value(rpeOf(type.wire))
              : const Value.absent(),
        );
        await _recalculate();
        // A warm-up holds no record.
        await _rebuildRecordsOfSet(setId);
      });

  Future<void> insertWarmupSets(
    String workoutExerciseId,
    List<({double weightKg, int reps})> warmups,
  ) => _db.workoutsDao.prependWarmupSets(workoutExerciseId, warmups);

  /// Copies last session's numbers into a set, ready to be adjusted.
  ///
  /// Only the [columns] the exercise actually shows are written. Writing a
  /// hidden value would be worse than useless: a stored weight makes the
  /// weight column appear, so copying a forgotten kilogram onto a plank would
  /// give the plank a column it has no business having.
  Future<void> copyPreviousInto(
    String setId,
    WorkoutSetRow previous,
    List<KeypadFieldKind> columns,
  ) => _db.transaction(() async {
    await _db.workoutsDao.updateSet(
      setId,
      weightKg: columns.contains(KeypadFieldKind.weight)
          ? Value(previous.weightKg)
          : const Value.absent(),
      reps: columns.contains(KeypadFieldKind.reps)
          ? Value(previous.reps)
          : const Value.absent(),
      durationSeconds: columns.contains(KeypadFieldKind.duration)
          ? Value(previous.durationSeconds)
          : const Value.absent(),
      distanceM: columns.contains(KeypadFieldKind.distance)
          ? Value(previous.distanceM)
          : const Value.absent(),
    );
    await _recalculate();
  });

  /// Checks a set off: writes the values, runs the personal record check and
  /// reports how long the rest should be.
  ///
  /// In one transaction, as everything here that writes more than once: each
  /// write by itself had every screen read and draw it again
  /// (DECISIONS 379).
  Future<SetCompletionResult?> completeSet({
    required String setId,
    double? weightKg,
    int? reps,
    int? durationSeconds,
    double? distanceM,
  }) => _db.transaction(() async {
    // Read straight from the DAO rather than from activeWorkoutProvider: a
    // provider only starts once something listens to it, and this method must
    // work no matter which screen calls it.
    final running = await _db.workoutsDao.getActiveWorkoutRow();
    if (running == null) return null;
    final workout = await _db.workoutsDao.getWorkoutDetail(running.id);
    if (workout == null) return null;

    WorkoutExerciseDetail? owner;
    WorkoutSetRow? row;
    for (final exercise in workout.exercises) {
      for (final s in exercise.sets) {
        if (s.id == setId) {
          owner = exercise;
          row = s;
        }
      }
    }
    if (owner == null || row == null) return null;
    // Ticked off already - a second tap, here or on the notification: no
    // second rest, and nothing counted twice.
    if (row.isCompleted) return null;

    // One tick for the set and what hangs from it (DECISIONS 382).
    final records = await _settle(
      owner: owner,
      setId: setId,
      runningId: workout.workout.id,
      weightKg: weightKg,
      reps: reps,
      durationSeconds: durationSeconds,
      distanceM: distanceM,
    );
    for (final drop in withDrops(owner.sets, setId).skip(1)) {
      records.addAll(
        await _settle(
          owner: owner,
          setId: drop.id,
          runningId: workout.workout.id,
        ),
      );
    }

    await _recalculate();

    return SetCompletionResult(
      records: records,
      rest: _restAfter(workout, owner, row),
    );
  });

  /// Writes one row as done, with what it shows in grey in its empty cells,
  /// and the records it makes.
  Future<List<PrCandidate>> _settle({
    required WorkoutExerciseDetail owner,
    required String setId,
    required String runningId,
    double? weightKg,
    int? reps,
    int? durationSeconds,
    double? distanceM,
  }) async {
    final row = owner.sets.firstWhere((s) => s.id == setId);
    final now = DateTime.now();
    var finalWeight = weightKg ?? row.weightKg;
    var finalReps = reps ?? row.reps;
    var finalDuration = durationSeconds ?? row.durationSeconds;
    var finalDistance = distanceM ?? row.distanceM;

    // What the empty cells show in grey is the matching set from last time.
    // Ticking the set off used to store nothing at all, which made that grey
    // number a lie: it looked like a value the app would use and it was not.
    // Anything still empty now takes what the row is showing.
    if (finalWeight == null ||
        finalReps == null ||
        finalDuration == null ||
        finalDistance == null) {
      final last = await _previousSetFor(owner, row, runningId);
      if (last != null) {
        // Only what the row shows: a value of a column it does not have -
        // a weight on a plank of long ago - gave it that column
        // (DECISIONS 286).
        final shown = setColumnsFor(
          owner.category,
          owner.sets.map(setValues),
        ).toSet();
        if (shown.contains(KeypadFieldKind.weight)) {
          finalWeight ??= last.weightKg;
        }
        if (shown.contains(KeypadFieldKind.reps)) finalReps ??= last.reps;
        if (shown.contains(KeypadFieldKind.duration)) {
          finalDuration ??= last.durationSeconds;
        }
        if (shown.contains(KeypadFieldKind.distance)) {
          finalDistance ??= last.distanceM;
        }
      }
    }

    await _db.workoutsDao.updateSet(
      setId,
      weightKg: Value(finalWeight),
      reps: Value(finalReps),
      durationSeconds: Value(finalDuration),
      distanceM: Value(finalDistance),
      isCompleted: const Value(true),
      completedAt: Value(now.millisecondsSinceEpoch),
      isSkipped: const Value(false),
      isMissed: const Value(false),
      // From before this filled itself in.
      rpe: row.setType == SetType.failure.wire
          ? const Value(kFailureRpe)
          : const Value.absent(),
    );

    final setType = SetType.fromWire(row.setType);
    // A one-armed set has its own history and does not sit in the same
    // records as the two-handed one; see records_dao.
    return row.side != null
        ? <PrCandidate>[]
        : [
            ...await _db.recordsDao.registerSet(
              exerciseId: owner.exercise.id,
              workoutSetId: setId,
              setType: setType,
              isCompleted: true,
              weightKg: finalWeight,
              reps: finalReps,
              durationSeconds: finalDuration,
              distanceM: finalDistance,
              achievedAt: now.millisecondsSinceEpoch,
            ),
          ];
  }

  /// Says how an attempt at a record went; the records and the totals follow.
  ///
  /// The answer can be given again as often as you like: made becomes missed
  /// and the record goes back to what it was, and the other way round. The
  /// moment it was lifted stays the one of the first answer.
  Future<AttemptOutcome?> answerAttempt(String setId, AttemptAnswer answer) =>
      _db.transaction(() async {
        final running = await _db.workoutsDao.getActiveWorkoutRow();
        if (running == null) return null;
        final workout = await _db.workoutsDao.getWorkoutDetail(running.id);
        if (workout == null) return null;

        WorkoutExerciseDetail? owner;
        WorkoutSetRow? row;
        for (final exercise in workout.exercises) {
          for (final s in exercise.sets) {
            if (s.id == setId) (owner, row) = (exercise, s);
          }
        }
        if (owner == null || row == null || !row.isAttempt) return null;

        await _db.workoutsDao.answerAttempt(
          setId,
          answer,
          at: row.completedAt == null ? DateTime.now() : null,
        );
        await _recalculate();
        await _rebuildRecords([owner.exercise.id]);

        return (
          isRecord:
              answer == AttemptAnswer.made &&
              (await _db.recordsDao.recordSetIds(running.id)).contains(setId),
          rest: answer == AttemptAnswer.open
              ? RestAfter(setId: setId, exerciseName: owner.exercise.name)
              : _restAfter(workout, owner, row),
        );
      });

  /// The set from the previous session that sits in this row's place.
  ///
  /// Matched by working-set number, the same way the previous column on screen
  /// matches them, so warm-ups line up with nothing and a third working set
  /// looks at the third working set of last time.
  Future<WorkoutSetRow?> _previousSetFor(
    WorkoutExerciseDetail owner,
    WorkoutSetRow row,
    String runningWorkoutId,
  ) async {
    final position = owner.sets.indexWhere((s) => s.id == row.id);
    if (position < 0) return null;

    final labels = labelsOf(owner.sets);
    if (labels[position].workingIndex == null) return null;

    final previous = await _db.workoutsDao.previousSetsFor(
      owner.exercise.id,
      excludingWorkoutId: runningWorkoutId,
      side: SetSide.fromWire(row.side),
      machineId: owner.workoutExercise.machineId,
    );
    final match = matchingSet(previous, labels[position]);
    // A skipped set holds no numbers worth taking over; the grey placeholder
    // reads "Overgeslagen" there rather than a weight, so there is nothing on
    // screen for the empty cell to adopt.
    return match == null || match.isSkipped ? null : match;
  }

  /// Skips what is left of an exercise in one go, or takes that back.
  ///
  /// The machine is taken, or you are out of time. Doing it set by set works
  /// too, but four sets is four double taps.
  /// Returns how many sets it moved, so a menu that could do nothing does not
  /// report that it did something.
  Future<int> setExerciseSkipped(
    String workoutExerciseId, {
    required bool skipped,
  }) async {
    final changed = await _setExerciseSkipped(
      workoutExerciseId,
      skipped: skipped,
    );
    await _dropRest();
    return changed;
  }

  Future<int> _setExerciseSkipped(
    String workoutExerciseId, {
    required bool skipped,
  }) => _db.transaction(() async {
    final changed = await _db.workoutsDao.setExerciseSkipped(
      workoutExerciseId,
      skipped: skipped,
    );
    if (changed == 0) return 0;
    await _recalculate();
    // A set that was completed is untouched, but a record could have come from
    // one that is now skipped, so its records are worked out again.
    final exercise = await _db.workoutsDao.exerciseOfWorkoutExercise(
      workoutExerciseId,
    );
    await _rebuildRecords([?exercise]);
    return changed;
  });

  /// Marks a set as one you deliberately left out.
  ///
  /// The values that were typed stay where they are: skipping is reversible,
  /// and clearing them would make going back lose work. Nothing counts them,
  /// because everything that counts keys on `is_completed`.
  Future<void> skipSet(String setId) async {
    await _skipSet(setId);
    await _dropRest({setId});
  }

  Future<void> _skipSet(String setId) => _db.transaction(() async {
    for (final row in await _db.workoutsDao.setWithDrops(setId)) {
      await _db.workoutsDao.updateSet(
        row.id,
        isCompleted: const Value(false),
        completedAt: const Value(null),
        isSkipped: const Value(true),
        isMissed: const Value(false),
      );
    }
    await _recalculate();
    // The set may have been completed a moment ago, and a record may have come
    // from it, so the records of its exercise are worked out again.
    await _rebuildRecordsOfSet(setId, always: true);
  });

  /// Back to an ordinary empty set, from either of the other two states.
  Future<void> uncompleteSet(String setId) async {
    await _uncompleteSet(setId);
    await _dropRest({setId});
  }

  Future<void> _uncompleteSet(String setId) => _db.transaction(() async {
    for (final row in await _db.workoutsDao.setWithDrops(setId)) {
      await _db.workoutsDao.updateSet(
        row.id,
        isCompleted: const Value(false),
        completedAt: const Value(null),
        isSkipped: const Value(false),
        isMissed: const Value(false),
      );
    }
    await _recalculate();
    // A record may have come from this set, so the records of its exercise
    // are worked out again.
    await _rebuildRecordsOfSet(setId, always: true);
  });

  /// Inside a superset the rest only starts once there is no exercise after
  /// this one left to move on to; between the members you go straight on. By
  /// what is still open, not by who is last: with a set more on the first
  /// exercise than on the second, that set got no rest at all.
  ///
  /// The two arms of one set go the same way: rest comes after the second.
  int _restFor(
    WorkoutDetail workout,
    WorkoutExerciseDetail exercise,
    WorkoutSetRow row,
    SetType setType,
  ) {
    if (row.isAttempt) return kAttemptRestSeconds;
    // A PR ladder rests between its warm-ups too, and longer as the bar gets
    // heavier. Recomputing from the reps reproduces exactly what the ladder
    // proposed, without storing a rest per set.
    if (setType == SetType.warmup) {
      return exercise.hasAttempt ? restForReps(row.reps ?? 1) : 0;
    }

    if (otherArmOpen(exercise, row)) return 0;

    final group = exercise.workoutExercise.supersetGroup;
    if (group != null) {
      final after = workout
          .supersetMembers(group)
          .skipWhile((m) => m.workoutExercise.id != exercise.workoutExercise.id)
          .skip(1);
      if (after.any((m) => m.openSets > 0)) return 0;
    }
    return exercise.workoutExercise.restSeconds;
  }

  /// The rest after [row], and the exercise it is for: the one that really
  /// comes next, also when this one is finished.
  RestAfter _restAfter(
    WorkoutDetail workout,
    WorkoutExerciseDetail exercise,
    WorkoutSetRow row,
  ) {
    final seconds = _restFor(
      workout,
      exercise,
      row,
      SetType.fromWire(row.setType),
    );
    final next = nextSetOf(workout, afterSetId: row.id);
    return RestAfter(
      setId: row.id,
      exerciseName: (next?.exercise ?? exercise).exercise.name,
      seconds: next == null ? 0 : seconds,
      heldSeconds: next == null ? seconds : 0,
    );
  }

  /// After a set or an exercise came in: the rest of the last set, if it was
  /// not counted because nothing was left to do.
  Future<void> _restForAdded() async {
    final workout = await _running();
    if (workout == null) return;
    final next = nextSetOf(workout);
    if (next == null) return;
    await ref
        .read(restTimerProvider.notifier)
        .resumeHeld(next.exercise.exercise.name);
  }

  /// After a set was taken back, left out or thrown away: no rest any more
  /// when it was the rest of that set, or when nothing is left to rest for.
  Future<void> _dropRest([Set<String> setIds = const {}]) async {
    final timer = ref.read(restTimerProvider.notifier);
    if (!timer.isPending) return;
    final workout = await _running();
    if (workout == null) return;
    if (timer.follows(setIds) || nextSetOf(workout) == null) {
      await timer.skip();
    }
  }

  Future<WorkoutDetail?> _running() async {
    final running = await _db.workoutsDao.getActiveWorkoutRow();
    return running == null
        ? null
        : _db.workoutsDao.getWorkoutDetail(running.id);
  }

  Future<void> _recalculate() async {
    final workout = await _db.workoutsDao.getActiveWorkoutRow();
    if (workout != null) {
      await _db.workoutsDao.recalculateTotals(workout.id);
    }
  }

  Future<void> finish(
    String workoutId, {
    required bool discardPending,
    String? notes,
  }) async {
    await _db.transaction(() async {
      await _db.workoutsDao.finishWorkout(
        workoutId,
        discardPending: discardPending,
        notes: notes,
      );
      // Whatever happened to the sets on the way, the session ends with the
      // records its sets hold.
      await _rebuildRecords(
        await _db.workoutsDao.exercisesOfWorkout(workoutId),
      );
    });
    await ref.read(restTimerProvider.notifier).skip();
    // Into Health Connect too, when you asked for that. It gives up after a
    // few seconds and never throws, so it cannot hold up the finish.
    await ref.read(healthSyncProvider.notifier).writeWorkouts();
  }

  Future<void> cancel(String workoutId) async {
    // Same single transaction as deleting from the history: children, records
    // and the routine stamp all go together.
    await _db.workoutsDao.deleteWorkoutCompletely(workoutId);
    await ref.read(restTimerProvider.notifier).skip();
  }

  /// Saves a finished session as a new routine.
  Future<String> saveAsRoutine(String workoutId, String name) async {
    final detail = await _db.workoutsDao.getWorkoutDetail(workoutId);
    if (detail == null) throw StateError('Workout $workoutId bestaat niet');

    return _db.routinesDao.createRoutine(
      RoutineDraft(
        name: name,
        exercises: detail.exercises
            .map(
              (e) => RoutineExerciseDraft(
                exerciseId: e.exercise.id,
                restSeconds: e.workoutExercise.restSeconds,
                supersetGroup: e.workoutExercise.supersetGroup,
                notes: e.workoutExercise.notes,
                sets: _routineSets(e),
              ),
            )
            .toList(),
      ),
    );
  }

  /// What a routine keeps of an exercise: not the warm-ups, and not an
  /// attempt at a record, which is no plan for next week. One where that was
  /// all there was gets an empty set.
  ///
  /// A routine is done with both hands (DECISIONS 49), so left and right are
  /// one set in it, and what one arm lifted is no target for two.
  static List<RoutineSetDraft> _routineSets(WorkoutExerciseDetail exercise) {
    final labels = labelsOf(exercise.sets);
    final pairs = <(int, int?)>{};
    final sets = [
      for (final (i, s) in exercise.sets.indexed)
        if (!s.isAttempt &&
            SetType.fromWire(s.setType) != SetType.warmup &&
            (s.side == null ||
                pairs.add((
                  labels[i].workingIndex ?? -1 - i,
                  labels[i].dropIndex,
                ))))
          RoutineSetDraft(
            setType: SetType.fromWire(s.setType),
            targetReps: s.reps,
            targetWeightKg: s.side == null ? s.weightKg : null,
            targetDurationSeconds: s.durationSeconds,
            targetDistanceM: s.distanceM,
          ),
    ];
    return sets.isEmpty && exercise.hasAttempt
        ? const [RoutineSetDraft()]
        : sets;
  }

  /// A plain-text summary for the system share sheet.
  Future<String> shareText(String workoutId) async {
    final detail = await _db.workoutsDao.getWorkoutDetail(workoutId);
    if (detail == null) return '';
    final formatters = ref.read(formattersProvider);
    final buffer = StringBuffer()
      ..writeln(detail.workout.name)
      ..writeln(
        '${detail.workout.durationSeconds ~/ 60} min - '
        '${formatters.volume(detail.workout.totalVolumeKg)} - '
        '${Formatters.amount(detail.workout.totalSets, 'set', 'sets')}',
      )
      ..writeln();

    for (final exercise in detail.exercises) {
      final stack = formatters.onPulley(exercise.pulley);
      buffer.writeln(
        exercise.pulley == 1
            ? exercise.exercise.name
            : '${exercise.exercise.name} '
                  '(${Formatters.pulleyName(exercise.pulley).toLowerCase()})',
      );
      var index = 1;
      for (final s in exercise.sets.where((s) => s.isCompleted)) {
        final marker = s.isAttempt
            ? 'PR'
            : SetType.fromWire(s.setType).marker ?? '${index++}';
        buffer.writeln(
          '  $marker  ${stack.setSummary(weightKg: s.weightKg, reps: s.reps, durationSeconds: s.durationSeconds, distanceM: s.distanceM, rpe: s.rpe)}',
        );
      }
      buffer.writeln();
    }
    return buffer.toString().trimRight();
  }
}
