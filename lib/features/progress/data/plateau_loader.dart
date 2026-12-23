import '../../../core/calc/plateau.dart';
import '../../../core/calc/progression.dart';
import '../../../core/calc/recovery.dart';
import '../../../core/calc/stall_advice.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/providers/core_providers.dart';
import 'recovery_loader.dart';

/// A stalled exercise, what went on while it stood still, and what FitLog
/// would change.
class ExercisePlateau {
  const ExercisePlateau({
    required this.exercise,
    required this.plateau,
    required this.context,
    required this.advice,
    this.step,
  });

  final ExerciseRow exercise;
  final Plateau plateau;
  final PlateauContext context;
  final StallAdvice advice;

  /// What you are doing about it already, or null.
  final StallStepRow? step;
}

/// A proposal you chose, as it stands now.
class ChosenStep {
  const ChosenStep({
    required this.row,
    required this.pulley,
    required this.measure,
    required this.trained,
    required this.bestAfter,
    required this.helped,
  });

  final StallStepRow row;

  /// The pulley the exercise is usually on: how its weights are said.
  final double pulley;
  final ProgressMeasure measure;

  /// Whether you did the exercise since.
  final bool trained;

  /// The best since, or null.
  final double? bestAfter;

  /// Its three weeks are over, and it helped.
  final bool helped;
}

/// Everything about standing still, at one moment.
class Stalls {
  const Stalls({
    this.plateaus = const [],
    this.steps = const {},
    this.muted = const {},
  });

  /// Stalled or dropping, the longest first; without the [muted] ones.
  final List<ExercisePlateau> plateaus;

  /// What you are trying, by exercise: also once it moves again.
  final Map<String, ChosenStep> steps;

  /// The exercises you said it is on purpose for.
  final Set<String> muted;
}

/// Every exercise in [sets] that has stalled as of [now], the longest first:
/// [findStalls] without the rest.
Future<List<ExercisePlateau>> findPlateaus(
  AppDatabase db,
  List<ProgressSet> sets, {
  required DateTime now,
  bool healthConnect = true,
}) async => (await findStalls(
  db,
  sets,
  now: now,
  healthConnect: healthConnect,
)).plateaus;

