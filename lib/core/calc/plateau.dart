/// Telling an exercise that has stopped moving from one that is still going.
///
/// Every session of an exercise is read down to one number - the estimated
/// one-rep max of its best set, the most repetitions, or the longest hold -
/// and the question is when that number last went up by something real.
///
/// Pure Dart on purpose: no Flutter import anywhere in `lib/core/calc/`.
library;

import '../db/enums.dart';
import 'calendar.dart';
import 'one_rm.dart';
import 'recovery.dart';

/// How long without a step forward before an exercise counts as stalled.
///
/// Four weeks: long enough that one bad evening, or a week of holidays,
/// does not set it off.
const Duration kPlateauAfter = Duration(days: 28);

/// How many sessions there have to have been since the last step forward.
///
/// Four weeks of not doing an exercise is not being stuck on it.
const int kPlateauSessions = 3;

/// A break this long starts the exercise's history over.
///
/// Coming back after a month off you are rebuilding, not stuck: measured
/// against what you could do before the break, every exercise would be.
const Duration kPlateauBreak = Duration(days: 21);

/// What counts as a step forward: one percent above the last one.
///
/// Less is a matter of which set happened to be the best that day - 97.5 kg
/// for six against 100 for five. A percent is still one repetition more on
/// most sets, or the smallest plate on a heavy lift.
const double kProgressMargin = 0.01;

/// How many more repetitions, over the same sets at the same weight, count as
/// a step forward: 8, 5 and 4 going to 8, 8 and 8 is one, though the best set
/// stayed what it was (DECISIONS 375).
const double kWorkMargin = 0.03;

/// How far under its best an exercise has to be to be dropping rather than
/// standing still: the middle one of its last [kPlateauSessions] sessions.
const double kFallingMargin = 0.05;

/// How far back the app looks for a step forward.
const Duration kPlateauLookback = Duration(days: 182);

/// The longest stretch the period before a plateau is compared over.
const Duration kPlateauCompareAtMost = Duration(days: 56);

/// One completed working set, as far as progress goes.
class ProgressSet {
  const ProgressSet({
    required this.workoutId,
    required this.startedAt,
    required this.exerciseId,
    required this.primaryMuscle,
    required this.category,
    this.weightKg,
    this.reps,
    this.durationSeconds,
    this.side,
    this.machineId,
    this.isDeload = false,
    this.isLight = false,
    this.isDrop = false,
    this.exerciseName = '',
  });

  final String workoutId;
  final DateTime startedAt;
  final String exerciseId;

  /// What it is called: how much of the body a bodyweight movement lifts
  /// goes by it.
  final String exerciseName;
  final String primaryMuscle;
  final ExerciseCategory category;
  final double? weightKg;
  final int? reps;
  final int? durationSeconds;

  /// Set while the exercise was done one side at a time.
  final String? side;

  /// The machine it was done on, when you said so.
  final String? machineId;

  /// What it counts for among the sets of its muscle: left and right are two
  /// rows, but one set for each arm (DECISIONS 368).
  /// A drop is part of the set above it, and none of its own (DECISIONS 382).
  double get muscleSets => isDrop
      ? 0
      : side == null
      ? 1
      : 0.5;

  /// A branch of the set above it.
  final bool isDrop;

  bool get _extra => (weightKg ?? 0) > 0;

  /// Done in a deload: lighter on purpose. Not progress lost, nor a week
  /// short of sets - progress, plateaus and what is usual look past it.
  final bool isDeload;

  /// Done in a session made lighter on its own: looked past like a deload,
  /// but its week is no rest - its sets count.
  final bool isLight;
}

/// What progress on an exercise is measured in.
enum ProgressMeasure {
  /// The estimated one-rep max of the best set.
  oneRm,

  /// The same with the body in it, for bodyweight work with extra weight:
  /// ten kilos on a belt is a tenth more, not ten times nothing
  /// (DECISIONS 368).
  loadedOneRm,

  /// The most repetitions in one set, for work without a weight.
  reps,

  /// The longest hold.
  hold;

