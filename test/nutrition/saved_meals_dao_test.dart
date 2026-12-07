import 'package:fitlog/core/calc/nutrition.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

void main() {
  const yesterday = 20261130;
  const today = 20261201;
  final originalTime = DateTime(2026, 12, 1, 2);
  final copyTime = DateTime(2026, 12, 1, 12);
  late AppDatabase db;
  late NutritionDao dao;

  setUp(() {
    db = createTestDatabase();
    dao = db.nutritionDao;
  });
  tearDown(() => db.close());

  Future<String> logOats() async {
    final id = await dao.saveFood(
      const FoodDraft(name: 'Havermout', kcal100g: 390, carbs100g: 64),
    );
    return dao.logFood(
      food: (await dao.foodById(id))!,
      grams: 60,
      day: yesterday,
      meal: Meal.breakfast,
      now: originalTime,
    );
  }

  Future<void> logSnack(Meal meal) => dao.logEntries(
    const [EntryDraft(name: 'Cake', macros: Macros(kcal: 125))],
    day: yesterday,
    meal: meal,
    source: EntrySource.quick,
    now: originalTime.add(const Duration(seconds: 1)),
  );

  test('saved values survive edits, food deletion and meal deletion', () async {
    final original = (await dao.entryById(await logOats()))!;
    await logSnack(Meal.breakfast);
    final id = await dao.saveMeal(
      ' Mijn ontbijt ',
      from: (day: yesterday, meal: Meal.breakfast),
    );
    expect((await dao.watchMeals().first).single.name, 'Mijn ontbijt');
    await dao.renameMeal(id, 'Vroeg ontbijt');
    expect((await dao.watchMeals().first).single.name, 'Vroeg ontbijt');

    final items = await dao.watchMealItems(id).first;
    expect(items.map((item) => item.name), ['Havermout', 'Cake']);
    final oats = items.first;
    expect(oats.foodId, original.foodId);
    for (final invalid in [double.nan, double.infinity, 0.0, -1.0, 1e308]) {
      expect(await dao.setMealItemGrams(id, oats.id, invalid), isFalse);
    }
    expect((await dao.watchMealItems(id).first).first.grams, 60);
    expect(await dao.setMealItemGrams(id, oats.id, 100), isTrue);
    expect(await dao.setMealItemGrams(id, items.last.id, 80), isTrue);

    await (db.delete(
      db.foodsTable,
    )..where((t) => t.id.equals(oats.foodId!))).go();
    expect((await dao.watchMealItems(id).first).first.foodId, isNull);
    final logged = await dao.logMeal(id, day: today, meal: Meal.lunch);
    final rows = await dao.watchDay(today).first;
    expect(rows.map((row) => row.id), logged);
    expect(rows.map((row) => row.meal), everyElement(Meal.lunch.wire));
    expect(rows.map((row) => row.source), everyElement(EntrySource.meal));
    expect(rows.first.kcal, 390);
    expect(rows.first.carbs100g, 64);
    expect(rows.first.protein, isNull);
    expect(rows.first.foodId, isNull);
    expect(rows.last.kcal100g, isNull);
    expect(rows.last.kcal, 125);
    expect(rows.last.grams, 80);

    await dao.deleteMealItem(id, items.last.id);
    expect((await dao.watchMealItems(id).first).single.id, oats.id);
    await dao.deleteMeal(id);
    expect(await dao.watchMeals().first, isEmpty);
    expect(await dao.watchMealItems(id).first, isEmpty);
    expect(await dao.watchDay(today).first, rows);
    expect((await dao.entryById(original.id))!.grams, 60);
    await dao.undoLoggedEntries(logged);
    expect(await dao.watchDay(today).first, isEmpty);
  });

  test('an empty meal can take a food without logging it', () async {
    final original = (await dao.entryById(await logOats()))!;
    final id = await dao.saveMeal('Havermout');
    expect(await dao.logMeal(id, day: today, meal: Meal.dinner), isEmpty);
    expect(await dao.addMealFood(id, original.foodId!, 25), isTrue);
    final item = (await dao.watchMealItems(id).first).single;
    expect(item.kcal, 97.5);
    expect(item.protein, isNull);
    expect(await dao.watchDay(today).first, isEmpty);
  });

  test(
    'copies a meal or a day with new ids and times, and undoes by id',
    () async {
      final original = (await dao.entryById(await logOats()))!;
      await logSnack(Meal.snack);
      await db.customStatement(
        'UPDATE food_entries SET health_id = ? WHERE id = ?',
        ['old-health-id', original.id],
      );
      final first = await dao.copyEntries(
        from: yesterday,
        to: today,
        meal: Meal.breakfast,
        onlyIfEmpty: true,
        now: copyTime,
      );
      expect(first, hasLength(1));
      expect(
        await dao.copyEntries(
          from: yesterday,
          to: today,
          meal: Meal.breakfast,
          onlyIfEmpty: true,
        ),
        isEmpty,
      );
      final all = await dao.copyEntries(
        from: yesterday,
        to: today,
        now: copyTime,
      );
      expect(all, hasLength(2));
      // A day onto itself would only double it.
      expect(await dao.copyEntries(from: today, to: today), isEmpty);
      final copied = (await dao.entryById(all.first))!;
      expect(copied.id, isNot(original.id));
      expect(copied.day, today);
      expect(copied.createdAt, copyTime.millisecondsSinceEpoch);
      expect(copied.healthId, isNull);
      expect(copied.source, original.source);
      expect(copied.foodId, original.foodId);
      expect(copied.kcal100g, original.kcal100g);
      expect(copied.macros, original.macros);
      expect((await dao.entryById(all.last))!.meal, Meal.snack.wire);

      await dao.undoLoggedEntries(all);
      await dao.undoLoggedEntries(all);
      expect((await dao.watchDay(today).first).single.id, first.single);
      expect(await dao.watchDay(yesterday).first, hasLength(2));
    },
  );

  test(
    'a failing second insert rolls back both logging and day copy',
    () async {
      await logOats();
      await logSnack(Meal.breakfast);
      final id = await dao.saveMeal(
        'Ontbijt',
        from: (day: yesterday, meal: Meal.breakfast),
      );
      await db.customStatement("""
      CREATE TRIGGER reject_cake BEFORE INSERT ON food_entries
      WHEN NEW.name = 'Cake'
      BEGIN SELECT RAISE(ABORT, 'no cake'); END
      """);
      await expectLater(
        dao.logMeal(id, day: today, meal: Meal.lunch),
        throwsA(isA<Exception>()),
      );
      await expectLater(
        dao.copyEntries(from: yesterday, to: today),
        throwsA(isA<Exception>()),
      );
      expect(await dao.watchDay(today).first, isEmpty);
      expect(await dao.watchDay(yesterday).first, hasLength(2));
    },
  );
}
