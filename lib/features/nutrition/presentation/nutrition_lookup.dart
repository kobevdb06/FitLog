import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/nutrition.dart';
import '../../../core/db/database.dart';
import '../../chat/data/ai_client.dart';
import '../../chat/presentation/food_lookup_provider.dart';

part 'nutrition_lookup.g.dart';

/// What a scanned barcode turned out to be.
sealed class BarcodeResult {
  const BarcodeResult();
}

/// One of your own foods: nothing went online.
class FoundLocally extends BarcodeResult {
  const FoundLocally(this.food);
  final FoodRow food;
}

/// Found at Open Food Facts; not stored until you pick it.
class FoundOnline extends BarcodeResult {
  const FoundOnline(this.product);
  final OffProduct product;
}

/// Not yours, and not looked up or not known there.
class NotFound extends BarcodeResult {
  const NotFound({required this.lookedUp});

  /// Whether Open Food Facts was asked.
  final bool lookedUp;
}

/// Where the nutrition screens ask for a food: first your own, and online
/// only with both switches on, checked again at the moment of asking
/// (DECISIONS 320).
class NutritionLookup {
  NutritionLookup({
    required this.db,
    required this.settings,
    required this.newLookup,
  });

  final AppDatabase db;

  /// The settings as they are now.
  final Future<AppSettingsRow> Function() settings;
  final FoodLookup Function() newLookup;

  /// Whether a lookup may go to Open Food Facts right now.
  Future<bool> online() async {
    final s = await settings();
    return s.trackNutrition && s.nutritionOnline;
  }

  /// A scanned barcode: your own food when you have it, archived too;
  /// otherwise Open Food Facts, when that is switched on. Throws
  /// [FoodLookupException] when it could not be asked.
  Future<BarcodeResult> barcode(String code) async {
    final local = await db.nutritionDao.foodByBarcode(code);
    if (local != null) return FoundLocally(local);
    if (!await online()) return const NotFound(lookedUp: false);
    final lookup = newLookup();
    try {
      final product = await lookup.byBarcode(code);
      return product == null
          ? const NotFound(lookedUp: true)
          : FoundOnline(product);
    } finally {
      lookup.close();
    }
  }

  /// Products matching [term] at Open Food Facts; nothing when that is
  /// switched off. Throws [FoodLookupException] when it could not be asked.
  Future<List<OffProduct>> search(String term) async {
    if (!await online()) return const [];
    final lookup = newLookup();
    try {
      return await lookup.search(term);
    } finally {
      lookup.close();
    }
  }
}

@riverpod
NutritionLookup nutritionLookup(Ref ref) {
  final db = ref.watch(databaseProvider);
  return NutritionLookup(
    db: db,
    settings: () => db.settingsDao.ensureInitialized(),
    newLookup: ref.watch(foodLookupFactoryProvider),
  );
}

/// A product of Open Food Facts as a food, before it is stored. Null when
/// it has no kcal: then it has to be filled in first.
FoodDraft? draftOf(OffProduct product) {
  final kcal = product.kcal100g;
  if (kcal == null) return null;
  return FoodDraft(
    name: product.name,
    brand: product.brand,
    barcode: normalizeBarcode(product.barcode),
    kcal100g: kcal,
    protein100g: product.protein100g,
    carbs100g: product.carbs100g,
    fat100g: product.fat100g,
    fiber100g: product.fiber100g,
    source: FoodSource.openFoodFacts,
  );
}

/// The same, with what is known filled in and the rest left for you: for a
/// product without kcal.
FoodDraft partialDraftOf(OffProduct product) => FoodDraft(
  name: product.name,
  brand: product.brand,
  barcode: normalizeBarcode(product.barcode),
  kcal100g: 0,
  protein100g: product.protein100g,
  carbs100g: product.carbs100g,
  fat100g: product.fat100g,
  fiber100g: product.fiber100g,
  source: FoodSource.openFoodFacts,
);

/// A draft as a row the amount sheet can show, before anything is stored.
FoodRow unsavedRow(FoodDraft draft) => FoodRow(
  id: '',
  name: draft.name,
  brand: draft.brand,
  barcode: draft.barcode,
  kcal100g: draft.kcal100g,
  protein100g: draft.protein100g,
  carbs100g: draft.carbs100g,
  fat100g: draft.fat100g,
  fiber100g: draft.fiber100g,
  servingGrams: draft.servingGrams,
  servingName: draft.servingName,
  source: draft.source,
  favorite: false,
  archived: false,
  createdAt: 0,
  updatedAt: 0,
);

/// Stores [draft] as a food, or finds the one that already has its barcode,
/// and gives back the row.
Future<FoodRow> keepFood(NutritionDao dao, FoodDraft draft) async {
  final barcode = draft.barcode;
  if (barcode != null) {
    final existing = await dao.foodByBarcode(barcode);
    if (existing != null) return existing;
  }
  final id = await dao.saveFood(draft);
  return (await dao.foodById(id))!;
}