  /// The measure that fits [category], or null where the app cannot say.
  ///
  /// Assisted work is left out: less assistance is the progress there, and a
  /// one-rep max read off the assistance would run backwards. Cardio has its
  /// own place, under Gezondheid.
  static ProgressMeasure? of(ExerciseCategory category) => switch (category) {
    ExerciseCategory.barbell ||
    ExerciseCategory.dumbbell ||
    ExerciseCategory.machine ||
    ExerciseCategory.cable => oneRm,
    ExerciseCategory.bodyweight => reps,
    ExerciseCategory.duration => hold,
    ExerciseCategory.assistedBodyweight || ExerciseCategory.cardio => null,
  };

  /// The measure for the sets of one exercise: as [of], and with the body
  /// counted in when the last session had extra weight on it.
  static ProgressMeasure? forSets(List<ProgressSet> sets) {
    if (sets.isEmpty) return null;
    final last = sets.reduce(
      (a, b) => b.startedAt.isBefore(a.startedAt) ? a : b,
    );
    final measure = of(last.category);
    if (measure != reps) return measure;
    final loaded = sets.any((s) => s.workoutId == last.workoutId && s._extra);
    return loaded ? loadedOneRm : reps;
  }

  double? _of(ProgressSet set, double? bodyWeightKg) => switch (this) {
    oneRm => reliableOneRm(weightKg: set.weightKg, reps: set.reps),
    loadedOneRm => reliableOneRm(
      weightKg:
          (set.weightKg ?? 0) +
          bodyLoadKg(
            set.exerciseName,
            set.primaryMuscle,
            bodyWeightKg: bodyWeightKg,
          ),
      reps: set.reps,
    ),
    // Fewer repetitions with weight on are no step back.
    reps =>
      set.reps == null || set.reps! <= 0 || set._extra
          ? null
          : set.reps!.toDouble(),
    hold =>
      set.durationSeconds == null || set.durationSeconds! <= 0
          ? null
          : set.durationSeconds!.toDouble(),
  };
}

/// One session of one exercise, read down to a number.
class ProgressPoint {
  const ProgressPoint({
    required this.at,
    required this.workoutId,
    required this.value,
    this.sided = false,
    this.best,
    this.topKg,
    this.amounts = const [],
  });

  final DateTime at;
  final String workoutId;
  final double value;

  /// Read off sets done one side at a time.
  final bool sided;

  /// The set [value] came from.
  final ProgressSet? best;

  /// The heaviest weight of the session, 0 for work without one.
  final double? topKg;

  /// The repetitions - or seconds - of every set at [topKg], most first.
  final List<int> amounts;
}

/// The sets of one exercise that can be told apart from each other: another
/// machine feels different at the same number, so 40 kg there is no worse day
/// than 60 here (DECISIONS 375).
///
/// Of [sets] only those on the machine it was done on most since
/// [kPlateauAfter] before the last time; of two done as often the last one.
/// With one machine or none, everything: naming the machine you were always
/// on starts nothing over.
List<ProgressSet> onOneMachine(List<ProgressSet> sets) {
  if ({for (final s in sets) ?s.machineId}.length < 2) return sets;
  final last = sets.reduce((a, b) => b.startedAt.isBefore(a.startedAt) ? a : b);
  final since = last.startedAt.subtract(kPlateauAfter);
  final sessions = <String?, Set<String>>{};
  for (final s in sets) {
    if (s.startedAt.isBefore(since)) continue;
    sessions.putIfAbsent(s.machineId, () => {}).add(s.workoutId);
  }
  var most = last.machineId;
  for (final MapEntry(:key, :value) in sessions.entries) {
    if (value.length > sessions[most]!.length) most = key;
  }
  return [
    for (final s in sets)
      if (s.machineId == most) s,
  ];
}