/// What stands still or drops in [sets] as of [now], and what you are doing
/// about it.
///
/// [sets] is every working set since [kPlateauLookback]. Everything else -
/// the nights, and the recovery estimate session by session - is read once
/// here, and only when something has stalled. Without [healthConnect], from
/// what you filled in yourself only, as for [loadRecoveryEstimates].
///
/// A deload, and a step back you chose, start the counting over. Not when
/// they came after [restartsUntil]: the weekly review asks what stood still
/// before the week and does not now, and starting over is not moving again.
Future<Stalls> findStalls(
  AppDatabase db,
  List<ProgressSet> sets, {
  required DateTime now,
  bool healthConnect = true,
  DateTime? restartsUntil,
}) async {
  final muted = await db.stallDao.muted();
  // Only what had happened by [now]: asked about a moment in the past - the
  // start of a week, for the weekly review - a later session must not count.
  final byExercise = <String, List<ProgressSet>>{};
  for (final set in sets) {
    if (set.startedAt.isAfter(now)) continue;
    // Lighter on purpose: a deload is not a session without progress.
    if (set.isDeload || muted.contains(set.exerciseId)) continue;
    byExercise.putIfAbsent(set.exerciseId, () => []).add(set);
  }

  final weight = await db.recordsDao.weightNearest(
    now,
    ownOnly: !healthConnect,
  );
  final last = restartsUntil ?? now;
  final deloads = [
    for (final row in await db.deloadDao.all())
      // A deload called off after a day changed nothing.
      if (row.until.difference(row.from) >= _kRealDeload &&
          !row.until.isAfter(last))
        row.until,
  ];
  final chosen = <String, List<StallStepRow>>{};
  for (final step in await db.stallDao.all()) {
    if (step.began.isAfter(now)) continue;
    chosen.putIfAbsent(step.exerciseId, () => []).add(step);
  }

  final found = <String, Plateau>{};
  final steps = <String, ChosenStep>{};
  for (final MapEntry(key: id, value: all) in byExercise.entries) {
    final mine = onOneMachine(all);
    final measure = ProgressMeasure.forSets(mine);
    if (measure == null) continue;
    final points = progressPoints(mine, measure, bodyWeightKg: weight?.value);
    final own = chosen[id] ?? const <StallStepRow>[];
    final plateau = detectPlateau(
      points,
      measure: measure,
      now: now,
      restarts: [
        ...deloads,
        for (final step in own)
          if ((step.what?.startsOver ?? false) && !step.began.isAfter(last))
            step.began,
      ],
    );
    if (plateau != null) found[id] = plateau;

    final step = own.lastOrNull;
    if (step == null || step.what == null) continue;
    final after = [
      for (final p in points)
        if (p.at.isAfter(step.began)) p.value,
    ];
    final best = after.isEmpty ? null : after.reduce((a, b) => a > b ? a : b);
    final over = step.isJustOverAt(now);
    if (!over && !step.isOnAt(now)) continue;
    // Higher than it was, or - where nothing started over - going forward
    // again in the work it does.
    final helped =
        best != null &&
        (best >= step.bestBefore * (1 + kProgressMargin) ||
            plateau == null &&
                !step.what!.startsOver &&
                after.length >= kPlateauSessions &&
                !deloads.any((d) => d.isAfter(step.began)));
    if (over && !helped) continue;
    steps[id] = ChosenStep(
      row: step,
      pulley: (await db.exercisesDao.getById(id))?.usualPulley ?? 1,
      measure: measure,
      trained: after.isNotEmpty,
      bestAfter: best,
      helped: over,
    );
  }
  if (found.isEmpty) return Stalls(steps: steps, muted: muted);

  final exercises = {
    for (final row in await db.exercisesDao.getByIds(found.keys))
      if (!row.isArchived) row.id: row,
  };
  if (exercises.isEmpty) return Stalls(steps: steps, muted: muted);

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

  final settings = await db.settingsDao.getSettings();
  final plateaus = <ExercisePlateau>[];
  for (final MapEntry(key: id, value: plateau) in found.entries) {
    final exercise = exercises[id];
    if (exercise == null) continue;
    final context = plateauContext(
      plateau: plateau,
      exerciseId: id,
      primaryMuscle: exercise.primaryMuscle,
      sets: sets,
      now: now,
      nights: nights,
      history: history[exercise.primaryMuscle] ?? const [],
    );
    final pulley = exercise.usualPulley;
    final advices = stallAdvices(
      plateau,
      context,
      stepKg:
          await db.workoutsDao.learnedStepFor(id, pulley: pulley) ??
          defaultWeightStep(
            ExerciseCategory.fromWire(exercise.category),
            platesKg: decodePlates(settings.availablePlatesKg),
            pounds: settings.unitWeight == WeightUnit.lb.wire,
            pulley: pulley,
          ),
    );
    plateaus.add(
      ExercisePlateau(
        exercise: exercise,
        plateau: plateau,
        context: context,
        advice: pickAdvice(advices, [
          for (final step in chosen[id] ?? const <StallStepRow>[])
            if (step.what case final kind?
                when !step.isOnAt(now) && _tried(step, plateau))
              kind,
        ]),
        step: switch (steps[id]) {
          final step? when !step.helped => step.row,
          _ => null,
        },
      ),
    );
  }
  return Stalls(
    plateaus: plateaus
      ..sort((a, b) => a.plateau.since.compareTo(b.plateau.since)),
    steps: steps,
    muted: muted,
  );
}

/// How long a deload has to last to be one.
const Duration _kRealDeload = Duration(days: 3);

/// Whether [step] was tried against this [plateau]: chosen in this stretch,
/// or the step back this stretch began with.
bool _tried(StallStepRow step, Plateau plateau) =>
    step.began.isAfter(plateau.since) ||
    (step.what?.startsOver ?? false) &&
        plateau.runStart.difference(step.began) < kStallStepFor;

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
  final falling = item.plateau.fallingSince;
  String day(DateTime at) =>
      '${at.year}-${at.month.toString().padLeft(2, '0')}-'
      '${at.day.toString().padLeft(2, '0')}';
  return {
    'exercise': item.exercise.name,
    'state': item.plateau.isFalling ? 'falling' : 'standing_still',
    'muscle': item.exercise.primaryMuscle,
    'measured_in': switch (item.plateau.measure) {
      ProgressMeasure.oneRm => 'estimated_1rm_kg',
      ProgressMeasure.loadedOneRm => 'estimated_1rm_kg_including_body_weight',
      ProgressMeasure.reps => 'most_reps_in_a_set',
      ProgressMeasure.hold => 'longest_hold_seconds',
    },
    'since': day(since),
    if (falling != null) 'falling_since': day(falling),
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
    'fitlog_proposes': {
      'kind': item.advice.kind.wire,
      if (item.advice.weightKg case final kg?) 'weight_kg': one(kg),
      'reps': ?item.advice.reps,
    },
    if (item.step case final step?)
      'trying_since': {'kind': step.kind, 'date': day(step.began)},
  };
}

/// The exercises that stood still at [from] and are really going forward by
/// [now], by id: a deload or a step back in between starts the counting over,
/// and is no progress.
Future<Set<String>> stillStalled(
  AppDatabase db, {
  required DateTime from,
  required DateTime now,
  bool healthConnect = true,
}) async {
  final stalls = await findStalls(
    db,
    await db.workoutsDao.progressSets(since: now.subtract(kPlateauLookback)),
    now: now,
    healthConnect: healthConnect,
    restartsUntil: from,
  );
  return {for (final p in stalls.plateaus) p.exercise.id};
}
