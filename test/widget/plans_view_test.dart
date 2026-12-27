import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/calc/plan_weeks.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/formatting/formatters.dart';
import 'package:fitlog/core/util/paths.dart';
import 'package:fitlog/core/widgets/rows.dart';
import 'package:fitlog/features/dashboard/presentation/dashboard_screen.dart';
import 'package:fitlog/features/dashboard/presentation/today_providers.dart';
import 'package:fitlog/features/routines/presentation/routine_providers.dart';
import 'package:fitlog/features/chat/domain/coach_proposal.dart';
import 'package:fitlog/features/routines/presentation/routines_screen.dart';
import 'package:fitlog/core/widgets/number_columns.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Trainen in two: your own workouts, and the schema's - switched under the
/// title.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  ProviderContainer? container;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
  });

  tearDown(() async {
    container?.dispose();
    container = null;
    await db.close();
  });

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(1100, 2400),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    await tester.pumpWidget(
      wrapWithContainer(container!, const RoutinesScreen()),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
  }

  Future<void> toPlans(WidgetTester tester) async {
    await tester.tap(find.text("Schema's"));
    // The schema, its sessions, then what was done in them: one after the
    // other.
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Finder semantics(String label) => find.byWidgetPredicate(
    (w) => w is Semantics && w.properties.label == label,
  );

  /// A draft called [name], not started.
  Future<void> draft(String id, String name) async {
    await db.plansDao.createDraft(
      id: id,
      goal: 'Sterker',
      split: PlanSplit.upperLower,
      days: 0x15,
      progression: PlanProgression.app,
      at: DateTime.now(),
    );
    await db.plansDao.layOut(
      id,
      name: name,
      weeks: const [PlanWeek(), PlanWeek()],
      at: DateTime.now(),
    );
  }

  /// A running schema of three weeks, from this Monday, with [sessions].
  Future<List<String>> runningPlan({int sessions = 3}) async {
    await db.plansDao.createDraft(
      id: 'p-1',
      goal: 'Sterker',
      split: PlanSplit.pushPullLegs,
      days: 0x15,
      progression: PlanProgression.app,
      at: DateTime.now(),
    );
    await db.plansDao.layOut(
      'p-1',
      name: 'Kracht en massa',
      weeks: const [
        PlanWeek(note: 'rustig beginnen'),
        PlanWeek(sets: 1),
        PlanWeek(kind: PlanWeekKind.deload),
      ],
      at: DateTime.now(),
    );
    final ids = <String>[];
    for (var i = 0; i < sessions; i++) {
      final id = await db.routinesDao.createRoutine(
        RoutineDraft(name: 'Sessie ${i + 1}', exercises: const []),
      );
      await db.plansDao.placeSession(
        id,
        planId: 'p-1',
        position: i,
        weekday: i % 7 + 1,
      );
      ids.add(id);
    }
    final now = DateTime.now();
    await db.plansDao.start(
      'p-1',
      startDay: DateTime(now.year, now.month, now.day - (now.weekday - 1)),
      at: now,
    );
    return ids;
  }

  testWidgets('Workouts is wat het was, met een plusje voor een nieuwe', (
    tester,
  ) async {
    await db.routinesDao.createRoutine(
      const RoutineDraft(name: 'Eigen routine', exercises: []),
    );
    await runningPlan();
    await pump(tester);

    expect(find.text('Eigen routine'), findsOneWidget);
    expect(find.text('Sessie 1'), findsNothing);
    expect(find.byTooltip('Nieuwe routine'), findsOneWidget);
  });

  testWidgets('de wissel staat onder de titel, ook met grote letters', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(tester, size: const Size(360, 800));
    expect(tester.takeException(), isNull);
    expect(
      tester.getRect(find.text('Workouts')).top,
      greaterThan(tester.getRect(find.text('Trainen')).bottom),
    );

    await tester.tap(find.text("Schema's"));
    await tester.pumpAndSettle();
    // Search and the menu belong to your own routines.
    expect(find.byTooltip('Routine zoeken'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('zonder schema nodigt Schema\'s uit om er een te maken', (
    tester,
  ) async {
    await pump(tester);
    await toPlans(tester);

    expect(find.text('Nog geen schema'), findsOneWidget);
    expect(find.byTooltip('Nieuw schema'), findsOneWidget);
    expect(find.byTooltip('Routine zoeken'), findsNothing);
  });

  testWidgets('het lopende schema: de week, wat gedaan is en wat volgt', (
    tester,
  ) async {
    final ids = await runningPlan();
    await db
        .into(db.workoutsTable)
        .insert(
          WorkoutsTableCompanion.insert(
            id: 'w-1',
            routineId: Value(ids[0]),
            planSessionId: Value(ids[0]),
            name: 'Sessie 1',
            startedAt: DateTime.now()
                .subtract(const Duration(minutes: 90))
                .millisecondsSinceEpoch,
            endedAt: Value(
              DateTime.now()
                  .subtract(const Duration(minutes: 30))
                  .millisecondsSinceEpoch,
            ),
          ),
        );
    await pump(tester);
    await toPlans(tester);

    expect(find.text('Kracht en massa'), findsOneWidget);
    // The weeks are the bars, this week the line above them.
    expect(semantics('Week 1 van 3'), findsOneWidget);
    expect(find.text('Week 1 van 3. Nog 2 sessies deze week.'), findsOneWidget);
    expect(find.text('Rustig beginnen'), findsOneWidget);
    expect(find.text('Gedaan'), findsOneWidget);
    expect(find.text('dagen zijn een richtlijn'), findsNothing);
    // The next is the first not done, whatever day it is meant for.
    final start = find.widgetWithText(FilledButton, 'Start');
    expect(start, findsOneWidget);
    final row = find.ancestor(
      of: find.text('Sessie 2'),
      matching: find.byType(LooseRow),
    );
    expect(find.descendant(of: row, matching: start), findsOneWidget);
    // Lighter is there once you open it.
    expect(find.text('Lichter'), findsNothing);
    await tester.tap(find.text('Sessie 2'));
    await tester.pump();
    expect(find.widgetWithText(OutlinedButton, 'Lichter'), findsOneWidget);
    expect(start, findsOneWidget);
  });

  testWidgets('een tik op een andere sessie zet die open', (tester) async {
    await runningPlan();
    await pump(tester);
    await toPlans(tester);

    await tester.tap(find.text('Sessie 3'));
    await tester.pump();

    final starts = find.widgetWithText(FilledButton, 'Start');
    expect(
      tester.getTopLeft(starts.last).dy,
      greaterThan(tester.getTopLeft(find.text('Sessie 3')).dy),
    );
    expect(find.widgetWithText(OutlinedButton, 'Lichter'), findsOneWidget);

    // And shut again.
    await tester.tap(find.text('Sessie 3'));
    await tester.pump();
    expect(find.text('Lichter'), findsNothing);
  });

  testWidgets('een open sessie zet haar oefeningen in kolommen', (
    tester,
  ) async {
    final ids = await runningPlan();
    for (final (id, name) in [('ex-a', 'Bankdrukken'), ('ex-b', 'Plank')]) {
      await db.exercisesDao.insertExercise(
        ExercisesTableCompanion.insert(
          id: id,
          name: name,
          primaryMuscle: 'borst',
          category: 'barbell',
          createdAt: 0,
        ),
      );
    }
    await db.routinesDao.updateRoutine(
      ids[2],
      const RoutineDraft(
        name: 'Sessie 3',
        exercises: [
          RoutineExerciseDraft(
            exerciseId: 'ex-a',
            sets: [
              // A warm-up and a drop are no sets of their own.
              RoutineSetDraft(setType: SetType.warmup, targetReps: 12),
              RoutineSetDraft(targetReps: 8),
              RoutineSetDraft(targetReps: 8),
              RoutineSetDraft(setType: SetType.drop, targetReps: 10),
            ],
          ),
          RoutineExerciseDraft(
            exerciseId: 'ex-b',
            sets: [RoutineSetDraft(targetDurationSeconds: 60)],
          ),
        ],
      ),
    );
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(tester, size: const Size(360, 1600));
    await toPlans(tester);
    await tester.tap(find.text('Sessie 3'));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(tester.widget<ColumnNames>(find.byType(ColumnNames)).names, [
      'Sets',
      'Keer',
      'Tijd',
    ]);
    final rows = tester.widgetList<ColumnNumbers>(find.byType(ColumnNumbers));
    expect(rows.map((r) => r.values), [
      ['2', '8', '-'],
      ['1', '-', '01:00'],
    ]);
    expect(rows.first.said, 'Bankdrukken, 2 sets, 8 keer');
  });

  testWidgets('onder ⋮: een nieuw schema, wat dit schema is, en stoppen', (
    tester,
  ) async {
    await runningPlan();
    await pump(tester);
    await toPlans(tester);
    // While one is followed, nothing floats over its sessions.
    expect(find.byTooltip('Nieuw schema'), findsNothing);

    await tester.tap(find.byTooltip('Meer'));
    await tester.pumpAndSettle();
    expect(find.text('Nieuw schema'), findsOneWidget);
    expect(find.text('Stoppen'), findsOneWidget);

    await tester.tap(find.text('Over dit schema').last);
    await tester.pumpAndSettle();
    expect(find.text('push/pull/legs'), findsOneWidget);
    expect(find.text('FitLog stelt ze bij'), findsWidgets);
    expect(find.text('Rustig beginnen'), findsWidgets);
    expect(find.text('Deload: elke sessie lichter'), findsOneWidget);
  });

  testWidgets('over dit schema op een smalle gsm: elke waarde rechts, op '
      'één regel', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await runningPlan();
    // The coach sets the numbers: the longest of the two.
    await (db.update(db.trainingPlansTable)..where((t) => t.id.equals('p-1')))
        .write(const TrainingPlansTableCompanion(progression: Value('coach')));
    await pump(tester, size: const Size(360, 800));
    await toPlans(tester);

    await tester.tap(find.byTooltip('Meer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Over dit schema').last);
    await tester.pumpAndSettle();

    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    final split = tester.getRect(find.text('push/pull/legs'));
    final numbers = tester.getRect(find.text('De coach zet ze elke week').last);
    final began = tester.getRect(
      find.text(Formatters.weekdayDayMonthShort(monday)),
    );
    // All the room beside its label, not half the row: in half,
    // "De coach zet ze elke week" broke over two lines on the phone. (The
    // test font is wider than the phone's, so the line itself is not what
    // to count here.)
    expect(
      numbers.left,
      closeTo(tester.getRect(find.text('Cijfers').last).right + 12, 1),
    );
    // And all three against the right edge.
    expect(numbers.right, closeTo(split.right, 1));
    expect(began.right, closeTo(split.right, 1));
  });

  testWidgets('de andere schema\'s staan eronder, één regel per soort', (
    tester,
  ) async {
    await runningPlan();
    await draft('p-2', 'Volgende blok');
    await pump(tester);
    await toPlans(tester);

    expect(find.text('In voorbereiding'), findsOneWidget);
    expect(find.text('Volgende blok'), findsNothing);
    await tester.tap(find.text('In voorbereiding'));
    await tester.pumpAndSettle();
    expect(find.text('Volgende blok'), findsOneWidget);
  });

  testWidgets('een voorstel van de coach staat bovenaan het schema', (
    tester,
  ) async {
    await db.settingsDao.setApiKey('AQ.Ab8RNiZhX2Mkg');
    await runningPlan();
    await db.chatDao.createThread('t-1', 'Kracht en massa', planId: 'p-1');
    await db.chatDao.addMessage(
      id: 'm-1',
      threadId: 't-1',
      role: 'assistant',
      content: 'Sessie 3 schuift op.',
      proposals: encodeProposals([
        CoachProposal.ofPlanChange(
          const PlanChangeProposal(
            layout: PlanProposal(
              name: 'Kracht en massa',
              weeks: [PlanWeek(), PlanWeek()],
              sessions: [],
            ),
            input: {'name': 'Kracht en massa'},
          ),
          planId: 'p-1',
          change: 'Sessie 3 schuift op.',
        ),
      ]),
    );
    await pump(tester);
    await toPlans(tester);

    expect(find.text('De coach stelt iets voor'), findsOneWidget);
    expect(find.text('Aanvaarden of houden'), findsOneWidget);
    // And a dot on the conversation in the bar.
    expect(
      find.byWidgetPredicate((w) => w is Badge && w.isLabelVisible),
      findsOneWidget,
    );
  });

  testWidgets('op Start biedt Vandaag de volgende sessie van het schema aan', (
    tester,
  ) async {
    final ids = await runningPlan();
    await db
        .into(db.workoutsTable)
        .insert(
          WorkoutsTableCompanion.insert(
            id: 'w-1',
            routineId: Value(ids[0]),
            planSessionId: Value(ids[0]),
            name: 'Sessie 1',
            startedAt: DateTime.now()
                .subtract(const Duration(minutes: 90))
                .millisecondsSinceEpoch,
            endedAt: Value(
              DateTime.now()
                  .subtract(const Duration(minutes: 30))
                  .millisecondsSinceEpoch,
            ),
          ),
        );
    tester.view.physicalSize = const Size(1100, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        appPathsProvider.overrideWith((ref) => AppPaths(Directory.systemTemp)),
        scheduledRoutinesProvider.overrideWith((ref) => Stream.value([])),
        favouriteRoutinesProvider.overrideWith((ref) => Stream.value([])),
        suggestedRoutineProvider.overrideWith((ref) => Stream.value(null)),
      ],
    );
    await tester.pumpWidget(
      wrapWithContainer(container!, const DashboardScreen()),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('Sessie 2'), findsOneWidget);
    expect(
      find.textContaining('Kracht en massa, week 1 van 3, 1 van 3 gedaan.'),
      findsOneWidget,
    );
    expect(find.text('Nog deze week'), findsOneWidget);
  });

  testWidgets('het lopende schema past op een smalle gsm met grote letters', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await db.settingsDao.setApiKey('AQ.Ab8RNiZhX2Mkg');
    await runningPlan(sessions: 5);
    await pump(tester, size: const Size(360, 800));
    await toPlans(tester);

    expect(tester.takeException(), isNull);
    expect(semantics('Week 1 van 3'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Start'), findsOneWidget);
    await tester.tap(find.text('Sessie 2'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.widgetWithText(OutlinedButton, 'Lichter'), findsOneWidget);
  });

  testWidgets('een lopend schema: tot de laatste sessie in beeld', (
    tester,
  ) async {
    await runningPlan(sessions: 7);
    await pump(tester, size: const Size(360, 640));
    await toPlans(tester);

    final page = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    page.position.jumpTo(page.position.maxScrollExtent);
    await tester.pump();

    expect(tester.getRect(find.text('Sessie 7')).bottom, lessThan(640));
  });
}
