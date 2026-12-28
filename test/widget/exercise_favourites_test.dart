import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/providers/core_providers.dart';
import 'package:fitlog/core/widgets/exercise_image.dart';
import 'package:fitlog/features/exercises/presentation/exercise_library_screen.dart';
import 'package:fitlog/features/exercises/presentation/exercise_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Starring an exercise, and finding your starred ones back.
///
/// The catalogue has hundreds of exercises and most people do a dozen. A star
/// marks the dozen; the tab Favorieten shows only them, and says how to get
/// there while it is still empty (DECISIONS 392).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late ProviderContainer container;

  Future<void> add(String id, String name, {bool favourite = false}) => db
      .into(db.exercisesTable)
      .insert(
        ExercisesTableCompanion.insert(
          id: id,
          name: name,
          primaryMuscle: 'borst',
          category: 'barbell',
          createdAt: 0,
          isFavourite: Value(favourite),
        ),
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
            withoutImages: {'ex-bench', 'ex-fly', 'ex-dip'},
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await add('ex-bench', 'Bench Press');
    await add('ex-fly', 'Cable Fly');
    await add('ex-dip', 'Dips');
  });

  tearDown(() => db.close());

  group('in de database', () {
    test('het filter toont alleen wat een ster heeft', () async {
      await db.exercisesDao.setFavourite('ex-fly', favourite: true);

      final starred = await db.exercisesDao.getExercises(
        const ExerciseFilter(favouritesOnly: true),
      );

      expect(starred.map((e) => e.id), ['ex-fly']);
    });
  });

  group('in de catalogus', () {
    Future<void> pumpLibrary(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1100, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        wrapWithContainer(container, const ExerciseLibraryScreen()),
      );
      await tester.pumpAndSettle();
    }

    Future<void> openTab(WidgetTester tester, String name) async {
      await tester.tap(find.widgetWithText(Tab, name));
      await tester.pumpAndSettle();
    }

    Finder starOf(String name) => find.descendant(
      of: find.widgetWithText(ListTile, name),
      matching: find.byTooltip('Als favoriet bewaren'),
    );

    testWidgets('zonder favorieten zegt de tab hoe je er een maakt', (
      tester,
    ) async {
      await pumpLibrary(tester);
      await openTab(tester, 'Favorieten');

      expect(find.text('Nog geen favorieten'), findsOneWidget);
      expect(find.byType(ListTile), findsNothing);
    });

    testWidgets('een ster zetten bewaart hem, en dan staat hij in de tab', (
      tester,
    ) async {
      await pumpLibrary(tester);
      await tester.tap(starOf('Cable Fly'));
      await tester.pumpAndSettle();
      expect((await db.exercisesDao.getById('ex-fly'))!.isFavourite, isTrue);

      await openTab(tester, 'Favorieten');
      expect(find.widgetWithText(ListTile, 'Cable Fly'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Bench Press'), findsNothing);
      expect(find.text('1 oefening'), findsOneWidget);
    });

    testWidgets('ook bij recent gebruikt vult de ster meteen in', (
      tester,
    ) async {
      // Die rij las de catalogus maar één keer: de ster stond pas ingevuld
      // na het scherm te verlaten en terug te openen.
      await tester.runAsync(() async {
        await db
            .into(db.workoutsTable)
            .insert(
              WorkoutsTableCompanion.insert(
                id: 'w1',
                name: 'Borst',
                startedAt: 1000,
                endedAt: const Value(2000),
              ),
            );
        await db
            .into(db.workoutExercisesTable)
            .insert(
              WorkoutExercisesTableCompanion.insert(
                id: 'we1',
                workoutId: 'w1',
                exerciseId: 'ex-fly',
                sortOrder: 0,
              ),
            );
      });
      // De lijst van recent gebruikt wordt één keer gelezen; dat gebeurt hier
      // vooraf, met echte tijd, zoals de app het bij het openen doet.
      container.listen(recentExercisesProvider, (_, _) {});
      await tester.runAsync(
        () => container.read(recentExercisesProvider.future),
      );
      await pumpLibrary(tester);
      await openTab(tester, 'Recent');
      expect(find.byType(ListTile), findsOneWidget);

      await tester.tap(starOf('Cable Fly'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.widgetWithText(ListTile, 'Cable Fly'),
          matching: find.byTooltip('Uit je favorieten halen'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('de laatste ster weghalen laat je niet vastzitten', (
      tester,
    ) async {
      await db.exercisesDao.setFavourite('ex-fly', favourite: true);
      await pumpLibrary(tester);
      await openTab(tester, 'Favorieten');

      await tester.tap(
        find.descendant(
          of: find.widgetWithText(ListTile, 'Cable Fly'),
          matching: find.byTooltip('Uit je favorieten halen'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Nog geen favorieten'), findsOneWidget);
      await openTab(tester, 'Alle');
      expect(find.widgetWithText(ListTile, 'Bench Press'), findsOneWidget);
    });

    testWidgets('bij het kiezen voor een routine werkt de tab ook', (
      tester,
    ) async {
      await db.exercisesDao.setFavourite('ex-bench', favourite: true);
      tester.view.physicalSize = const Size(1100, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        wrapWithContainer(
          container,
          const ExerciseLibraryScreen(selectionMode: true),
        ),
      );
      await tester.pumpAndSettle();
      await openTab(tester, 'Favorieten');

      expect(find.widgetWithText(ListTile, 'Bench Press'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Dips'), findsNothing);
    });
  });
}
