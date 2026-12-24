import 'dart:async';

import 'package:drift/drift.dart' hide isNull;
import 'package:fitlog/core/calc/plateau.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// The history is only told again when it changed, not each time a set of the
/// running session is written (DECISIONS 379).
void main() {
  late AppDatabase db;
  late List<List<ProgressSet>> told;
  late StreamSubscription<List<ProgressSet>> listening;
  final since = DateTime(2020);

  Future<void> quiet() =>
      Future<void>.delayed(const Duration(milliseconds: 60));

  /// A session with one set of bench press, ticked off; its set's id.
  Future<({String workout, String set})> session({bool finish = true}) async {
    final workout = await db.workoutsDao.startWorkout(defaultRestSeconds: 90);
    await db.workoutsDao.addExercises(workout, [
      'ex-bench',
    ], defaultRestSeconds: 90);
    final detail = await db.workoutsDao.getWorkoutDetail(workout);
    final set = detail!.exercises.single.sets.first.id;
    await db.workoutsDao.updateSet(
      set,
      weightKg: const Value(80),
      reps: const Value(5),
      isCompleted: const Value(true),
    );
    if (finish) {
      await db.workoutsDao.finishWorkout(workout, discardPending: true);
    }
    return (workout: workout, set: set);
  }

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    await db
        .into(db.exercisesTable)
        .insert(
          ExercisesTableCompanion.insert(
            id: 'ex-bench',
            name: 'Bench Press',
            primaryMuscle: 'borst',
            category: 'barbell',
            createdAt: 0,
          ),
        );
  });

  void listen() {
    told = [];
    listening = db.workoutsDao
        .watchProgressSets(since: since)
        .listen((sets) => told.add(sets));
  }

  tearDown(() async {
    await listening.cancel();
    await db.close();
  });

  test('a set of the running session is no news, finishing it is', () async {
    await session();
    listen();
    await quiet();
    expect(told, hasLength(1));

    final running = await session(finish: false);
    await db.workoutsDao.updateSet(running.set, reps: const Value(6));
    await db.workoutsDao.recalculateTotals(running.workout);
    await quiet();
    expect(told, hasLength(1));

    await db.workoutsDao.finishWorkout(running.workout, discardPending: true);
    await quiet();
    expect(told, hasLength(2));
    expect(told.last, hasLength(2));
  });

  test('a corrected set of long ago is', () async {
    final before = await session();
    listen();
    await quiet();

    await db.workoutsDao.updateSet(before.set, weightKg: const Value(82.5));
    await quiet();
    expect(told.last.single.weightKg, 82.5);

    await db.workoutsDao.deleteWorkoutCompletely(before.workout);
    await quiet();
    expect(told.last, isEmpty);
  });

  test('so are an exercise and a deload that change', () async {
    await session();
    listen();
    await quiet();

    await (db.update(db.exercisesTable))
        .write(const ExercisesTableCompanion(name: Value('Bankdrukken')));
    await quiet();
    expect(told.last.single.exerciseName, 'Bankdrukken');

    final seen = told.length;
    db.markTablesUpdated({db.deloadWeeksTable});
    await quiet();
    expect(told, hasLength(seen + 1));
  });

  test('what changed during a pause is told once afterwards', () async {
    final before = await session();
    listen();
    await quiet();

    listening.pause();
    await db.workoutsDao.updateSet(before.set, reps: const Value(6));
    await db.workoutsDao.updateSet(before.set, reps: const Value(7));
    await quiet();
    expect(told, hasLength(1));

    listening.resume();
    await quiet();
    expect(told, hasLength(2));
    expect(told.last.single.reps, 7);

    // And without a change nothing is: every read pauses the stream for a
    // moment, and telling it again after that never ended.
    listening
      ..pause()
      ..resume();
    await quiet();
    expect(told, hasLength(2));
  });
}
