import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/widgets/common.dart';
import 'package:fitlog/features/prompts/data/year_numbers.dart';
import 'package:fitlog/features/prompts/presentation/overview_screen.dart';
import 'package:fitlog/features/prompts/presentation/year_card.dart';
import 'package:fitlog/features/prompts/presentation/year_review.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// The year overview (DECISIONS 374): what a year came to, against which
/// year it is held, and Overzicht as one page for week, month and year.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  var made = 0;

  /// A finished session of three sets on [day].
  Future<void> session(
    DateTime day, {
    String name = 'Push',
    String exercise = 'bench',
    double kg = 80,
  }) async {
    final id = 'w${made++}';
    final at = day.millisecondsSinceEpoch;
    await db
        .into(db.workoutsTable)
        .insert(
          WorkoutsTableCompanion.insert(
            id: id,
            name: name,
            startedAt: at,
            endedAt: Value(at + 3600000),
            durationSeconds: const Value(3600),
            totalVolumeKg: Value(kg * 15),
            totalSets: const Value(3),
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
    for (var i = 0; i < 3; i++) {
      await db
          .into(db.workoutSetsTable)
          .insert(
            WorkoutSetsTableCompanion.insert(
              id: 's$i-$id',
              workoutExerciseId: 'we-$id',
              sortOrder: i,
              setType: Value(SetType.normal.wire),
              weightKg: Value(kg),
              reps: const Value(5),
              isCompleted: const Value(true),
            ),
          );
    }
  }

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    for (final (id, name, muscle) in [
      ('bench', 'Bench Press', 'borst'),
      ('row', 'Barbell Row', 'rug'),
    ]) {
      await db
          .into(db.exercisesTable)
          .insert(
            ExercisesTableCompanion.insert(
              id: id,
              name: name,
              primaryMuscle: muscle,
              category: 'barbell',
              createdAt: 0,
            ),
          );
    }
  });
  tearDown(() => db.close());

  Future<YearNumbers> read(int year, DateTime now) =>
      yearNumbers(db, year, now: now, health: true);

  group('de cijfers', () {
    test('de dagen, de maanden en wat eruit sprong', () async {
      await session(DateTime(2026, 3, 2, 18), kg: 80);
      await session(DateTime(2026, 3, 9, 18), kg: 82.5);
      await session(DateTime(2026, 3, 16, 18), kg: 85);
      // Two on one day: one dot, two sessions.
      await session(DateTime(2026, 5, 4, 9), kg: 90);
      await session(
        DateTime(2026, 5, 4, 18),
        name: 'Benen',
        exercise: 'row',
        kg: 100,
      );

      final n = await read(2026, DateTime(2027, 1, 3));
      expect(n.totals.workouts, 5);
      expect(n.trained, {
        DateTime(2026, 3, 2),
        DateTime(2026, 3, 9),
        DateTime(2026, 3, 16),
        DateTime(2026, 5, 4),
      });
      expect(n.perMonth, [0, 0, 3, 0, 2, 0, 0, 0, 0, 0, 0, 0]);
      expect(n.busiest, (month: 3, workouts: 3));
      expect(n.streak, (weeks: 3, since: DateTime(2026, 3, 2)));
      expect(n.heaviest!.name, 'Benen');
      expect(n.heaviest!.day, DateTime(2026, 5, 4));
      expect(n.mostDone, (name: 'Bench Press', workouts: 4));
      expect(n.lifts.single.exercise.name, 'Bench Press');
      expect(n.isFirst, isTrue);
      expect(n.firstMonth, 3);
    });

    test('na middernacht op oudejaar hoort nog bij het oude jaar', () async {
      await session(DateTime(2027, 1, 1, 0, 30));

      final old = await read(2026, DateTime(2027, 1, 3));
      expect(old.trained, {DateTime(2026, 12, 31)});
      expect(old.perMonth[11], 1);
      expect((await read(2027, DateTime(2027, 1, 3))).totals.workouts, 0);
    });

    test('het volgende jaar telt niet mee in de hoofdoefeningen', () async {
      await session(DateTime(2026, 6, 1, 18), kg: 80);
      await session(DateTime(2026, 6, 8, 18), kg: 85);
      await session(DateTime(2027, 1, 4, 18), kg: 120);

      final trend = (await read(2026, DateTime(2027, 2))).lifts.single.trend;
      expect(trend.points, hasLength(2));
      expect(trend.latest, lessThan(110));
    });

    test('een jaar zonder trainingen is leeg, geen fout', () async {
      final n = await read(2026, DateTime(2026, 6));
      expect(n.trained, isEmpty);
      expect(
        (n.busiest, n.streak, n.heaviest, n.mostDone),
        (null, null, null, null),
      );
      expect(yearSentence(n, running: true), 'Nog niet getraind in 2026');
      expect(yearMore(n, running: true), isNull);
    });
  });

  group('de zin', () {
    test('een heel jaar naast een heel jaar', () async {
      await session(DateTime(2025, 1, 6, 18));
      await session(DateTime(2026, 2, 2, 18));
      await session(DateTime(2026, 2, 9, 18));

      final n = await read(2026, DateTime(2027, 1, 3));
      expect(n.comparable, isTrue);
      expect(
        yearSentence(n, running: false),
        '2 trainingen, 1 meer dan in 2025',
      );
      expect(yearMore(n, running: false), isNull);
      expect(yearSentence(n, running: true), '2 trainingen tot nu toe');
      expect(yearMore(n, running: true), 'In heel 2025 waren het er 1.');
    });

    test('je eerste jaar, zonder vergelijking', () async {
      await session(DateTime(2026, 10, 5, 18));
      await session(DateTime(2026, 11, 5, 18));

      final n = await read(2026, DateTime(2026, 12, 3));
      expect(yearSentence(n, running: true), '2 trainingen sinds oktober');
      expect(yearMore(n, running: true), 'Je eerste jaar met FitLog.');
      expect(yearSentence(n, running: false), '2 trainingen in 2026');
      expect(
        yearMore(n, running: false),
        'Je eerste jaar met FitLog, sinds oktober.',
      );
    });

    test('niet naast een jaar waarin je halverwege begon', () async {
      await session(DateTime(2025, 10, 6, 18));
      await session(DateTime(2026, 2, 2, 18));
      await session(DateTime(2026, 2, 9, 18));

      final n = await read(2026, DateTime(2027, 1, 3));
      expect(n.comparable, isFalse);
      expect(yearSentence(n, running: false), '2 trainingen in 2026');
      expect(
        yearMore(n, running: false),
        'In 2025 begon je in oktober, en werden het er 1.',
      );
      final facts = await yearFacts(
        db,
        2026,
        health: true,
        now: DateTime(2027, 1, 3),
      );
      expect(facts, isNot(contains('previous')));
    });
  });

  test('Start wijst naar het jaar tot en met 14 januari, tot je het zag', () {
    expect(yearForStart(DateTime(2026, 12, 31), seen: null), isNull);
    expect(yearForStart(DateTime(2027), seen: null), 2026);
    expect(yearForStart(DateTime(2027, 1, 14), seen: 2025), 2026);
    expect(yearForStart(DateTime(2027, 1, 15), seen: null), isNull);
    expect(yearForStart(DateTime(2027, 1, 3), seen: 2026), isNull);
  });

  group('de pagina', () {
    late ProviderContainer container;

    Future<void> pump(
      WidgetTester tester, {
      required DateTime now,
      OverviewPeriod period = OverviewPeriod.year,
      DateTime? initial,
      double scale = 1,
    }) async {
      tester.view.physicalSize = const Size(360, 3000);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      container = ProviderContainer(
        overrides: [databaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        wrapWithContainer(
          container,
          OverviewScreen(period: period, initial: initial, now: now),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> twoYears() async {
      await session(DateTime(2025, 1, 6, 18));
      for (var week = 0; week < 6; week++) {
        await session(DateTime(2026, 9, 7 + 7 * week, 18), kg: 80.0 + 5 * week);
      }
    }

    testWidgets('week, maand en jaar staan op een pagina', (tester) async {
      await tester.runAsync(twoYears);
      await pump(
        tester,
        now: DateTime(2026, 10, 20, 12),
        period: OverviewPeriod.week,
      );
      expect(find.text('Deze week'), findsOneWidget);

      await tester.tap(find.text('Maand'));
      await tester.pumpAndSettle();
      expect(find.text('September 2026'), findsOneWidget);
      expect(find.text('Deze week'), findsNothing);

      await tester.tap(find.text('Jaar'));
      await tester.pumpAndSettle();
      expect(find.text('Dit jaar'), findsOneWidget);
      expect(find.text('6 trainingen tot nu toe'), findsOneWidget);
      expect(find.text('In heel 2025 waren het er 1.'), findsOneWidget);
      expect(find.text('Sterker geworden'), findsOneWidget);
      expect(find.text('Langste reeks'), findsOneWidget);
      expect(find.text('6 weken'), findsOneWidget);
      // October is the last row: the rest of the year still has to come.
      expect(find.text('okt'), findsOneWidget);
      expect(find.text('nov'), findsNothing);

      // Back on the month, it stands where it was left.
      await tester.tap(find.text('Maand'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Vorige maand'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Week'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Maand'));
      await tester.pumpAndSettle();
      expect(find.text('Augustus 2026'), findsOneWidget);
    });

    testWidgets('een jaar dat om is, en het verdwijnt van Start', (
      tester,
    ) async {
      await tester.runAsync(twoYears);
      await pump(
        tester,
        now: DateTime(2027, 1, 3, 12),
        initial: DateTime(2026),
      );
      expect(find.text('Vorig jaar'), findsOneWidget);
      expect(find.text('6 trainingen, 5 meer dan in 2025'), findsOneWidget);
      expect(find.text('In 2025 1 uur'), findsOneWidget);
      expect(find.text('Rechts het verschil met 2025.'), findsOneWidget);
      final settings = await tester.runAsync(db.settingsDao.getSettings);
      expect(settings!.yearSeen, 2026);
    });

    testWidgets('het jaar dat nog loopt telt niet als bekeken', (tester) async {
      await tester.runAsync(twoYears);
      await pump(tester, now: DateTime(2026, 10, 20, 12));
      final settings = await tester.runAsync(db.settingsDao.getSettings);
      expect(settings!.yearSeen, isNull);
    });

    testWidgets('voor je eerste jaar is er niets om naar terug te gaan', (
      tester,
    ) async {
      await tester.runAsync(() => session(DateTime(2026, 10, 5, 18)));
      await pump(tester, now: DateTime(2026, 12, 3, 12));
      IconButton arrow(String tooltip) => tester.widget<IconButton>(
        find.ancestor(
          of: find.byTooltip(tooltip),
          matching: find.byType(IconButton),
        ),
      );
      expect(arrow('Vorig jaar').onPressed, isNull);
      expect(arrow('Volgend jaar').onPressed, isNull);
      expect(find.text('sep'), findsNothing);
      expect(find.text('okt'), findsOneWidget);

      // A swipe back stays where it is too.
      await tester.fling(find.text('Dit jaar'), const Offset(200, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('2026'), findsOneWidget);
    });

    testWidgets('past op 360 dp met grote tekst, met alles erop', (
      tester,
    ) async {
      await tester.runAsync(twoYears);
      await pump(
        tester,
        now: DateTime(2027, 1, 3, 12),
        initial: DateTime(2026),
        scale: 1.4,
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(ErrorState), findsNothing);
    });
  });
}
