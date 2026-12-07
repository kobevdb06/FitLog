import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../calc/nutrition.dart';
import '../database.dart';

part 'nutrition_dao.drift.dart';

const _uuid = Uuid();

/// A food as the edit screen, a scan or Open Food Facts hands it over.
class FoodDraft {
  const FoodDraft({
    required this.name,
    this.brand,
    this.barcode,
    required this.kcal100g,
    this.protein100g,
    this.carbs100g,
    this.fat100g,
    this.fiber100g,
    this.servingGrams,
    this.servingName,
    this.source = FoodSource.own,
  });

  final String name;
  final String? brand;

  /// Already normalized (`normalizeBarcode`).
  final String? barcode;
  final double kcal100g;
  final double? protein100g;
  final double? carbs100g;
  final double? fat100g;
  final double? fiber100g;
  final double? servingGrams;
  final String? servingName;
  final String source;

  Macros get per100g => Macros(
    kcal: kcal100g,
    protein: protein100g,
    carbs: carbs100g,
    fat: fat100g,
  );
}

/// One line of a photo estimate or a coach proposal, as it is to be
/// stored: a name, an amount if known, and its values.
class EntryDraft {
  const EntryDraft({required this.name, this.grams, required this.macros})
    : _snapshot = null;

  const EntryDraft._saved(
    this._snapshot, {
    required this.name,
    required this.grams,
    required this.macros,
  });

  final String name;
  final double? grams;
  final Macros macros;
  final _FoodSnapshot? _snapshot;
}

typedef _FoodSnapshot = ({
  String? foodId,
  double? kcal100g,
  double? protein100g,
  double? carbs100g,
  double? fat100g,
});

