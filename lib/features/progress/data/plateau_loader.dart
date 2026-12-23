import '../../../core/calc/plateau.dart';
import '../../../core/calc/recovery.dart';
import '../../../core/db/database.dart';
import 'recovery_loader.dart';

/// A stalled exercise, and what went on while it stood still.
class ExercisePlateau {
  const ExercisePlateau({
    required this.exercise,
    required this.plateau,
    required this.context,
  });

  final ExerciseRow exercise;
  final Plateau plateau;
  final PlateauContext context;
}

/// Every exercise in [sets] that has stalled as of [now], the longest first.
///
/// [sets] is every working set since [kPlateauLookback]. Everything else -
/// the nights, and the recovery estimate session by session - is read once
/// here, and only when something has stalled. Without [healthConnect], from
/// what you filled in yourself only, as for [loadRecoveryEstimates].
Future<List<ExercisePlateau>> findPlateaus(
  AppDatabase db,
  List<ProgressSet> sets, {
  required DateTime now,
  bool healthConnect = true,
}) async {
  // Only what had happened by [now]: asked about a moment in the past - the
  // start of a week, for the weekly review - a later session must not count.
  final byExercise = <String, List<ProgressSet>>{};
  for (final set in sets) {
    if (set.startedAt.isAfter(now)) continue;
    // Lighter on purpose: a deload is not a session without progress.
    if (set.isDeload) continue;
    byExercise.putIfAbsent(set.exerciseId, () => []).add(set);
  }

  final weight = await db.recordsDao.weightNearest(
    now,
    ownOnly: !healthConnect,
  );
  final found = <String, Plateau>{};
  for (final entry in byExercise.entries) {
    final measure = ProgressMeasure.forSets(entry.value);
    if (measure == null) continue;
    final plateau = detectPlateau(
      progressPoints(entry.value, measure, bodyWeightKg: weight?.value),
      measure: measure,
      now: now,
    );
    if (plateau != null) found[entry.key] = plateau;
  }
  if (found.isEmpty) return const [];

  final exercises = {
    for (final row in await db.exercisesDao.getByIds(found.keys))
      if (!row.isArchived) row.id: row,
  };
  if (exercises.isEmpty) return const [];

  // The same estimate the Herstel screen makes, kept session by session, so
  // "nog niet hersteld" here means what it meant there at the time.
  final since = now.subtract(kPlateauLookback);
  final nights = [
    for (final row in await db.recoveryDao.sleepSince(since))
      if (healthConnect || row.source == null) sleepNightOf(row),
  ];
  final history = recoveryHistory(
    muscleSessions(
      await db.workoutsDao.recoverySets(since: since),
      bodyWeightKg: weight?.value,
    ),
    checks: [
      for (final row in await db.recoveryDao.sorenessSince(since))
        ?sorenessCheckOf(row),
    ],
    nights: nights,
    drinks: [
      for (final row in await db.recoveryDao.drinksSince(since))
        drinkDayOf(row),
    ],
    vitals: [
      if (healthConnect)
        for (final row in await db.healthDao.vitalsSince(
          since.subtract(kVitalsBaselineWindow),
        ))
          vitalsDayOf(row),
    ],
    bodyWeightKg: weight?.value,
  );

  return [
    for (final MapEntry(key: id, value: plateau) in found.entries)
      if (exercises[id] case final exercise?)
        ExercisePlateau(
          exercise: exercise,
          plateau: plateau,
          context: plateauContext(
            plateau: plateau,
            exerciseId: id,
            primaryMuscle: exercise.primaryMuscle,
            sets: sets,
            now: now,
            nights: nights,
            history: history[exercise.primaryMuscle] ?? const [],
          ),
        ),
  ]..sort((a, b) => a.plateau.since.compareTo(b.plateau.since));
}

/// The stalled exercises as of [now], read once: for the coach, which asks
/// in the middle of a conversation and has no use for a stream.
Future<List<ExercisePlateau>> loadPlateaus(
  AppDatabase db, {
  DateTime? now,
  bool healthConnect = true,
}) async {
  final at = now ?? DateTime.now();
  return findPlateaus(
    db,
    await db.workoutsDao.progressSets(since: at.subtract(kPlateauLookback)),
    now: at,
    healthConnect: healthConnect,
  );
}

/// [item] as the coach is given it: in the chat's lookup and when an
/// exercise stalls (Geplande prompts).
Map<String, Object?> plateauForCoach(ExercisePlateau item, {DateTime? now}) {
  double one(double value) => (value * 10).round() / 10;
  Map<String, Object?> compared(Object? now, Object? before) => {
    'now': now,
    'before': ?before,
  };
  final since = item.plateau.since;
  return {
    'exercise': item.exercise.name,
    'muscle': item.exercise.primaryMuscle,
    'measured_in': switch (item.plateau.measure) {
      ProgressMeasure.oneRm => 'estimated_1rm_kg',
      ProgressMeasure.loadedOneRm => 'estimated_1rm_kg_including_body_weight',
      ProgressMeasure.reps => 'most_reps_in_a_set',
      ProgressMeasure.hold => 'longest_hold_seconds',
    },
    'since':
        '${since.year}-${since.month.toString().padLeft(2, '0')}-'
        '${since.day.toString().padLeft(2, '0')}',
    'weeks': item.plateau.weeksAt(now ?? DateTime.now()),
    'best': one(item.plateau.best),
    'latest': one(item.plateau.latest),
    'sessions_since': item.context.sessions,
    'sessions_per_week': one(item.context.sessionsPerWeek),
    'working_sets_per_session': one(item.context.setsPerSession),
    'typical_reps': ?item.context.typicalReps,
    'muscle_sets_per_week': compared(
      one(item.context.muscleSetsPerWeek),
      switch (item.context.muscleSetsPerWeekBefore) {
        final rate? => one(rate),
        null => null,
      },
    ),
    if (item.context.averageSleep case final sleep?)
      'sleep_minutes_per_night': compared(
        sleep.inMinutes,
        item.context.averageSleepBefore?.inMinutes,
      ),
    if (item.plateau.measure != ProgressMeasure.hold)
      'started_before_recovered': item.context.unrecovered,
  };
}
