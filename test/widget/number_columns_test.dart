import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/widgets/exercise_avatar.dart';
import 'package:fitlog/core/widgets/number_columns.dart';
import 'package:fitlog/features/progress/presentation/records_screen.dart';
import 'package:fitlog/features/routines/presentation/routine_detail_screen.dart';
import 'package:fitlog/features/workout/presentation/warmup_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Where numbers stood in a sentence they stand in columns, each under its
/// name (DECISIONS 391).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
  });
  tearDown(() => db.close());

  Future<void> exercise(
    String name, [
    ExerciseCategory category = ExerciseCategory.barbell,
  ]) => db.exercisesDao.insertExercise(
    ExercisesTableCompanion.insert(
      id: name,
      name: name,
      primaryMuscle: 'borst',
      category: category.wire,
      createdAt: 0,
    ),
  );

  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    double scale = 1,
  }) async {
    tester.view.physicalSize = const Size(360, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      wrapWithContainer(container, screen, largeText: scale > 1),
    );
    await tester.pumpAndSettle();
  }

  double middle(WidgetTester tester, String text) =>
      tester.getCenter(find.text(text)).dx;

  List<List<String>> rows(WidgetTester tester) => [
    for (final row in tester.widgetList<ColumnNumbers>(
      find.byType(ColumnNumbers),
    ))
      row.values,
  ];

  List<List<String>> names(WidgetTester tester) => [
    for (final row in tester.widgetList<ColumnNames>(find.byType(ColumnNames)))
      row.names,
  ];

  group('een routine', () {
    Future<void> open(
      WidgetTester tester,
      List<RoutineSetDraft> sets, {
      ExerciseCategory category = ExerciseCategory.barbell,
      double scale = 1,
      int? rest = 90,
    }) async {
      await exercise('Oefening', category);
      final id = await db.routinesDao.createRoutine(
        RoutineDraft(
          name: 'Push',
          exercises: [
            RoutineExerciseDraft(
              exerciseId: 'Oefening',
              restSeconds: rest,
              sets: sets,
            ),
          ],
        ),
      );
      await pump(tester, RoutineDetailScreen(routineId: id), scale: scale);
      expect(find.byType(ColumnNumbers), findsNothing);
      await tester.tap(find.text('Oefening'));
      await tester.pumpAndSettle();
    }

    const heavy = [
      RoutineSetDraft(
        setType: SetType.warmup,
        targetReps: 10,
        targetWeightKg: 40,
      ),
      RoutineSetDraft(targetReps: 8, targetWeightKg: 82.5),
      RoutineSetDraft(targetReps: 6),
      RoutineSetDraft(
        setType: SetType.drop,
        targetReps: 12,
        targetWeightKg: 60,
      ),
    ];

    testWidgets('elk getal onder zijn naam', (tester) async {
      await open(tester, heavy);

      expect(names(tester).single, ['Kg', 'Keer']);
      expect(rows(tester), [
        ['40', '10'],
        ['82,5', '8'],
        ['-', '6'],
        ['60', '12'],
      ]);
      expect(middle(tester, '82,5'), closeTo(middle(tester, 'Kg'), 0.5));
      expect(middle(tester, '8'), closeTo(middle(tester, 'Keer'), 0.5));
      expect(find.text('Rust 90 sec'), findsOneWidget);
      expect(find.text('Bekijk de oefening'), findsOneWidget);
      expect(
        tester
            .widgetList<ColumnNumbers>(find.byType(ColumnNumbers))
            .map((row) => row.said),
        [
          'Opwarmen, 40 kg × 10',
          'Set 1, 82,5 kg × 8',
          'Set 2, 6 reps',
          'Drop, 60 kg × 12',
        ],
      );
    });

    testWidgets('op tijd heeft geen kolom voor kilo of keer', (tester) async {
      await open(
        tester,
        const [RoutineSetDraft(targetDurationSeconds: 90)],
        category: ExerciseCategory.duration,
        rest: null,
      );
      expect(names(tester).single, ['Tijd']);
      expect(find.textContaining('Rust'), findsNothing);
    });

    testWidgets('past met grote letters', (tester) async {
      await open(tester, heavy, scale: 1.4);
      expect(tester.takeException(), isNull);
      expect(middle(tester, '82,5'), closeTo(middle(tester, 'Kg'), 0.5));
    });

    testWidgets('zonder sets geen lege tabel', (tester) async {
      await open(tester, const []);
      expect(find.byType(ColumnNames), findsNothing);
      expect(find.text('Bekijk de oefening'), findsOneWidget);
    });
  });

  testWidgets('de warming-up: zwaarte, kilo en keer', (tester) async {
    await pump(
      tester,
      const Scaffold(body: WarmupSheet(workWeightKg: 90, stepKg: 2.5)),
      scale: 1.4,
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Zwaarte'), findsOneWidget);
    expect(names(tester).single, ['Kg', 'Keer']);
    expect(rows(tester), isNotEmpty);
    expect(find.textContaining('×'), findsNothing);
    final first = rows(tester).first;
    expect(middle(tester, first[0]), closeTo(middle(tester, 'Kg'), 0.5));
  });

  group('records', () {
    var at = 0;
    Future<void> record(String name, PrType type, double value, int day) => db
        .into(db.personalRecordsTable)
        .insert(
          PersonalRecordsTableCompanion.insert(
            id: 'r${at++}',
            exerciseId: name,
            recordType: type.wire,
            value: value,
            achievedAt: DateTime(
              DateTime.now().year,
              1,
              day,
              12,
            ).millisecondsSinceEpoch,
          ),
        );

    setUp(() async {
      await exercise('Squat');
      await exercise('Bankdrukken');
      await exercise('Opdrukken', ExerciseCategory.bodyweight);
      await exercise('Plank', ExerciseCategory.duration);
      await record('Squat', PrType.maxWeight, 102.5, 3);
      await record('Squat', PrType.est1rm, 133.2, 3);
      await record('Squat', PrType.maxSetVolume, 1372.5, 2);
      await record('Squat', PrType.maxReps, 9, 1);
      await record('Bankdrukken', PrType.maxWeight, 82.5, 5);
      await record('Bankdrukken', PrType.maxReps, 12, 4);
      await record('Opdrukken', PrType.maxReps, 28, 6);
      await record('Plank', PrType.maxDuration, 90, 7);
    });

    Future<void> sort(WidgetTester tester, String how) async {
      await tester.tap(find.byTooltip('Volgorde'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(how));
      await tester.pumpAndSettle();
    }

    testWidgets('elke oefening één keer, met alles naast elkaar', (
      tester,
    ) async {
      await pump(tester, const RecordsScreen());

      expect(find.text('Met gewicht'), findsOneWidget);
      expect(find.text('Zonder gewicht'), findsOneWidget);
      expect(names(tester), [
        ['Kg', '1RM', 'Volume', 'Keer'],
        ['Keer', 'Tijd'],
      ]);
      expect(find.text('Squat'), findsOneWidget);
      // The newest record first.
      expect(rows(tester), [
        ['82,5', '-', '-', '12'],
        ['102,5', '133', '1.373', '9'],
        ['-', '01:30'],
        ['28', '-'],
      ]);
      // The day of the newest of them.
      expect(find.textContaining('3 jan'), findsOneWidget);
      expect(find.textContaining('2 jan'), findsNothing);
      expect(middle(tester, '1.373'), closeTo(middle(tester, 'Volume'), 0.5));
    });

    testWidgets('de volgorde geldt binnen elke groep', (tester) async {
      await pump(tester, const RecordsScreen());
      await sort(tester, 'Hoogste waarde');
      expect(rows(tester).map((r) => r.first), ['102,5', '82,5', '28', '-']);
      await sort(tester, 'Op oefening');
      expect(rows(tester).map((r) => r.first), ['82,5', '102,5', '28', '-']);
    });

    testWidgets('één soort: een rij per oefening, met haar eigen dag', (
      tester,
    ) async {
      await pump(tester, const RecordsScreen());
      await tester.scrollUntilVisible(
        find.text('Meeste reps'),
        100,
        // The chips of the kinds, not the page.
        scrollable: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Meeste reps'));
      await tester.pumpAndSettle();

      expect(find.byType(ColumnNumbers), findsNothing);
      expect(find.byType(ExerciseAvatar), findsNWidgets(3));
      expect(find.textContaining('1 jan'), findsOneWidget);
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('Opdrukken'), lessThan(top('Bankdrukken')));
      await sort(tester, 'Hoogste waarde');
      expect(top('Bankdrukken'), lessThan(top('Squat')));
    });

    testWidgets('past met grote letters', (tester) async {
      await pump(tester, const RecordsScreen(), scale: 1.4);
      expect(tester.takeException(), isNull);
    });
  });
}
