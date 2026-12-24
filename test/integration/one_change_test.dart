import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/db/models.dart';
import 'package:fitlog/features/workout/presentation/workout_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// What is done in one go reaches the screens in one go. Each write by itself
/// had all of them read and drawn again (DECISIONS 379).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late ProviderContainer container;
  late WorkoutController controller;
  late String workoutId;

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

    workoutId = await controller.startEmpty(name: 'Benen');
    await controller.addExercises(workoutId, ['ex-squat']);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<WorkoutExerciseDetail> squat() async =>
      (await db.workoutsDao.getWorkoutDetail(workoutId))!.exercises.single;

  /// How often the running session is told while [act] is at work.
  Future<int> toldDuring(Future<void> Function() act) async {
    var told = 0;
    final listening = db.workoutsDao.watchActiveWorkout().listen((_) => told++);
    Future<void> quiet() =>
        Future<void>.delayed(const Duration(milliseconds: 60));
    await quiet();
    told = 0;
    await act();
    await quiet();
    await listening.cancel();
    return told;
  }

  test('a set ticked off, undone, skipped and swiped away', () async {
    final set = (await squat()).sets.first.id;

    expect(
      await toldDuring(
        () => controller.completeSet(setId: set, weightKg: 80, reps: 8),
      ),
      1,
    );
    expect((await squat()).sets.first.isCompleted, isTrue);
    expect(await db.recordsDao.recordSetIds(workoutId), {set});

    expect(await toldDuring(() => controller.uncompleteSet(set)), 1);
    expect(await db.recordsDao.recordSetIds(workoutId), isEmpty);

    expect(await toldDuring(() => controller.skipSet(set)), 1);
    expect(await toldDuring(() => controller.deleteSet(set)), 1);
  });

  test('filling the sets after it', () async {
    final id = (await squat()).workoutExercise.id;
    for (var i = 0; i < 4; i++) {
      await controller.addSet(id);
    }
    final set = (await squat()).sets.first.id;
    await controller.completeSet(setId: set, weightKg: 80, reps: 8);

    expect(await toldDuring(() => controller.fillRemainingSets(id)), 1);
    expect((await squat()).sets.every((s) => s.weightKg == 80), isTrue);
  });
}
