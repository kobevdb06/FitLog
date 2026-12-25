/// Estimates how long a muscle group is likely to need before it is ready
/// again, from what the user logged and nothing else.
///
/// The estimate is deliberately modest about what it knows. Food, stress, age
/// and illness all outweigh training volume, and none of them are in the
/// database. What is in the database is how hard this session was **compared
/// to your own recent sessions for that muscle**, which is the only
/// comparison that survives the differences between people - and, since the
/// user rates the session afterwards, how it felt. Around that come what the
/// user chose to keep track of: how sore they say they are, their nights,
/// their drinks, and what a watch reports through Health Connect.
///
/// Nothing here is advice. It is a reading of a logbook.
library;

import '../db/enums.dart';
import 'rpe.dart';

/// How much of a set's load a secondary muscle takes.
///
/// Shared with the muscle map on the summary screen so the two never disagree
/// about what a session worked.
const double kSecondaryMuscleShare = 0.4;

/// Sessions older than this do not inform the baseline.
const Duration kRecoveryHistoryWindow = Duration(days: 56);

/// An exercise the user has not done inside this window counts as
/// unaccustomed. Unfamiliar movements are the classic reason for being unable
/// to walk two days later.
const Duration kUnaccustomedWindow = Duration(days: 28);

/// How many earlier sessions a muscle needs before its baseline means
/// anything. Below this the estimate is marked provisional.
const int kSessionsForBaseline = 3;

/// The load ratio is clamped before it is applied: one enormous session should
/// stretch the estimate, not triple it.
const double kMinLoadRatio = 0.6;
const double kMaxLoadRatio = 1.5;

/// The RPE an ordinary hard working set sits at, and how much one point above
/// or below it moves the estimate.
///
/// Deliberately small. An RPE is one person's impression of one set, given
/// while out of breath; it deserves a nudge, not a verdict. Two full points
/// above a normal day - every set at 10 - stretches the estimate by a tenth,
/// which is about seven hours on a leg day of 72.
const double kNeutralRpe = 8;
const double kRpeHoursPerPoint = 0.05;

/// Added on top, in hours, for the three things that leave a muscle sorer than
/// its tonnage suggests.
const double kFailureBonusHours = 12;
const double kPrAttemptBonusHours = 12;
const double kUnaccustomedBonusHours = 12;

/// How much of an earlier session's unfinished recovery is carried into the
/// next one.
///
/// Train legs on Monday and again on Wednesday, and Monday was not done yet:
/// a day of it was still open. That day does not vanish because you trained
/// again, but it does not stack in full either - the two repairs overlap. Half
/// is a starting point, not a measurement.
const double kCarryoverShare = 0.5;

/// How long a muscle still needs at least, after you said it is stiff or
/// sore.
///
/// An answer is an observation and outranks the arithmetic: if the estimate
/// said ready and you say sore, you are not ready. Stiff is nearly there, sore
/// is a day off.
const Duration kStiffAtLeast = Duration(hours: 12);
const Duration kSoreAtLeast = Duration(hours: 24);

/// Before this, feeling fresh says nothing: muscle soreness usually arrives a
/// day after the session, not during the evening of it. An early "fresh" can
/// neither pull the estimate in nor teach the app that you recover fast.
const Duration kFreshMeansSomethingAfter = Duration(hours: 24);

/// How far your own pace may move the estimate for a muscle, either way.
const double kMinPersonalFactor = 0.75;
const double kMaxPersonalFactor = 1.5;

/// How many answers a muscle needs before the app believes a pattern in them,
/// and how many recent ones it listens to.
const int kChecksForPersonalFactor = 3;
const int kChecksRemembered = 8;

/// How much sleep counts as enough, in hours.
///
/// Below it recovery is measurably slower; above it the evidence that more
/// sleep speeds anything up is thin. So short nights stretch the estimate and
/// long ones do not shorten it.
const double kEnoughSleepHours = 7;

/// How much each hour short of [kEnoughSleepHours] stretches the estimate,
/// averaged over the nights after a session, and the most it ever adds.
///
/// Five hours a night for three nights takes a 72-hour estimate to about 81.
/// A starting point, not a measurement - like every other number here.
const double kSleepCostPerMissingHour = 0.06;
const double kMaxSleepFactor = 1.25;

/// How many nights after a session speak for it.
const int kNightsAfterSession = 3;

/// About ten grams of alcohol: a pint of pils, a glass of wine, a shot. A
/// strong Belgian beer is closer to two.
const double kGramsPerStandardDrink = 10;

/// Alcohol per kilo of body weight, in grams, below which no difference in
/// recovery was measured, and at which the effect found in the studies is
/// fully reached.
///
/// Half a gram per kilo after heavy training changed nothing measurable; one
/// gram left more strength lost in the days after; one and a half cut muscle
/// protein synthesis by roughly a quarter to a third. For someone of 75 kg the
/// threshold is three or four drinks, and the full effect about eleven.
const double kAlcoholNoEffectBelow = 0.5;
const double kAlcoholFullEffectAt = 1.5;

/// The most a day of drinking adds to a session's estimate.
const double kMaxAlcoholFactor = 1.2;

/// How many days before a session make up your usual HRV and resting heart
/// rate, and how many of them need a reading before "usual" means anything.
///
/// Your own usual, not a population norm: a resting heart rate of 48 is
/// ordinary for one person and a warning for the next.
const Duration kVitalsBaselineWindow = Duration(days: 28);
const int kVitalsForBaseline = 7;