/// What you eat, and the foods you eat it from (DECISIONS 320, 321).
@DriftAccessor(tables: [FoodsTable, FoodEntriesTable])
class NutritionDao extends DatabaseAccessor<AppDatabase>
    with _$NutritionDaoMixin {
  NutritionDao(super.db);

  // Foods.

  Future<FoodRow?> foodById(String id) =>
      (select(foodsTable)..where((t) => t.id.equals(id))).getSingleOrNull();

  /// The food with [barcode], archived or not: a product you once took
  /// over is found again without going online.
  Future<FoodRow?> foodByBarcode(String barcode) => (select(
    foodsTable,
  )..where((t) => t.barcode.equals(barcode))).getSingleOrNull();

  /// Your foods that are not archived, by name.
  Stream<List<FoodRow>> watchFoods() =>
      (select(foodsTable)
            ..where((t) => t.archived.equals(false))
            ..orderBy([(t) => OrderingTerm.asc(t.name.lower())]))
          .watch();

  /// Unarchived catalogue foods, by name.
  Stream<List<FoodRow>> watchBaseFoods() =>
      (select(foodsTable)
            ..where(
              (t) =>
                  t.source.equals(FoodSource.base) & t.archived.equals(false),
            )
            ..orderBy([(t) => OrderingTerm.asc(t.name.lower())]))
          .watch();

  /// Local foods whose name or brand holds [query]. Personal foods come
  /// first, then the catalogue, with favourites first and [limit] results
  /// at most within each group. [sources] selects which sources to include.
  Future<List<FoodRow>> searchFoods(
    String query, {
    Set<String>? sources,
    int limit = 30,
  }) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty || limit <= 0 || sources?.isEmpty == true) return const [];
    final like = '%${q.replaceAll('%', '').replaceAll('_', '')}%';

    Future<List<FoodRow>> searchGroup({required bool base}) {
      final group = select(foodsTable)
        ..where((t) {
          final isBase = t.source.equals(FoodSource.base);
          return (base ? isBase : isBase.not()) &
              t.archived.equals(false) &
              (t.name.lower().like(like) | t.brand.lower().like(like));
        })
        ..orderBy([
          (t) => OrderingTerm.desc(t.favorite),
          (t) => OrderingTerm.asc(t.name.lower()),
          (t) => OrderingTerm.asc(t.id),
        ])
        ..limit(limit);
      if (sources != null) group.where((t) => t.source.isIn(sources));
      return group.get();
    }

    return [
      if (sources == null || sources.any((source) => source != FoodSource.base))
        ...await searchGroup(base: false),
      if (sources == null || sources.contains(FoodSource.base))
        ...await searchGroup(base: true),
    ];
  }

  Stream<List<FoodRow>> watchFavorites() =>
      (select(foodsTable)
            ..where((t) => t.favorite.equals(true) & t.archived.equals(false))
            ..orderBy([(t) => OrderingTerm.asc(t.name.lower())]))
          .watch();

  /// The foods you logged last, newest first, each once.
  Stream<List<FoodRow>> watchRecentFoods({int limit = 12}) {
    final last = foodEntriesTable.createdAt.max();
    final query =
        (selectOnly(foodEntriesTable)
              ..addColumns([foodEntriesTable.foodId, last])
              ..where(foodEntriesTable.foodId.isNotNull())
              ..groupBy([foodEntriesTable.foodId])
              ..orderBy([OrderingTerm.desc(last)])
              ..limit(limit * 2))
            .map((row) => row.read(foodEntriesTable.foodId)!);
    return query.watch().asyncMap((ids) async {
      if (ids.isEmpty) return const <FoodRow>[];
      final rows = await (select(
        foodsTable,
      )..where((t) => t.id.isIn(ids) & t.archived.equals(false))).get();
      final byId = {for (final r in rows) r.id: r};
      return [for (final id in ids) ?byId[id]].take(limit).toList();
    });
  }

  /// Adds a food, or changes one: [id] null for a new one. An existing food
  /// keeps its source, including foods from the catalogue or Open Food Facts.
  Future<String> saveFood(FoodDraft draft, {String? id, DateTime? now}) {
    final at = (now ?? DateTime.now()).millisecondsSinceEpoch;
    if (id == null) {
      final foodId = _uuid.v4();
      return into(foodsTable)
          .insert(
            FoodsTableCompanion.insert(
              id: foodId,
              name: draft.name,
              brand: Value(draft.brand),
              barcode: Value(draft.barcode),
              kcal100g: draft.kcal100g,
              protein100g: Value(draft.protein100g),
              carbs100g: Value(draft.carbs100g),
              fat100g: Value(draft.fat100g),
              fiber100g: Value(draft.fiber100g),
              servingGrams: Value(draft.servingGrams),
              servingName: Value(draft.servingName),
              source: Value(draft.source),
              createdAt: at,
              updatedAt: at,
            ),
          )
          .then((_) => foodId);
    }
    return (update(foodsTable)..where((t) => t.id.equals(id)))
        .write(
          FoodsTableCompanion(
            name: Value(draft.name),
            brand: Value(draft.brand),
            barcode: Value(draft.barcode),
            kcal100g: Value(draft.kcal100g),
            protein100g: Value(draft.protein100g),
            carbs100g: Value(draft.carbs100g),
            fat100g: Value(draft.fat100g),
            fiber100g: Value(draft.fiber100g),
            servingGrams: Value(draft.servingGrams),
            servingName: Value(draft.servingName),
            updatedAt: Value(at),
          ),
        )
        .then((_) => id);
  }

  Future<void> setFavorite(String id, {required bool favorite}) =>
      (update(foodsTable)..where((t) => t.id.equals(id))).write(
        FoodsTableCompanion(favorite: Value(favorite)),
      );

  /// Out of the lists; what you logged from it stays, and its barcode is
  /// still found.
  Future<void> setArchived(String id, {required bool archived}) =>
      (update(foodsTable)..where((t) => t.id.equals(id))).write(
        FoodsTableCompanion(
          archived: Value(archived),
          favorite: archived ? const Value(false) : const Value.absent(),
        ),
      );

  // Entries.

  /// The entries of training day [day], in the order they were made.
  Stream<List<FoodEntryRow>> watchDay(int day) =>
      (select(foodEntriesTable)
            ..where((t) => t.day.equals(day))
            ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
          .watch();

  /// The entries of the training days [from] to [to], both included.
  Future<List<FoodEntryRow>> entries({required int from, required int to}) =>
      (select(foodEntriesTable)
            ..where((t) => t.day.isBetweenValues(from, to))
            ..orderBy([
              (t) => OrderingTerm.asc(t.day),
              (t) => OrderingTerm.asc(t.createdAt),
            ]))
          .get();

  Stream<List<FoodEntryRow>> watchEntries({
    required int from,
    required int to,
  }) => (select(
    foodEntriesTable,
  )..where((t) => t.day.isBetweenValues(from, to))).watch();

  Future<FoodEntryRow?> entryById(String id) => (select(
    foodEntriesTable,
  )..where((t) => t.id.equals(id))).getSingleOrNull();

  /// Whether anything was ever logged: the first entry asks "Ook op Start?".
  Stream<bool> watchHasEntries() =>
      (selectOnly(foodEntriesTable)
            ..addColumns([foodEntriesTable.id])
            ..limit(1))
          .watch()
          .map((rows) => rows.isNotEmpty);

  /// [grams] of [food] at [meal] on [day]. The food's values go along as
  /// they are now, so the entry can be changed later without it.
  Future<String> logFood({
    required FoodRow food,
    required double grams,
    required int day,
    required Meal meal,
    String source = EntrySource.food,
    DateTime? now,
  }) => transaction(() async {
    final id = _uuid.v4();
    final per100 = Macros(
      kcal: food.kcal100g,
      protein: food.protein100g,
      carbs: food.carbs100g,
      fat: food.fat100g,
    );
    final values = per100.forGrams(grams);
    await into(foodEntriesTable).insert(
      FoodEntriesTableCompanion.insert(
        id: id,
        day: day,
        meal: meal.wire,
        foodId: Value(food.id),
        name: food.name,
        source: source,
        grams: Value(grams),
        kcal100g: Value(per100.kcal),
        protein100g: Value(per100.protein),
        carbs100g: Value(per100.carbs),
        fat100g: Value(per100.fat),
        kcal: values.kcal,
        protein: Value(values.protein),
        carbs: Value(values.carbs),
        fat: Value(values.fat),
        createdAt: (now ?? DateTime.now()).millisecondsSinceEpoch,
      ),
    );
    await _queueHealthChanges([id]);
    return id;
  });

  /// Writes a group of entries, preserving saved snapshots where supplied.
  Future<List<String>> logEntries(
    List<EntryDraft> drafts, {
    required int day,
    required Meal meal,
    required String source,
    DateTime? now,
  }) => transaction(() async {
    final at = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final ids = <String>[];
    for (final (i, draft) in drafts.indexed) {
      final id = _uuid.v4();
      final grams = draft.grams;
      final snapshot = draft._snapshot;
      final scaled = snapshot == null && grams != null && grams > 0
          ? draft.macros.rescaled(from: grams, to: 100)
          : null;
      // Never a value that is not a number: then there is no amount to go
      // by, and the entry keeps only what it adds up to.
      final per100 = scaled != null && scaled.kcal.isFinite ? scaled : null;
      await into(foodEntriesTable).insert(
        FoodEntriesTableCompanion.insert(
          id: id,
          day: day,
          meal: meal.wire,
          foodId: Value(snapshot?.foodId),
          name: draft.name,
          source: source,
          grams: Value(grams),
          kcal100g: Value(snapshot?.kcal100g ?? per100?.kcal),
          protein100g: Value(snapshot?.protein100g ?? per100?.protein),
          carbs100g: Value(snapshot?.carbs100g ?? per100?.carbs),
          fat100g: Value(snapshot?.fat100g ?? per100?.fat),
          kcal: draft.macros.kcal,
          protein: Value(draft.macros.protein),
          carbs: Value(draft.macros.carbs),
          fat: Value(draft.macros.fat),
          // Kept in the order they were given.
          createdAt: at + i,
        ),
      );
      ids.add(id);
    }
    await _queueHealthChanges(ids);
    return ids;
  });

  /// Another amount: the values follow from the ones per 100 g the entry
  /// carries. Nothing for an entry without them.
  Future<void> setGrams(String id, double grams) => transaction(() async {
    final row = await entryById(id);
    final kcal100g = row?.kcal100g;
    if (row == null || kcal100g == null) return;
    final values = Macros(
      kcal: kcal100g,
      protein: row.protein100g,
      carbs: row.carbs100g,
      fat: row.fat100g,
    ).forGrams(grams);
    // Never a value that is not a number in the log.
    if (!values.kcal.isFinite) return;
    await _updateEntry(
      id,
      FoodEntriesTableCompanion(
        grams: Value(grams),
        kcal: Value(values.kcal),
        protein: Value(values.protein),
        carbs: Value(values.carbs),
        fat: Value(values.fat),
      ),
    );
  });

  /// The values of an entry typed in directly, such as a quick one.
  Future<void> setValues(String id, Macros values, {String? name}) =>
      transaction(
        () => _updateEntry(
          id,
          FoodEntriesTableCompanion(
            name: name == null ? const Value.absent() : Value(name),
            kcal: Value(values.kcal),
            protein: Value(values.protein),
            carbs: Value(values.carbs),
            fat: Value(values.fat),
          ),
        ),
      );

  Future<void> setMeal(String id, Meal meal) => transaction(
    () => _updateEntry(id, FoodEntriesTableCompanion(meal: Value(meal.wire))),
  );

  /// Gone; the row comes back for *ongedaan maken*.
  Future<FoodEntryRow?> deleteEntry(String id) => transaction(() async {
    final row = await entryById(id);
    if (row != null) {
      await (delete(foodEntriesTable)..where((t) => t.id.equals(id))).go();
      await _queueHealthChanges([id], deleting: true);
    }
    return row;
  });

  /// An entry back as it was. Its food may be gone since; then it comes
  /// back without one.
  Future<void> restoreEntry(FoodEntryRow row) => transaction(() async {
    final foodId = row.foodId;
    final food = foodId == null ? null : await foodById(foodId);
    final existing = await entryById(row.id);
    await into(foodEntriesTable).insertOnConflictUpdate(
      row.copyWith(
        foodId: Value(food?.id),
        healthId: Value(existing?.healthId ?? row.healthId),
      ),
    );
    await _queueHealthChanges([row.id]);
  });

  Future<void> _updateEntry(
    String id,
    FoodEntriesTableCompanion changes,
  ) async {
    final updated = await (update(
      foodEntriesTable,
    )..where((t) => t.id.equals(id))).write(changes);
    if (updated != 0) await _queueHealthChanges([id]);
  }

  Future<bool> enableHealthWriting({required DateTime now}) =>
      transaction(() async {
        final settings = await attachedDatabase.settingsDao.getSettings();
        // Checked again when the permission comes back: nutrition switched
        // off meanwhile is off (DECISIONS 334).
        if (!settings.healthConnectEnabled || !settings.trackNutrition) {
          return false;
        }
        if (settings.nutritionHealthWrite) return true;
        await attachedDatabase.settingsDao.updateSettings(
          const AppSettingsTableCompanion(nutritionHealthWrite: Value(true)),
        );
        final today = nutritionDay(now.toLocal());
        final firstDay = DateTime(
          today ~/ 10000,
          today ~/ 100 % 100,
          today % 100 - 29,
          12,
        );
        final recent = await entries(from: nutritionDay(firstDay), to: today);
        await _queueHealthChanges(recent.map((row) => row.id));
        return true;
      });

  /// Nutrition off, and with it the writing to Health Connect and what
  /// still waits, at once (DECISIONS 334).
  Future<void> turnNutritionOff() => transaction(() async {
    await attachedDatabase.settingsDao.updateSettings(
      const AppSettingsTableCompanion(
        trackNutrition: Value(false),
        nutritionHealthWrite: Value(false),
      ),
    );
    await delete(attachedDatabase.nutritionHealthQueueTable).go();
  });

  Future<void> disableHealthWriting() => transaction(() async {
    await attachedDatabase.settingsDao.updateSettings(
      const AppSettingsTableCompanion(nutritionHealthWrite: Value(false)),
    );
    await delete(attachedDatabase.nutritionHealthQueueTable).go();
  });

  Selectable<NutritionHealthQueueRow> _healthQueue() =>
      select(attachedDatabase.nutritionHealthQueueTable)..orderBy([
        (t) => OrderingTerm.asc(t.createdAt),
        (t) => OrderingTerm.asc(t.entryId),
      ]);

  Stream<List<NutritionHealthQueueRow>> watchHealthQueue() =>
      _healthQueue().watch();

  Future<List<NutritionHealthQueueRow>> healthQueue() => _healthQueue().get();

  Expression<bool> Function($NutritionHealthQueueTableTable) _sameWork(
    NutritionHealthQueueRow work,
  ) =>
      (t) =>
          t.entryId.equals(work.entryId) &
          t.op.equals(work.op) &
          t.createdAt.equals(work.createdAt);

  Future<bool> isHealthWorkCurrent(NutritionHealthQueueRow work) async =>
      await (select(
        attachedDatabase.nutritionHealthQueueTable,
      )..where(_sameWork(work))).getSingleOrNull() !=
      null;

  Future<void> completeHealthWork(NutritionHealthQueueRow work) async {
    await (delete(
      attachedDatabase.nutritionHealthQueueTable,
    )..where(_sameWork(work))).go();
  }

  /// Call inside the same transaction as the entry changes. The entry id
  /// identifies the remote record; health_id stores its decimal version.
  /// Seed versions from the clock to keep undo and re-enabling safe across
  /// drains, and advance past the stored version even if the clock goes back.
  Future<void> _queueHealthChanges(
    Iterable<String> ids, {
    bool deleting = false,
  }) async {
    if (ids.isEmpty) return;
    final settings = await (select(
      attachedDatabase.appSettingsTable,
    )..where((t) => t.id.equals(kSingletonId))).getSingleOrNull();
    if (settings?.nutritionHealthWrite != true) return;
    final queue = attachedDatabase.nutritionHealthQueueTable;
    for (final id in ids) {
      final pending = await (select(
        queue,
      )..where((t) => t.entryId.equals(id))).getSingleOrNull();
      final row = deleting ? null : await entryById(id);
      if (!deleting && row == null) continue;
      var revision = DateTime.now().microsecondsSinceEpoch;
      final previous = int.tryParse(row?.healthId ?? '') ?? 0;
      if (revision <= previous) revision = previous + 1;
      if (pending != null && revision <= pending.createdAt) {
        revision = pending.createdAt + 1;
      }
      if (row != null) {
        await (update(foodEntriesTable)..where((t) => t.id.equals(id))).write(
          FoodEntriesTableCompanion(healthId: Value('$revision')),
        );
      }
      await into(queue).insertOnConflictUpdate(
        NutritionHealthQueueRow(
          entryId: id,
          op: deleting ? 'delete' : 'upsert',
          createdAt: revision,
        ),
      );
    }
  }

  /// Totals for logged training days in an inclusive range. SQL sums only
  /// known protein values and returns null when none of them are known.
  Stream<
    List<({int day, double kcal, double? protein, bool proteinIncomplete})>
  >
  watchDailyIntake({required int from, required int to}) {
    final t = foodEntriesTable;
    final kcal = t.kcal.sum();
    final protein = t.protein.sum();
    final knownProtein = t.protein.count();
    final entries = t.day.count();
    final query = selectOnly(t)
      ..addColumns([t.day, kcal, protein, knownProtein, entries])
      ..where(t.day.isBetweenValues(from, to))
      ..groupBy([t.day]);
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          (
            day: row.read(t.day)!,
            kcal: row.read(kcal)!,
            protein: row.read(protein),
            proteinIncomplete: row.read(knownProtein)! < row.read(entries)!,
          ),
      ],
    );
  }

  // Saved meals and copying.

  $FoodMealsTableTable get _foodMealsTable => attachedDatabase.foodMealsTable;
  $FoodMealItemsTableTable get _foodMealItemsTable =>
      attachedDatabase.foodMealItemsTable;

  Stream<List<FoodMealRow>> watchMeals() =>
      (select(_foodMealsTable)..orderBy([
            (t) => OrderingTerm.asc(t.name.lower()),
            (t) => OrderingTerm.asc(t.id),
          ]))
          .watch();

  Selectable<FoodMealItemRow> _mealItems(String mealId) =>
      select(_foodMealItemsTable)
        ..where((t) => t.mealId.equals(mealId))
        ..orderBy([
          (t) => OrderingTerm.asc(t.sortOrder),
          (t) => OrderingTerm.asc(t.id),
        ]);

  Stream<List<FoodMealItemRow>> watchMealItems(String mealId) =>
      _mealItems(mealId).watch();

  Future<String> saveMeal(
    String name, {
    ({int day, Meal meal})? from,
    DateTime? now,
  }) => transaction(() async {
    final id = _uuid.v4();
    final at = (now ?? DateTime.now()).millisecondsSinceEpoch;
    await into(_foodMealsTable).insert(
      FoodMealsTableCompanion.insert(
        id: id,
        name: _mealName(name),
        createdAt: at,
        updatedAt: at,
      ),
    );
    if (from != null) {
      final rows = await _entriesToCopy(from.day, from.meal);
      await batch((batch) {
        batch.insertAll(_foodMealItemsTable, [
          for (final (index, row) in rows.indexed)
            FoodMealItemRow(
              id: _uuid.v4(),
              mealId: id,
              foodId: row.foodId,
              name: row.name,
              grams: row.grams,
              kcal100g: row.kcal100g,
              protein100g: row.protein100g,
              carbs100g: row.carbs100g,
              fat100g: row.fat100g,
              kcal: row.kcal,
              protein: row.protein,
              carbs: row.carbs,
              fat: row.fat,
              sortOrder: index,
            ),
        ]);
      });
    }
    return id;
  });

  static String _mealName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ArgumentError.value(name, 'name');
    return trimmed;
  }

  Future<void> renameMeal(String id, String name) =>
      (update(_foodMealsTable)..where((t) => t.id.equals(id))).write(
        FoodMealsTableCompanion(
          name: Value(_mealName(name)),
          updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
        ),
      );

  Future<void> deleteMeal(String id) =>
      (delete(_foodMealsTable)..where((t) => t.id.equals(id))).go();

  Future<void> _touchMeal(String id) =>
      (update(_foodMealsTable)..where((t) => t.id.equals(id))).write(
        FoodMealsTableCompanion(
          updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
        ),
      );

  Future<bool> addMealFood(String mealId, String foodId, double grams) =>
      transaction(() async {
        final food = await foodById(foodId);
        if (food == null || food.archived || !_validMealGrams(grams)) {
          return false;
        }
        final meal = await (select(
          _foodMealsTable,
        )..where((t) => t.id.equals(mealId))).getSingleOrNull();
        if (meal == null) return false;
        final values = Macros(
          kcal: food.kcal100g,
          protein: food.protein100g,
          carbs: food.carbs100g,
          fat: food.fat100g,
        ).forGrams(grams);
        if (!_finiteMacros(values)) return false;
        final items = await _mealItems(mealId).get();
        await into(_foodMealItemsTable).insert(
          FoodMealItemRow(
            id: _uuid.v4(),
            mealId: mealId,
            foodId: foodId,
            name: food.name,
            grams: grams,
            kcal100g: food.kcal100g,
            protein100g: food.protein100g,
            carbs100g: food.carbs100g,
            fat100g: food.fat100g,
            kcal: values.kcal,
            protein: values.protein,
            carbs: values.carbs,
            fat: values.fat,
            sortOrder: items.isEmpty ? 0 : items.last.sortOrder + 1,
          ),
        );
        await _touchMeal(mealId);
        return true;
      });

  Future<void> deleteMealItem(String mealId, String itemId) =>
      transaction(() async {
        final deleted = await (delete(
          _foodMealItemsTable,
        )..where((t) => t.id.equals(itemId) & t.mealId.equals(mealId))).go();
        if (deleted > 0) await _touchMeal(mealId);
      });

  Future<bool> setMealItemGrams(String mealId, String itemId, double grams) =>
      transaction(() async {
        if (!_validMealGrams(grams)) return false;
        final item =
            await (select(_foodMealItemsTable)
                  ..where((t) => t.id.equals(itemId) & t.mealId.equals(mealId)))
                .getSingleOrNull();
        if (item == null) return false;
        final factor = grams / 100;
        final values = Macros(
          kcal: item.kcal100g == null ? item.kcal : item.kcal100g! * factor,
          protein: item.protein100g == null
              ? item.protein
              : item.protein100g! * factor,
          carbs: item.carbs100g == null ? item.carbs : item.carbs100g! * factor,
          fat: item.fat100g == null ? item.fat : item.fat100g! * factor,
        );
        if (!_finiteMacros(values)) return false;
        await (update(
          _foodMealItemsTable,
        )..where((t) => t.id.equals(itemId))).write(
          FoodMealItemsTableCompanion(
            grams: Value(grams),
            kcal: Value(values.kcal),
            protein: Value(values.protein),
            carbs: Value(values.carbs),
            fat: Value(values.fat),
          ),
        );
        await _touchMeal(mealId);
        return true;
      });

  static bool _validMealGrams(double grams) => grams.isFinite && grams > 0;

  static bool _finiteMacros(Macros values) => [
    values.kcal,
    values.protein,
    values.carbs,
    values.fat,
  ].whereType<double>().every((value) => value.isFinite);

  Future<List<String>> logMeal(
    String id, {
    required int day,
    required Meal meal,
    DateTime? now,
  }) => transaction(() async {
    final items = await _mealItems(id).get();
    return logEntries(
      [
        for (final item in items)
          EntryDraft._saved(
            (
              foodId: item.foodId,
              kcal100g: item.kcal100g,
              protein100g: item.protein100g,
              carbs100g: item.carbs100g,
              fat100g: item.fat100g,
            ),
            name: item.name,
            grams: item.grams,
            macros: Macros(
              kcal: item.kcal,
              protein: item.protein,
              carbs: item.carbs,
              fat: item.fat,
            ),
          ),
      ],
      day: day,
      meal: meal,
      source: EntrySource.meal,
      now: now,
    );
  });

  Future<List<FoodEntryRow>> _entriesToCopy(int day, Meal? meal) =>
      (select(foodEntriesTable)
            ..where(
              (t) =>
                  t.day.equals(day) &
                  (meal == null
                      ? const Constant(true)
                      : t.meal.equals(meal.wire)),
            )
            ..orderBy([
              (t) => OrderingTerm.asc(t.createdAt),
              (t) => OrderingTerm.asc(t.id),
            ]))
          .get();

  /// Copies a day's entries, or just one meal. The yesterday shortcut
  /// also checks that the target meal is still empty inside the transaction.
  Future<List<String>> copyEntries({
    required int from,
    required int to,
    Meal? meal,
    bool onlyIfEmpty = false,
    DateTime? now,
  }) => transaction(() async {
    // A day onto itself would only double it.
    if (from == to) return [];
    if (onlyIfEmpty && (await _entriesToCopy(to, meal)).isNotEmpty) return [];
    final rows = await _entriesToCopy(from, meal);
    final at = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final ids = <String>[];
    for (final (index, row) in rows.indexed) {
      ids.addAll(
        await logEntries(
          [
            EntryDraft._saved(
              (
                foodId: row.foodId,
                kcal100g: row.kcal100g,
                protein100g: row.protein100g,
                carbs100g: row.carbs100g,
                fat100g: row.fat100g,
              ),
              name: row.name,
              grams: row.grams,
              macros: row.macros,
            ),
          ],
          day: to,
          meal: Meal.fromWire(row.meal),
          source: row.source,
          now: DateTime.fromMillisecondsSinceEpoch(at + index),
        ),
      );
    }
    return ids;
  });

  /// Removes just the entries created by one log or copy operation.
  Future<void> undoLoggedEntries(List<String> ids) => transaction(() async {
    for (final id in ids) {
      await deleteEntry(id);
    }
  });
}

/// The values an entry adds up to.
extension FoodEntryMacros on FoodEntryRow {
  Macros get macros =>
      Macros(kcal: kcal, protein: protein, carbs: carbs, fat: fat);
}
