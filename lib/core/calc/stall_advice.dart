/// What to change on an exercise that stands still or drops: one proposal at
/// a time, read off your own numbers (DECISIONS 375).
///
/// Pure Dart on purpose: no Flutter import anywhere in `lib/core/calc/`.
library;

import 'plateau.dart';

/// What FitLog can propose.
enum StallKind {
  /// A step back in weight, and up again from there.
  lighter('lighter'),

  /// A day more between two times: the muscle was not recovered.
  rest('rest'),

  /// One set more each time.
  moreSets('more_sets'),

  /// Sleep went down.
  sleep('sleep'),

  /// Fewer repetitions with more weight.
  fewerReps('fewer_reps');

  const StallKind(this.wire);

  final String wire;

  /// Whether FitLog can put it ready in a session. A day of rest and a night
  /// of sleep it cannot.
  bool get inSession => switch (this) {
    lighter || moreSets || fewerReps => true,
    rest || sleep => false,
  };

  /// Whether it means going back to come further: what you do after it is not
  /// measured against what came before.
  bool get startsOver => this == lighter || this == fewerReps;

  static StallKind? fromWire(String? value) {
    for (final kind in values) {
      if (kind.wire == value) return kind;
    }
    return null;
  }
}

/// How long a proposal is followed before FitLog looks whether it helped.
const Duration kStallStepFor = Duration(days: 21);

/// How long after that the card says that it helped.
const Duration kStallHelpedFor = Duration(days: 14);

/// From this share of the sessions begun before the muscle was recovered,
/// rest is what is missing.
const double kUnrecoveredShare = 0.5;

/// Below this share of the sets of before, there were clearly fewer.
const double kFewerSetsShare = 0.85;

/// This much less sleep a night is clearly less.
const Duration kLessSleep = Duration(minutes: 30);

/// With this many sets each time, one more is not what is missing.
const double kEnoughSets = 6;

/// How much lighter a step back is.
const double kStepBack = 0.1;

/// One proposal, with the numbers it asks for where it asks for any.
class StallAdvice {
  const StallAdvice(this.kind, {this.weightKg, this.reps});

  final StallKind kind;
  final double? weightKg;
  final int? reps;
}

/// Everything that fits [plateau], the best first; never empty.
///
/// [stepKg] is one step of weight on this exercise.
List<StallAdvice> stallAdvices(
  Plateau plateau,
  PlateauContext context, {
  required double stepKg,
}) {
  final lighter = _lighter(plateau, context, stepKg);
  const rest = StallAdvice(StallKind.rest);
  const moreSets = StallAdvice(StallKind.moreSets);

  final before = context.muscleSetsPerWeekBefore;
  final fewerSets =
      before != null &&
      before - context.muscleSetsPerWeek >= 1 &&
      context.muscleSetsPerWeek < before * kFewerSetsShare;
  final slept = context.averageSleep;
  final sleptBefore = context.averageSleepBefore;

  final all = [
    // Dropping: adding work to it is the last thing to do.
    if (plateau.isFalling) lighter ?? rest,
    if (context.sessions > 0 &&
        context.unrecovered >= context.sessions * kUnrecoveredShare)
      rest,
    if (fewerSets) moreSets,
    if (slept != null &&
        sleptBefore != null &&
        sleptBefore - slept >= kLessSleep)
      const StallAdvice(StallKind.sleep),
    if (!plateau.isFalling) ?_fewerReps(plateau, context, stepKg),
    ?lighter,
    if (!plateau.isFalling && context.setsPerSession < kEnoughSets) moreSets,
    rest,
  ];
  final seen = <StallKind>{};
  return [
    for (final advice in all)
      if (seen.add(advice.kind)) advice,
  ];
}

/// The one to show: the first of [advices] that was not tried yet, and once
/// everything was, the first that is not what you did last.
///
/// [tried] is what was tried in this stretch, oldest first.
StallAdvice pickAdvice(List<StallAdvice> advices, List<StallKind> tried) {
  for (final advice in advices) {
    if (!tried.contains(advice.kind)) return advice;
  }
  for (final advice in advices) {
    if (advice.kind != tried.last) return advice;
  }
  return advices.first;
}

bool _onWeight(Plateau plateau) =>
    plateau.measure == ProgressMeasure.oneRm ||
    plateau.measure == ProgressMeasure.loadedOneRm;

StallAdvice? _lighter(Plateau plateau, PlateauContext context, double stepKg) {
  if (!_onWeight(plateau) || stepKg <= 0) return null;
  final now = plateau.last?.weightKg;
  final reps = plateau.isFalling ? plateau.peak?.reps : context.typicalReps;
  if (now == null || now <= 0 || reps == null) return null;
  // Whole steps from where you are, so it stays a weight you can put on.
  final steps = (now * kStepBack / stepKg).round();
  final weight = now - (steps < 1 ? 1 : steps) * stepKg;
  if (weight <= 0) return null;
  return StallAdvice(StallKind.lighter, weightKg: weight, reps: reps);
}

StallAdvice? _fewerReps(
  Plateau plateau,
  PlateauContext context,
  double stepKg,
) {
  // With the body in it the estimate says nothing about the belt alone.
  if (plateau.measure != ProgressMeasure.oneRm || stepKg <= 0) return null;
  final now = plateau.last?.weightKg;
  final usual = context.typicalReps;
  if (now == null || now <= 0 || usual == null || usual < 6) return null;
  final reps = usual <= 8 ? 5 : 8;
  final weight = plateau.latest / (1 + reps / 30);
  final steps = ((weight - now) / stepKg).round();
  if (steps < 1) return null;
  return StallAdvice(
    StallKind.fewerReps,
    weightKg: now + steps * stepKg,
    reps: reps,
  );
}
