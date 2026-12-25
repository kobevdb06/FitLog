import 'package:fitlog/core/app/app_controller.dart';
import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/db/models.dart';
import 'package:fitlog/features/workout/presentation/workout_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// Ticking off a set without typing anything used to store nothing, while the
/// cells showed last session's numbers in grey. The hint now does what it
/// looks like it does.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late ProviderContainer container;
  late WorkoutController controller;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    controller = container.read(workoutControllerProvider);

    await db
        .into(db.exercisesTable)
        .insert(
          ExercisesTableCompanion.insert(
            id: 'ex-squat',
            name: 'Barbell Squat',
            primaryMuscle: 'quadriceps',
            category: 'barbell',
            createdAt: 0,
          ),
        );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<WorkoutExerciseDetail> squatIn(String workoutId) async =>
      (await db.workoutsDao.getWorkoutDetail(workoutId))!.exercises.single;

  /// A running session with [sets] empty sets of the same exercise.
  Future<WorkoutExerciseDetail> thisWeek({int sets = 3}) async {
    final id = await controller.startEmpty(name: 'Deze week');
    await controller.addExercises(id, ['ex-squat']);
    var squat = await squatIn(id);
    while (squat.sets.length < sets) {
      await controller.addSet(squat.workoutExercise.id);
      squat = await squatIn(id);
    }
    return squat;
  }

  Future<WorkoutExerciseDetail> now(WorkoutExerciseDetail of) =>
      squatIn(of.workoutExercise.workoutId);

  /// A session with a set of 110 × 5 and a drop of 90 × 8 under it.
  Future<WorkoutExerciseDetail> withDrop() async {
    var squat = await thisWeek(sets: 2);
    await controller.updateSetValues(
      squat.sets.first.id,
      weightKg: const Value(110),
      reps: const Value(5),
    );
    await controller.addDrop(squat.sets.first.id);
    squat = await now(squat);
    await controller.updateSetValues(
      squat.sets[1].id,
      weightKg: const Value(90),
      reps: const Value(8),
    );
    return now(squat);
  }

  test('een drop komt onder zijn set, en begint lichter', () async {
    final squat = await thisWeek(sets: 2);
    await controller.updateSetValues(
      squat.sets.first.id,
      weightKg: const Value(100),
      reps: const Value(5),
    );
    await controller.addDrop(squat.sets.first.id);
    await controller.addDrop(squat.sets.first.id);

    final sets = (await now(squat)).sets;
    expect(sets.map((s) => s.setType), ['normal', 'drop', 'drop', 'normal']);
    expect(sets.map((s) => s.sortOrder), [0, 1, 2, 3]);
    expect(sets[1].weightKg, 80);
    expect(sets[1].reps, 5);
    expect(sets[2].weightKg, lessThan(80));
  });

  test('één tik voor de set en zijn drop, en hij telt voor één', () async {
    final squat = await withDrop();
    final result = await controller.completeSet(setId: squat.sets.first.id);

    final done = await now(squat);
    expect(done.sets.map((s) => s.isCompleted), [true, true, false]);
    expect(done.completedSets, 1);
    expect(done.openSets, 1);
    expect(result!.restSeconds, greaterThan(0));

    await controller.finish(
      done.workoutExercise.workoutId,
      discardPending: true,
    );
    final workout = (await db.workoutsDao.getWorkoutDetail(
      done.workoutExercise.workoutId,
    ))!.workout;
    expect(workout.totalSets, 1);
    expect(workout.totalVolumeKg, 110 * 5 + 90 * 8);
  });

  test('overslaan en terugzetten gaan voor de drop mee', () async {
    final squat = await withDrop();
    await controller.completeSet(setId: squat.sets.first.id);
    await controller.skipSet(squat.sets.first.id);
    expect((await now(squat)).sets.take(2).map((s) => s.isSkipped), [
      true,
      true,
    ]);
    await controller.uncompleteSet(squat.sets.first.id);
    expect((await now(squat)).sets.any((s) => s.isSettled), isFalse);
  });

  test(
    'verwijderen neemt de drop mee, ongedaan maken brengt hem terug',
    () async {
      final squat = await withDrop();
      final gone = await controller.deleteSet(squat.sets.first.id);
      expect((await now(squat)).sets, hasLength(1));

      await controller.restoreSets(gone);
      final back = (await now(squat)).sets;
      expect(back.map((s) => s.id), squat.sets.map((s) => s.id));
      expect(back.map((s) => s.setType), ['normal', 'drop', 'normal']);
    },
  );

  test('een drop bij een set die al klaar is, is ook klaar', () async {
    final squat = await thisWeek(sets: 1);
    await controller.completeSet(
      setId: squat.sets.first.id,
      weightKg: 100,
      reps: 5,
    );
    await controller.addDrop(squat.sets.first.id);

    final sets = (await now(squat)).sets;
    expect(sets.last.isCompleted, isTrue);
    expect(sets.last.weightKg, 80);
  });

  test('de volgende keer staat de drop bij de drop', () async {
    final before = await withDrop();
    for (final set in before.ownSets) {
      await controller.completeSet(setId: set.id, reps: 5, weightKg: 110);
    }
    await controller.finish(
      before.workoutExercise.workoutId,
      discardPending: true,
    );

    final squat = await thisWeek(sets: 2);
    await controller.addDrop(squat.sets.first.id);
    expect(
      (await now(squat)).sets[1].weightKg,
      isNull,
      reason: 'last time stands there in grey',
    );
    await controller.completeSet(setId: squat.sets.first.id);
    final sets = (await now(squat)).sets;
    expect(sets[0].weightKg, 110);
    expect(sets[1].weightKg, 90);
    expect(sets[1].reps, 8);
  });

  test('tot falen is RPE 10, en daarna weer leeg', () async {
    final squat = await thisWeek(sets: 1);
    final id = squat.sets.first.id;
    await controller.setSetType(id, SetType.failure);
    expect((await now(squat)).sets.first.rpe, 10);
    await controller.setSetType(id, SetType.normal);
    expect((await now(squat)).sets.first.rpe, isNull);
  });

  test('onder een warming-up hangt niets', () async {
    final squat = await withDrop();
    await controller.setSetType(squat.sets.first.id, SetType.warmup);
    expect((await now(squat)).sets.map((s) => s.setType), [
      'warmup',
      'normal',
      'normal',
    ]);
  });

  test('een drop zonder set erboven wordt een gewone set', () async {
    final squat = await withDrop();
    await db.workoutsDao.updateSet(
      squat.sets.first.id,
      setType: const Value('warmup'),
    );
    await db.workoutsDao.looseDropsToSets();
    expect((await now(squat)).sets.map((s) => s.setType), [
      'warmup',
      'normal',
      'normal',
    ]);
  });

  test('één arm tegelijk: elke kant krijgt de drop', () async {
    final squat = await withDrop();
    await controller.setUnilateral(squat.workoutExercise.id, unilateral: true);
    var sets = (await now(squat)).sets;
    expect(sets.map((s) => (s.setType, s.side)), [
      ('normal', 'left'),
      ('drop', 'left'),
      ('normal', 'right'),
      ('drop', 'right'),
      ('normal', 'left'),
      ('normal', 'right'),
    ]);
    await controller.setUnilateral(squat.workoutExercise.id, unilateral: false);
    sets = (await now(squat)).sets;
    expect(sets.map((s) => s.setType), ['normal', 'drop', 'normal']);
  });
}
