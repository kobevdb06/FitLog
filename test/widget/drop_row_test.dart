import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/security/secret_store.dart';
import 'package:fitlog/core/widgets/drop_line.dart';
import 'package:fitlog/features/workout/presentation/active_workout_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// A drop hangs from the set above it: a branch, with nothing of its own to
/// tick off (DECISIONS 382).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late String workoutId;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    await db
        .into(db.exercisesTable)
        .insert(
          ExercisesTableCompanion.insert(
            id: 'ex',
            name: 'Lat Pulldown',
            primaryMuscle: 'rug',
            category: 'cable',
            createdAt: 0,
          ),
        );
    workoutId = await db.workoutsDao.startWorkout(
      name: 'Pull',
      defaultRestSeconds: 90,
    );
    await db.workoutsDao.addExercises(workoutId, [
      'ex',
    ], defaultRestSeconds: 90);
    final set = (await db.workoutsDao.getWorkoutDetail(workoutId))!
        .exercises
        .single
        .sets
        .single;
    await db.workoutsDao.updateSet(
      set.id,
      weightKg: const Value(100),
      reps: const Value(5),
    );
  });
  tearDown(() => db.close());

  Future<List<WorkoutSetRow>> sets() async =>
      (await db.workoutsDao.getWorkoutDetail(workoutId))!.exercises.single.sets;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('kiezen, de lijn, en één tik voor allebei', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        secretStoreProvider.overrideWithValue(InMemorySecretStore()),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      wrapWithContainer(container, const ActiveWorkoutScreen()),
    );
    await settle(tester);

    await tester.tap(find.bySemanticsLabel(RegExp(r'^Set 1, type')));
    await settle(tester);
    await tester.tap(find.text('Drop toevoegen'));
    await settle(tester);
    expect(find.byType(DropLine), findsWidgets);
    expect((await sets()).map((s) => s.setType), ['normal', 'drop']);

    // One box, for the set and what hangs from it.
    final check = find.bySemanticsLabel(
      RegExp('afvinken|afgerond', caseSensitive: false),
    );
    expect(check, findsOneWidget);
    await tester.tap(check);
    await settle(tester);
    expect((await sets()).every((s) => s.isCompleted), isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
