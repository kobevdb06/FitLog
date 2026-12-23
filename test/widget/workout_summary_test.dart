import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/features/workout/presentation/workout_summary_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// The screen after a session: what you got better at, next to what it was.
void main() {
  setUpAll(initialiseTestLocale);

  late AppDatabase db;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    await db
        .into(db.exercisesTable)
        .insert(
          ExercisesTableCompanion.insert(
            id: 'ex-bench',
            name: 'Bankdrukken',
            primaryMuscle: 'borst',
            category: 'barbell',
            createdAt: 0,
          ),
        );
  });

  tearDown(() => db.close());

  /// A finished session of one set, records written as the app does.
  Future<String> session(double kg, int reps) async {
    final id = await db.workoutsDao.startWorkout(
      name: 'Push',
      defaultRestSeconds: 90,
    );
    await db.workoutsDao.addExercises(id, ['ex-bench'], defaultRestSeconds: 90);
    final set = (await db.workoutsDao.getWorkoutDetail(id))!
        .exercises
        .single
        .sets
        .single;
    await db.workoutsDao.updateSet(
      set.id,
      weightKg: Value(kg),
      reps: Value(reps),
    );
    await (db.update(db.workoutSetsTable)..where((t) => t.id.equals(set.id)))
        .write(const WorkoutSetsTableCompanion(isCompleted: Value(true)));
    await db.recordsDao.registerSet(
      exerciseId: 'ex-bench',
      workoutSetId: set.id,
      setType: SetType.normal,
      isCompleted: true,
      weightKg: kg,
      reps: reps,
    );
    await db.workoutsDao.finishWorkout(id, discardPending: false);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    return id;
  }

  Future<void> pump(
    WidgetTester tester,
    String id, {
    Size size = const Size(400, 1800),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      wrapWithContainer(container, WorkoutSummaryScreen(workoutId: id)),
    );
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> done(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('one line per exercise, with the best before it', (tester) async {
    final id = await tester.runAsync(() async {
      await session(87.5, 5);
      return session(90, 5);
    });
    await pump(tester, id!);

    expect(find.text('Sterker op 1 oefening'), findsOneWidget);
    expect(find.text('90 kg × 5'), findsOneWidget);
    expect(find.text('Vorige beste 87,5 kg × 5'), findsOneWidget);
    expect(find.text('Bankdrukken'), findsOneWidget);
    await done(tester);
  });

  testWidgets('a first time is a record, not getting stronger', (tester) async {
    final id = await tester.runAsync(() => session(60, 8));
    await pump(tester, id!);

    expect(find.text('Goed gedaan'), findsOneWidget);
    expect(find.text('Je eerste keer'), findsOneWidget);
    await done(tester);
  });

  testWidgets('without a record there is no heading for them', (tester) async {
    final id = await tester.runAsync(() async {
      await session(90, 5);
      return session(80, 5);
    });
    await pump(tester, id!);

    expect(find.text('Goed gedaan'), findsOneWidget);
    expect(find.text('Nieuwe records'), findsNothing);
    await done(tester);
  });

  testWidgets('how heavy it was is written away', (tester) async {
    final id = await tester.runAsync(() => session(60, 8));
    await pump(tester, id!);
    expect(find.text('Kies'), findsOneWidget);

    // Right on the middle, where the knob already stands: also an answer.
    await tester.tap(find.byType(Slider));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Normaal'), findsOneWidget);

    await tester.tapAt(
      tester.getRect(find.byType(Slider)).centerRight - const Offset(4, 0),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Alles gegeven'), findsNWidgets(2));
    final row = await tester.runAsync(
      () => db.workoutsDao.getWorkoutDetail(id),
    );
    expect(row!.workout.perceivedEffort, PerceivedEffort.allOut.wire);
    await done(tester);
  });

  testWidgets('terug naar boven scrollen springt niet', (tester) async {
    final id = await tester.runAsync(() async {
      await session(87.5, 5);
      return session(90, 5);
    });
    await pump(tester, id!, size: const Size(360, 300));

    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pump();
    position.jumpTo(position.maxScrollExtent);
    await tester.pump(const Duration(milliseconds: 100));
    final bottom = position.pixels;
    expect(bottom, greaterThan(500), reason: 'a page to scroll back up');

    // What was out of sight came back empty while it loaded again, and the
    // page jumped to the top.
    for (var to = bottom - 50; to > 0; to -= 50) {
      position.jumpTo(to);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(position.pixels, closeTo(to, 1), reason: 'back up to $to');
    }
    await done(tester);
  });
}
