import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/calc/schedule.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/providers/core_providers.dart';
import 'package:fitlog/core/widgets/charts.dart';
import 'package:fitlog/features/dashboard/presentation/dashboard_screen.dart';
import 'package:fitlog/features/dashboard/presentation/start_today.dart';
import 'package:fitlog/features/progress/presentation/recovery_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Start as one fixed screen (DECISIONS 347): the days, what today is for,
/// and a row for what you eat, take and walk - each only when you use it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  ProviderContainer? container;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    await db
        .into(db.exercisesTable)
        .insert(
          ExercisesTableCompanion.insert(
            id: 'bench',
            name: 'Bankdrukken',
            primaryMuscle: 'borst',
            category: 'barbell',
            createdAt: 0,
          ),
        );
  });

  tearDown(() async {
    container?.dispose();
    container = null;
    await db.close();
  });

  Future<void> pump(
    WidgetTester tester, {
    double scale = 1,
    DateTime? day,
  }) async {
    tester.view.physicalSize = const Size(360, 2400);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        if (day != null) currentDayProvider.overrideWith(() => _OnDay(day)),
      ],
    );
    await tester.pumpWidget(
      wrapWithContainer(container!, const DashboardScreen()),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<String> routine({required bool today}) async {
    final id = await db.routinesDao.createRoutine(
      RoutineDraft(
        name: 'Push',
        exercises: [
          RoutineExerciseDraft(
            exerciseId: 'bench',
            sets: [
              for (var i = 0; i < 4; i++)
                const RoutineSetDraft(targetReps: 8, targetWeightKg: 80),
            ],
          ),
        ],
      ),
    );
    final weekday = trainingWeekday(DateTime.now());
    await db.routinesDao.setScheduledDays(
      id,
      WeekdaySet.of([
        for (var day = 1; day <= 7; day++)
          if ((day == weekday) == today) day,
      ]),
    );
    return id;
  }

  /// A session of bench at [kg], [days] ago.
  Future<void> trained(int days, double kg) async {
    final id = await db.workoutsDao.startWorkout(
      name: 'Push',
      defaultRestSeconds: 90,
    );
    await db.workoutsDao.addExercises(id, ['bench'], defaultRestSeconds: 90);
    final set = (await db.workoutsDao.getWorkoutDetail(id))!
        .exercises
        .single
        .sets
        .first;
    await db.workoutsDao.updateSet(
      set.id,
      weightKg: Value(kg),
      reps: const Value(8),
      isCompleted: const Value(true),
    );
    await db.workoutsDao.finishWorkout(id, discardPending: false);
    final day = trainingDay(DateTime.now());
    final at = DateTime(day.year, day.month, day.day - days, 12);
    await (db.update(db.workoutsTable)..where((t) => t.id.equals(id))).write(
      WorkoutsTableCompanion(
        startedAt: Value(at.millisecondsSinceEpoch),
        endedAt: Value(at.add(const Duration(hours: 1)).millisecondsSinceEpoch),
      ),
    );
  }

  Finder day(String part) => find.byWidgetPredicate(
    (w) => w is Semantics && (w.properties.label ?? '').contains(part),
  );

  testWidgets('niets te eten, te nemen of te stappen: geen rijen', (
    tester,
  ) async {
    await pump(tester);

    expect(find.text('Nog geen routine'), findsOneWidget);
    expect(find.text('Voeding'), findsNothing);
    expect(find.text('Supplementen'), findsNothing);
    expect(find.text('Stappen'), findsNothing);
  });

  testWidgets('met voeding aan: wat je at en wat nog mag', (tester) async {
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(
        trackNutrition: Value(true),
        targetKcal: Value(2600),
      ),
    );
    await pump(tester);

    expect(find.text('Voeding'), findsOneWidget);
    expect(find.text('Nog niets vandaag'), findsOneWidget);
    expect(find.text('0 kcal'), findsOneWidget);
  });

  testWidgets('met supplementen: hoeveel er af zijn en wat er nog is', (
    tester,
  ) async {
    await db.supplementsDao.save(
      name: 'Creatine',
      unit: 'g',
      withFood: 'any',
      moments: const [
        SupplementMomentDraft(kind: 'time', minuteOfDay: 480, amount: 5),
        SupplementMomentDraft(kind: 'time', minuteOfDay: 1260, amount: 5),
      ],
      now: DateTime.now().subtract(const Duration(days: 3)),
    );
    await pump(tester);

    expect(find.text('Supplementen'), findsOneWidget);
    expect(find.text('0 van 2'), findsOneWidget);
    expect(find.text('Nog creatine'), findsOneWidget);
    expect(find.text('Ook op Start?'), findsNothing);
  });

  testWidgets('de dagen: vandaag gepland', (tester) async {
    await routine(today: true);
    await pump(tester);
    expect(day('vandaag, Push gepland'), findsOneWidget);
  });

  testWidgets('en na de training gedaan', (tester) async {
    await routine(today: true);
    await trained(0, 80);
    await pump(tester);
    expect(day('vandaag, Push gedaan'), findsOneWidget);
  });

  testWidgets('een trainingsdag toont hoe je eerste oefening ging', (
    tester,
  ) async {
    await routine(today: true);
    await trained(9, 77.5);
    await trained(6, 80);
    await pump(tester);

    expect(find.byType(EdgeLineChart), findsOneWidget);
    expect(
      find.textContaining('Vorige keer deed je', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('1 oefening'), findsOneWidget);
    expect(find.text('Ongeveer 5 minuten'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Start'), findsOneWidget);
  });

  testWidgets('een rustdag toont je herstel en wat er komt', (tester) async {
    await routine(today: false);
    await trained(1, 80);
    await pump(tester);

    expect(find.text('Rustdag'), findsOneWidget);
    expect(find.byType(RecoveryRow), findsOneWidget);
    expect(find.text('Morgen Push'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Toch trainen'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });

  for (final today in [true, false]) {
    testWidgets('past op 360 breed met letters 1,4 '
        '(${today ? 'training' : 'rust'})', (tester) async {
      await routine(today: today);
      await trained(9, 77.5);
      await trained(1, 80);
      await pump(tester, scale: 1.4);
      expect(tester.takeException(), isNull);
    });
  }

  test('spieren in een zin', () {
    expect(muscleWords(['borst']), 'borst is');
    expect(muscleWords(['schouders']), 'schouders zijn');
    expect(muscleWords(['biceps']), 'biceps is');
    expect(muscleWords(['borst', 'triceps']), 'borst en triceps zijn');
  });

  testWidgets('begin januari wijst Start naar je jaar, tot je het opende', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final at = DateTime(2026, 10, 12, 18).millisecondsSinceEpoch;
      await db
          .into(db.workoutsTable)
          .insert(
            WorkoutsTableCompanion.insert(
              id: 'w',
              name: 'Push',
              startedAt: at,
              endedAt: Value(at + 3600000),
            ),
          );
    });
    await pump(tester, scale: 1.4, day: DateTime(2027, 1, 3));
    expect(tester.takeException(), isNull);
    expect(find.text('Je jaar 2026'), findsOneWidget);
    expect(find.text('1 training'), findsOneWidget);

    await tester.runAsync(
      () => db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(yearSeen: Value(2026)),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Je jaar 2026'), findsNothing);
  });
}

class _OnDay extends CurrentDay {
  _OnDay(this.day);

  final DateTime day;

  @override
  DateTime build() => day;
}
