import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/providers/core_providers.dart';
import 'package:fitlog/core/widgets/exercise_image.dart';
import 'package:fitlog/features/exercises/presentation/exercise_detail_screen.dart';
import 'package:fitlog/features/workout/domain/set_columns.dart';
import 'package:fitlog/core/widgets/numeric_keypad.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// The Geschiedenis tab of an exercise: the numbers in the columns they were
/// typed in, a month at a time, and never an @ (DECISIONS 390).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late ProviderContainer container;

  Future<void> exercise(String category) => db
      .into(db.exercisesTable)
      .insert(
        ExercisesTableCompanion.insert(
          id: 'ex',
          name: 'Bankdrukken',
          primaryMuscle: 'borst',
          category: category,
          createdAt: 0,
        ),
      );

  Future<void> session(
    String id,
    DateTime at,
    List<WorkoutSetsTableCompanion> sets,
  ) async {
    final start = at.millisecondsSinceEpoch;
    await db
        .into(db.workoutsTable)
        .insert(
          WorkoutsTableCompanion.insert(
            id: 'w-$id',
            name: 'Push',
            startedAt: start,
            endedAt: Value(start + 3600000),
          ),
        );
    await db
        .into(db.workoutExercisesTable)
        .insert(
          WorkoutExercisesTableCompanion.insert(
            id: 'we-$id',
            workoutId: 'w-$id',
            exerciseId: 'ex',
            sortOrder: 0,
          ),
        );
    for (final (i, set) in sets.indexed) {
      await db
          .into(db.workoutSetsTable)
          .insert(
            set.copyWith(
              id: Value('$id-$i'),
              workoutExerciseId: Value('we-$id'),
              sortOrder: Value(i),
            ),
          );
    }
  }

  WorkoutSetsTableCompanion set({
    double? kg,
    int? reps,
    int? seconds,
    double? rpe,
    String type = 'normal',
    bool done = true,
    bool skipped = false,
  }) => WorkoutSetsTableCompanion(
    weightKg: Value(kg),
    reps: Value(reps),
    durationSeconds: Value(seconds),
    rpe: Value(rpe),
    setType: Value(type),
    isCompleted: Value(done),
    isSkipped: Value(skipped),
  );

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        exerciseImagesProvider.overrideWith(
          (ref) => const ExerciseImageManifest(
            format: 'webp',
            animated: {},
            staticOnly: {},
            withoutImages: {'ex'},
          ),
        ),
      ],
    );
  });

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      wrapWithContainer(
        container,
        const ExerciseDetailScreen(exerciseId: 'ex', initialTab: 1),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(db.close);
  }

  testWidgets('de getallen staan onder hun kolom, zonder @', (tester) async {
    await tester.runAsync(() async {
      await exercise('barbell');
      await session('a', DateTime(2024, 3, 14, 18), [
        set(kg: 40, reps: 10, type: 'warmup'),
        set(kg: 82.5, reps: 9, rpe: 7),
        set(kg: 80, reps: 6, rpe: 10, type: 'failure'),
        set(kg: 60, reps: 12, type: 'drop'),
        set(skipped: true, done: false),
      ]);
    });
    await pump(tester);

    for (final name in ['Set', 'Kg', 'Keer', 'RPE']) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.textContaining('@'), findsNothing);
    expect(find.text('Donderdag 14'), findsOneWidget);
    expect(find.text('Drop'), findsOneWidget);
    expect(find.text('Overgeslagen'), findsOneWidget);
    // Onder elkaar: elk getal in het midden van zijn kolom.
    double middle(String text) => tester.getCenter(find.text(text)).dx;
    expect(middle('82,5'), closeTo(middle('Kg'), 0.5));
    expect(middle('60'), closeTo(middle('Kg'), 0.5));
    expect(middle('9'), closeTo(middle('Keer'), 0.5));
    expect(middle('7'), closeTo(middle('RPE'), 0.5));
    expect(
      find.bySemanticsLabel(RegExp('Set 1, 82,5 kg × 9, RPE 7')),
      findsOneWidget,
    );
    await leave(tester);
  });

  testWidgets('per maand, met het jaar als het niet dit jaar is', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await exercise('barbell');
      await session('a', DateTime(2024, 3, 14, 18), [set(kg: 80, reps: 9)]);
      await session('b', DateTime(2024, 3, 7, 18), [set(kg: 77.5, reps: 9)]);
      // Na middernacht hoort bij de avond ervoor, en die is nog februari.
      await session('c', DateTime(2024, 3, 1, 1), [set(kg: 75, reps: 9)]);
    });
    await pump(tester);

    expect(find.text('Maart 2024'), findsOneWidget);
    expect(find.text('2 keer'), findsOneWidget);
    expect(find.text('Februari 2024'), findsOneWidget);
    expect(find.text('Donderdag 29'), findsOneWidget);
    // Nergens een RPE, dus ook geen kolom.
    expect(find.text('RPE'), findsNothing);
    await leave(tester);
  });

  testWidgets('een oefening op tijd toont alleen de tijd', (tester) async {
    await tester.runAsync(() async {
      await exercise('duration');
      await session('a', DateTime(2024, 3, 14, 18), [set(seconds: 90)]);
    });
    await pump(tester);
    expect(find.text('Tijd'), findsOneWidget);
    expect(find.text('01:30'), findsOneWidget);
    expect(find.text('Kg'), findsNothing);
    expect(find.text('Keer'), findsNothing);
    await leave(tester);
  });

  testWidgets('smal en met grote letters loopt er niets over', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.runAsync(() async {
      await exercise('bodyweight');
      await session('a', DateTime(2024, 3, 14, 18), [
        set(kg: 102.5, reps: 12, rpe: 8.5),
        set(kg: 102.5, reps: 12, done: false),
      ]);
    });
    await pump(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Kg erbij'), findsOneWidget);
    await leave(tester);
  });

  test('alleen kolommen waar iets in staat', () {
    const nothing = (
      weightKg: null,
      reps: null,
      durationSeconds: null,
      distanceM: null,
      rpe: null,
    );
    expect(filledColumns([nothing]), [KeypadFieldKind.reps]);
    expect(
      filledColumns([
        (
          weightKg: null,
          reps: null,
          durationSeconds: 60,
          distanceM: 500.0,
          rpe: 8.0,
        ),
      ]),
      [KeypadFieldKind.distance, KeypadFieldKind.duration, KeypadFieldKind.rpe],
    );
  });
}
