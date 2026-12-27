import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/db/models.dart';
import 'package:fitlog/features/workout/presentation/workout_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// Doing it again one arm at a time, and when a rest starts (DECISIONS 369).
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
    for (final id in ['a', 'b']) {
      await db
          .into(db.exercisesTable)
          .insert(
            ExercisesTableCompanion.insert(
              id: id,
              name: id,
              primaryMuscle: 'borst',
              category: 'dumbbell',
              createdAt: 0,
            ),
          );
    }
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<List<WorkoutExerciseDetail>> exercises(String workout) async =>
      (await db.workoutsDao.getWorkoutDetail(workout))!.exercises;

  /// A session of 'a' with [sets] sets per arm.
  Future<String> oneArmed(int sets) async {
    final workout = await controller.startEmpty(name: 'Arm');
    await controller.addExercises(workout, ['a']);
    final id = (await exercises(workout)).single.workoutExercise.id;
    while ((await exercises(workout)).single.sets.length < sets) {
      await db.workoutsDao.addSet(id);
    }
    await controller.setUnilateral(id, unilateral: true);
    return workout;
  }

  Future<void> doAll(String workout) async {
    for (final exercise in await exercises(workout)) {
      for (final set in exercise.sets) {
        await db.workoutsDao.updateSet(
          set.id,
          weightKg: const Value(14),
          reps: Value(set.side == 'left' ? 8 : 10),
        );
        await controller.completeSet(setId: set.id);
      }
    }
    await db.workoutsDao.finishWorkout(workout, discardPending: true);
  }

  test('doing a session again keeps it one arm at a time', () async {
    final before = await oneArmed(3);
    await doAll(before);

    final again = await db.workoutsDao.startFromWorkout(
      before,
      defaultRestSeconds: 90,
    );
    final exercise = (await exercises(again)).single;
    expect(exercise.workoutExercise.isUnilateral, isTrue);
    expect(exercise.sets.map((s) => s.side), [
      for (var i = 0; i < 3; i++) ...['left', 'right'],
    ]);
  });

  test('a routine of it has one set for the two arms, without the weight of '
      'one', () async {
    final before = await oneArmed(3);
    await doAll(before);

    final id = await controller.saveAsRoutine(before, 'Arm');
    final routine = (await db.routinesDao.getRoutineDetail(id))!;
    final sets = routine.exercises.single.sets;
    expect(sets.map((s) => s.targetReps), [8, 8, 8]);
    expect(sets.map((s) => s.targetWeightKg), [null, null, null]);
  });

  test('rest comes after the second arm', () async {
    final workout = await oneArmed(2);
    final rests = [
      for (final set in (await exercises(workout)).single.sets)
        (await controller.completeSet(setId: set.id))!.restSeconds > 0,
    ];
    // After the very last one there is nothing left to rest for.
    expect(rests, [false, true, false, false]);
  });

  test('the longer half of a superset rests once the other is done', () async {
    final workout = await controller.startEmpty(name: 'Push');
    await controller.addExercises(workout, ['a', 'b']);
    for (final e in await exercises(workout)) {
      await controller.setSupersetGroup(e.workoutExercise.id, 0);
    }
    await db.workoutsDao.addSet(
      (await exercises(workout)).first.workoutExercise.id,
    );
    final [a, b] = await exercises(workout);
    expect(a.sets.length, b.sets.length + 1);

    // Everything but the last set of a, round by round.
    for (var i = 0; i < b.sets.length; i++) {
      final first = await controller.completeSet(setId: a.sets[i].id);
      expect(first!.restSeconds, 0);
      final second = await controller.completeSet(setId: b.sets[i].id);
      expect(second!.restSeconds, greaterThan(0));
      expect(second.exerciseName, 'a');
    }
    final last = await controller.completeSet(setId: a.sets.last.id);
    expect(last!.restSeconds, 0, reason: 'nothing is left');
    expect(last.rest.heldSeconds, greaterThan(0));
  });

  test('a goal stays until you take it away', () async {
    await db.exercisesDao.setGoal('a', 100);
    expect(await db.exercisesDao.watchGoals().first, {'a': 100.0});
    await db.exercisesDao.setGoal('a', null);
    expect(await db.exercisesDao.watchGoals().first, isEmpty);
  });

  test('the type of a warm-up comes along when doing it again', () async {
    final workout = await oneArmed(1);
    await doAll(workout);
    final again = await db.workoutsDao.startFromWorkout(
      workout,
      defaultRestSeconds: 90,
    );
    expect((await exercises(again)).single.sets.map((s) => s.setType).toSet(), {
      SetType.normal.wire,
    });
  });
}
