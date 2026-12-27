import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/db/models.dart';
import 'package:fitlog/features/workout/domain/next_set.dart';
import 'package:fitlog/features/workout/presentation/workout_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// When a rest runs, when it does not, and what it is for (DECISIONS 385).
///
/// "Rust voorbij" came in the middle of the warm-up of the next exercise and
/// after the last set of the session, and named the exercise just finished.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late ProviderContainer container;
  late WorkoutController controller;
  late RestTimer timer;
  late String workout;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    for (final id in ['a', 'b', 'c']) {
      await db
          .into(db.exercisesTable)
          .insert(
            ExercisesTableCompanion.insert(
              id: id,
              name: id.toUpperCase(),
              primaryMuscle: 'borst',
              category: 'barbell',
              createdAt: 0,
            ),
          );
    }
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        restNoticesProvider.overrideWithValue(_NoNotices()),
      ],
    );
    controller = container.read(workoutControllerProvider);
    timer = container.read(restTimerProvider.notifier);
    workout = await controller.startEmpty(name: 'Push');
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  bool resting() => container.read(restTimerProvider).isActive;
  String? before() => container.read(restTimerProvider).exerciseName;

  Future<WorkoutDetail> now() async =>
      (await db.workoutsDao.getWorkoutDetail(workout))!;

  /// Exercises with the sets given: `w` a warm-up, `s` a working set.
  Future<void> build(Map<String, String> plan) async {
    await controller.addExercises(workout, plan.keys.toList());
    for (final e in (await now()).exercises) {
      final kinds = plan[e.exercise.id]!;
      while ((await now()).exerciseById(e.workoutExercise.id)!.sets.length <
          kinds.length) {
        await controller.addSet(e.workoutExercise.id);
      }
      final sets = (await now()).exerciseById(e.workoutExercise.id)!.sets;
      for (final (i, set) in sets.indexed) {
        await controller.setSetType(
          set.id,
          kinds[i] == 'w' ? SetType.warmup : SetType.normal,
        );
      }
    }
  }

  Future<String> setOf(int exercise, int set) async =>
      (await now()).exercises[exercise].sets[set].id;

  Future<void> tick(int exercise, int set) async {
    final result = await controller.completeSet(
      setId: await setOf(exercise, set),
      weightKg: 50,
      reps: 5,
    );
    await timer.after(result!.rest, withSound: false);
  }

  Future<String?> next() async {
    final set = nextSetOf(await now());
    return set == null ? null : '${set.exercise.exercise.id}${set.index}';
  }

  test('a warm-up ends the rest of the exercise before it', () async {
    await build({'a': 's', 'b': 'wss'});
    await tick(0, 0);
    expect(resting(), isTrue);
    expect(before(), 'B', reason: 'A is finished: B is what you rest for');

    await tick(1, 0);
    expect(resting(), isFalse, reason: 'you are lifting again');
  });

  test('no rest after the last set of the session', () async {
    await build({'a': 'ss'});
    await tick(0, 0);
    expect(resting(), isTrue);
    await tick(0, 1);
    expect(resting(), isFalse);
  });

  test('a set added after the last one gets the rest after all', () async {
    await build({'a': 's'});
    await tick(0, 0);
    expect(resting(), isFalse);

    await controller.addSet((await now()).exercises.first.workoutExercise.id);
    expect(resting(), isTrue);
    expect(before(), 'A');
    expect(
      container.read(restTimerProvider).remainingSeconds(),
      lessThanOrEqualTo(90),
    );
  });

  test('a rest you skipped does not come back with a set added', () async {
    await build({'a': 's'});
    await tick(0, 0);
    await timer.skip();
    await controller.addSet((await now()).exercises.first.workoutExercise.id);
    expect(resting(), isFalse);
  });

  test(
    'taking a tick back takes its rest along, another one does not',
    () async {
      await build({'a': 'sss'});
      await tick(0, 0);
      await tick(0, 1);
      await controller.uncompleteSet(await setOf(0, 0));
      expect(resting(), isTrue);
      await controller.skipSet(await setOf(0, 1));
      expect(resting(), isFalse);
    },
  );

  test('leaving out all that is left ends the rest', () async {
    await build({'a': 'ss', 'b': 's'});
    await tick(0, 0);
    await controller.setExerciseSkipped(
      (await now()).exercises.last.workoutExercise.id,
      skipped: true,
    );
    expect(resting(), isTrue);
    await controller.skipSet(await setOf(0, 1));
    expect(resting(), isFalse);
  });

  group('what comes next', () {
    test('nothing done yet: the first set', () async {
      await build({'a': 'ws', 'b': 's'});
      expect(await next(), 'a0');
    });

    test('goes by where you are, not by what is first in the list', () async {
      await build({'a': 'ss', 'b': 'ss'});
      await tick(1, 0);
      expect(await next(), 'b1');
      await tick(1, 1);
      expect(await next(), 'a0', reason: 'A was left for later');
    });

    test('a warm-up you passed over does not come back', () async {
      await build({'a': 'ws', 'b': 's'});
      await tick(0, 1);
      expect(await next(), 'b0');
      await tick(1, 0);
      expect(await next(), isNull);
      expect(resting(), isFalse);
    });

    test('a superset goes to and fro, after the warm-up', () async {
      await build({'a': 'wss', 'b': 'ss', 'c': 's'});
      for (final e in (await now()).exercises.take(2)) {
        await controller.setSupersetGroup(e.workoutExercise.id, 0);
      }
      final order = <String?>[];
      while (true) {
        final step = await next();
        if (step == null) break;
        order.add(step);
        await tick('abc'.indexOf(step[0]), int.parse(step[1]));
      }
      expect(order, ['a0', 'a1', 'b0', 'a2', 'b1', 'c0']);
    });
  });
}

class _NoNotices implements RestNotices {
  @override
  Future<void> schedule({
    required DateTime endsAt,
    required String exerciseName,
    required bool withSound,
  }) async {}

  @override
  Future<void> cancel() async {}
}
