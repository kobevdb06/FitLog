import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/calc/plateau.dart';
import 'package:fitlog/core/calc/stall_advice.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/db/models.dart';
import 'package:fitlog/core/util/paths.dart';
import 'package:fitlog/core/widgets/charts.dart';
import 'package:fitlog/core/widgets/rows.dart';
import 'package:fitlog/features/exercises/presentation/exercise_detail_screen.dart';
import 'package:fitlog/features/health/presentation/health_overview_screen.dart';
import 'package:fitlog/features/health/presentation/heart_rate_week_screen.dart';
import 'package:fitlog/features/health/presentation/steps_week_screen.dart';
import 'package:fitlog/features/morning/domain/morning_facts.dart';
import 'package:fitlog/features/morning/presentation/morning_report_card.dart';
import 'package:fitlog/features/progress/data/plateau_loader.dart';
import 'package:fitlog/features/progress/presentation/plateau_card.dart';
import 'package:fitlog/features/history/presentation/history_screen.dart';
import 'package:fitlog/features/measurements/presentation/measurements_screen.dart';
import 'package:fitlog/features/morning/presentation/report_week_screen.dart';
import 'package:fitlog/features/photos/presentation/photos_screen.dart';
import 'package:fitlog/features/progress/presentation/recovery_screen.dart';
import 'package:fitlog/features/progress/presentation/sleep_week_screen.dart';
import 'package:fitlog/features/prompts/presentation/overview_screen.dart';
import 'package:fitlog/features/routines/presentation/routine_editor_screen.dart';
import 'package:fitlog/features/routines/presentation/routines_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// The screens as they look on a real phone: about 412 points wide, with the
/// text a little larger than the default, as many people set it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(healthConnectEnabled: Value(true)),
    );
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        // Photos wait for the folder they are in.
        appPathsProvider.overrideWith((ref) => AppPaths(Directory.systemTemp)),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> pumpPhone(
    WidgetTester tester,
    Widget screen, {
    Size size = const Size(412, 2400),
    double textScale = 1.15,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      wrapWithContainer(
        container,
        MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(textScale),
          ),
          child: screen,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// One finished session of [exerciseId] [weeksAgo] weeks back: three sets
  /// of [reps] at [weight].
  Future<void> logSession(
    String exerciseId,
    int weeksAgo,
    double weight, {
    int reps = 8,
  }) async {
    final at = DateTime.now().subtract(Duration(days: 7 * weeksAgo, hours: 2));
    final id = '$exerciseId-$weeksAgo';
    await db
        .into(db.workoutsTable)
        .insert(
          WorkoutsTableCompanion.insert(
            id: id,
            name: 'Training',
            startedAt: at.millisecondsSinceEpoch,
            endedAt: Value(at.millisecondsSinceEpoch + 3600000),
          ),
        );
    await db
        .into(db.workoutExercisesTable)
        .insert(
          WorkoutExercisesTableCompanion.insert(
            id: 'we-$id',
            workoutId: id,
            exerciseId: exerciseId,
            sortOrder: 0,
          ),
        );
    for (var i = 0; i < 3; i++) {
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
  }

  Future<void> addExercise(String id, String name) => db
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

  /// A real phone screen, with the text as large as on the user's.
  const phone = Size(412, 915);
  const largeText = 1.3;

  /// That these numbers stand on one line. One that had to shrink stands on
  /// the same line as the rest, its bottom a hair higher at most for its
  /// smaller descent.
  void expectOnOneLine(WidgetTester tester, List<Finder> numbers) {
    final bottoms = [for (final n in numbers) tester.getBottomLeft(n).dy];
    for (final bottom in bottoms) {
      expect(bottom, closeTo(bottoms.first, 1.5), reason: 'niet op één lijn');
    }
  }

  testWidgets('de rapportkaart past, met beide knoppen', (tester) async {
    final now = DateTime.now();
    await tester.runAsync(
      () => db.reportsDao.saveReport(
        day: now,
        createdAt: now,
        facts: jsonEncode(
          MorningFacts(
            day: DateTime(now.year, now.month, now.day),
            score: 100,
          ).toJson(),
        ),
        coachText: 'Een rapport.',
      ),
    );
    await pumpPhone(
      tester,
      const Scaffold(body: SingleChildScrollView(child: MorningReportCard())),
    );

    expect(tester.takeException(), isNull);
    for (final label in ['Alle rapporten', 'Opnieuw opstellen']) {
      final right = tester.getBottomRight(find.text(label)).dx;
      expect(
        right,
        lessThanOrEqualTo(412),
        reason: '$label valt van het scherm',
      );
    }
  });

  testWidgets('op Gezondheid staan de getallen onder elkaar rechts', (
    tester,
  ) async {
    // At noon: the night below ends at 9:40, and before then it has not
    // ended yet - the test failed every morning.
    final clock = DateTime.now();
    final today = DateTime(clock.year, clock.month, clock.day);
    final now = DateTime(clock.year, clock.month, clock.day, 12);
    await tester.runAsync(() async {
      await db.recoveryDao.setSleep(
        fellAsleepAt: today.subtract(const Duration(minutes: 30)),
        wokeAt: today.add(const Duration(hours: 9, minutes: 40)),
      );
      await db.healthDao.setSteps(today, 3249);
    });
    await pumpPhone(tester, HealthOverviewScreen(now: now));

    // Elk getal rechts in zijn kaart, onder elkaar op één lijn.
    final sleep = tester.getTopRight(find.text('10 u 10')).dx;
    final steps = tester.getTopRight(find.text('3.249')).dx;
    expect(sleep, closeTo(steps, 0.5));
    expect(sleep, lessThanOrEqualTo(412 - 12 - 16));
    expect(tester.takeException(), isNull);
  });

  testWidgets('bij de stappen raken de labels elkaar niet', (tester) async {
    await tester.runAsync(() async {
      await db.healthDao.setSteps(DateTime(2026, 10, 1), 6775);
      await db.healthDao.setSteps(DateTime(2026, 10, 3), 9600);
    });
    await pumpPhone(tester, StepsWeekScreen(now: DateTime(2026, 10, 4, 21)));

    expect(find.text('Gemiddeld 8.188 stappen per dag'), findsOneWidget);
    final total = tester.getBottomRight(find.text('In deze week')).dx;
    final best = tester.getTopLeft(find.text('Beste dag')).dx;
    expect(best - total, greaterThanOrEqualTo(8));
    expectOnOneLine(tester, [
      for (final value in ['16.375', '9.600']) find.text(value).first,
    ]);
    // Side by side, from the same height; a long one may take two lines.
    expect(
      tester.getTopLeft(find.text('In deze week')).dy,
      tester.getTopLeft(find.text('Beste dag')).dy,
    );
  });

  testWidgets('bij de hartslag ook', (tester) async {
    await tester.runAsync(
      () => db
          .into(db.workoutsTable)
          .insert(
            WorkoutsTableCompanion.insert(
              id: 'w1',
              name: 'Leg day',
              startedAt: DateTime(2026, 9, 30, 18).millisecondsSinceEpoch,
              endedAt: Value(DateTime(2026, 9, 30, 19).millisecondsSinceEpoch),
              avgHeartRate: const Value(116),
              maxHeartRate: const Value(150),
            ),
          ),
    );
    await pumpPhone(
      tester,
      HeartRateWeekScreen(now: DateTime(2026, 10, 4, 21)),
    );

    expectOnOneLine(tester, [
      for (final value in ['150', '1']) find.text(value).first,
    ]);
    expect(tester.takeException(), isNull);
  });

  // A row that is too wide is an exception in a test: a screen that shows
  // without one has room for everything on it.
  final narrow = <String, Widget Function()>{
    'Workouts': RoutinesScreen.new,
    'een workout maken': RoutineEditorScreen.new,
    'Geschiedenis': HistoryScreen.new,
    for (final period in OverviewPeriod.values)
      'het overzicht per ${period.label.toLowerCase()}': () =>
          OverviewScreen(period: period, now: DateTime(2026, 10, 4, 21)),
    'Herstel': RecoveryScreen.new,
    'Slaap': () => SleepWeekScreen(now: DateTime(2026, 10, 4, 21)),
    'Stappen': () => StepsWeekScreen(now: DateTime(2026, 10, 4, 21)),
    'Hartslag': () => HeartRateWeekScreen(now: DateTime(2026, 10, 4, 21)),
    'de rapporten': () => ReportWeekScreen(now: DateTime(2026, 10, 4, 21)),
    'Gezondheid': () => HealthOverviewScreen(now: DateTime(2026, 10, 4, 21)),
    'Gewicht en maten': MeasurementsScreen.new,
    "Foto's": PhotosScreen.new,
  };
  for (final MapEntry(key: name, value: screen) in narrow.entries) {
    testWidgets('$name past op 360 dp met grote tekst', (tester) async {
      await tester.runAsync(() async {
        await db.healthDao.setSteps(DateTime(2026, 10, 3), 9600);
        for (final (type, value) in [
          (MeasurementType.weight, 102.5),
          (MeasurementType.weight, 104.5),
          (MeasurementType.bodyFat, 15.2),
          (MeasurementType.chest, 104.5),
        ]) {
          await db.recordsDao.addMeasurement(
            type: type,
            value: value,
            measuredAt: DateTime(2026, 9, 29),
          );
        }
        for (final pose in PhotoPose.values) {
          await db.recordsDao.addPhoto(
            fileName: '${pose.wire}.jpg',
            pose: pose,
            takenAt: DateTime(2026, 9, 29),
            note: 'nuchter',
          );
        }
      });
      await pumpPhone(
        tester,
        screen(),
        size: const Size(360, 2400),
        textScale: 1.4,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('de tabs van een oefening passen op 360 dp met grote tekst', (
    tester,
  ) async {
    // "Geschiedenis" needs about 125 dp at 1,4, and four tabs on 360 dp
    // leave about 58: it faded out at the edge (DECISIONS 288).
    await tester.runAsync(() => addExercise('ex-bench', 'Bench Press'));
    await pumpPhone(
      tester,
      const ExerciseDetailScreen(exerciseId: 'ex-bench'),
      size: const Size(360, 780),
      textScale: 1.4,
    );

    for (final label in ['Info', 'Geschiedenis', 'Grafieken', 'Records']) {
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.byType(Tab), matching: find.text(label)),
      );
      expect(paragraph.debugHasOverflowShader, isFalse, reason: label);
    }
  });

  group('de grafieken van een oefening', () {
    testWidgets('de PR-knop staat over niets als je onderaan bent', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await addExercise('ex-incline', 'Incline Dumbbell Press');
        for (final (w, weight) in [
          (8, 40.0),
          (7, 42.5),
          (6, 45.0),
          (5, 45.0),
          (4, 42.5),
          (3, 45.0),
          (2, 45.0),
          (1, 42.5),
          (0, 45.0),
        ]) {
          await logSession('ex-incline', w, weight);
        }
      });
      await pumpPhone(
        tester,
        const ExerciseDetailScreen(
          exerciseId: 'ex-incline',
          initialTab: ExerciseDetailScreen.chartsTab,
        ),
        size: phone,
        textScale: largeText,
      );
      expect(find.textContaining('Staat stil sinds'), findsOneWidget);

      await tester.drag(find.byType(ListView).last, const Offset(0, -3000));
      await tester.pumpAndSettle();

      final button = tester.getRect(find.byType(FloatingActionButton));
      expect(
        tester.getRect(find.text('Keer gedaan')).bottom,
        lessThanOrEqualTo(button.top),
        reason: 'het laatste staat onder de PR-knop',
      );
    });

    testWidgets('de getallen onder de grafiek houden afstand', (tester) async {
      await tester.runAsync(() async {
        await addExercise('ex-bench', 'Barbell Bench Press - Medium Grip');
        for (var w = 4; w >= 0; w--) {
          await logSession('ex-bench', w, 100 + (4 - w) * 4.5, reps: 11);
        }
      });
      await pumpPhone(
        tester,
        const ExerciseDetailScreen(
          exerciseId: 'ex-bench',
          initialTab: ExerciseDetailScreen.chartsTab,
        ),
        size: phone,
        textScale: largeText,
      );

      // The best is below the chart, a row of its own: name left, number
      // right, on one line.
      final best = tester.getRect(find.text('Beste'));
      final value = tester.getRect(
        find.descendant(
          of: find.ancestor(
            of: find.text('Beste'),
            matching: find.byType(LooseRow),
          ),
          matching: find.textContaining('161 kg'),
        ),
      );
      expect(value.left - best.right, greaterThanOrEqualTo(8));
    });

    testWidgets('en "3 maanden" op één regel', (tester) async {
      await tester.runAsync(() async {
        await addExercise('ex-bench', 'Barbell Bench Press - Medium Grip');
        for (var w = 4; w >= 0; w--) {
          await logSession('ex-bench', w, 100 + (4 - w) * 4.5);
        }
      });
      await pumpPhone(
        tester,
        const ExerciseDetailScreen(
          exerciseId: 'ex-bench',
          initialTab: ExerciseDetailScreen.chartsTab,
        ),
        size: phone,
        textScale: largeText,
      );

      expect(
        tester.getSize(find.text('3 maanden')).height,
        tester.getSize(find.text('1 jaar')).height,
      );
    });
  });

  testWidgets('de datums onder een grafiek lopen niet door elkaar', (
    tester,
  ) async {
    // De sessies van de schermafbeelding: 29 augustus tot 28 september.
    await pumpPhone(
      tester,
      Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: TrendLineChart(
            height: 240,
            points: [
              for (final (month, day, kg) in [
                (8, 29, 120.0),
                (9, 15, 126.0),
                (9, 20, 130.0),
                (9, 28, 136.75),
              ])
                ChartPoint(DateTime(2026, month, day, 18), kg),
            ],
          ),
        ),
      ),
      size: phone,
      textScale: largeText,
    );

    final date = RegExp(r'^\d+ [a-z]+\.?$');
    final dates = [
      for (final element
          in find
              .descendant(
                of: find.byType(TrendLineChart),
                matching: find.byType(Text),
              )
              .evaluate())
        if (date.hasMatch((element.widget as Text).data ?? ''))
          tester.getRect(find.byWidget(element.widget)),
    ]..sort((a, b) => a.left.compareTo(b.left));

    expect(dates.length, greaterThanOrEqualTo(3));
    for (var i = 1; i < dates.length; i++) {
      expect(
        dates[i].left,
        greaterThanOrEqualTo(dates[i - 1].right),
        reason: 'twee datums over elkaar',
      );
    }
  });

  testWidgets('de kaart van een oefening die stilstaat, met de coach', (
    tester,
  ) async {
    final now = DateTime.now();
    final found = await tester.runAsync(() async {
      await db.settingsDao.setApiKey('AQ.Ab8RNiZhX2Mkg');
      await db
          .into(db.exercisesTable)
          .insert(
            ExercisesTableCompanion.insert(
              id: 'ex-row',
              name: 'Single Arm Dumbbell Row On Incline Bench',
              primaryMuscle: 'bovenrug',
              category: 'dumbbell',
              createdAt: 0,
            ),
          );
      for (var w = 9; w >= 0; w--) {
        final at = now.subtract(Duration(days: 7 * w, hours: 2));
        final id = 'w$w';
        await db
            .into(db.workoutsTable)
            .insert(
              WorkoutsTableCompanion.insert(
                id: id,
                name: 'Rug',
                startedAt: at.millisecondsSinceEpoch,
                endedAt: Value(at.millisecondsSinceEpoch + 3600000),
              ),
            );
        await db
            .into(db.workoutExercisesTable)
            .insert(
              WorkoutExercisesTableCompanion.insert(
                id: 'we$w',
                workoutId: id,
                exerciseId: 'ex-row',
                sortOrder: 0,
              ),
            );
        await db
            .into(db.workoutSetsTable)
            .insert(
              WorkoutSetsTableCompanion.insert(
                id: 's$w',
                workoutExerciseId: 'we$w',
                sortOrder: 0,
                weightKg: Value(w > 6 ? 30.0 + (9 - w) * 2.5 : 35.0),
                reps: const Value(8),
                isCompleted: const Value(true),
              ),
            );
        await db.recoveryDao.setSleep(
          fellAsleepAt: at.subtract(const Duration(hours: 20)),
          wokeAt: at.subtract(const Duration(hours: 13)),
        );
      }
      return loadPlateaus(db, now: now);
    });
    await pumpPhone(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: PlateauCard(found: found!.single, now: now),
        ),
      ),
    );

    expect(find.text('Vraag de coach'), findsOneWidget);
    await tester.tap(find.text('Bekijk de cijfers'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    for (final label in ['Sets voor bovenrug per week', 'Slaap per nacht']) {
      expect(
        tester.getBottomRight(find.text(label)).dx,
        lessThanOrEqualTo(412),
        reason: '$label valt van het scherm',
      );
    }
  });

  testWidgets('elk voorstel past op 360 punten met grote tekst', (
    tester,
  ) async {
    await tester.runAsync(
      () => db
          .into(db.exercisesTable)
          .insert(
            ExercisesTableCompanion.insert(
              id: 'ex',
              name: 'Press',
              primaryMuscle: 'schouders',
              category: 'dumbbell',
              createdAt: 0,
            ),
          ),
    );
    final exercise = (await tester.runAsync(
      () => db.exercisesDao.getById('ex'),
    ))!;
    final now = DateTime(2026, 12, 20);
    ProgressSet set(double kg, int reps) => ProgressSet(
      workoutId: 'w',
      startedAt: now,
      exerciseId: 'ex',
      primaryMuscle: 'schouders',
      category: ExerciseCategory.dumbbell,
      weightKg: kg,
      reps: reps,
    );
    final said = <StallKind, (String, String)>{
      StallKind.lighter: (
        'Ga terug naar 45 kg',
        'Je tilde 50 kg eerst 8 keer en nu nog 5 keer. Doe 3 sets van 8 met '
            '45 kg en bouw weer op.',
      ),
      StallKind.rest: (
        'Geef je schouders een dag meer rust',
        'Bij 6 van je 10 trainingen waren je schouders nog niet hersteld.',
      ),
      StallKind.moreSets: (
        'Doe een set meer',
        'Je deed 9 sets voor schouders per week. Daarvoor waren het er 13.',
      ),
      StallKind.sleep: (
        'Slaap eerst weer wat langer',
        'Je sliep 6 u 5 per nacht. Daarvoor was dat 7 u 10.',
      ),
      StallKind.fewerReps: (
        'Doe minder herhalingen, met meer gewicht',
        'Je deed 4 weken lang sets van 8. Doe er nu 3 van 5 met 45 kg.',
      ),
    };
    for (final kind in StallKind.values) {
      await pumpPhone(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: PlateauCard(
              key: ValueKey(kind),
              now: now,
              found: ExercisePlateau(
                exercise: exercise,
                advice: StallAdvice(
                  kind,
                  weightKg: 45,
                  reps: kind == StallKind.fewerReps ? 5 : 8,
                ),
                plateau: Plateau(
                  measure: ProgressMeasure.oneRm,
                  since: now.subtract(const Duration(days: 40)),
                  runStart: now.subtract(const Duration(days: 80)),
                  best: 63,
                  latest: 58,
                  lastAt: now,
                  sessionsSince: 10,
                  isFalling: true,
                  fallingSince: now.subtract(const Duration(days: 28)),
                  peak: set(50, 8),
                  last: set(50, 5),
                ),
                context: const PlateauContext(
                  sessions: 10,
                  sessionsPerWeek: 2,
                  setsPerSession: 3,
                  typicalReps: 8,
                  muscleSetsPerWeek: 9,
                  muscleSetsPerWeekBefore: 13,
                  averageSleep: Duration(hours: 6, minutes: 5),
                  averageSleepBefore: Duration(hours: 7, minutes: 10),
                  unrecovered: 6,
                ),
              ),
            ),
          ),
        ),
        size: const Size(360, 1600),
        textScale: 1.4,
      );
      await tester.tap(find.text('Bekijk de cijfers'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: kind.name);
      expect(find.text(said[kind]!.$1), findsOneWidget);
      expect(find.text(said[kind]!.$2), findsOneWidget);
      expect(find.text('Zakt sinds 22 november'), findsOneWidget);
      expect(
        find.text('Je geschatte 1RM ging van 63 naar 58 kg.'),
        findsOneWidget,
      );
      // Rust en slaap kan FitLog niet klaarzetten.
      expect(
        find.text('Volgende keer doen'),
        kind.inSession ? findsOneWidget : findsNothing,
      );
    }
  });
}
