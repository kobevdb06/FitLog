import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/db/models.dart';
import 'package:fitlog/core/providers/core_providers.dart';
import 'package:fitlog/features/workout/domain/pr_ramp.dart';
import 'package:fitlog/features/workout/presentation/pr_attempt_providers.dart';
import 'package:fitlog/features/workout/presentation/workout_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// The ladder maths is covered in test/calc/pr_ramp_test.dart; this is about
/// what a PR attempt does to the session and the records.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    await db
        .into(db.exercisesTable)
        .insert(
          ExercisesTableCompanion.insert(
            id: 'squat',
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

  PrAttemptConfig config({double targetKg = 120, int warmupSets = 4}) =>
      PrAttemptConfig(
        targetKg: targetKg,
        warmupSets: warmupSets,
        barKg: 20,
        platesKg: const [25, 20, 15, 10, 5, 2.5, 1.25],
      );

  test('starting an attempt fills a session with the ladder', () async {
    final workoutExerciseId = await container
        .read(prAttemptActionsProvider)
        .start(exerciseId: 'squat', config: config());

    final active = await db.workoutsDao.getActiveWorkoutRow();
    expect(active, isNotNull, reason: 'er hoort een sessie te lopen');

    final detail = await db.workoutsDao.getWorkoutDetail(active!.id);
    final exercise = detail!.exercises.single;

    expect(exercise.workoutExercise.id, workoutExerciseId);
    expect(exercise.openAttempt, exercise.sets.last);

    expect(exercise.sets, hasLength(5));
    // 40% of 120 is 48 and 57% is 68.6; neither fits, so both round onto
    // the nearest loadable weight.
    expect(exercise.sets.map((s) => s.weightKg), [
      47.5,
      67.5,
      87.5,
      107.5,
      120.0,
    ]);
    expect(exercise.sets.map((s) => s.reps), [5, 3, 2, 1, 1]);
  });

  test('only the attempt is a working set', () async {
    await container
        .read(prAttemptActionsProvider)
        .start(exerciseId: 'squat', config: config());

    final active = await db.workoutsDao.getActiveWorkoutRow();
    final detail = await db.workoutsDao.getWorkoutDetail(active!.id);
    final sets = detail!.exercises.single.sets;

    expect(
      sets.take(4).map((s) => s.setType),
      everyElement(SetType.warmup.wire),
    );
    expect(sets.last.setType, SetType.normal.wire);
  });

  test('warm-ups in a ladder do rest, and the rests grow', () async {
    await container
        .read(prAttemptActionsProvider)
        .start(exerciseId: 'squat', config: config());

    final controller = container.read(workoutControllerProvider);
    final active = await db.workoutsDao.getActiveWorkoutRow();
    final detail = await db.workoutsDao.getWorkoutDetail(active!.id);
    final sets = detail!.exercises.single.sets;

    final rests = <int>[];
    for (final set in sets) {
      final result = await controller.completeSet(setId: set.id);
      rests.add(result!.restSeconds);
    }

    // Unlike an ordinary warm-up, a ladder rung rests, and longer each time.
    expect(rests, [90, 120, 180, 240, 0]);
  });

  test('a warm-up rung never sets a record, the attempt does', () async {
    await container
        .read(prAttemptActionsProvider)
        .start(exerciseId: 'squat', config: config());

    final controller = container.read(workoutControllerProvider);
    final active = await db.workoutsDao.getActiveWorkoutRow();
    final detail = await db.workoutsDao.getWorkoutDetail(active!.id);
    final sets = detail!.exercises.single.sets;

    for (final warmup in sets.take(4)) {
      final result = await controller.completeSet(setId: warmup.id);
      expect(result!.records, isEmpty);
    }
    expect(await db.recordsDao.recordsForExercise('squat'), isEmpty);

    final attempt = await controller.answerAttempt(
      sets.last.id,
      AttemptAnswer.made,
    );
    expect(attempt!.isRecord, isTrue);
    expect(attempt.rest.seconds, 0, reason: 'nothing follows');
    expect(attempt.rest.heldSeconds, 300);

    final bests = await db.recordsDao.currentBests('squat');
    expect(bests[PrType.maxWeight], 120);
    expect(bests[PrType.est1rm], 120);
  });

  /// The exercise of the running session.
  Future<WorkoutExerciseDetail> running() async {
    final active = await db.workoutsDao.getActiveWorkoutRow();
    return (await db.workoutsDao.getWorkoutDetail(active!.id))!
        .exercises
        .single;
  }

  Future<String> attempt([double targetKg = 120]) async {
    await container
        .read(prAttemptActionsProvider)
        .start(
          exerciseId: 'squat',
          config: config(targetKg: targetKg),
        );
    return (await running()).openAttempt!.id;
  }

  test('a missed attempt was lifted, and counts for nothing', () async {
    final controller = container.read(workoutControllerProvider);
    final id = await attempt();

    final outcome = await controller.answerAttempt(id, AttemptAnswer.missed);

    expect(outcome!.isRecord, isFalse);
    expect(outcome.rest.heldSeconds, 300, reason: 'it was just as heavy');
    final exercise = await running();
    expect(exercise.sets.last.isMissed, isTrue);
    expect(exercise.sets.last.isCompleted, isFalse);
    expect(exercise.openAttempt, isNull);
    expect(await db.recordsDao.recordsForExercise('squat'), isEmpty);

    final active = (await db.workoutsDao.getActiveWorkoutRow())!;
    expect(active.totalVolumeKg, 0);
    expect(active.totalSets, 0);
  });

  test('finishing keeps a missed attempt, and recovery counts it', () async {
    final controller = container.read(workoutControllerProvider);
    final id = await attempt();
    final workoutId = (await db.workoutsDao.getActiveWorkoutRow())!.id;
    await controller.answerAttempt(id, AttemptAnswer.missed);
    await controller.finish(workoutId, discardPending: true);

    final sets = (await db.workoutsDao.getWorkoutDetail(workoutId))!
        .exercises
        .single
        .sets;
    expect(sets.single.id, id, reason: 'only the open warm-ups go');
    expect(sets.single.isMissed, isTrue);

    final recovery = await db.workoutsDao.recoverySets(since: DateTime(2020));
    expect(recovery.single.isPrAttempt, isTrue);

    // Nothing a set of next time goes by.
    expect(await db.workoutsDao.previousSetsFor('squat'), isEmpty);
    expect(
      (await container.read(prBaselineProvider('squat').future)).hasEstimate,
      isFalse,
    );
  });

  test('changing the answer takes the record along, both ways', () async {
    final controller = container.read(workoutControllerProvider);
    final id = await attempt();

    await controller.answerAttempt(id, AttemptAnswer.made);
    final lifted = (await running()).sets.last.completedAt;
    expect((await db.recordsDao.currentBests('squat'))[PrType.maxWeight], 120);

    await controller.answerAttempt(id, AttemptAnswer.missed);
    expect(await db.recordsDao.currentBests('squat'), isEmpty);
    expect((await running()).sets.last.completedAt, lifted);

    await controller.answerAttempt(id, AttemptAnswer.made);
    expect((await db.recordsDao.currentBests('squat'))[PrType.maxWeight], 120);

    await controller.answerAttempt(id, AttemptAnswer.open);
    expect(await db.recordsDao.currentBests('squat'), isEmpty);
    expect((await running()).openAttempt!.id, id);
    expect((await running()).sets.last.completedAt, isNull);
  });

  test('sets for reps after a miss are ordinary sets', () async {
    final controller = container.read(workoutControllerProvider);
    final id = await attempt();
    final exercise = (await running()).workoutExercise;
    await controller.answerAttempt(id, AttemptAnswer.missed);

    final reps = await controller.addSet(exercise.id);
    final result = await controller.completeSet(
      setId: reps,
      weightKg: 80,
      reps: 8,
    );

    // The rest of the exercise, not the five minutes of an attempt.
    expect(result!.rest.heldSeconds, exercise.restSeconds);
    final after = await running();
    expect(after.sets.where((s) => s.isMissed).single.id, id);
    expect((await db.recordsDao.currentBests('squat'))[PrType.maxWeight], 80);
    expect(labelsOf(after.sets).last.text, '1');
  });

  test('every attempt has its own weight and outcome', () async {
    final controller = container.read(workoutControllerProvider);
    final first = await attempt();
    await controller.answerAttempt(first, AttemptAnswer.made);

    final second = await container
        .read(prAttemptActionsProvider)
        .addAttempt((await running()).workoutExercise.id, weightKg: 122.5);
    expect(
      await db.workoutsDao.watchBestWithout(second).first,
      120,
      reason: 'what the second one has to beat',
    );
    await controller.answerAttempt(second, AttemptAnswer.missed);

    final attempts = (await running()).sets.where((s) => s.isAttempt).toList();
    expect(attempts.map((s) => s.weightKg), [120, 122.5]);
    expect(attempts.map((s) => s.attemptAnswer), [
      AttemptAnswer.made,
      AttemptAnswer.missed,
    ]);
    expect((await db.recordsDao.currentBests('squat'))[PrType.maxWeight], 120);
  });

  test('converting keeps what was ticked off', () async {
    final controller = container.read(workoutControllerProvider);
    final workoutId = await controller.startEmpty();
    await controller.addExercises(workoutId, ['squat']);
    final before = await running();
    await controller.completeSet(
      setId: before.sets.single.id,
      weightKg: 100,
      reps: 5,
    );
    await controller.addSet(before.workoutExercise.id);

    await container
        .read(prAttemptActionsProvider)
        .start(
          exerciseId: 'squat',
          config: config(),
          existingWorkoutExerciseId: before.workoutExercise.id,
        );

    final sets = (await running()).sets;
    expect(sets, hasLength(6), reason: 'the open one makes way');
    expect(sets.first.id, before.sets.single.id);
    expect(sets.first.isCompleted, isTrue);
    expect(sets.last.isAttempt, isTrue);
    expect(sets.map((s) => s.sortOrder), [0, 1, 2, 3, 4, 5]);
  });

  test('reverting leaves an ordinary exercise with its sets', () async {
    await attempt();
    await container
        .read(prAttemptActionsProvider)
        .revertToNormalExercise((await running()).workoutExercise.id);

    final exercise = await running();
    expect(exercise.hasAttempt, isFalse);
    expect(exercise.sets, hasLength(5));
  });

  test('last time looks past a session with nothing but an attempt', () async {
    final controller = container.read(workoutControllerProvider);
    final ordinary = await controller.startEmpty();
    await controller.addExercises(ordinary, ['squat']);
    await controller.completeSet(
      setId: (await running()).sets.single.id,
      weightKg: 100,
      reps: 5,
    );
    await controller.finish(ordinary, discardPending: true);
    await db.customStatement(
      'UPDATE workouts SET started_at = started_at - 86400000',
    );

    final id = await attempt();
    final workoutId = (await db.workoutsDao.getActiveWorkoutRow())!.id;
    await controller.answerAttempt(id, AttemptAnswer.made);
    await controller.finish(workoutId, discardPending: true);

    final previous = await db.workoutsDao.previousSetsFor('squat');
    expect(previous.single.weightKg, 100);
    expect(previous.single.reps, 5);
  });

  test('a routine made from the session does not plan the attempt', () async {
    final controller = container.read(workoutControllerProvider);
    final id = await attempt();
    final workoutId = (await db.workoutsDao.getActiveWorkoutRow())!.id;
    await controller.answerAttempt(id, AttemptAnswer.missed);
    await controller.finish(workoutId, discardPending: true);

    final routineId = await controller.saveAsRoutine(workoutId, 'Benen');
    final routine = await db.routinesDao.getRoutineDetail(routineId);
    expect(routine!.exercises.single.sets.single.targetWeightKg, isNull);
  });

  test('an unloadable target is refused instead of half-applied', () async {
    await expectLater(
      container
          .read(prAttemptActionsProvider)
          .start(exerciseId: 'squat', config: config(targetKg: 10)),
      throwsArgumentError,
    );

    expect(await db.workoutsDao.getActiveWorkoutRow(), isNull);
  });

  test('an attempt joins a session that is already running', () async {
    final controller = container.read(workoutControllerProvider);
    final workoutId = await controller.startEmpty(name: 'Beendag');
    await controller.addExercises(workoutId, ['squat']);

    await container
        .read(prAttemptActionsProvider)
        .start(exerciseId: 'squat', config: config());

    final detail = await db.workoutsDao.getWorkoutDetail(workoutId);
    expect(detail!.workout.name, 'Beendag');
    expect(
      detail.exercises,
      hasLength(2),
      reason: 'de poging komt naast de bestaande oefening te staan',
    );
    expect(detail.exercises.last.hasAttempt, isTrue);
  });

  group('baseline', () {
    test('is empty for an exercise that was never logged', () async {
      final baseline = await container.read(prBaselineProvider('squat').future);
      expect(baseline.hasEstimate, isFalse);
      expect(baseline.trainedRecently, isFalse);
    });

    test('reads the estimate from the best working set', () async {
      final controller = container.read(workoutControllerProvider);
      final workoutId = await controller.startEmpty();
      await controller.addExercises(workoutId, ['squat']);
      final detail = await db.workoutsDao.getWorkoutDetail(workoutId);
      await controller.completeSet(
        setId: detail!.exercises.single.sets.single.id,
        weightKg: 100,
        reps: 4,
      );
      await controller.finish(workoutId, discardPending: false);

      final baseline = await container.read(prBaselineProvider('squat').future);

      // Epley: 100 * (1 + 4/30) = 113.33
      expect(baseline.estimatedOneRmKg, closeTo(113.333, 0.01));
      expect(baseline.sourceWeightKg, 100);
      expect(baseline.sourceReps, 4);
      expect(baseline.sourceDate, isNotNull);
      expect(
        baseline.trainedRecently,
        isTrue,
        reason: 'die sessie was net, dus vermoeidheid telt',
      );
    });

    test('the prefilled target sits one step above the estimate', () async {
      final controller = container.read(workoutControllerProvider);
      final workoutId = await controller.startEmpty();
      await controller.addExercises(workoutId, ['squat']);
      final detail = await db.workoutsDao.getWorkoutDetail(workoutId);
      await controller.completeSet(
        setId: detail!.exercises.single.sets.single.id,
        weightKg: 100,
        reps: 1,
      );
      await controller.finish(workoutId, discardPending: false);

      final baseline = await container.read(prBaselineProvider('squat').future);
      final initial = initialPrConfig(
        baseline: baseline,
        settings: await db.settingsDao.getSettings(),
        setup: container.read(barbellSetupProvider),
      );

      expect(baseline.estimatedOneRmKg, 100);
      expect(initial.targetKg, 102.5);
      expect(initial.warmupSets, kDefaultPrWarmupSets);
      expect(initial.ramp, isNotNull);
    });

    test('dumbbells are aimed in their own steps (DECISIONS 368)', () async {
      final config = initialPrConfig(
        baseline: PrBaseline(
          estimatedOneRmKg: 26.7,
          sourceWeightKg: 20,
          sourceReps: 10,
          sourceDate: DateTime(2026),
          recentVolumeKg: 0,
          learnedStepKg: 2,
        ),
        settings: await db.settingsDao.getSettings(),
        setup: container.read(barbellSetupProvider),
        category: ExerciseCategory.dumbbell,
      );

      expect(config.stepKg, 2);
      expect(config.targetKg, 28);
      expect(config.ramp!.sets.map((s) => s.weightKg % 2), everyElement(0));
    });

    test('a warm-up never becomes the estimate', () async {
      final controller = container.read(workoutControllerProvider);
      final workoutId = await controller.startEmpty();
      await controller.addExercises(workoutId, ['squat']);
      final detail = await db.workoutsDao.getWorkoutDetail(workoutId);
      final exerciseId = detail!.exercises.single.workoutExercise.id;

      final warmup = await controller.addSet(
        exerciseId,
        setType: SetType.warmup,
      );
      await controller.completeSet(setId: warmup, weightKg: 200, reps: 5);
      await controller.completeSet(
        setId: detail.exercises.single.sets.single.id,
        weightKg: 100,
        reps: 1,
      );
      await controller.finish(workoutId, discardPending: false);

      final baseline = await container.read(prBaselineProvider('squat').future);
      expect(baseline.estimatedOneRmKg, 100);
      expect(baseline.sourceWeightKg, 100);
    });
  });
}
