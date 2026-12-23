import 'package:flutter_riverpod/flutter_riverpod.dart'
    show Provider, StreamProvider;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/main_lifts.dart';
import '../../../core/calc/muscle_sets.dart';
import '../../../core/calc/nutrition.dart';
import '../../../core/calc/plateau.dart';
import '../../../core/calc/progress_period.dart';
import '../../../core/calc/schedule.dart';
import '../../../core/calc/streak.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/providers/core_providers.dart';
import '../../history/presentation/history_providers.dart';
import '../data/plateau_loader.dart';

part 'progress_providers.g.dart';

/// One bar of a training chart: a week, or a month.
class TrainingBucket {
  const TrainingBucket({
    required this.start,
    required this.volumeKg,
    required this.workouts,
    required this.sets,
  });

  final DateTime start;
  final double volumeKg;
  final int workouts;
  final int sets;
}

/// The workouts summed per bar, one bar for each of [starts], oldest first.
List<TrainingBucket> _sumPerBucket(
  List<DateTime> starts,
  Iterable<WorkoutRow> workouts,
  DateTime Function(DateTime) bucketOf,
) {
  final sums = {
    for (final start in starts) start: (volume: 0.0, count: 0, sets: 0),
  };
  for (final w in workouts) {
    final key = bucketOf(DateTime.fromMillisecondsSinceEpoch(w.startedAt));
    final current = sums[key];
    if (current == null) continue;
    sums[key] = (
      volume: current.volume + w.totalVolumeKg,
      count: current.count + 1,
      sets: current.sets + w.totalSets,
    );
  }
  return [
    for (final start in starts)
      TrainingBucket(
        start: start,
        volumeKg: sums[start]!.volume,
        workouts: sums[start]!.count,
        sets: sums[start]!.sets,
      ),
  ];
}

/// Volume, workouts and sets per calendar week, oldest bucket first.
@riverpod
Stream<List<TrainingBucket>> weeklyBuckets(Ref ref, {int weeks = 8}) {
  ref.watch(currentDayProvider);
  final db = ref.watch(databaseProvider);
  final now = DateTime.now();
  final thisWeek = startOfWeek(trainingDay(now));
  final starts = [
    for (var i = weeks - 1; i >= 0; i--)
      DateTime(thisWeek.year, thisWeek.month, thisWeek.day - 7 * i),
  ];

  return db.workoutsDao
      .watchWorkoutsBetween(
        trainingDayStart(starts.first),
        now.add(const Duration(days: 1)),
      )
      .map(
        (workouts) => _sumPerBucket(
          starts,
          workouts,
          (at) => startOfWeek(trainingDay(at)),
        ),
      );
}

/// What Voortgang looks back over.
///
/// A way of looking rather than a setting: it holds while the app is open,
/// across tabs, and starts at three months - long enough for a line to mean
/// something, short enough that last winter does not flatten it.
@Riverpod(keepAlive: true)
class ProgressPeriodChoice extends _$ProgressPeriodChoice {
  @override
  ProgressPeriod build() => ProgressPeriod.threeMonths;

  void choose(ProgressPeriod period) => state = period;
}

/// What the training chart on Voortgang shows.
enum TrainingMeasure {
  volume('Volume'),
  workouts('Workouts'),
  sets('Sets');

  const TrainingMeasure(this.label);

  final String label;
}

/// Which [TrainingMeasure] the chart shows. Held like the period, while the
/// app is open: still what you chose after scrolling away and back.
@Riverpod(keepAlive: true)
class TrainingMeasureChoice extends _$TrainingMeasureChoice {
  @override
  TrainingMeasure build() => TrainingMeasure.volume;

  void choose(TrainingMeasure measure) => state = measure;
}

/// Volume, workouts and sets per bar of [period], oldest first.
@riverpod
Stream<List<TrainingBucket>> trainingBuckets(Ref ref, ProgressPeriod period) {
  ref.watch(currentDayProvider);
  final db = ref.watch(databaseProvider);
  final now = DateTime.now();
  final starts = period.bucketStarts(now);

  return db.workoutsDao
      .watchWorkoutsBetween(
        trainingDayStart(starts.first),
        now.add(const Duration(days: 1)),
      )
      .map((workouts) => _sumPerBucket(starts, workouts, period.bucketOf));
}

/// An exercise Voortgang follows, with the row it belongs to.
class MainLift {
  const MainLift({required this.exercise, required this.trend});

  final ExerciseRow exercise;
  final LiftTrend trend;
}

/// The exercises you did most in [period], at most [kMainLifts].
///
/// A stream: the session you just finished is the newest point of the line.
@riverpod
Stream<List<MainLift>> mainLifts(Ref ref, ProgressPeriod period) {
  ref.watch(currentDayProvider);
  final db = ref.watch(databaseProvider);
  return db.workoutsDao
      .watchProgressSets(since: period.since(DateTime.now()))
      .asyncMap((sets) async {
        final weight = await db.recordsDao.weightNearest(DateTime.now());
        // A deload's lighter sets are not a dip in the line.
        final trends = liftTrends([
          for (final set in sets)
            if (!set.isDeload) set,
        ], bodyWeightKg: weight?.value);
        if (trends.isEmpty) return const <MainLift>[];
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
      });
}