/// How many mornings after a session speak for it, averaged: one bad reading
/// is noise, three in a row is the body saying something.
const int kVitalsDaysAfterSession = 3;

/// How far below your usual HRV the mornings after a session sit, as a
/// share of it.
///
/// Below the first figure nothing: HRV swings about a tenth from day to day
/// without anything being wrong. At the second the full effect.
const double kHrvDropNoEffect = 0.10;
const double kHrvDropFullEffect = 0.25;

/// How far above your usual resting heart rate those mornings sit, in beats
/// per minute. A few beats is an ordinary day; ten is a body still busy.
const double kRestingHrRiseNoEffect = 3;
const double kRestingHrRiseFullEffect = 10;

/// The most HRV and resting heart rate together add to a session's estimate.
///
/// They only ever stretch it. A good morning does not prove a muscle is
/// repaired - HRV reads the nervous system, not the quadriceps - but a bad
/// one is a fair sign that the body is not done yet.
const double kMaxVitalsFactor = 1.2;

/// A run or ride up to this long counts as an ordinary one; longer ones keep
/// the legs busy for longer.
const Duration kLongCardio = Duration(minutes: 60);

/// Which muscles a run or a ride tires.
///
/// Running takes the whole leg, and the calves take the landing; cycling is
/// mostly the front of the thigh and the glutes.
const Map<CardioKind, Set<String>> kCardioMuscles = {
  CardioKind.running: {'quadriceps', 'hamstrings', 'bilspieren', 'kuiten'},
  CardioKind.cycling: {'quadriceps', 'bilspieren'},
  CardioKind.crosstrainer: {'quadriceps', 'bilspieren'},
  CardioKind.rowing: {'quadriceps', 'bilspieren', 'bovenrug', 'lats'},
  CardioKind.stairs: {'quadriceps', 'bilspieren', 'kuiten'},
};

/// The estimate never leaves this range, whatever the arithmetic says.
const double kMinRecoveryHours = 24;
const double kMaxRecoveryHours = 96;

/// The latest an answer about a muscle still says something about the
/// session before it. Not the 96 hours of the table: still sore at 100
/// hours is exactly the slow recovery the app should learn from. But a week
/// on, the next session of that muscle is usually due, and soreness then
/// comes from something else (DECISIONS 271).
const Duration kLatestAnswerFor = Duration(days: 7);

/// Stands in when the user has never logged a body weight, so that
/// bodyweight work still counts for something.
const double kAssumedBodyWeightKg = 75;

/// Roughly how long each muscle group takes after an ordinary session.
///
/// Big muscles that move the whole body take longer than the small ones people
/// train several times a week. These are starting points that the load ratio
/// and the user's own rating then move; they are not claims about physiology.
const Map<String, double> kBaseRecoveryHours = {
  'quadriceps': 72,
  'hamstrings': 72,
  'bilspieren': 72,
  'onderrug': 72,
  'borst': 60,
  'lats': 60,
  'bovenrug': 60,
  'schouders': 48,
  'trapezius': 48,
  'adductoren': 48,
  'abductoren': 48,
  'nek': 36,
  'biceps': 36,
  'triceps': 36,
  'kuiten': 36,
  'buik': 36,
  'onderarmen': 36,
};

/// Used for a muscle name the table does not know, which can only come from an
/// exercise the user made themselves.
const double kDefaultBaseRecoveryHours = 48;

double baseRecoveryHours(String muscle) =>
    kBaseRecoveryHours[muscle] ?? kDefaultBaseRecoveryHours;

/// Reads the JSON array of muscle names stored on an exercise row.
///
/// Deliberately not `jsonDecode`: the column is written by the app and never
/// holds anything but a flat list of strings, and this runs over every set of
/// every session in the window.
List<String> decodeMuscleList(String raw) {
  final trimmed = raw.trim();
  if (trimmed.length < 2) return const [];
  return trimmed
      .substring(1, trimmed.length - 1)
      .split(',')
      .map((s) => s.trim().replaceAll('"', ''))
      .where((s) => s.isNotEmpty)
      .toList();
}

/// One night, as far as the estimate is concerned: when it ended and how
/// long it was.
///
/// Only the length. Watches that report light, REM and deep sleep estimate
/// those stages poorly compared with a sleep lab; they are kept and shown, but
/// an estimate that leaned on them would lean on a guess about a guess.
class SleepNight {
  const SleepNight({required this.wokeAt, required this.duration});

  final DateTime wokeAt;
  final Duration duration;
}

/// What the nights after a session do to its recovery: nothing when they were
/// long enough, a stretch when they were short.
double sleepFactor(Iterable<SleepNight> nights) {
  final list = nights.toList();
  if (list.isEmpty) return 1;
  final hours =
      list.fold<int>(0, (sum, n) => sum + n.duration.inMinutes) /
      60 /
      list.length;
  if (hours >= kEnoughSleepHours) return 1;
  return (1 + (kEnoughSleepHours - hours) * kSleepCostPerMissingHour).clamp(
    1.0,
    kMaxSleepFactor,
  );
}

/// How much was drunk on one day, in standard drinks.
class DrinkDay {
  const DrinkDay({required this.day, required this.drinks});

  final DateTime day;
  final int drinks;
}

