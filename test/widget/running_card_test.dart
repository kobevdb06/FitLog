import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/features/dashboard/domain/home_layout.dart';
import 'package:fitlog/features/dashboard/presentation/dashboard_screen.dart';
import 'package:fitlog/features/dashboard/presentation/today_providers.dart';
import 'package:fitlog/features/routines/presentation/routine_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// The Vandaag block while a session runs: where you are in it, not one line
/// in an empty block.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  ProviderContainer? container;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    for (final (id, name) in [('bench', 'Bankdrukken'), ('fly', 'Flyes')]) {
      await db
          .into(db.exercisesTable)
          .insert(
            ExercisesTableCompanion.insert(
              id: id,
              name: name,
              primaryMuscle: 'chest',
              category: 'barbell',
              createdAt: 0,
            ),
          );
    }
    // Push A: three sets of bench, the first done, and two of flyes.
    final workout = await db.workoutsDao.startWorkout(
      name: 'Push A',
      defaultRestSeconds: 90,
    );
    await db.workoutsDao.addExercises(workout, [
      'bench',
      'fly',
    ], defaultRestSeconds: 90);
    final detail = (await db.workoutsDao.getWorkoutDetail(workout))!;
    final bench = detail.exercises[0].workoutExercise.id;
    final fly = detail.exercises[1].workoutExercise.id;
    await db.workoutsDao.addSet(bench);
    await db.workoutsDao.addSet(bench);
    await db.workoutsDao.addSet(fly);
    final first = (await db.workoutsDao.getWorkoutDetail(workout))!
        .exercises[0]
        .sets
        .first
        .id;
    await db.workoutsDao.updateSet(
      first,
      weightKg: const Value(80),
      reps: const Value(8),
      isCompleted: const Value(true),
    );
  });

  tearDown(() async {
    container?.dispose();
    container = null;
    await db.close();
  });

  Future<void> pump(
    WidgetTester tester,
    HomeSpot spot, {
    bool largeText = false,
  }) async {
    tester.view.physicalSize = const Size(1100, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        homeLayoutProvider.overrideWithValue(
          HomeLayout({HomeBlock.today: spot}),
        ),
        scheduledRoutinesProvider.overrideWith((ref) => Stream.value([])),
        favouriteRoutinesProvider.overrideWith((ref) => Stream.value([])),
        suggestedRoutineProvider.overrideWith((ref) => Stream.value(null)),
      ],
    );

    await tester.pumpWidget(
      wrapWithContainer(
        container!,
        const DashboardScreen(),
        largeText: largeText,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('it says where you are, and how far along', (tester) async {
    await pump(tester, const HomeSpot(0, 0, 4, 3));

    expect(find.text('Je workout loopt'), findsOneWidget);
    expect(find.text('Push A'), findsOneWidget);
    expect(find.text('Bankdrukken · set 2 van 3'), findsOneWidget);
    expect(find.text('1 van 5 sets'), findsOneWidget);
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, closeTo(0.2, 0.001));
    expect(find.text('Ga verder met je workout'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('with room, every exercise and its sets', (tester) async {
    await pump(tester, const HomeSpot(0, 0, 4, 5));

    expect(find.text('Bankdrukken'), findsOneWidget);
    expect(find.text('Flyes'), findsOneWidget);
    // The dots, which a screen reader hears as a count.
    Finder sets(String label) => find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.label == label,
    );
    expect(sets('1 van 3 sets gedaan'), findsOneWidget);
    expect(sets('0 van 2 sets gedaan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a small block keeps the name and the way back in', (
    tester,
  ) async {
    await pump(tester, const HomeSpot(0, 0, 2, 2));

    expect(find.text('JE WORKOUT LOOPT'), findsOneWidget);
    expect(find.text('Push A'), findsOneWidget);
    expect(find.text('Ga verder'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('it fits its three rows at the largest text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(tester, const HomeSpot(0, 0, 4, 3), largeText: true);

    expect(find.text('Ga verder met je workout'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
