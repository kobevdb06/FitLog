import '../../../core/calc/main_lifts.dart';
import '../../../core/calc/plateau.dart';
import '../../../core/db/database.dart';

/// One of the exercises you do most, and how it went.
class MainLift {
  const MainLift({required this.exercise, required this.trend});

  final ExerciseRow exercise;
  final LiftTrend trend;
}

/// The [kMainLifts] exercises done most in [sets], with bodyweight work read
/// at what you weighed around [at].
Future<List<MainLift>> mainLiftsOf(
  AppDatabase db,
  Iterable<ProgressSet> sets, {
  required DateTime at,
}) async {
  final weight = await db.recordsDao.weightNearest(at);
  // A deload's lighter sets are not a dip in the line.
  final trends = liftTrends([
    for (final set in sets)
      if (!set.isDeload) set,
  ], bodyWeightKg: weight?.value);
  if (trends.isEmpty) return const [];
  final exercises = {
    for (final row in await db.exercisesDao.getByIds([
      for (final trend in trends) trend.exerciseId,
    ]))
      row.id: row,
  };
  // An archived exercise is one you put away; the next one moves up.
  return [
    for (final trend in trends)
      if (exercises[trend.exerciseId] case final exercise?
          when !exercise.isArchived)
        MainLift(exercise: exercise, trend: trend),
  ].take(kMainLifts).toList();
}