/// What drinking on the day of a session does to its recovery: nothing below
/// the threshold for your weight, rising to [kMaxAlcoholFactor] at the amount
/// the studies found a clear effect at.
double alcoholFactor(int drinks, {double? bodyWeightKg}) {
  if (drinks <= 0) return 1;
  final body = bodyWeightKg ?? kAssumedBodyWeightKg;
  final perKg = drinks * kGramsPerStandardDrink / body;
  if (perKg <= kAlcoholNoEffectBelow) return 1;
  final share =
      ((perKg - kAlcoholNoEffectBelow) /
              (kAlcoholFullEffectAt - kAlcoholNoEffectBelow))
          .clamp(0.0, 1.0);
  return 1 + share * (kMaxAlcoholFactor - 1);
}

/// One day's HRV and resting heart rate, as a watch reported them.
class VitalsDay {
  const VitalsDay({required this.day, this.hrvMs, this.restingHr});

  /// Midnight at the start of the day.
  final DateTime day;

  /// RMSSD in milliseconds.
  final double? hrvMs;

  /// Beats per minute.
  final double? restingHr;
}

/// What the mornings after a session said, against your usual.
class VitalsEffect {
  const VitalsEffect({this.factor = 1, this.hrvDrop, this.restingHrRise});

  /// What they do to the session's recovery: 1 or more.
  final double factor;

  /// How far HRV sat below your usual, as a share of it; negative when it
  /// sat above. Null without a usual or without mornings to compare.
  final double? hrvDrop;

  /// How far the resting heart rate sat above your usual, in beats per
  /// minute. Null likewise.
  final double? restingHrRise;
}

/// Compares the mornings after [trainedAt] with the four weeks before it.
///
/// The days that count start the day after the session and end at [until]:
/// the next session of the muscle, whose own mornings they then are.
VitalsEffect vitalsEffect(
  DateTime trainedAt,
  Iterable<VitalsDay> days, {
  DateTime? until,
}) {
  final sessionDay = DateTime(trainedAt.year, trainedAt.month, trainedAt.day);
  final from = DateTime(
    sessionDay.year,
    sessionDay.month,
    sessionDay.day - kVitalsBaselineWindow.inDays,
  );
  final end =
      until ??
      trainedAt.add(Duration(minutes: (kMaxRecoveryHours * 60).round()));

  final ordered = days.toList()..sort((a, b) => a.day.compareTo(b.day));
  final before = [
    for (final day in ordered)
      if (!day.day.isBefore(from) && day.day.isBefore(sessionDay)) day,
  ];
  final after = [
    for (final day in ordered)
      if (day.day.isAfter(sessionDay) && !day.day.isAfter(end)) day,
  ].take(kVitalsDaysAfterSession).toList();
  if (after.isEmpty) return const VitalsEffect();

  double? compare(
    double? Function(VitalsDay) read,
    double Function(double, double) diff,
  ) {
    final usual = [for (final d in before) ?read(d)];
    final now = [for (final d in after) ?read(d)];
    if (usual.length < kVitalsForBaseline || now.isEmpty) return null;
    final baseline = _median(usual);
    if (baseline <= 0) return null;
    final mean = now.fold<double>(0, (sum, v) => sum + v) / now.length;
    return diff(mean, baseline);
  }

  final hrvDrop = compare((d) => d.hrvMs, (mean, usual) => 1 - mean / usual);
  final rise = compare((d) => d.restingHr, (mean, usual) => mean - usual);

  double share(double? value, double none, double full) =>
      value == null ? 0 : ((value - none) / (full - none)).clamp(0.0, 1.0);
  final worst = [
    share(hrvDrop, kHrvDropNoEffect, kHrvDropFullEffect),
    share(rise, kRestingHrRiseNoEffect, kRestingHrRiseFullEffect),
  ].reduce((a, b) => a > b ? a : b);

  return VitalsEffect(
    factor: 1 + worst * (kMaxVitalsFactor - 1),
    hrvDrop: hrvDrop,
    restingHrRise: rise,
  );
}

/// A run or a ride another app recorded.
class CardioSession {
  const CardioSession({
    required this.start,
    required this.end,
    required this.kind,
  });

  final DateTime start;
  final DateTime end;
  final CardioKind kind;

  Duration get duration => end.difference(start);
}

/// How long the muscles a run or ride tired need at least, counted from its
/// end.
///
/// A floor, like "stiff" and "sore": it does not add to a leg day, it keeps
/// the estimate from saying ready the morning after a long run. Starting
/// points, not measurements - a run is lighter on the muscles than a squat
/// session, a ride lighter still.
Duration cardioAtLeast(CardioSession session) {
  final long = session.duration > kLongCardio;
  return switch (session.kind) {
    // No landing in any of the others.
    CardioKind.running || CardioKind.stairs => Duration(hours: long ? 36 : 24),
    CardioKind.cycling ||
    CardioKind.crosstrainer ||
    CardioKind.rowing => Duration(hours: long ? 24 : 12),
  };
}

/// One answer to "how does this muscle feel?".
class SorenessCheck {
  const SorenessCheck({
    required this.muscle,
    required this.at,
    required this.level,
  });

  final String muscle;
  final DateTime at;
  final SorenessLevel level;
}

