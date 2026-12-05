import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/nutrition.dart';
import '../../../core/db/database.dart';
import '../../../core/providers/core_providers.dart';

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
