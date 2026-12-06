import 'dart:convert';

import 'package:fitlog/core/calc/nutrition.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/db/food_seeder.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

import '../../tool/build_food_seed.dart' show foodSeedNamespace;
import '../widget/helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<Map<String, dynamic>> foods;
  late Map<String, String> idsByKey;
  const macroFields = ['protein_100g', 'carbs_100g', 'fat_100g', 'fiber_100g'];

  setUpAll(() async {
    final raw = await rootBundle.loadString(kFoodSeedAsset);
    final catalog = jsonDecode(raw) as Map<String, dynamic>;
    foods = (catalog['foods'] as List).cast<Map<String, dynamic>>();
    idsByKey = {
      for (final food in foods) food['key'] as String: food['id'] as String,
    };
  });

  test('the catalogue has stable ids and valid per-100 g values', () {
    expect(foods.length, inInclusiveRange(270, 340));
    expect(idsByKey.length, foods.length);
    expect(idsByKey.values.toSet().length, foods.length);

    final keyPattern = RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$');
    for (final food in foods) {
      final key = food['key'] as String;
      expect(key, matches(keyPattern));
      expect(
        food['id'],
        const Uuid().v5(foodSeedNamespace, 'fitlog-food:$key'),
      );
      expect(food['name'], isNotEmpty, reason: key);
      expect(food['fdc_id'], isA<int>().having((id) => id, 'id', isPositive));
      expect(food, isNot(contains('barcode')), reason: key);

      final kcal = food['kcal_100g'] as num;
      expect(kcal.isFinite && kcal >= 0, isTrue, reason: key);
      var total = 0.0;
      for (final field in macroFields) {
        expect(food, contains(field), reason: key);
        final value = food[field] as num?;
        if (value == null) continue;
        expect(value.isFinite && value >= 0, isTrue, reason: '$key $field');
        total += value;
      }
      expect(total, lessThanOrEqualTo(100.000000001), reason: key);
      if (food['serving_name'] == null) {
        expect(food['serving_grams'], isNull, reason: key);
      } else {
        expect(food['serving_name'], isNotEmpty, reason: key);
        expect(food['serving_grams'], isPositive, reason: key);
      }
    }

    Map<String, dynamic> byKey(String key) =>
        foods.singleWhere((food) => food['key'] == key);

    final apple = byKey('appel');
    expect(apple['carbs_100g'], closeTo(11.41, 0.001));
    expect(apple['fiber_100g'], 2.4);
    final tempeh = byKey('tempeh');
    expect(tempeh['fiber_100g'], isNull);
    expect(tempeh['carbs_100g'], isNull);
  });

  test('seeding restores a missing id and keeps every existing row', () async {
    final db = createTestDatabase();
    addTearDown(db.close);
    final dao = db.nutritionDao;
    final seeder = FoodSeeder(db);

    await seeder.seedIfNeeded();
    final initial = await dao.watchBaseFoods().first;
    expect(initial, hasLength(foods.length));
    expect(
      initial.every(
        (food) => !food.favorite && !food.archived && food.barcode == null,
      ),
      isTrue,
    );
    final eggId = idsByKey['ei']!;
    final egg = (await dao.foodById(eggId))!;
    expect(egg.servingName, '1 stuk');
    expect(egg.servingGrams, 50);
    await dao.saveFood(
      const FoodDraft(name: 'Mijn ei', kcal100g: 144, protein100g: 13),
      id: eggId,
    );
    await dao.setFavorite(eggId, favorite: true);
    final edited = (await dao.foodById(eggId))!;
    expect(edited.source, FoodSource.base);
    expect(edited.name, 'Mijn ei');
    expect(edited.favorite, isTrue);
    final appleId = idsByKey['appel']!;
    await dao.setArchived(appleId, archived: true);
    final archived = (await dao.foodById(appleId))!;
    expect(archived.archived, isTrue);

    // A row from a previous catalogue may keep the overall count the same.
    final riceId = idsByKey['rijst-gekookt']!;
    await (db.delete(db.foodsTable)..where((t) => t.id.equals(riceId))).go();
    await dao.saveFood(
      const FoodDraft(
        name: 'Oud basisproduct',
        kcal100g: 30,
        source: FoodSource.base,
      ),
    );
    await seeder.seedIfNeeded();
    expect(await dao.foodById(riceId), isNotNull);
    expect(await dao.foodById(eggId), edited);
    expect(await dao.foodById(appleId), archived);

    final afterRepair = await db.select(db.foodsTable).get();
    await seeder.seedIfNeeded();
    expect(await db.select(db.foodsTable).get(), unorderedEquals(afterRepair));
  });
}