/// The sessions of one exercise in [sets], oldest first.
///
/// A session's number comes from its two-handed sets when it has any, and
/// from the one-sided ones otherwise. Only sessions done the same way as the
/// latest are kept: 15 kg in one hand is not a worse day than 30 in two, and
/// letting both in would read every switch as a plateau or a leap.
///
/// [bodyWeightKg] is one weight for all of them, the one of now: a kilo you
/// gained or lost is not a kilo you lifted.
List<ProgressPoint> progressPoints(
  Iterable<ProgressSet> sets,
  ProgressMeasure measure, {
  double? bodyWeightKg,
}) {
  final byWorkout = <String, List<ProgressSet>>{};
  for (final set in sets) {
    byWorkout.putIfAbsent(set.workoutId, () => []).add(set);
  }

  final points = <ProgressPoint>[];
  for (final entry in byWorkout.entries) {
    final both = [
      for (final s in entry.value)
        if (s.side == null) s,
    ];
    final sided = both.isEmpty;
    double? best;
    ProgressSet? bestSet;
    var top = 0.0;
    var amounts = <int>[];
    for (final set in sided ? entry.value : both) {
      final value = measure._of(set, bodyWeightKg);
      if (value == null) continue;
      if (best == null || value > best) {
        best = value;
        bestSet = set;
      }
      final kg = set.weightKg ?? 0;
      if (kg > top) {
        top = kg;
        amounts = [];
      }
      final amount = measure == ProgressMeasure.hold
          ? set.durationSeconds
          : set.reps;
      if (kg == top && amount != null) amounts.add(amount);
    }
    if (best == null) continue;
    points.add(
      ProgressPoint(
        at: entry.value.first.startedAt,
        workoutId: entry.key,
        value: best,
        sided: sided,
        best: bestSet,
        topKg: top,
        amounts: amounts..sort((a, b) => b.compareTo(a)),
      ),
    );
  }

  points.sort((a, b) => a.at.compareTo(b.at));
  if (points.isEmpty) return points;
  final way = points.last.sided;
  return [
    for (final p in points)
      if (p.sided == way) p,
  ];
}

/// An exercise that has not gone forward for a while.
class Plateau {
  const Plateau({
    required this.measure,
    required this.since,
    required this.runStart,
    required this.best,
    required this.latest,
    required this.lastAt,
    required this.sessionsSince,
    this.isFalling = false,
    this.fallingSince,
    this.peak,
    this.last,
  });

  final ProgressMeasure measure;

  /// The session of the last step forward.
  final DateTime since;

  /// Where the exercise's current stretch began: the first session after the
  /// last long break, or the first one the app looked at.
  final DateTime runStart;

  /// The best number of the stretch.
  final double best;

  /// The number of the newest session.
  final double latest;

  /// When that newest session was.
  final DateTime lastAt;

  /// How many sessions came after [since] without a step forward.
  final int sessionsSince;

  /// Whether it is going down rather than standing still.
  final bool isFalling;

  /// The last session it was still at its best, while [isFalling].
  final DateTime? fallingSince;

  /// The best set of the best session, and of the newest.
  final ProgressSet? peak;
  final ProgressSet? last;

  /// Whole weeks since the last step forward, or since it began to drop.
  int weeksAt(DateTime now) => calendarDays(fallingSince ?? since, now) ~/ 7;
}

