import 'package:drift/drift.dart' show Variable;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/nutrition.dart';
import '../../../core/calc/nutrition_targets.dart';
import '../../../core/db/database.dart';
import '../../../core/providers/core_providers.dart';
import '../data/intake.dart';

part 'nutrition_providers.g.dart';

/// Whether nutrition is switched on; off while the settings load, so
/// nothing of it flashes into view (DECISIONS 320).
@riverpod
bool nutritionEnabled(Ref ref) =>
    ref.watch(settingsProvider).value?.trackNutrition ?? false;

/// Today, as the training day that turns at four.
@riverpod
int nutritionToday(Ref ref) {
  final day = ref.watch(currentDayProvider);
  return day.year * 10000 + day.month * 100 + day.day;
}

/// What you ate on [day], in the order you logged it.
@riverpod
Stream<List<FoodEntryRow>> dayEntries(Ref ref, int day) =>
    ref.watch(databaseProvider).nutritionDao.watchDay(day);

/// What [day] adds up to.
@riverpod
NutritionTotals dayTotals(Ref ref, int day) {
  final entries = ref.watch(dayEntriesProvider(day)).value ?? const [];
  return NutritionTotals.of(entries.map((e) => e.macros));
}

/// Whether anything was ever logged: the first entry asks "Ook op Start?".
@riverpod
Stream<bool> nutritionHasEntries(Ref ref) =>
    ref.watch(databaseProvider).nutritionDao.watchHasEntries();

@riverpod
Stream<List<FoodRow>> recentFoods(Ref ref) =>
    ref.watch(databaseProvider).nutritionDao.watchRecentFoods();

/// The base list, by name.
@riverpod
Stream<List<FoodRow>> baseFoods(Ref ref) =>
    ref.watch(databaseProvider).nutritionDao.watchBaseFoods();

@riverpod
Stream<List<FoodRow>> favoriteFoods(Ref ref) =>
    ref.watch(databaseProvider).nutritionDao.watchFavorites();

/// Your daily targets; each null for none.
class NutritionTargets {
  const NutritionTargets({this.kcal, this.protein, this.carbs, this.fat});

  final double? kcal;
  final double? protein;
  final double? carbs;
  final double? fat;

  bool get any =>
      kcal != null || protein != null || carbs != null || fat != null;
}

@riverpod
NutritionTargets nutritionTargets(Ref ref) {
  final s = ref.watch(settingsProvider).value;
  return NutritionTargets(
    kcal: s?.targetKcal,
    protein: s?.targetProtein,
    carbs: s?.targetCarbs,
    fat: s?.targetFat,
  );
}

/// What a day burned above resting, roughly: its workouts and its steps
/// (DECISIONS 326). Only shown, never added to a target.
class DayBurn {
  const DayBurn({
    required this.workoutKcal,
    required this.workouts,
    required this.stepsKcal,
    required this.steps,
  });

  final double workoutKcal;
  final int workouts;

  /// Null when Health Connect gave no count for that calendar day - not
  /// the same as none walked.
  final double? stepsKcal;
  final int? steps;

  double get kcal => workoutKcal + (stepsKcal ?? 0);
}

/// The burn of [day], `yyyymmdd`; null without a weight, for a day still to
/// come, or with neither workouts nor steps.
@riverpod
Future<DayBurn?> dayBurn(Ref ref, int day) async {
  final db = ref.watch(databaseProvider);
  final today = ref.watch(nutritionTodayProvider);
  if (day > today) return null;
  ref.watch(dayEntriesProvider(day));
  final weight = await latestWeight(db);
  if (weight == null) return null;
  final date = DateTime(day ~/ 10000, day ~/ 100 % 100, day % 100);
  // Workouts that began within the training day, 04:00 to 04:00.
  final from = DateTime(date.year, date.month, date.day, 4);
  final to = DateTime(date.year, date.month, date.day + 1, 4);
  final workouts = await db
      .customSelect(
        'SELECT started_at, ended_at, duration_seconds FROM workouts '
        'WHERE ended_at IS NOT NULL AND started_at >= ? AND started_at < ?',
        variables: [
          Variable.withInt(from.millisecondsSinceEpoch),
          Variable.withInt(to.millisecondsSinceEpoch),
        ],
        readsFrom: {db.workoutsTable},
      )
      .get();
  var fromWorkouts = 0.0;
  for (final w in workouts) {
    final seconds = w.read<int>('duration_seconds');
    final span = seconds > 0
        ? Duration(seconds: seconds)
        : Duration(
            milliseconds: w.read<int>('ended_at') - w.read<int>('started_at'),
          );
    fromWorkouts += workoutKcal(weightKg: weight, duration: span);
  }
  // Steps of that calendar day: a count from 04:00 does not exist.
  final id =
      '${date.year}${date.month.toString().padLeft(2, '0')}'
      '${date.day.toString().padLeft(2, '0')}';
  final vitals = await db
      .customSelect(
        'SELECT steps FROM daily_vitals WHERE id = ?',
        variables: [Variable.withString(id)],
        readsFrom: {db.dailyVitalsTable},
      )
      .get();
  final steps = vitals.isEmpty ? null : vitals.single.read<int?>('steps');
  if (workouts.isEmpty && steps == null) return null;
  return DayBurn(
    workoutKcal: fromWorkouts,
    workouts: workouts.length,
    stepsKcal: steps == null ? null : stepsKcal(weightKg: weight, steps: steps),
    steps: steps,
  );
}

/// The days of the month of [month] (any day in it) that have an entry, for
/// the dots in the calendar.
@riverpod
Future<Set<int>> loggedDays(Ref ref, int month) async {
  final db = ref.watch(databaseProvider);
  ref.watch(dayEntriesProvider(ref.watch(nutritionTodayProvider)));
  final first = month ~/ 100 * 100 + 1;
  final last = month ~/ 100 * 100 + 31;
  final rows = await db
      .customSelect(
        'SELECT DISTINCT day FROM food_entries WHERE day BETWEEN ? AND ?',
        variables: [Variable.withInt(first), Variable.withInt(last)],
        readsFrom: {db.foodEntriesTable},
      )
      .get();
  return {for (final r in rows) r.read<int>('day')};
}

/// Whether the intake should open by itself: nutrition on, not done, and no
/// target yet (DECISIONS 327).
@riverpod
bool intakeDue(Ref ref) {
  final s = ref.watch(settingsProvider).value;
  if (s == null || !s.trackNutrition || s.nutritionIntakeDone) return false;
  return s.targetKcal == null &&
      s.targetProtein == null &&
      s.targetCarbs == null &&
      s.targetFat == null;
}