/// One completed working set, with everything the estimate needs about the
/// session and the exercise it belongs to.
class RecoverySet {
  const RecoverySet({
    required this.workoutId,
    required this.startedAt,
    required this.exerciseId,
    required this.primaryMuscle,
    required this.secondaryMuscles,
    required this.category,
    required this.setType,
    required this.isPrAttempt,
    required this.effort,
    this.weightKg,
    this.reps,
    this.rpe,
    this.exerciseName = '',
  });

  final String workoutId;
  final DateTime startedAt;
  final String exerciseId;

  /// What it is called: how much of the body a bodyweight movement lifts
  /// goes by it ([bodyweightShare]).
  final String exerciseName;
  final String primaryMuscle;
  final List<String> secondaryMuscles;
  final ExerciseCategory category;
  final SetType setType;
  final bool isPrAttempt;
  final PerceivedEffort? effort;
  final double? weightKg;
  final int? reps;

  /// How hard this set felt, 1 to 10, when the user is keeping track of that.
  final double? rpe;
}

/// What one muscle got out of one session.
class MuscleSession {
  const MuscleSession({
    required this.muscle,
    required this.workoutId,
    required this.at,
    required this.loadKg,
    required this.exerciseIds,
    required this.hadFailureSets,
    required this.wasPrAttempt,
    required this.effort,
    this.averageRpe,
  });

  final String muscle;
  final String workoutId;
  final DateTime at;

  /// Volume in kilograms, with secondary muscles taking their share.
  final double loadKg;

  /// Which exercises hit this muscle, for the unaccustomed check.
  final Set<String> exerciseIds;

  final bool hadFailureSets;
  final bool wasPrAttempt;
  final PerceivedEffort? effort;

  /// The RPE of this muscle's sets in this session, weighted by how much load
  /// each of them put on it, or null when none were scored.
  ///
  /// Weighted rather than averaged flat: a heavy set at 9 says more about what
  /// the muscle went through than a light one at 6 does.
  final double? averageRpe;
}

/// One muscle's estimate, as of [RecoveryEstimate.trainedAt].
class RecoveryEstimate {
  const RecoveryEstimate({
    required this.muscle,
    required this.workoutId,
    required this.trainedAt,
    required this.recovery,
    required this.loadRatio,
    required this.provisional,
    this.carryover = Duration.zero,
    this.personalFactor = 1,
    this.check,
    this.checkedAt,
    this.sleepFactor = 1,
    this.averageSleep,
    this.alcoholFactor = 1,
    this.drinks = 0,
    this.vitalsFactor = 1,
    this.hrvDrop,
    this.restingHrRise,
    this.cardio,
  });

  final String muscle;

  /// The session this estimate came out of - the last one to train the muscle.
  final String workoutId;

  final DateTime trainedAt;
  final Duration recovery;

  /// This session's load against the muscle's own recent baseline. 1.0 is an
  /// ordinary day for that muscle.
  final double loadRatio;

  /// True while the muscle has too little history for the baseline to mean
  /// anything, so the estimate is the starting point and little more.
  final bool provisional;

  /// What an earlier session still owed when this one started, already
  /// included in [recovery]. Zero when the muscle had fully recovered.
  final Duration carryover;

  /// How much faster or slower than the table this muscle recovers for you,
  /// learned from what you said about it before. 1 until there is enough to
  /// go on.
  final double personalFactor;

  /// What you said about this muscle since it was last trained, if anything,
  /// and when. Already applied to [recovery].
  final SorenessLevel? check;
  final DateTime? checkedAt;

  /// What the nights since this session did to [recovery]: 1 when they were
  /// long enough or not filled in, more when they were short.
  final double sleepFactor;

  /// How long those nights were on average, when any were filled in.
  final Duration? averageSleep;

  /// What drinking on the day of this session did to [recovery], and how
  /// much it was.
  final double alcoholFactor;
  final int drinks;

  /// What HRV and resting heart rate in the mornings after this session said,
  /// against your usual: 1 when they were ordinary or not there.
  ///
  /// Not on top of [sleepFactor]: a short night shows up in the next
  /// morning's HRV, and counting both would count that night twice. Only the
  /// larger of the two went into [recovery].
  final double vitalsFactor;

  /// How far HRV sat below your usual, as a share, and how far the resting
  /// heart rate sat above it, in beats per minute - when there was a usual to
  /// compare with.
  final double? hrvDrop;
  final double? restingHrRise;

  /// The run or ride since this session that holds the muscle back longer
  /// than the estimate would, if there was one.
  final CardioSession? cardio;

  DateTime get readyAt => trainedAt.add(recovery);

  bool isReadyAt(DateTime now) => !now.isBefore(readyAt);

  Duration remainingAt(DateTime now) {
    final left = readyAt.difference(now);
    return left.isNegative ? Duration.zero : left;
  }

  /// How far along the recovery is, 0 to 1.
  double progressAt(DateTime now) {
    if (recovery.inSeconds <= 0) return 1;
    final done = now.difference(trainedAt).inSeconds / recovery.inSeconds;
    return done.clamp(0.0, 1.0);
  }

