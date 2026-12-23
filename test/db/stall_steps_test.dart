import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/calc/deload.dart';
import 'package:fitlog/core/calc/stall_advice.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/db/models.dart';
import 'package:fitlog/features/deload/data/deload_standing.dart';
import 'package:fitlog/features/progress/data/plateau_loader.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// Choosing a proposal, finding it ready in the session, and whether it
/// helped (DECISIONS 375).
void main() {
  late AppDatabase db;
  final now = DateTime.now();
  DateTime weeksAgo(num w) =>
      now.subtract(Duration(hours: (w * 7 * 24).round() + 2));

  Future<String> log(
    DateTime at,
    double weight, {
    int reps = 5,
    int sets = 3,
    String exercise = 'bench',
    bool deload = false,
  }) async {
    final id = '$exercise-${at.millisecondsSinceEpoch}';
    await db
        .into(db.workoutsTable)
        .insert(
          WorkoutsTableCompanion.insert(
            id: id,
            name: 'Training',
            startedAt: at.millisecondsSinceEpoch,
            endedAt: Value(at.millisecondsSinceEpoch + 3600000),
            isDeload: Value(deload),
          ),
        );
    await db
        .into(db.workoutExercisesTable)
        .insert(
          WorkoutExercisesTableCompanion.insert(
            id: 'we-$id',
            workoutId: id,
            exerciseId: exercise,
            sortOrder: 0,
          ),
        );
    for (var i = 0; i < sets; i++) {
      await db
          .into(db.workoutSetsTable)
          .insert(
            WorkoutSetsTableCompanion.insert(
              id: 'ws-$id-$i',
              workoutExerciseId: 'we-$id',
              sortOrder: i,
              weightKg: Value(weight),
              reps: Value(reps),
              isCompleted: const Value(true),
            ),
          );
    }
    return id;
  }

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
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
  });
  tearDown(() => db.close());

  Future<Stalls> stalls() async => findStalls(
    db,
    await db.workoutsDao.progressSets(
      since: now.subtract(const Duration(days: 182)),
    ),
    now: now,
  );

  /// Six weeks at the same weight.
  Future<void> stuck({double kg = 80, int until = 0}) async {
    for (var w = 6; w >= until; w--) {
      await log(weeksAgo(w), kg);
    }
  }

  /// Starts a session with the bench in it, as a copy of the last.
  Future<WorkoutDetail> start() async {
    final last = await db
        .customSelect('SELECT id FROM workouts ORDER BY started_at DESC')
        .get();
    final id = await db.workoutsDao.startFromWorkout(
      last.first.read<String>('id'),
      defaultRestSeconds: 90,
    );
    await db.stallDao.prepare(id, defaultStep: (_) => 2.5);
    return (await db.workoutsDao.getWorkoutDetail(id))!;
  }

  Future<void> finish(WorkoutDetail workout, {double? kg, int? reps}) async {
    for (final set in workout.exercises.single.sets) {
      await db.workoutsDao.updateSet(
        set.id,
        weightKg: kg == null ? const Value.absent() : Value(kg),
        reps: reps == null ? const Value.absent() : Value(reps),
      );
      await db.workoutsDao.updateSet(set.id, isCompleted: const Value(true));
    }
    await db.workoutsDao.finishWorkout(
      workout.workout.id,
      discardPending: true,
    );
  }

  Future<void> choose(StallAdvice advice, {DateTime? at}) =>
      db.stallDao.choose('bench', advice, bestBefore: 93, now: at);

  group('klaarzetten', () {
    test('een set meer, en de volgende keer niet nog een', () async {
      await stuck();
      await choose(const StallAdvice(StallKind.moreSets));

      var workout = await start();
      var bench = workout.exercises.single;
      expect(bench.sets, hasLength(4));
      final step = PreparedStep.of(bench.workoutExercise.stallStep)!;
      expect(step.added, [bench.sets.last.id]);
      expect((bench.sets.last.weightKg, bench.sets.last.reps), (80, 5));

      await finish(workout, kg: 80, reps: 5);
      workout = await start();
      bench = workout.exercises.single;
      expect(bench.sets, hasLength(4));
    });

    test('niet vandaag haalt ze weg, maar niet wat je al deed', () async {
      await stuck();
      await choose(const StallAdvice(StallKind.moreSets));
      final workout = await start();
      final bench = workout.exercises.single;
      await db.stallDao.notToday(bench.workoutExercise.id);
      var after = (await db.workoutsDao.getWorkoutDetail(workout.workout.id))!;
      expect(after.exercises.single.sets, hasLength(3));
      expect(after.exercises.single.workoutExercise.stallStep, isNull);

      // Een oefening erbij zetten brengt ze niet terug.
      await db.stallDao.prepare(
        workout.workout.id,
        defaultStep: (_) => 2.5,
        only: const {'een-andere'},
      );
      after = (await db.workoutsDao.getWorkoutDetail(workout.workout.id))!;
      expect(after.exercises.single.sets, hasLength(3));
    });

    test('een afgevinkte set blijft staan', () async {
      await stuck();
      await choose(const StallAdvice(StallKind.moreSets));
      final workout = await start();
      final bench = workout.exercises.single;
      await db.workoutsDao.updateSet(
        bench.sets.last.id,
        isCompleted: const Value(true),
      );
      await db.stallDao.notToday(bench.workoutExercise.id);
      final after = await db.workoutsDao.getWorkoutDetail(workout.workout.id);
      expect(after!.exercises.single.sets, hasLength(4));
    });

    test('lichter, en van daar weer omhoog', () async {
      await stuck();
      await choose(
        const StallAdvice(StallKind.lighter, weightKg: 72.5, reps: 5),
      );

      var workout = await start();
      expect(
        [for (final s in workout.exercises.single.sets) (s.weightKg, s.reps)],
        [(72.5, 5), (72.5, 5), (72.5, 5)],
      );

      await finish(workout);
      workout = await start();
      expect(workout.exercises.single.sets.first.weightKg, 75);

      // Niet gehaald: hetzelfde gewicht nog eens, niet terug naar het begin.
      await finish(workout, reps: 4);
      workout = await start();
      expect(workout.exercises.single.sets.first.weightKg, 75);
    });

    test('niet vandaag zet terug wat er stond', () async {
      await stuck();
      await choose(
        const StallAdvice(StallKind.lighter, weightKg: 72.5, reps: 5),
      );
      final workout = await start();
      final bench = workout.exercises.single;
      await db.workoutsDao.updateSet(
        bench.sets.first.id,
        isCompleted: const Value(true),
      );
      await db.stallDao.notToday(bench.workoutExercise.id);
      final after = await db.workoutsDao.getWorkoutDetail(workout.workout.id);
      expect(
        [for (final s in after!.exercises.single.sets) s.weightKg],
        [72.5, null, null],
      );
    });

    test('niet in een deload, en niet als ze voorbij is', () async {
      await stuck();
      await choose(
        const StallAdvice(StallKind.moreSets),
        at: now.subtract(const Duration(days: 22)),
      );
      expect((await start()).exercises.single.sets, hasLength(3));
      await db.workoutsDao.deleteWorkout(
        (await db.workoutsDao.getActiveWorkoutRow())!.id,
      );

      await choose(const StallAdvice(StallKind.moreSets));
      final id = await db.workoutsDao.startFromWorkout(
        'bench-${weeksAgo(0).millisecondsSinceEpoch}',
        defaultRestSeconds: 90,
      );
      await db.workoutsDao.makeDeload(id, const DeloadPlan(setsPercent: 0));
      await db.stallDao.prepare(id, defaultStep: (_) => 2.5);
      final workout = await db.workoutsDao.getWorkoutDetail(id);
      expect(workout!.exercises.single.sets, hasLength(3));
    });
  });

  group('wat FitLog zegt', () {
    test('bewust gelijk: niet in de lijst, en niet voor een deload', () async {
      await stuck();
      expect((await stalls()).plateaus, hasLength(1));
      expect((await deloadStanding(db)).stalled, ['Bench Press']);

      await db.stallDao.setMuted('bench', true);
      expect((await stalls()).plateaus, isEmpty);
      expect((await stalls()).muted, {'bench'});
      expect((await deloadStanding(db)).stalled, isEmpty);

      await db.stallDao.setMuted('bench', false);
      expect((await stalls()).plateaus, hasLength(1));
    });

    test('na een deload begint het opnieuw, zonder dat het vooruitgang '
        'heet', () async {
      await stuck(until: 2);
      final from = weeksAgo(1.6);
      await db.deloadDao.start(
        from: from,
        days: 7,
        plan: const DeloadPlan(),
        source: 'manual',
        now: from,
      );
      await log(weeksAgo(0), 80);

      expect((await stalls()).plateaus, isEmpty);
      expect((await deloadStanding(db)).stalled, isEmpty);
      // Voor de terugblik op de week: stond stil, en nog altijd.
      expect(await stillStalled(db, from: weeksAgo(1.7), now: now), {'bench'});
    });

    test('hielp het na drie weken niet, dan het volgende', () async {
      await stuck();
      await choose(const StallAdvice(StallKind.moreSets), at: weeksAgo(2));
      expect((await stalls()).plateaus.single.step, isNotNull);

      await db.stallDao.undo((await db.stallDao.all()).single.id);
      await choose(const StallAdvice(StallKind.moreSets), at: weeksAgo(3.5));
      final next = (await stalls()).plateaus.single;
      expect(next.step, isNull);
      expect(next.advice.kind, StallKind.lighter);
      expect((await stalls()).steps, isEmpty);
    });

    test('een stap terug begint opnieuw te tellen', () async {
      await stuck();
      await choose(
        const StallAdvice(StallKind.lighter, weightKg: 72.5, reps: 5),
        at: weeksAgo(2.5),
      );
      final now = await stalls();
      expect(now.plateaus, isEmpty);
      expect(now.steps['bench']!.trained, isTrue);
    });

    test('hielp het wel, dan zegt FitLog dat, tot je het sluit', () async {
      await stuck(until: 4);
      await choose(
        const StallAdvice(StallKind.moreSets),
        at: now.subtract(const Duration(days: 23)),
      );
      await log(weeksAgo(2), 82.5);
      await log(weeksAgo(1), 85);
      await log(weeksAgo(0), 87.5);

      final step = (await stalls()).steps['bench']!;
      expect(step.helped, isTrue);
      expect(step.bestAfter, closeTo(102, 1));

      await db.stallDao.end(step.row.id);
      expect((await stalls()).steps, isEmpty);
    });

    test(
      'bewust stopt ook wat je probeerde; toch niet doen wist het',
      () async {
        await stuck();
        await choose(const StallAdvice(StallKind.moreSets));
        await db.stallDao.setMuted('bench', true);
        expect((await db.stallDao.all()).single.endedAt, isNotNull);

        await db.stallDao.setMuted('bench', false);
        await choose(const StallAdvice(StallKind.moreSets));
        await db.stallDao.undo((await db.stallDao.all()).last.id);
        expect(await db.stallDao.all(), hasLength(1));
      },
    );
  });
}
