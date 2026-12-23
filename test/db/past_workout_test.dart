import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/calc/deload.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/db/models.dart';
import 'package:fitlog/core/db/past_workout.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// Adding and correcting a session afterwards (DECISIONS 343).
void main() {
  late AppDatabase db;
  late ExerciseRow bench;
  late ExerciseRow squat;

  final now = DateTime(2026, 12, 21, 20);
  final friday = DateTime(2026, 12, 18, 18, 30);
  final monday = DateTime(2026, 12, 14, 18, 30);

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    for (final (id, name) in const [
      ('bench', 'Bench Press'),
      ('squat', 'Squat'),
    ]) {
      await db
          .into(db.exercisesTable)
          .insert(
            ExercisesTableCompanion.insert(
              id: id,
              name: name,
              primaryMuscle: 'borst',
              category: 'barbell',
              createdAt: 0,
            ),
          );
    }
    bench = (await db.exercisesDao.getById('bench'))!;
    squat = (await db.exercisesDao.getById('squat'))!;
  });

  tearDown(() => db.close());

  PastSet done(double kg, int reps) =>
      PastSet(weightKg: kg, reps: reps, isDone: true);

  test('een poging op een record houdt haar uitkomst, en is te verbeteren '
      '(DECISIONS 365)', () async {
    PastSet attempt() =>
        PastSet(weightKg: 102.5, reps: 1, isAttempt: true, isMissed: true);
    final id = (await db.workoutsDao.savePastWorkout(
      PastWorkout(
        name: 'Push',
        startedAt: friday,
        exercises: [
          PastExercise(exercise: bench, sets: [attempt(), done(80, 8)]),
        ],
      ),
      defaultRestSeconds: 90,
    )).id;

    Future<WorkoutDetail> stored() async =>
        (await db.workoutsDao.getWorkoutDetail(id))!;
    var set = (await stored()).exercises.single.sets.first;
    expect((set.isAttempt, set.isMissed, set.isCompleted), (true, true, false));
    expect((await stored()).workout.totalVolumeKg, 640);

    // Alles afvinken beslist niet hoe een poging ging.
    final draft = PastWorkout.of(await stored());
    expect(draft.canTickAll, isFalse);
    // Een set erbij komt van de set voor reps, niet van de poging.
    draft.exercises.single.addSet();
    expect(draft.exercises.single.sets.last.weightKg, 80);

    // Tikken: niet gehaald, niet gedaan, gehaald, niet gehaald.
    final past = draft.exercises.single.sets.first..tick();
    expect((past.isDone, past.isMissed), (false, false));
    past.tick();
    expect((past.isDone, past.isMissed), (true, false));
    past.tick();
    expect((past.isDone, past.isMissed), (false, true));
    past
      ..tick()
      ..tick();
    draft.exercises.single.sets.removeLast();
    await db.workoutsDao.savePastWorkout(draft, defaultRestSeconds: 90);

    set = (await stored()).exercises.single.sets.first;
    expect((set.isAttempt, set.isMissed, set.isCompleted), (true, false, true));
    final bests = await db.recordsDao.currentBests('bench');
    expect(bests[PrType.maxWeight], 102.5);
  });

  Future<SavedPastWorkout> save(PastWorkout draft) =>
      db.workoutsDao.savePastWorkout(draft, defaultRestSeconds: 90);

  Future<String> add(
    DateTime at, {
    double kg = 60,
    String? routineId,
    List<PastExercise>? exercises,
  }) async => (await save(
    PastWorkout(
      name: 'Push',
      routineId: routineId,
      startedAt: at,
      durationSeconds: 3600,
      exercises:
          exercises ??
          [
            PastExercise(exercise: bench, sets: [done(kg, 10)]),
          ],
    ),
  )).id;

  Future<PastWorkout> open(String id) async =>
      PastWorkout.of((await db.workoutsDao.getWorkoutDetail(id))!);

  Future<double?> best(String exerciseId) async =>
      (await db.recordsDao.currentBests(exerciseId))[PrType.maxWeight];

  Future<String> routine() => db.routinesDao.createRoutine(
    const RoutineDraft(
      name: 'Push A',
      exercises: [
        RoutineExerciseDraft(
          exerciseId: 'bench',
          sets: [
            RoutineSetDraft(targetWeightKg: 60, targetReps: 10),
            RoutineSetDraft(targetWeightKg: 60, targetReps: 8),
          ],
        ),
        RoutineExerciseDraft(
          exerciseId: 'squat',
          sets: [RoutineSetDraft(targetWeightKg: 80, targetReps: 5)],
        ),
      ],
    ),
  );

  group('toevoegen', () {
    test('bewaart alleen wat je afvinkte, op de dag van toen', () async {
      final routineId = await routine();
      final draft = PastWorkout.fromRoutine(
        (await db.routinesDao.getRoutineDetail(routineId))!,
        startedAt: friday,
      );
      expect(draft.problem(now), 'Vink minstens één set af.');
      draft.exercises.first.sets.first.setDone(true);
      expect(draft.problem(now), isNull);

      final id = (await save(draft)).id;
      final saved = (await db.workoutsDao.getWorkoutDetail(id))!;

      expect(saved.exercises.single.exercise.id, 'bench');
      expect(saved.exercises.single.sets.single.completedAt, isNull);
      expect(saved.workout.startedAt, friday.millisecondsSinceEpoch);
      expect(saved.workout.durationSeconds, 3600);
      expect(
        saved.workout.endedAt,
        friday.add(const Duration(hours: 1)).millisecondsSinceEpoch,
      );
      expect(saved.workout.totalSets, 1);
      expect(saved.workout.totalVolumeKg, 600);
      expect(await db.workoutsDao.getActiveWorkoutRow(), isNull);

      final records = await db.recordsDao.recordsForExercise('bench');
      expect(records, isNotEmpty);
      expect(records.map((r) => r.achievedAt).toSet(), {
        friday.millisecondsSinceEpoch,
      });
    });

    test('kan terwijl er een workout loopt, en laat die met rust', () async {
      final running = await db.workoutsDao.startWorkout(defaultRestSeconds: 90);
      await add(friday);
      expect((await db.workoutsDao.getActiveWorkoutRow())!.id, running);
    });

    test('een oudere zet "laatst gedaan" niet terug', () async {
      final routineId = await routine();
      await add(friday, routineId: routineId);
      await add(monday, routineId: routineId);
      expect(
        (await db.routinesDao.getRoutine(routineId))!.lastPerformedAt,
        friday.millisecondsSinceEpoch,
      );
    });

    test('een open routinescherm ziet "laatst gedaan" meteen', () async {
      final routineId = await routine();
      final seen = <int?>[];
      final sub = db.routinesDao.watchRoutines().listen(
        (rows) => seen.add(rows.single.routine.lastPerformedAt),
      );
      await pumpEventQueue();
      await add(friday, routineId: routineId);
      await pumpEventQueue();
      await sub.cancel();
      expect(seen.last, friday.millisecondsSinceEpoch);
    });

    test('een routine die intussen weg is, houdt niets tegen', () async {
      final id = await add(friday, routineId: 'weg');
      final saved = (await db.workoutsDao.getWorkoutDetail(id))!.workout;
      expect(saved.routineId, isNull);
    });

    test('een sessie uit een schema telt daar als gedaan', () async {
      final routineId = await routine();
      final saved = await save(
        PastWorkout(
          name: 'Push',
          routineId: routineId,
          isPlanSession: true,
          startedAt: friday,
          exercises: [
            PastExercise(exercise: bench, sets: [done(60, 10)]),
          ],
        ),
      );
      final row = (await db.workoutsDao.getWorkoutDetail(saved.id))!.workout;
      expect(row.planSessionId, routineId);
    });

    test('in een deload van toen telt ze als deload, ook met een nieuwe '
        'gepland', () async {
      const plan = DeloadPlan(
        setsPercent: 50,
        weightPercent: 10,
        repsPercent: 0,
        dropHardSets: true,
        prAttempts: false,
      );
      await db.deloadDao.start(
        from: DateTime(2026, 11, 16),
        days: 7,
        plan: plan,
        source: 'user',
        now: DateTime(2026, 11, 16),
      );
      await db.deloadDao.start(
        from: DateTime(2026, 12, 28),
        days: 7,
        plan: plan,
        source: 'user',
        now: now,
      );
      final inside = await add(DateTime(2026, 11, 18, 18));
      final outside = await add(friday);
      Future<bool> isDeload(String id) async =>
          (await db.workoutsDao.getWorkoutDetail(id))!.workout.isDeload;
      expect(await isDeload(inside), isTrue);
      expect(await isDeload(outside), isFalse);
    });
  });

  group('verbeteren', () {
    test('houdt de rijen, en rekent totalen en records opnieuw', () async {
      final id = await add(friday, kg: 60);
      final before = (await db.workoutsDao.getWorkoutDetail(id))!;
      final draft = await open(id);
      draft.exercises.single.sets.single.weightKg = 70;
      draft.exercises.single
        ..addSet()
        ..sets.last.setDone(true);
      await save(draft);

      final after = (await db.workoutsDao.getWorkoutDetail(id))!;
      expect(
        after.exercises.single.sets.first.id,
        before.exercises.single.sets.single.id,
      );
      expect(after.workout.totalVolumeKg, 1400);
      expect(await best('bench'), 70);
    });

    test(
      'een oefening die weggaat, verliest haar record aan de vorige keer',
      () async {
        await add(monday, kg: 60);
        final id = await add(
          friday,
          exercises: [
            PastExercise(exercise: bench, sets: [done(100, 5)]),
            PastExercise(exercise: squat, sets: [done(120, 5)]),
          ],
        );
        expect(await best('bench'), 100);

        final draft = await open(id);
        draft.removeExercise(draft.exercises.first);
        await save(draft);

        expect(await best('bench'), 60);
        expect(await best('squat'), 120);
      },
    );

    test('een andere dag verschuift de sets en het record mee', () async {
      final id = await add(friday);
      final set = (await db.workoutsDao.getWorkoutDetail(id))!
          .exercises
          .single
          .sets
          .single;
      final ticked = friday.add(const Duration(minutes: 10));
      await db.workoutsDao.updateSet(
        set.id,
        completedAt: Value(ticked.millisecondsSinceEpoch),
      );
      await db.healthDao.setWorkoutHeartRate(id, average: 110, highest: 150);

      final draft = await open(id);
      draft.startedAt = monday;
      await save(draft);

      final after = (await db.workoutsDao.getWorkoutDetail(id))!;
      final moved = monday.add(const Duration(minutes: 10));
      expect(
        after.exercises.single.sets.single.completedAt,
        moved.millisecondsSinceEpoch,
      );
      expect(after.workout.avgHeartRate, isNull);
      expect(
        (await db.recordsDao.recordsForExercise('bench')).first.achievedAt,
        moved.millisecondsSinceEpoch,
      );
    });

    test('zonder andere tijd blijven hartslag en tijden staan', () async {
      final id = await add(friday);
      await db.healthDao.setWorkoutHeartRate(id, average: 110, highest: 150);
      await db.healthDao.markWritten(id, 'hc-1');
      final draft = await open(id);
      draft.name = 'Push B';
      final saved = await save(draft);

      final after = (await db.workoutsDao.getWorkoutDetail(id))!.workout;
      expect(after.name, 'Push B');
      expect(after.avgHeartRate, 110);
      expect(saved.movedInHealth, isNull);
    });

    test('laat overgeslagen en open sets staan', () async {
      final id = await add(friday);
      final we = (await db.workoutsDao.getWorkoutDetail(id))!
          .exercises
          .single
          .workoutExercise
          .id;
      await db.workoutsDao.addSet(we);
      final skipped = await db.workoutsDao.addSet(we);
      await db.workoutsDao.updateSet(skipped, isSkipped: const Value(true));

      await save((await open(id))..name = 'Anders');

      final sets = (await db.workoutsDao.getWorkoutDetail(id))!
          .exercises
          .single
          .sets;
      expect(sets, hasLength(3));
      expect(sets.last.isSkipped, isTrue);
    });

    test('gaat het halverwege mis, dan is er niets veranderd', () async {
      final id = await add(friday, kg: 60);
      final draft = await open(id);
      draft
        ..name = 'Half'
        ..startedAt = monday;
      draft.exercises.single.sets.single.weightKg = 999;
      await db.customStatement(
        'CREATE TRIGGER kapot BEFORE INSERT ON personal_records '
        "BEGIN SELECT RAISE(ABORT, 'kapot'); END",
      );

      await expectLater(save(draft), throwsA(anything));

      final after = (await db.workoutsDao.getWorkoutDetail(id))!;
      expect(after.workout.name, 'Push');
      expect(after.workout.startedAt, friday.millisecondsSinceEpoch);
      expect(after.exercises.single.sets.single.weightKg, 60);
      expect(await best('bench'), 60);
    });

    test('een verwijderde of lopende training wordt geweigerd', () async {
      final id = await add(friday);
      final draft = await open(id);
      await db.workoutsDao.deleteWorkoutCompletely(id);
      await expectLater(save(draft), throwsStateError);

      final running = await db.workoutsDao.startWorkout(defaultRestSeconds: 90);
      await expectLater(save(await open(running)), throwsStateError);
    });
  });

  group('wat niet kan', () {
    PastWorkout draft({DateTime? at, int seconds = 3600, PastSet? set}) =>
        PastWorkout(
          name: 'Push',
          startedAt: at ?? friday,
          durationSeconds: seconds,
          exercises: [
            PastExercise(exercise: bench, sets: [set ?? done(60, 10)]),
          ],
        );

    test('de toekomst, een rare duur, geen naam, een lege set', () {
      expect(draft().problem(now), isNull);
      expect(
        draft(at: now.subtract(const Duration(minutes: 30))).problem(now),
        contains('toekomst'),
      );
      expect(draft(seconds: 59).problem(now), contains('duur'));
      expect(draft(seconds: 12 * 3600 + 1).problem(now), contains('duur'));
      expect((draft()..name = ' ').problem(now), contains('naam'));
      expect(
        draft(set: PastSet(weightKg: 60, isDone: true)).problem(now),
        startsWith('Bench Press'),
      );
    });

    test('een oude van meer dan 12 uur, met een lege set, blijft te '
        'verbeteren', () async {
      final id = await add(monday);
      await db.customStatement(
        'UPDATE workouts SET duration_seconds = 50400, '
        'ended_at = started_at + 50400000',
      );
      await db.customStatement('UPDATE workout_sets SET reps = NULL');

      final opened = await open(id);
      expect(opened.problem(now), isNull);
      opened.exercises.single.sets.single.markChanged();
      expect(opened.problem(now), isNotNull);
    });
  });

  test('één arm per keer krijgt er links en rechts een bij', () {
    final exercise = PastExercise(
      exercise: bench,
      isUnilateral: true,
      sets: [
        PastSet(side: SetSide.left, weightKg: 10, reps: 8),
        PastSet(side: SetSide.right, weightKg: 12, reps: 8),
      ],
    )..addSet();
    expect(
      [for (final s in exercise.sets) (s.side, s.weightKg)],
      [
        (SetSide.left, 10),
        (SetSide.right, 12),
        (SetSide.left, 10),
        (SetSide.right, 12),
      ],
    );
  });
}