  /// The same estimate, made ready at [readyAt] instead, with what moved it.
  RecoveryEstimate _movedTo(
    DateTime readyAt, {
    SorenessCheck? check,
    CardioSession? cardio,
  }) => RecoveryEstimate(
    muscle: muscle,
    workoutId: workoutId,
    trainedAt: trainedAt,
    recovery: readyAt.difference(trainedAt),
    loadRatio: loadRatio,
    provisional: provisional,
    carryover: carryover,
    personalFactor: personalFactor,
    check: check?.level ?? this.check,
    checkedAt: check?.at ?? checkedAt,
    sleepFactor: sleepFactor,
    averageSleep: averageSleep,
    alcoholFactor: alcoholFactor,
    drinks: drinks,
    vitalsFactor: vitalsFactor,
    hrvDrop: hrvDrop,
    restingHrRise: restingHrRise,
    cardio: cardio ?? this.cardio,
  );
}

/// How much of the body a bodyweight movement lifts, by its name - in the
/// catalogue's English or your own Dutch - and otherwise by the muscle.
///
/// A push-up counted the whole body each rep, as much as a squat with that
/// on the bar. In a push-up you move about two thirds of it, and as the load
/// is held against your own usual per muscle, a session of push-ups read as
/// more than twice one of bench presses (DECISIONS 270). Rough shares, from
/// what is measured under hands and feet; a movement not named here keeps
/// the whole body, as before.
double bodyweightShare(String name, String primaryMuscle) {
  final n = name.toLowerCase();
  bool has(List<String> words) => words.any(n.contains);

  if (has(['push-up', 'push up', 'pushup', 'opdruk'])) return 0.65;
  if (has(['bench dip'])) return 0.6;
  if (has([
    'squat',
    'lunge',
    'step-up',
    'step up',
    'pistol',
    'hurk',
    'uitval',
  ])) {
    return 0.8;
  }
  // A row as a word: "narrow" or "throw" is something else.
  if (RegExp(r'\brows?\b').hasMatch(n) || n.contains('roei')) return 0.6;
  if (has(['bridge', 'hip thrust', 'hip raise', 'brug'])) return 0.5;
  if (has([
    'pull-up',
    'pull up',
    'pullup',
    'chin-up',
    'chin up',
    'chinup',
    'muscle-up',
    'optrek',
    'dip',
    'calf',
    'kuit',
  ])) {
    return n.contains('dip') ? 0.95 : 1.0;
  }
  if (primaryMuscle == 'buik') return 0.35;
  return 1.0;
}

/// How much of you one repetition of a bodyweight movement lifts, in kilos:
/// the share of [bodyWeightKg] that goes with it, or of an assumed weight
/// when you never logged one.
double bodyLoadKg(String name, String primaryMuscle, {double? bodyWeightKg}) =>
    (bodyWeightKg ?? kAssumedBodyWeightKg) *
    bodyweightShare(name, primaryMuscle);

/// The load one set puts on the muscles it works.
///
/// Bodyweight movements carry no weight in the log but plainly train the
/// muscle, so the share of the user's own body weight the movement lifts
/// stands in ([bodyweightShare]); on an assisted machine the logged weight
/// is what is taken off instead of added.
double setLoadKg(RecoverySet set, {double? bodyWeightKg}) {
  final reps = set.reps;
  if (!set.category.hasReps || reps == null || reps <= 0) return 0;

  final logged = set.weightKg ?? 0;
  final body =
      (bodyWeightKg ?? kAssumedBodyWeightKg) *
      (set.category == ExerciseCategory.bodyweight ||
              set.category == ExerciseCategory.assistedBodyweight
          ? bodyweightShare(set.exerciseName, set.primaryMuscle)
          : 1);

  final perRep = switch (set.category) {
    ExerciseCategory.bodyweight => body + logged,
    ExerciseCategory.assistedBodyweight => (body - logged).clamp(0.0, body),
    _ => logged,
  };
  return perRep * reps;
}

/// Groups completed sets into one entry per muscle per session.
///
/// Sets that carry no load at all - cardio, a duration hold, a rep count
/// without a weight on a machine - are left out rather than counted as zero: a
/// muscle that got nothing measurable should have no estimate, not a short
/// one.
List<MuscleSession> muscleSessions(
  Iterable<RecoverySet> sets, {
  double? bodyWeightKg,
}) {
  final byKey = <String, _Accumulator>{};

  for (final set in sets) {
    if (set.setType == SetType.warmup) continue;
    final load = setLoadKg(set, bodyWeightKg: bodyWeightKg);
    if (load <= 0) continue;

    void add(String muscle, double share) {
      if (muscle.isEmpty) return;
      byKey
          .putIfAbsent(
            '${set.workoutId}\u0000$muscle',
            () => _Accumulator(
              muscle: muscle,
              workoutId: set.workoutId,
              at: set.startedAt,
              effort: set.effort,
            ),
          )
          .add(
            load: load * share,
            exerciseId: set.exerciseId,
            failure: set.setType == SetType.failure,
            prAttempt: set.isPrAttempt,
            rpe: set.rpe,
          );
    }

    add(set.primaryMuscle, 1);
    for (final secondary in set.secondaryMuscles) {
      add(secondary, kSecondaryMuscleShare);
    }
  }

  final sessions = byKey.values.map((a) => a.build()).toList()
    ..sort((a, b) => a.at.compareTo(b.at));
  return sessions;
}

