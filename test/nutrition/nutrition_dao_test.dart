import 'package:fitlog/core/calc/nutrition.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// What you eat, stored: foods, entries that carry their own values, and
/// what survives a food changing or going (DECISIONS 320, 321).
void main() {
  late AppDatabase db;
  const day = 20261205;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
  });
  tearDown(() => db.close());

  Future<FoodRow> food(
    String name, {
    String? barcode,
    double kcal = 100,
    double? protein = 10,
    String source = FoodSource.own,
  }) async {
    final id = await db.nutritionDao.saveFood(
      FoodDraft(
        name: name,
        barcode: barcode,
        kcal100g: kcal,
        protein100g: protein,
        carbs100g: 5,
        fat100g: 2,
        source: source,
      ),
    );
    return (await db.nutritionDao.foodById(id))!;
  }

  test('everything is off and without targets on a new install', () async {
    final settings = await db.settingsDao.ensureInitialized();
    expect(settings.trackNutrition, isFalse);
    expect(settings.nutritionOnline, isFalse);
    expect(settings.nutritionPhotoOk, isFalse);
    expect(settings.targetKcal, isNull);
  });

  test('food search limits each group and keeps favourites first', () async {
    final dao = db.nutritionDao;
    final local = await food('Yoghurt A');
    final online = await food('Yoghurt Z', source: FoodSource.openFoodFacts);
    final baseA = await food('Yoghurt Basis A', source: FoodSource.base);
    final baseZ = await food('Yoghurt Basis Z', source: FoodSource.base);
    final archived = await food('Yoghurt Basis B', source: FoodSource.base);
    await dao.setFavorite(online.id, favorite: true);
    await dao.setFavorite(baseZ.id, favorite: true);
    await dao.setArchived(archived.id, archived: true);
    final byBrand = await dao.saveFood(
      const FoodDraft(name: 'Naturel', brand: 'Yoghurt Merk', kcal100g: 100),
    );

    Future<List<String>> search({Set<String>? sources, int limit = 30}) async {
      final matches = await dao.searchFoods(
        ' YOGHURT ',
        sources: sources,
        limit: limit,
      );
      return matches.map((row) => row.id).toList();
    }

    expect(await search(), [online.id, byBrand, local.id, baseZ.id, baseA.id]);
    expect(await search(limit: 1), [online.id, baseZ.id]);
    expect(await search(sources: {FoodSource.own, FoodSource.openFoodFacts}), [
      online.id,
      byBrand,
      local.id,
    ]);
    expect(await search(sources: {FoodSource.openFoodFacts}), [online.id]);
    expect(await search(sources: {FoodSource.base}), [baseZ.id, baseA.id]);
    expect(await search(sources: {}), isEmpty);
    expect(await dao.searchFoods(' '), isEmpty);
    expect((await dao.watchBaseFoods().first).map((row) => row.id), [
      baseA.id,
      baseZ.id,
    ]);
  });

  test('an entry carries the food as it was, so a later change to the food '
      'leaves it be, and its amount can still change', () async {
    final kwark = await food('Kwark', kcal: 60, protein: 10);
    final id = await db.nutritionDao.logFood(
      food: kwark,
      grams: 250,
      day: day,
      meal: Meal.breakfast,
    );
    await db.nutritionDao.saveFood(
      const FoodDraft(name: 'Kwark', kcal100g: 90, protein100g: 12),
      id: kwark.id,
    );
    var entry = (await db.nutritionDao.entryById(id))!;
    expect(entry.kcal, 150);
    expect(entry.protein, 25);

    await db.nutritionDao.setGrams(id, 100);
    entry = (await db.nutritionDao.entryById(id))!;
    expect(entry.kcal, 60, reason: 'from the values it carries, not the food');
    expect(entry.protein, 10);
    expect(entry.grams, 100);
  });

  test('a food that goes leaves what you ate from it, which can still '
      'change its amount', () async {
    final rijst = await food('Rijst', kcal: 130, protein: 2.7);
    final id = await db.nutritionDao.logFood(
      food: rijst,
      grams: 200,
      day: day,
      meal: Meal.dinner,
    );
    await db.customStatement("DELETE FROM foods WHERE id = '${rijst.id}'");
    await db.nutritionDao.setGrams(id, 100);
    final entry = (await db.nutritionDao.entryById(id))!;
    expect(entry.foodId, isNull);
    expect(entry.name, 'Rijst');
    expect(entry.kcal, 130);
  });

  test('a quick entry, or the lines of an estimate, go in at once, with '
      'unknown macros left unknown', () async {
    final ids = await db.nutritionDao.logEntries(
      const [
        EntryDraft(
          name: 'Spaghetti',
          grams: 300,
          macros: Macros(kcal: 450, protein: 15, carbs: 80, fat: 8),
        ),
        EntryDraft(name: 'Taart', macros: Macros(kcal: 350)),
      ],
      day: day,
      meal: Meal.dinner,
      source: EntrySource.photo,
    );
    final rows = await db.nutritionDao.entries(from: day, to: day);
    expect(rows.map((r) => r.id), ids, reason: 'in the order given');
    expect(rows.first.kcal100g, 150, reason: 'per 100 g, so grams can change');
    expect(rows.last.grams, isNull);
    expect(rows.last.protein, isNull);
    expect(rows.every((r) => r.source == EntrySource.photo), isTrue);

    final totals = NutritionTotals.of(rows.map((r) => r.macros));
    expect(totals.kcal, 800);
    expect(totals.protein.known, 15);
    expect(totals.protein.missing, 1);

    await db.nutritionDao.setGrams(ids.first, 150);
    expect((await db.nutritionDao.entryById(ids.first))!.kcal, 225);
  });

  test('none of an estimate goes in when one line cannot', () async {
    // NaN is stored as NULL, which kcal does not take: the second line
    // fails, and the first must not stay behind.
    await expectLater(
      db.nutritionDao.logEntries(
        const [
          EntryDraft(name: 'Brood', macros: Macros(kcal: 250)),
          EntryDraft(
            name: 'Kapot',
            macros: Macros(kcal: double.nan),
          ),
        ],
        day: day,
        meal: Meal.lunch,
        source: EntrySource.photo,
      ),
      throwsA(anything),
    );
    expect(await db.nutritionDao.entries(from: day, to: day), isEmpty);
  });

  test('a deleted entry comes back as it was', () async {
    final brood = await food('Brood');
    final id = await db.nutritionDao.logFood(
      food: brood,
      grams: 70,
      day: day,
      meal: Meal.lunch,
    );
    final gone = (await db.nutritionDao.deleteEntry(id))!;
    expect(await db.nutritionDao.entryById(id), isNull);
    await db.nutritionDao.restoreEntry(gone);
    final back = (await db.nutritionDao.entryById(id))!;
    expect(back.foodId, brood.id);
    expect(back.kcal, 70);
  });

  test('a product is found by its barcode, archived too, so it never has '
      'to be looked up again', () async {
    final cola = await food(
      'Cola',
      barcode: '5449000000996',
      source: FoodSource.openFoodFacts,
    );
    await db.nutritionDao.setArchived(cola.id, archived: true);
    final found = await db.nutritionDao.foodByBarcode('5449000000996');
    expect(found?.id, cola.id);
    expect(found?.source, FoodSource.openFoodFacts);
    expect(await db.nutritionDao.searchFoods('cola'), isEmpty);
  });

  test('two foods cannot share a barcode, but many can have none', () async {
    await food('A', barcode: '96385074');
    await food('B');
    await food('C');
    await expectLater(food('D', barcode: '96385074'), throwsA(anything));
  });

  test(
    'searching stays on the phone, by name or brand, favourites first',
    () async {
      final appel = await food('Appel');
      await food('Appelsap');
      await db.nutritionDao.saveFood(
        const FoodDraft(name: 'Yoghurt', brand: 'Appelhof', kcal100g: 70),
      );
      await db.nutritionDao.setFavorite(appel.id, favorite: true);
      final found = await db.nutritionDao.searchFoods('APPEL');
      expect(found.map((f) => f.name), ['Appel', 'Appelsap', 'Yoghurt']);
      expect(await db.nutritionDao.searchFoods('  '), isEmpty);
      expect(
        await db.nutritionDao.searchFoods('%'),
        hasLength(3),
        reason: 'a wildcard typed is not one',
      );
    },
  );

  test('the recent foods are the ones logged last, each once', () async {
    final a = await food('A');
    final b = await food('B');
    final c = await food('C');
    var at = DateTime(2026, 12, 5, 8);
    for (final f in [a, b, a, c]) {
      at = at.add(const Duration(minutes: 1));
      await db.nutritionDao.logFood(
        food: f,
        grams: 100,
        day: day,
        meal: Meal.snack,
        now: at,
      );
    }
    await db.nutritionDao.setArchived(b.id, archived: true);
    final recent = await db.nutritionDao.watchRecentFoods().first;
    expect(recent.map((f) => f.name), ['C', 'A']);
  });

  test('whether anything was ever logged', () async {
    expect(await db.nutritionDao.watchHasEntries().first, isFalse);
    await db.nutritionDao.logEntries(
      const [EntryDraft(name: 'Banaan', macros: Macros(kcal: 90))],
      day: day,
      meal: Meal.snack,
      source: EntrySource.quick,
    );
    expect(await db.nutritionDao.watchHasEntries().first, isTrue);
  });
}