/// The weight you work towards, per exercise that has one.
@riverpod
Stream<Map<String, double>> exerciseGoals(Ref ref) =>
    ref.watch(databaseProvider).exercisesDao.watchGoals();

/// The working sets per muscle per week of [period], against the stretch
/// as long before it.
@riverpod
Stream<List<MuscleSets>> muscleSets(Ref ref, ProgressPeriod period) {
  ref.watch(currentDayProvider);
  final db = ref.watch(databaseProvider);
  final now = DateTime.now();
  final start = period.since(now);
  return db.workoutsDao
      .watchProgressSets(since: start.subtract(now.difference(start)))
      .map(
        (sets) => muscleSetsPerWeek(sets, period: period, now: DateTime.now()),
      );
}

/// The current training streak.
@riverpod
Future<StreakResult> streak(Ref ref) async {
  ref.watch(currentDayProvider);
  final dates = await ref.watch(finishedWorkoutDatesProvider.future);
  return computeStreak(dates);
}

/// This week in numbers, from Monday at four in the morning.
@riverpod
Stream<WeekStats> thisWeekStats(Ref ref) {
  ref.watch(currentDayProvider);
  final monday = startOfWeek(trainingDay(DateTime.now()));
  return ref
      .watch(databaseProvider)
      .workoutsDao
      .watchStatsBetween(
        trainingDayStart(monday),
        trainingDayStart(DateTime(monday.year, monday.month, monday.day + 7)),
      );
}

@riverpod
Future<LifetimeStats> lifetimeStats(Ref ref) =>
    ref.watch(databaseProvider).workoutsDao.lifetimeStats();

/// Body weight over time, oldest first.
@riverpod
Stream<List<ChartPoint>> bodyWeightSeries(Ref ref) {
  return ref
      .watch(databaseProvider)
      .recordsDao
      .watchMeasurements(type: MeasurementType.weight)
      .map(
        (rows) => rows.reversed
            .map(
              (r) => ChartPoint(
                DateTime.fromMillisecondsSinceEpoch(r.measuredAt),
                r.value,
              ),
            )
            .toList(),
      );
}

/// One chart slot per training day, including days with no food logged.
typedef NutritionProgressDay = ({
  DateTime date,
  double? kcal,
  double? protein,
  bool proteinIncomplete,
});

const nutritionProgressDays = 28;

final nutritionProgressIntakeProvider =
    StreamProvider.autoDispose<List<NutritionProgressDay>>((ref) {
      final today = ref.watch(currentDayProvider);
      final dates = [
        for (var offset = nutritionProgressDays - 1; offset >= 0; offset--)
          DateTime(today.year, today.month, today.day - offset),
      ];
      // At noon the calendar date and training date always agree.
      final keys = [
        for (final date in dates)
          nutritionDay(DateTime(date.year, date.month, date.day, 12)),
      ];
      return ref
          .watch(databaseProvider)
          .nutritionDao
          .watchDailyIntake(from: keys.first, to: keys.last)
          .map((rows) {
            final byDay = {for (final row in rows) row.day: row};
            return [
              for (final (index, key) in keys.indexed)
                (
                  date: dates[index],
                  kcal: byDay[key]?.kcal,
                  protein: byDay[key]?.protein,
                  proteinIncomplete: byDay[key]?.proteinIncomplete ?? false,
                ),
            ];
          });
    });

/// The latest weighing on each training day of the same four-week window.
final nutritionProgressWeightsProvider = Provider.autoDispose<List<ChartPoint>>(
  (ref) {
    final today = ref.watch(currentDayProvider);
    final start = DateTime(
      today.year,
      today.month,
      today.day - (nutritionProgressDays - 1),
    );
    final weights = <DateTime, double>{};
    // The source is ordered oldest first, so a newer weighing replaces its day.
    for (final point in ref.watch(bodyWeightSeriesProvider).value ?? const []) {
      final date = trainingDay(point.at);
      if (date.isBefore(start) || date.isAfter(today)) continue;
      weights[date] = point.value;
    }
    return [
      for (final entry in weights.entries) ChartPoint(entry.key, entry.value),
    ];
  },
);

@riverpod
Stream<List<RecordWithExercise>> allRecords(Ref ref, {PrType? type}) =>
    ref.watch(databaseProvider).recordsDao.watchRecords(type: type);

@riverpod
Stream<List<RecordWithExercise>> latestRecords(Ref ref, {int limit = 3}) =>
    ref.watch(databaseProvider).recordsDao.watchRecords(limit: limit);

/// The exercises that have stalled, the longest first.
///
/// A stream: finishing a workout can end a plateau as easily as start one.
@riverpod
Stream<List<ExercisePlateau>> plateaus(Ref ref) {
  ref.watch(currentDayProvider);
  final db = ref.watch(databaseProvider);
  return db.workoutsDao
      .watchProgressSets(since: DateTime.now().subtract(kPlateauLookback))
      .asyncMap((sets) => findPlateaus(db, sets, now: DateTime.now()));
}

/// The plateau of [exerciseId], or null while it is still going forward.
@riverpod
ExercisePlateau? exercisePlateau(Ref ref, String exerciseId) {
  for (final found in ref.watch(plateausProvider).value ?? const []) {
    if (found.exercise.id == exerciseId) return found;
  }
  return null;
}
