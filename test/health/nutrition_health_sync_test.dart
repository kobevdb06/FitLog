import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/calc/nutrition.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/features/health/data/nutrition_health_sync.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

typedef _Write = ({
  String id,
  int version,
  DateTime at,
  Meal meal,
  Macros macros,
});

class _Client implements NutritionHealthClient {
  bool granted = true;
  bool succeed = true;
  Completer<bool>? inFlight;
  Completer<void>? started;
  final writes = <_Write>[];
  final deletes = <String>[];

  @override
  Future<bool> hasWriteAccess() async => granted;

  @override
  Future<bool> requestWriteAccess() async => granted;

  @override
  Future<bool> upsert({
    required String id,
    required int version,
    required DateTime at,
    required Meal meal,
    required Macros macros,
  }) async {
    writes.add((id: id, version: version, at: at, meal: meal, macros: macros));
    started?.complete();
    if (inFlight case final pending?) return pending.future;
    return succeed;
  }

  @override
  Future<bool> deleteByClientRecordId(String id) async {
    deletes.add(id);
    return succeed;
  }
}

/// Asking for permission takes until [answer] comes.
class _SlowClient extends _Client {
  _SlowClient(this.answer);

  final Future<bool> answer;

  @override
  Future<bool> requestWriteAccess() => answer;
}