/// Whether the exercise behind [points] has stalled, as of [now].
///
/// Null when it is still going forward, when there is too little to go on,
/// and when it has not been done for [kPlateauBreak]: not doing an exercise
/// is not being stuck on it.
///
/// At each of [restarts] it starts over, as after a long break: what you do
/// after a deload, or after a step back you chose, is not measured against
/// what came before it. Without that, the first session after a deload was
/// one more without progress, and the deload was proposed again at once
/// (DECISIONS 375).
Plateau? detectPlateau(
  List<ProgressPoint> points, {
  required ProgressMeasure measure,
  required DateTime now,
  Iterable<DateTime> restarts = const [],
}) {
  if (points.isEmpty) return null;
  if (now.difference(points.last.at) >= kPlateauBreak) return null;

  var start = 0;
  for (var i = 1; i < points.length; i++) {
    if (points[i].at.difference(points[i - 1].at) >= kPlateauBreak) start = i;
    if (restarts.any(
      (r) => r.isAfter(points[i - 1].at) && !r.isAfter(points[i].at),
    )) {
      start = i;
    }
  }
  // Started over, and not done since: nothing to say yet.
  if (restarts.any((r) => r.isAfter(points.last.at) && !r.isAfter(now))) {
    return null;
  }
  final run = points.sublist(start);

  // The level is where the last step forward landed, not the best so far:
  // creeping up by half a percent a week adds up to progress, and measured
  // against the best of the week before it never would.
  var level = run.first.value;
  var since = run.first.at;
  var best = level;
  var after = 0;
  // And next to that number, the work at one weight: the same best set with
  // more repetitions in the sets after it is a step forward as well. Not
  // below the weight of the level: more of something lighter is not.
  var levelKg = run.first.topKg;
  final work = <double, List<int>>{?levelKg: run.first.amounts};
  for (final point in run.skip(1)) {
    final kg = point.topKg;
    final higher = point.value >= level * (1 + kProgressMargin);
    final more =
        kg != null &&
        levelKg != null &&
        kg >= levelKg &&
        _moreWork(point.amounts, work[kg]);
    if (higher || more) {
      if (point.value > level) level = point.value;
      levelKg = kg;
      if (kg != null) work[kg] = point.amounts;
      since = point.at;
      after = 0;
    } else {
      after++;
      if (kg != null) work.putIfAbsent(kg, () => point.amounts);
    }
    if (point.value > best) best = point.value;
  }

  if (now.difference(since) < kPlateauAfter || after < kPlateauSessions) {
    return null;
  }
  final falling = _fallingFrom(run, best);
  return Plateau(
    isFalling: falling != null,
    fallingSince: falling?.at,
    peak: (falling ?? run.lastWhere((p) => p.value == best)).best,
    last: run.last.best,
    measure: measure,
    since: since,
    runStart: run.first.at,
    best: best,
    latest: run.last.value,
    lastAt: run.last.at,
    sessionsSince: after,
  );
}

/// Whether [now] holds clearly more than [known] over as many sets: one more
/// set is more work, not a set that went better.
bool _moreWork(List<int> now, List<int>? known) {
  if (known == null) return false;
  final sets = now.length < known.length ? now.length : known.length;
  if (sets == 0) return false;
  int sum(List<int> list) => list.take(sets).fold(0, (a, b) => a + b);
  return sum(now) > sum(known) * (1 + kWorkMargin);
}

/// The last session at the [best] of [run] when it has been going down since,
/// or null while it stands still.
ProgressPoint? _fallingFrom(List<ProgressPoint> run, double best) {
  final top = run.lastIndexWhere(
    (p) => p.value >= best * (1 - kProgressMargin),
  );
  if (run.length - 1 - top < kPlateauSessions) return null;
  final last = [
    for (final p in run.skip(run.length - kPlateauSessions)) p.value,
  ]..sort();
  final under = best * (1 - kFallingMargin);
  if (last[kPlateauSessions ~/ 2] > under || run.last.value > under) {
    return null;
  }
  // Heavier for fewer repetitions is another way of doing it, not a drop.
  final before = run[top].topKg;
  final now = run.last.topKg;
  if (before != null && now != null && now > before) return null;
  return run[top];
}

/// What went on while an exercise stood still, and in the stretch before it
/// when there was one.
class PlateauContext {
  const PlateauContext({
    required this.sessions,
    required this.sessionsPerWeek,
    required this.setsPerSession,
    this.typicalReps,
    required this.muscleSetsPerWeek,
    this.muscleSetsPerWeekBefore,
    this.averageSleep,
    this.averageSleepBefore,
    required this.unrecovered,
  });

  /// Sessions of the exercise since the last step forward.
  final int sessions;

  final double sessionsPerWeek;

  /// Working sets of the exercise per session.
  final double setsPerSession;

  /// The median repetitions of those sets. Null for holds.
  final int? typicalReps;

