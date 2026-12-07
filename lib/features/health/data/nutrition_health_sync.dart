import 'dart:async';
import 'dart:io';

import 'package:health/health.dart';

import '../../../core/calc/nutrition.dart';
import '../../../core/db/database.dart';

abstract interface class NutritionHealthClient {
  Future<bool> requestWriteAccess();
  Future<bool> hasWriteAccess();

  Future<bool> upsert({
    required String id,
    required int version,
    required DateTime at,
    required Meal meal,
    required Macros macros,
  });

  Future<bool> deleteByClientRecordId(String id);
}

class HealthConnectNutritionClient implements NutritionHealthClient {
  HealthConnectNutritionClient({Health? health}) : _health = health ?? Health();

  final Health _health;
  static const _types = [HealthDataType.NUTRITION];
  static const _permissions = [HealthDataAccess.WRITE];

  @override
  Future<bool> requestWriteAccess() async {
    if (!Platform.isAndroid) return false;
    await _health.configure();
    return _health.requestAuthorization(_types, permissions: _permissions);
  }

  @override
  Future<bool> hasWriteAccess() async {
    if (!Platform.isAndroid) return false;
    await _health.configure();
    switch (await _health.getHealthConnectSdkStatus()) {
      case HealthConnectSdkStatus.sdkAvailable:
        final granted = await _health
            .hasPermissions(_types, permissions: _permissions)
            .timeout(const Duration(seconds: 5));
        if (granted != null) return granted;
        throw StateError('Health Connect did not report nutrition access');
      case HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired:
        throw StateError('Health Connect needs an update');
      case HealthConnectSdkStatus.sdkUnavailable:
        return false;
      case null:
        throw StateError('Health Connect did not report its availability');
    }
  }

  @override
  Future<bool> upsert({
    required String id,
    required int version,
    required DateTime at,
    required Meal meal,
    required Macros macros,
  }) => _health.writeMeal(
    mealType: switch (meal) {
      Meal.breakfast => MealType.BREAKFAST,
      Meal.lunch => MealType.LUNCH,
      Meal.dinner => MealType.DINNER,
      Meal.snack => MealType.SNACK,
    },
    startTime: at,
    endTime: at.add(const Duration(milliseconds: 1)),
    clientRecordId: id,
    clientRecordVersion: version.toDouble(),
    caloriesConsumed: macros.kcal,
    carbohydrates: macros.carbs,
    protein: macros.protein,
    fatTotal: macros.fat,
    recordingMethod: RecordingMethod.manual,
  );

  @override
  Future<bool> deleteByClientRecordId(String id) =>
      _health.deleteByClientRecordId(
        dataTypeKey: HealthDataType.NUTRITION,
        clientRecordId: id,
      );
}

/// Serializes platform writes, including when a newer edit arrives in flight.
class NutritionHealthSync {
  NutritionHealthSync(this._db, this._client, this._isOpen);

  final AppDatabase _db;
  final NutritionHealthClient _client;
  final bool Function() _isOpen;
  Timer? _timer;
  bool _running = false;
  bool _runAgain = false;

  /// Raised by [turnNutritionOff]: a permission asked before it no longer
  /// switches anything on (DECISIONS 334).
  int _generation = 0;

  Future<bool> enable({DateTime? now}) async {
    if (!_isOpen()) return false;
    final generation = _generation;
    if (!(await _db.settingsDao.getSettings()).healthConnectEnabled) {
      return false;
    }
    if (!await _client.requestWriteAccess() || !_isOpen()) return false;
    if (generation != _generation) return false;
    final enabled = await _db.nutritionDao.enableHealthWriting(
      now: now ?? DateTime.now(),
    );
    if (enabled) schedule();
    return enabled;
  }

  Future<void> disable() => _db.nutritionDao.disableHealthWriting();

  /// Nutrition off: the writing off with it, what waits wiped, and a
  /// permission still being asked made void.
  Future<void> turnNutritionOff() {
    _generation++;
    return _db.nutritionDao.turnNutritionOff();
  }

  void schedule() {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 350), () => unawaited(sync()));
  }

  void dispose() => _timer?.cancel();

  Future<void> sync() async {
    _timer?.cancel();
    if (!_isOpen()) return;
    if (_running) {
      _runAgain = true;
      return;
    }
    _running = true;
    try {
      do {
        _runAgain = false;
        await _drain();
      } while (_runAgain && _isOpen());
    } on Exception {
      // The database or Health Connect may be temporarily unavailable.
      // The queue is durable and will be tried on the next sync.
    } on StateError {
      // The database can close while the app locks or Health Connect updates.
    } finally {
      _running = false;
    }
  }

  Future<bool> _hasConsent() async {
    if (!_isOpen()) return false;
    final settings = await _db.settingsDao.getSettings();
    if (!settings.nutritionHealthWrite) return false;
    // Nutrition off stops the writing too: its switch is out of sight then
    // (DECISIONS 334).
    if (settings.healthConnectEnabled && settings.trackNutrition) return true;
    await disable();
    return false;
  }

  Future<void> _drain() async {
    if (!await _hasConsent()) return;
    if (!await _client.hasWriteAccess()) {
      if (_isOpen()) await disable();
      return;
    }
    final dao = _db.nutritionDao;
    for (final work in await dao.healthQueue()) {
      if (!await _hasConsent()) return;
      final entry = work.op == 'upsert'
          ? await dao.entryById(work.entryId)
          : null;
      if (!await dao.isHealthWorkCurrent(work) || !_isOpen()) continue;
      var done = false;
      try {
        if (work.op == 'delete') {
          done = await _client.deleteByClientRecordId(work.entryId);
        } else if (entry != null) {
          final created = DateTime.fromMillisecondsSinceEpoch(entry.createdAt);
          final at = nutritionDay(created) <= entry.day
              ? created
              : DateTime(
                  entry.day ~/ 10000,
                  entry.day ~/ 100 % 100,
                  entry.day % 100,
                  12,
                );
          done = await _client.upsert(
            id: entry.id,
            version: int.parse(entry.healthId!),
            at: at,
            meal: Meal.fromWire(entry.meal),
            macros: entry.macros,
          );
        }
      } on Exception {
        // A failed record stays in the queue, while the other records proceed.
      }
      if (!_isOpen()) return;
      if (done) {
        await dao.completeHealthWork(work);
      } else if (!await _client.hasWriteAccess()) {
        if (_isOpen()) await disable();
        return;
      }
    }
  }
}