void main() {
  final now = DateTime(2026, 12, 7, 2, 15);
  late AppDatabase db;
  late _Client client;
  late NutritionHealthSync sync;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(
        healthConnectEnabled: Value(true),
        trackNutrition: Value(true),
      ),
    );
    client = _Client();
    sync = NutritionHealthSync(db, client, () => true);
  });

  tearDown(() async {
    sync.dispose();
    await db.close();
  });

  Future<String> log({int? day, double? grams = 50}) async {
    final ids = await db.nutritionDao.logEntries(
      [
        EntryDraft(
          name: 'Test',
          grams: grams,
          macros: const Macros(kcal: 125, protein: 8),
        ),
      ],
      day: day ?? nutritionDay(now),
      meal: Meal.snack,
      source: EntrySource.quick,
      now: now,
    );
    return ids.single;
  }

  test(
    'only adds queue work with consent, including all entry mutations',
    () async {
      final dao = db.nutritionDao;
      expect(
        (await db.settingsDao.getSettings()).nutritionHealthWrite,
        isFalse,
      );
      final recent = await log();
      final lastIncluded = await log(day: 20261107);
      final tooOld = await log(day: 20261106);
      final future = await log(day: 20261207);
      expect(await dao.healthQueue(), isEmpty);

      expect(await sync.enable(now: now), isTrue);
      final queued = await dao.healthQueue();
      expect(queued.map((work) => work.entryId).toSet(), {
        recent,
        lastIncluded,
      });
      expect(
        queued.map((work) => work.entryId),
        isNot(contains(anyOf(tooOld, future))),
      );

      final foodId = await dao.saveFood(
        const FoodDraft(name: 'Melk', kcal100g: 60),
      );
      final id = await dao.logFood(
        food: (await dao.foodById(foodId))!,
        grams: 100,
        day: nutritionDay(now),
        meal: Meal.lunch,
      );
      for (final change in <Future<void> Function()>[
        () => dao.setGrams(id, 150),
        () => dao.setValues(id, const Macros(kcal: 80)),
        () => dao.setMeal(id, Meal.dinner),
      ]) {
        final before = (await dao.entryById(id))!.healthId!;
        await change();
        expect(
          int.parse((await dao.entryById(id))!.healthId!),
          greaterThan(int.parse(before)),
        );
      }
      final deleted = (await dao.deleteEntry(id))!;
      expect((await dao.healthQueue()).last.op, 'delete');
      await dao.restoreEntry(deleted);
      expect((await dao.healthQueue()).last.op, 'upsert');
      await sync.disable();
      await dao.setMeal(id, Meal.breakfast);
      expect(await dao.healthQueue(), isEmpty);
    },
  );

  test('nutrition off stops the writing, also what still waits', () async {
    expect(await sync.enable(now: now), isTrue);
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(trackNutrition: Value(true)),
    );
    await log();
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(trackNutrition: Value(false)),
    );
    await sync.sync();
    expect(client.writes, isEmpty);
    final s = await db.settingsDao.getSettings();
    expect(s.nutritionHealthWrite, isFalse);
    expect(await db.nutritionDao.healthQueue(), isEmpty);
  });

  test('nutrition off turns the writing off with it, and a permission '
      'that comes back after does not turn it on', () async {
    expect(await sync.enable(now: now), isTrue);
    await log();
    await db.nutritionDao.turnNutritionOff();
    var s = await db.settingsDao.getSettings();
    expect(s.trackNutrition, isFalse);
    expect(s.nutritionHealthWrite, isFalse);
    expect(await db.nutritionDao.healthQueue(), isEmpty);
    expect(await db.nutritionDao.enableHealthWriting(now: now), isFalse);
    s = await db.settingsDao.getSettings();
    expect(s.nutritionHealthWrite, isFalse);
  });

  test('a permission asked before nutrition went off and on again switches '
      'nothing on', () async {
    final asked = Completer<bool>();
    final slow = _SlowClient(asked.future);
    final slowSync = NutritionHealthSync(db, slow, () => true);
    addTearDown(slowSync.dispose);
    final enabling = slowSync.enable(now: now);
    await Future<void>.delayed(Duration.zero);
    await slowSync.turnNutritionOff();
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(trackNutrition: Value(true)),
    );
    asked.complete(true);
    expect(await enabling, isFalse);
    expect((await db.settingsDao.getSettings()).nutritionHealthWrite, isFalse);
  });

  test('failed queue insertion rolls back the food entry mutation', () async {
    await sync.enable(now: now);
    final id = await log();
    await sync.sync();
    await db.customStatement(
      'CREATE TRIGGER reject_nutrition_queue BEFORE INSERT ON nutrition_health_queue '
      "BEGIN SELECT RAISE(ABORT, 'queue failed'); END",
    );
    await expectLater(log(), throwsException);
    await expectLater(db.nutritionDao.setGrams(id, 100), throwsException);
    await expectLater(db.nutritionDao.deleteEntry(id), throwsException);
    final entries = await db.nutritionDao.entries(
      from: nutritionDay(now),
      to: nutritionDay(now),
    );
    expect(entries.single.id, id);
    expect(entries.single.grams, 50);
    expect(await db.nutritionDao.healthQueue(), isEmpty);
  });

  test(
    'upserts times, meal and nullable macros, then deletes by the same id',
    () async {
      await sync.enable(now: now);
      final current = await log();
      final backdated = await log(day: 20261205);
      await sync.sync();
      final first = client.writes.firstWhere((write) => write.id == current);
      expect(first.at, now);
      expect(first.meal, Meal.snack);
      expect(first.macros.kcal, 125);
      expect(first.macros.protein, 8);
      expect(first.macros.carbs, isNull);
      expect(first.macros.fat, isNull);
      expect(
        client.writes.firstWhere((write) => write.id == backdated).at,
        DateTime(2026, 12, 5, 12),
      );
      await db.nutritionDao.setGrams(current, 100);
      await sync.sync();
      expect(client.writes.last.macros.kcal, 250);
      expect(client.writes.last.version, greaterThan(first.version));
      expect(client.writes.last.id, current);
      await db.nutritionDao.deleteEntry(current);
      await sync.sync();
      expect(client.deletes, [current]);
      expect(await db.nutritionDao.healthQueue(), isEmpty);
    },
  );

  test('retries the same version after a platform failure', () async {
    await sync.enable(now: now);
    final id = await log();
    client.succeed = false;
    await sync.sync();
    expect((await db.nutritionDao.healthQueue()).single.entryId, id);
    client.succeed = true;
    await sync.sync();
    expect(client.writes, hasLength(2));
    expect(client.writes.last.version, client.writes.first.version);
    expect(await db.nutritionDao.healthQueue(), isEmpty);
  });

  test('acknowledging a write in flight preserves a newer edit', () async {
    await sync.enable(now: now);
    final id = await log();
    client.started = Completer<void>();
    client.inFlight = Completer<bool>();
    final running = sync.sync();
    await client.started!.future;
    await db.nutritionDao.setMeal(id, Meal.dinner);
    client.inFlight!.complete(true);
    await running;
    expect((await db.nutritionDao.healthQueue()).single.entryId, id);
    client.inFlight = null;
    client.started = null;
    await sync.sync();
    expect(client.writes.last.meal, Meal.dinner);
    expect(await db.nutritionDao.healthQueue(), isEmpty);
  });

  test(
    'denial stays off and revocation clears work without writing or deleting',
    () async {
      client.granted = false;
      expect(await sync.enable(now: now), isFalse);
      expect(
        (await db.settingsDao.getSettings()).nutritionHealthWrite,
        isFalse,
      );
      client.granted = true;
      await sync.enable(now: now);
      await log();
      client.granted = false;
      await sync.sync();
      expect(
        (await db.settingsDao.getSettings()).nutritionHealthWrite,
        isFalse,
      );
      expect(await db.nutritionDao.healthQueue(), isEmpty);
      expect(client.writes, isEmpty);
      expect(client.deletes, isEmpty);
    },
  );
}