  /// Working sets per week for the exercise's muscle, every exercise counted.
  final double muscleSetsPerWeek;
  final double? muscleSetsPerWeekBefore;

  /// The average night, when nights were filled in or came from a watch.
  final Duration? averageSleep;
  final Duration? averageSleepBefore;

  /// Of [sessions], how many began while the muscle was still recovering from
  /// the time before.
  final int unrecovered;
}

/// The facts around [plateau] of [exerciseId] up to [now].
///
/// [sets] holds every working set the app looked at, of every exercise: the
/// muscle's weekly sets need them all. [history] is the recovery estimate of
/// the exercise's muscle, session by session (see [recoveryHistory]).
///
/// The stretch before is as long as the plateau itself, at most
/// [kPlateauCompareAtMost], and never reaches back past [Plateau.runStart]:
/// before that there was a break, and a break says nothing about training.
PlateauContext plateauContext({
  required Plateau plateau,
  required String exerciseId,
  required String primaryMuscle,
  required Iterable<ProgressSet> sets,
  required DateTime now,
  Iterable<SleepNight> nights = const [],
  Iterable<RecoveryEstimate> history = const [],
}) {
  final since = plateau.since;
  final stalled = now.difference(since);
  final weeks = stalled.inMinutes / Duration.minutesPerDay / 7;

  final span = stalled > kPlateauCompareAtMost
      ? kPlateauCompareAtMost
      : stalled;
  var from = since.subtract(span);
  if (from.isBefore(plateau.runStart)) from = plateau.runStart;
  final before = since.difference(from);
  final weeksBefore = before.inMinutes / Duration.minutesPerDay / 7;
  // A week at least, or a rate per week means nothing.
  final compare = before >= const Duration(days: 7);

  bool during(DateTime at) => at.isAfter(since) && !at.isAfter(now);
  bool earlier(DateTime at) => !at.isBefore(from) && !at.isAfter(since);

  // Without a deload, as the stalling itself is found: it counted here as
  // one more session without progress (DECISIONS 276).
  final ordinary = [
    for (final s in sets)
      if (!s.isDeload) s,
  ];
  final mine = [
    for (final s in ordinary)
      if (s.exerciseId == exerciseId && during(s.startedAt)) s,
  ];
  final workouts = {for (final s in mine) s.workoutId};
  final reps = [
    for (final s in mine)
      if (s.reps != null && s.reps! > 0) s.reps!,
  ]..sort();

  var muscleSets = 0.0;
  var muscleSetsBefore = 0.0;
  for (final s in ordinary) {
    if (s.primaryMuscle != primaryMuscle) continue;
    if (during(s.startedAt)) muscleSets += s.muscleSets;
    if (earlier(s.startedAt)) muscleSetsBefore += s.muscleSets;
  }

  Duration? average(bool Function(DateTime) inside) {
    final slept = [
      for (final night in nights)
        if (inside(night.wokeAt)) night.duration,
    ];
    if (slept.isEmpty) return null;
    final total = slept.fold<int>(0, (sum, d) => sum + d.inMinutes);
    return Duration(minutes: (total / slept.length).round());
  }

  return PlateauContext(
    sessions: workouts.length,
    sessionsPerWeek: weeks <= 0 ? 0 : workouts.length / weeks,
    setsPerSession: workouts.isEmpty
        ? 0
        : mine.fold<double>(0, (sum, s) => sum + s.muscleSets) /
              workouts.length,
    typicalReps: plateau.measure == ProgressMeasure.hold || reps.isEmpty
        ? null
        : reps[reps.length ~/ 2],
    muscleSetsPerWeek: weeks <= 0 ? 0 : muscleSets / weeks,
    muscleSetsPerWeekBefore: compare ? muscleSetsBefore / weeksBefore : null,
    averageSleep: average(during),
    averageSleepBefore: compare ? average(earlier) : null,
    unrecovered: [
      for (final estimate in history)
        if (workouts.contains(estimate.workoutId) &&
            estimate.carryover > Duration.zero)
          estimate,
    ].length,
  );
}