/// The recovery time for one session of one muscle.
///
/// [baselineLoadKg] is what that muscle usually gets; null or zero means there
/// is nothing to compare against yet, and the ratio falls back to 1.
Duration recoveryDuration({
  required String muscle,
  required double loadKg,
  required double? baselineLoadKg,
  required bool hadFailureSets,
  required bool wasPrAttempt,
  required bool unaccustomed,
  required PerceivedEffort? effort,
  double? averageRpe,
}) {
  final ratio = (baselineLoadKg == null || baselineLoadKg <= 0)
      ? 1.0
      : loadKg / baselineLoadKg;

  var hours =
      baseRecoveryHours(muscle) * ratio.clamp(kMinLoadRatio, kMaxLoadRatio);

  // Both the RPE and the rating you give the session afterwards answer the
  // same question - how hard was that - so they are not applied on top of one
  // another. The RPE wins where there is one: it is per set and per muscle,
  // while the rating covers a whole evening in which the legs may have been
  // brutal and the arms an afterthought.
  hours *= averageRpe != null
      ? 1 + (averageRpe - kNeutralRpe) * kRpeHoursPerPoint
      : effort?.recoveryFactor ?? 1.0;

  if (hadFailureSets) hours += kFailureBonusHours;
  if (wasPrAttempt) hours += kPrAttemptBonusHours;
  if (unaccustomed) hours += kUnaccustomedBonusHours;

  final clamped = hours.clamp(kMinRecoveryHours, kMaxRecoveryHours);
  return Duration(minutes: (clamped * 60).round());
}

/// Every session of every muscle as the estimate saw it, oldest first per
/// muscle: what an earlier session still owed when it began is in its
/// [RecoveryEstimate.carryover].
///
/// What was said or run after the newest session only moves that one, so it
/// is not in here; [estimateRecovery] adds it.
Map<String, List<RecoveryEstimate>> recoveryHistory(
  List<MuscleSession> sessions, {
  Iterable<SorenessCheck> checks = const [],
  Iterable<SleepNight> nights = const [],
  Iterable<DrinkDay> drinks = const [],
  Iterable<VitalsDay> vitals = const [],
  double? bodyWeightKg,
}) {
  final slept = nights.toList()..sort((a, b) => a.wokeAt.compareTo(b.wokeAt));
  final drank = drinks.toList();
  final readings = vitals.toList()..sort((a, b) => a.day.compareTo(b.day));
  final byMuscle = <String, List<MuscleSession>>{};
  for (final session in sessions) {
    byMuscle.putIfAbsent(session.muscle, () => []).add(session);
  }
  final said = _checksByMuscle(checks);

  return {
    for (final entry in byMuscle.entries)
      entry.key: () {
        final ordered = entry.value.toList()
          ..sort((a, b) => a.at.compareTo(b.at));

        // First what the table would say, then what your own answers say
        // about the table, then the table again with that correction in it.
        final plain = _chain(
          ordered,
          factor: 1,
          nights: slept,
          drinks: drank,
          vitals: readings,
          bodyWeightKg: bodyWeightKg,
        );
        final factor = _personalFactor(plain, said[entry.key] ?? const []);
        return factor == 1
            ? plain
            : _chain(
                ordered,
                factor: factor,
                nights: slept,
                drinks: drank,
                vitals: readings,
                bodyWeightKg: bodyWeightKg,
              );
      }(),
  };
}

/// What the user said, per muscle, oldest first.
Map<String, List<SorenessCheck>> _checksByMuscle(
  Iterable<SorenessCheck> checks,
) {
  final byMuscle = <String, List<SorenessCheck>>{};
  for (final check in checks) {
    byMuscle.putIfAbsent(check.muscle, () => []).add(check);
  }
  for (final list in byMuscle.values) {
    list.sort((a, b) => a.at.compareTo(b.at));
  }
  return byMuscle;
}

/// One estimate per muscle, based on the most recent session for each.
///
/// [sessions] is everything inside [kRecoveryHistoryWindow]; the earlier
/// sessions are what the latest one is measured against. [checks] is what the
/// user said about how their muscles felt over the same stretch.
List<RecoveryEstimate> estimateRecovery(
  List<MuscleSession> sessions, {
  Iterable<SorenessCheck> checks = const [],
  Iterable<SleepNight> nights = const [],
  Iterable<DrinkDay> drinks = const [],
  Iterable<VitalsDay> vitals = const [],
  Iterable<CardioSession> cardio = const [],
  double? bodyWeightKg,
}) {
  final moved = cardio.toList()..sort((a, b) => a.end.compareTo(b.end));
  final checksByMuscle = _checksByMuscle(checks);
  final history = recoveryHistory(
    sessions,
    checks: checks,
    nights: nights,
    drinks: drinks,
    vitals: vitals,
    bodyWeightKg: bodyWeightKg,
  );

  final estimates = <RecoveryEstimate>[];
  for (final entry in history.entries) {
    final chain = entry.value;
    final said = checksByMuscle[entry.key] ?? const <SorenessCheck>[];

    // Then what happened since, in the order it happened: a run floors the
    // estimate, what you said about the muscle outranks everything before
    // it, and a run after that answer floors it again.
    final latest = chain.last;
    final newest = _newestCheck(latest, said);
    final runs = [
      for (final session in moved)
        if (session.start.isAfter(latest.trainedAt) &&
            (kCardioMuscles[session.kind]?.contains(entry.key) ?? false))
          session,
    ];
    var estimate = _withCardio(latest, [
      for (final run in runs)
        if (newest == null || !run.end.isAfter(newest.at)) run,
    ]);
    if (newest != null) {
      estimate = _withCheck(estimate, newest);
      estimate = _withCardio(estimate, [
        for (final run in runs)
          if (run.end.isAfter(newest.at)) run,
      ]);
    }
    estimates.add(estimate);
  }

  estimates.sort((a, b) => b.readyAt.compareTo(a.readyAt));
  return estimates;
}

