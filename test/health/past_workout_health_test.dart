import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/db/past_workout.dart';
import 'package:fitlog/features/health/data/health_source.dart';
import 'package:fitlog/features/health/presentation/health_providers.dart';
import 'package:fitlog/features/history/presentation/history_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// Health Connect follows a session added or moved afterwards
/// (DECISIONS 343).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late _Health health;
  late ProviderContainer container;
  late ExerciseRow bench;

  final now = DateTime.now();
  DateTime daysAgo(int days) =>
      DateTime(now.year, now.month, now.day - days, 9);

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(
        healthConnectEnabled: Value(true),
        healthConnectWriteWorkouts: Value(true),
      ),
    );
    await db
        .into(db.exercisesTable)
        .insert(
          ExercisesTableCompanion.insert(
            id: 'bench',
            name: 'Bench Press',
            primaryMuscle: 'borst',
            category: 'barbell',
            createdAt: 0,
          ),
        );
    bench = (await db.exercisesDao.getById('bench'))!;
    health = _Health();
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        healthSourceProvider.overrideWithValue(health),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<bool> save(PastWorkout draft) =>
      container.read(historyActionsProvider).savePast(draft);

  Future<PastWorkout> added(DateTime at) async {
    await save(
      PastWorkout(
        name: 'Push',
        startedAt: at,
        exercises: [
          PastExercise(
            exercise: bench,
            sets: [PastSet(weightKg: 60, reps: 10, isDone: true)],
          ),
        ],
      ),
    );
    final row = (await db.workoutsDao.getFinishedWorkouts()).single;
    return PastWorkout.of((await db.workoutsDao.getWorkoutDetail(row.id))!);
  }

  Future<String?> healthId() async =>
      (await db.workoutsDao.getFinishedWorkouts()).single.healthConnectId;

  test('een nieuwe gaat mee als ze hoogstens een maand oud is', () async {
    await added(daysAgo(3));
    expect(health.sessions, {'hc-1': daysAgo(3)});
    expect(await healthId(), 'hc-1');
  });

  test('een oudere niet', () async {
    await added(daysAgo(60));
    expect(health.sessions, isEmpty);
  });

  test(
    'een andere dag verhuist ze, ook naar langer dan een maand geleden',
    () async {
      final draft = await added(daysAgo(3));
      draft.startedAt = daysAgo(60);
      expect(await save(draft), isTrue);
      expect(health.sessions, {'hc-2': daysAgo(60)});
      expect(await healthId(), 'hc-2');
    },
  );

  test('een andere naam laat ze staan', () async {
    final draft = await added(daysAgo(3));
    draft.name = 'Push B';
    expect(await save(draft), isTrue);
    expect(health.sessions.keys, ['hc-1']);
  });

  for (final (how, silent) in const [('met een fout', false), ('stil', true)]) {
    test('lukt verwijderen niet ($how), dan komt er geen tweede', () async {
      final draft = await added(daysAgo(3));
      health
        ..refuses = true
        ..silent = silent;
      draft.startedAt = daysAgo(2);

      expect(await save(draft), isFalse);

      expect(health.sessions.keys, ['hc-1']);
      expect(await healthId(), 'hc-1');
      final row = (await db.workoutsDao.getFinishedWorkouts()).single;
      expect(row.startedAt, daysAgo(2).millisecondsSinceEpoch);
    });
  }

  test('met schrijven uit gebeurt er niets', () async {
    final draft = await added(daysAgo(3));
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(healthConnectWriteWorkouts: Value(false)),
    );
    draft.startedAt = daysAgo(2);
    expect(await save(draft), isTrue);
    expect(health.sessions.keys, ['hc-1']);
  });
}

/// Only what writing a session uses.
class _Health implements HealthSource {
  final Map<String, DateTime> sessions = {};
  bool refuses = false;
  bool silent = false;
  int _next = 1;

  @override
  Future<String?> writeWorkout({
    required DateTime start,
    required DateTime end,
    required String title,
  }) async {
    final id = 'hc-${_next++}';
    sessions[id] = start;
    return id;
  }

  @override
  Future<String?> findOwnWorkout({
    required DateTime start,
    required DateTime end,
  }) async => sessions.entries.where((e) => e.value == start).firstOrNull?.key;

  @override
  Future<void> deleteWorkout(String id) async {
    if (refuses) {
      if (silent) return;
      throw StateError('bezig');
    }
    sessions.remove(id);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
