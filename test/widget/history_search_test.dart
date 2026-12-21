import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/db/past_workout.dart';
import 'package:fitlog/features/history/domain/history_search.dart';
import 'package:fitlog/features/history/presentation/history_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Finding a session back in the history (DECISIONS 345).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late ProviderContainer container;
  final now = DateTime.now();

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    for (final (id, name) in const [
      ('bench', 'Bench Press'),
      ('squat', 'Squat'),
      ('row', 'Eénarmige Row'),
    ]) {
      await db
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
    }
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<String> session(
    String name, {
    required int daysAgo,
    List<String> exercises = const ['squat'],
    String? notes,
    String? exerciseNote,
  }) async {
    final saved = await db.workoutsDao.savePastWorkout(
      PastWorkout(
        name: name,
        notes: notes,
        startedAt: now.subtract(Duration(days: daysAgo)),
        exercises: [
          for (final id in exercises)
            PastExercise(
              exercise: (await db.exercisesDao.getById(id))!,
              notes: exerciseNote,
              sets: [PastSet(weightKg: 60, reps: 10, isDone: true)],
            ),
        ],
      ),
      defaultRestSeconds: 90,
    );
    return saved.id;
  }

  Future<List<HistoryHit>> search(String query) async => searchHistory(
    query,
    workouts: await db.workoutsDao.watchFinishedWorkouts().first,
    exercises: await db.workoutsDao.watchLoggedExerciseTexts().first,
  );

  Future<List<String>> names(String query) async => [
    for (final hit in await search(query)) hit.summary.workout.name,
  ];

  group('wat het vindt', () {
    test('op naam, oefening en notitie, nieuwste eerst', () async {
      await session('Push', daysAgo: 3, exercises: ['bench', 'squat']);
      await session('Benen', daysAgo: 1, notes: 'Bench was bezet');
      await session('Bench dag', daysAgo: 9);
      await session('Pull', daysAgo: 2, exerciseNote: 'liever de BENCH');
      await session('Iets anders', daysAgo: 4);

      final hits = await search('bench');
      expect(
        [for (final h in hits) h.summary.workout.name],
        ['Benen', 'Pull', 'Push', 'Bench dag'],
      );
      expect(
        [for (final h in hits) h.reasons],
        [
          ['Notitie: Bench was bezet'],
          ['Squat: liever de BENCH'],
          ['Bench Press'],
          <String>[],
        ],
      );
    });

    test('zonder op hoofdletters te letten, ook met een accent', () async {
      await session('Rug', daysAgo: 1, exercises: ['row']);
      expect(await names('EÉNARMIGE'), ['Rug']);
      expect(await names('eénarmige'), ['Rug']);
    });

    test('% en _ zijn gewone tekens', () async {
      await session('Op 80% gewerkt', daysAgo: 1);
      await session('Leg_day', daysAgo: 2);
      await session('Gewoon', daysAgo: 3);
      expect(await names('%'), ['Op 80% gewerkt']);
      expect(await names('_'), ['Leg_day']);
    });

    test(
      'spaties rond je zoekterm tellen niet, en niets vindt niets',
      () async {
        await session('Push', daysAgo: 1);
        expect(await names('  push '), ['Push']);
        expect(await names('   '), isEmpty);
        expect(await names('zwemmen'), isEmpty);
      },
    );

    test('de lopende workout staat er niet bij', () async {
      await db.workoutsDao.startWorkout(name: 'Push', defaultRestSeconds: 90);
      expect(await names('push'), isEmpty);
    });
  });

  test('van een lange notitie het stuk rond je woord', () {
    final note = '${'voor ' * 20}schouder deed\npijn ${'na ' * 30}';
    final cut = excerpt(note, 'schouder');
    expect(cut, startsWith('…voor'));
    expect(cut, contains('schouder deed pijn'));
    expect(cut, endsWith('…'));
    expect(cut.length, lessThan(75));
    expect(excerpt('kort', 'kort'), 'kort');
    // This capital is two characters long in lower case.
    expect(excerpt('${'İ' * 30} pijn', 'pijn'), endsWith('pijn'));
  });

  group('op het scherm', () {
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
    }

    Future<void> pump(WidgetTester tester) async {
      // Kobe's phone: 360 wide, with large text.
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        wrapWithContainer(container, const HistoryScreen()),
      );
      await settle(tester);
    }

    final calendar = find.byTooltip('Vorige maand');

    testWidgets('de kalender maakt plaats, en komt terug', (tester) async {
      await session('Push', daysAgo: 1, exercises: ['bench']);
      await session('Benen', daysAgo: 2);
      await pump(tester);
      expect(calendar, findsOneWidget);

      await tester.tap(find.byTooltip('Training zoeken'));
      await settle(tester);
      // Nothing typed yet: still everything.
      expect(calendar, findsOneWidget);

      await tester.enterText(find.byType(TextField), 'bench');
      await settle(tester);
      expect(calendar, findsNothing);
      expect(find.text('Push'), findsOneWidget);
      expect(find.text('Bench Press'), findsOneWidget);
      expect(find.text('Benen'), findsNothing);

      await tester.enterText(find.byType(TextField), '50%');
      await settle(tester);
      expect(find.text('Niets gevonden voor "50%".'), findsOneWidget);

      await tester.tap(find.byTooltip('Zoeken sluiten'));
      await settle(tester);
      expect(calendar, findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('terug sluit eerst het zoeken', (tester) async {
      await session('Push', daysAgo: 1);
      await pump(tester);
      await tester.tap(find.byTooltip('Training zoeken'));
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'zwemmen');
      await settle(tester);

      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byType(HistoryScreen), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(calendar, findsOneWidget);
    });

    testWidgets('vindt ook wat ouder is dan de eerste lading', (tester) async {
      await session('Lang geleden', daysAgo: 400);
      for (var i = 0; i < kHistoryPage + 5; i++) {
        await db
            .into(db.workoutsTable)
            .insert(
              WorkoutsTableCompanion.insert(
                id: 'w$i',
                name: 'Sessie $i',
                startedAt: now
                    .subtract(Duration(days: i + 1))
                    .millisecondsSinceEpoch,
                endedAt: Value(now.millisecondsSinceEpoch),
              ),
            );
      }
      await pump(tester);
      await tester.tap(find.byTooltip('Training zoeken'));
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'geleden');
      await settle(tester);
      expect(find.text('Lang geleden'), findsOneWidget);
    });

    testWidgets('een lange notitie past op een smal scherm', (tester) async {
      await session(
        'Push',
        daysAgo: 1,
        exercises: ['bench', 'squat', 'row'],
        notes: 'schouder ' * 40,
        exerciseNote: 'de schouder trok bij elke herhaling een beetje ' * 4,
      );
      await pump(tester);
      await tester.tap(find.byTooltip('Training zoeken'));
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'schouder');
      await settle(tester);
      expect(find.textContaining('Bench Press: '), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