/// Every session of one muscle in turn, each inheriting what the one before
/// it had not finished.
///
/// Every session, not only the last one: looking at the newest session alone
/// forgot that Monday was still open on Wednesday.
List<RecoveryEstimate> _chain(
  List<MuscleSession> ordered, {
  required double factor,
  List<SleepNight> nights = const [],
  List<DrinkDay> drinks = const [],
  List<VitalsDay> vitals = const [],
  double? bodyWeightKg,
}) {
  final chain = <RecoveryEstimate>[];
  final floor = Duration(minutes: (kMinRecoveryHours * 60).round());
  final ceiling = Duration(minutes: (kMaxRecoveryHours * 60).round());

  for (var i = 0; i < ordered.length; i++) {
    final session = ordered[i];
    final earlier = ordered.sublist(0, i);

    final baseline = earlier.isEmpty
        ? null
        : _median(earlier.map((s) => s.loadKg).toList());

    final table = recoveryDuration(
      muscle: session.muscle,
      loadKg: session.loadKg,
      baselineLoadKg: baseline,
      hadFailureSets: session.hadFailureSets,
      wasPrAttempt: session.wasPrAttempt,
      unaccustomed: _isUnaccustomed(session, earlier),
      effort: session.effort,
      averageRpe: session.averageRpe,
    );

    // The nights that followed, up to the next session or as long as any
    // session could keep a muscle busy.
    final until = i + 1 < ordered.length
        ? ordered[i + 1].at
        : session.at.add(Duration(minutes: (kMaxRecoveryHours * 60).round()));
    final after = [
      for (final night in nights)
        if (night.wokeAt.isAfter(session.at) && !night.wokeAt.isAfter(until))
          night,
    ].take(kNightsAfterSession).toList();
    final sleep = sleepFactor(after);

    // Drinking on the day you trained: that day, and not the one before.
    var drunk = 0;
    for (final day in drinks) {
      if (day.day.year == session.at.year &&
          day.day.month == session.at.month &&
          day.day.day == session.at.day) {
        drunk += day.drinks;
      }
    }
    final alcohol = alcoholFactor(drunk, bodyWeightKg: bodyWeightKg);

    // What the watch said about the mornings after. Short nights and a low
    // HRV are largely the same news, so the larger of the two counts.
    final body = vitalsEffect(session.at, vitals, until: until);
    final rest = body.factor > sleep ? body.factor : sleep;

    // Your own pace and your nights, kept inside the same range as
    // everything else.
    var own = Duration(
      minutes: (table.inMinutes * factor * rest * alcohol).round(),
    );
    if (own < floor) own = floor;
    if (own > ceiling) own = ceiling;

    final open = chain.isEmpty
        ? Duration.zero
        : chain.last.remainingAt(session.at);
    final carried = Duration(
      minutes: (open.inMinutes * kCarryoverShare).round(),
    );
    final total = own + carried > ceiling ? ceiling : own + carried;

    chain.add(
      RecoveryEstimate(
        muscle: session.muscle,
        workoutId: session.workoutId,
        trainedAt: session.at,
        recovery: total,
        loadRatio: baseline == null || baseline <= 0
            ? 1
            : session.loadKg / baseline,
        provisional: earlier.length < kSessionsForBaseline,
        // What actually made it in, after the ceiling.
        carryover: total - own,
        personalFactor: factor,
        sleepFactor: sleep,
        alcoholFactor: alcohol,
        drinks: drunk,
        vitalsFactor: body.factor,
        hrvDrop: body.hrvDrop,
        restingHrRise: body.restingHrRise,
        averageSleep: after.isEmpty
            ? null
            : Duration(
                minutes:
                    after.fold<int>(
                      0,
                      (sum, n) => sum + n.duration.inMinutes,
                    ) ~/
                    after.length,
              ),
      ),
    );
  }
  return chain;
}

/// How your answers compare with what the table predicted, per muscle.
///
/// Each answer is matched with the session before it and read only in the
/// direction it can actually tell something:
///
/// - after the predicted moment, "fresh" confirms it; "stiff" or "sore" say
///   it was too short, by at least as long as that answer implies;
/// - before it, "stiff" or "sore" is what the table expected and says
///   nothing; "fresh" says you were quicker - but only a day in, because
///   everyone feels fresh the evening of a session.
///
/// The middle of the recent answers, kept within bounds, and only once there
/// are a few: one bad night should not rewrite how the app sees your legs.
double _personalFactor(List<RecoveryEstimate> plain, List<SorenessCheck> said) {
  final ratios = <double>[];
  for (final check in said) {
    RecoveryEstimate? session;
    for (final estimate in plain) {
      if (estimate.trainedAt.isAfter(check.at)) break;
      session = estimate;
    }
    if (session == null) continue;

    final predicted = session.recovery.inMinutes / 60;
    if (predicted <= 0) continue;
    final elapsed = check.at.difference(session.trainedAt).inMinutes / 60;
    // A week on, it is no longer that session: "pijnlijk" twenty days after
    // the last leg day was taken for a recovery seven times as slow as the
    // table (DECISIONS 271).
    if (elapsed > kLatestAnswerFor.inMinutes / 60) continue;
    final ready = elapsed >= predicted;

    final ratio = switch (check.level) {
      SorenessLevel.fresh =>
        ready
            ? 1.0
            : elapsed * 60 >= kFreshMeansSomethingAfter.inMinutes
            ? elapsed / predicted
            : null,
      SorenessLevel.stiff =>
        ready ? (elapsed + kStiffAtLeast.inMinutes / 60) / predicted : null,
      SorenessLevel.sore =>
        ready ? (elapsed + kSoreAtLeast.inMinutes / 60) / predicted : null,
    };
    if (ratio != null) ratios.add(ratio);
  }

  final recent = ratios.length > kChecksRemembered
      ? ratios.sublist(ratios.length - kChecksRemembered)
      : ratios;
  if (recent.length < kChecksForPersonalFactor) return 1;
  return _median(recent).clamp(kMinPersonalFactor, kMaxPersonalFactor);
}

/// The newest answer since the muscle was last trained, applied on top.
///
/// An observation outranks the arithmetic, in both directions: said sore, it
/// is not ready for another day whatever the table thinks; said fresh a day
/// or more after the session, it is ready now.
RecoveryEstimate _withCheck(RecoveryEstimate latest, SorenessCheck newest) {
  var readyAt = latest.readyAt;
  switch (newest.level) {
    case SorenessLevel.fresh:
      final earliest = latest.trainedAt.add(kFreshMeansSomethingAfter);
      final candidate = newest.at.isBefore(earliest) ? earliest : newest.at;
      if (candidate.isBefore(readyAt)) readyAt = candidate;
    case SorenessLevel.stiff:
      final atLeast = newest.at.add(kStiffAtLeast);
      if (atLeast.isAfter(readyAt)) readyAt = atLeast;
    case SorenessLevel.sore:
      final atLeast = newest.at.add(kSoreAtLeast);
      if (atLeast.isAfter(readyAt)) readyAt = atLeast;
  }

  return latest._movedTo(readyAt, check: newest);
}

/// The newest answer about the muscle since it was last trained.
SorenessCheck? _newestCheck(RecoveryEstimate latest, List<SorenessCheck> said) {
  SorenessCheck? newest;
  for (final check in said) {
    if (check.at.isAfter(latest.trainedAt)) newest = check;
  }
  return newest;
}

/// Runs and rides since the session, each keeping the muscles it tired from
/// being ready before [cardioAtLeast] has passed.
///
/// Only ever later: a short jog does not make a leg day any shorter.
RecoveryEstimate _withCardio(
  RecoveryEstimate latest,
  List<CardioSession> runs,
) {
  var estimate = latest;
  for (final run in runs) {
    final atLeast = run.end.add(cardioAtLeast(run));
    if (atLeast.isAfter(estimate.readyAt)) {
      estimate = estimate._movedTo(atLeast, cardio: run);
    }
  }
  return estimate;
}

/// True when the session contained an exercise the user had not done for this
/// muscle inside [kUnaccustomedWindow].
bool _isUnaccustomed(MuscleSession latest, List<MuscleSession> earlier) {
  final since = latest.at.subtract(kUnaccustomedWindow);
  final familiar = <String>{
    for (final session in earlier)
      if (session.at.isAfter(since)) ...session.exerciseIds,
  };
  return latest.exerciseIds.any((id) => !familiar.contains(id));
}

double _median(List<double> values) {
  final sorted = values.toList()..sort();
  final middle = sorted.length ~/ 2;
  if (sorted.length.isOdd) return sorted[middle];
  return (sorted[middle - 1] + sorted[middle]) / 2;
}

class _Accumulator {
  _Accumulator({
    required this.muscle,
    required this.workoutId,
    required this.at,
    required this.effort,
  });

  final String muscle;
  final String workoutId;
  final DateTime at;
  final PerceivedEffort? effort;

  final Set<String> exerciseIds = {};
  double loadKg = 0;
  bool hadFailureSets = false;
  bool wasPrAttempt = false;

  /// Running totals for the load-weighted RPE, counting only the sets that
  /// were actually scored. Scoring half your sets should average those half,
  /// not treat the rest as zero.
  double rpeWeighted = 0;
  double rpeLoad = 0;

  void add({
    required double load,
    required String exerciseId,
    required bool failure,
    required bool prAttempt,
    double? rpe,
  }) {
    loadKg += load;
    exerciseIds.add(exerciseId);
    hadFailureSets |= failure;
    wasPrAttempt |= prAttempt;
    // Below 6 the scale says nothing (rpe.dart), and one such set outweighed
    // the rating of the whole session (DECISIONS 277).
    if (rpe != null && rpe >= kMinUsableRpe && load > 0) {
      rpeWeighted += rpe * load;
      rpeLoad += load;
    }
  }

  MuscleSession build() => MuscleSession(
    muscle: muscle,
    workoutId: workoutId,
    at: at,
    loadKg: loadKg,
    exerciseIds: exerciseIds,
    hadFailureSets: hadFailureSets,
    wasPrAttempt: wasPrAttempt,
    effort: effort,
    averageRpe: rpeLoad > 0 ? rpeWeighted / rpeLoad : null,
  );
}
