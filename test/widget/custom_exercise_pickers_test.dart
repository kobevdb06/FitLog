import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/features/chat/presentation/chat_providers.dart';
import 'package:fitlog/core/util/paths.dart';
import 'package:fitlog/core/db/models.dart';
import 'package:fitlog/core/widgets/choice_tiles.dart';
import 'package:fitlog/core/widgets/muscle_figure.dart';
import 'package:fitlog/features/exercises/presentation/custom_exercise_screen.dart';
import 'package:fitlog/features/exercises/presentation/exercise_pickers.dart';
import 'package:fitlog/features/exercises/presentation/exercise_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Making an exercise of your own: with pictures to tap, as in the filter
/// (DECISIONS 397).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        // Zonder fotomap tekent het scherm de fotovakken niet, en dan valt er
        // ook niets te tikken.
        appPathsProvider.overrideWith((ref) => AppPaths(Directory.systemTemp)),
      ],
    );
    addTearDown(container.dispose);

    // The muscle list comes from the catalogue, so there has to be one.
    for (final (id, muscle) in [('ex-bench', 'borst'), ('ex-curl', 'biceps')]) {
      await db
          .into(db.exercisesTable)
          .insert(
            ExercisesTableCompanion.insert(
              id: id,
              name: id,
              primaryMuscle: muscle,
              category: 'barbell',
              createdAt: 0,
            ),
          );
    }
  });

  tearDown(() async {
    await db.close();
  });

  /// The card or the row with [label] in it.
  Finder field(String label) =>
      find.ancestor(of: find.text(label), matching: find.byType(InkWell)).first;

  Finder tile(String label) => find.widgetWithText(ChoiceTile, label);

  Future<void> choose(
    WidgetTester tester,
    String row,
    List<String> tiles, {
    String? done,
  }) async {
    await tester.tap(field(row));
    await tester.pumpAndSettle();
    for (final name in tiles) {
      await tester.tap(tile(name));
      await tester.pumpAndSettle();
    }
    if (done != null) {
      await tester.tap(find.text(done));
      await tester.pumpAndSettle();
    }
  }

  Future<ExerciseRow> saved(WidgetTester tester, String name) async {
    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();
    return (await db.exercisesDao.getExercises()).firstWhere(
      (e) => e.name == name,
    );
  }

  Future<void> pumpForm(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1100, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      wrapWithContainer(container, const CustomExerciseScreen()),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  group('hoe je ze doet', () {
    testWidgets('het materiaal zegt meteen hoe je een set opschrijft', (
      tester,
    ) async {
      await pumpForm(tester);
      await tester.enterText(find.byType(TextField).first, 'Goblet squat');
      await choose(tester, 'Hoofdspier', ['Borst']);

      await tester.tap(field('Materiaal of soort'));
      await tester.pumpAndSettle();
      expect(find.text('Kies waarmee je ze doet.'), findsOneWidget);
      await tester.tap(tile('Dumbbells'));
      await tester.pumpAndSettle();
      expect(
        find.text('Per set vul je gewicht en herhalingen in.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Klaar'));
      await tester.pumpAndSettle();

      expect(find.text('Dumbbells'), findsOneWidget);
      expect(find.text('Gewicht en herhalingen'), findsOneWidget);
      final row = await saved(tester, 'Goblet squat');
      expect(row.category, 'dumbbell');
      expect(row.equipment, 'dumbbells');
    });

    testWidgets('een soort erbij bepaalt wat je per set invult', (
      tester,
    ) async {
      await pumpForm(tester);
      await tester.enterText(find.byType(TextField).first, 'Plank');
      await choose(tester, 'Hoofdspier', ['Borst']);
      await choose(tester, 'Materiaal of soort', ['Eigen gewicht', 'Op tijd']);
      expect(find.text('Per set vul je tijd in.'), findsOneWidget);
      await tester.tap(find.text('Klaar'));
      await tester.pumpAndSettle();

      expect(find.text('Eigen gewicht, op tijd'), findsOneWidget);
      final row = await saved(tester, 'Plank');
      expect(row.category, 'duration');
      expect(row.equipment, 'lichaamsgewicht');
    });

    testWidgets('nog eens tikken zet het uit, en zonder keuze geen Klaar', (
      tester,
    ) async {
      await pumpForm(tester);
      await choose(tester, 'Materiaal of soort', ['Kabel', 'Kabel']);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Klaar'))
            .onPressed,
        isNull,
      );
    });

    testWidgets('zelf iets toevoegen: een naam en hoe het telt', (
      tester,
    ) async {
      await pumpForm(tester);
      await tester.enterText(find.byType(TextField).first, 'Sledepush');
      await choose(tester, 'Hoofdspier', ['Borst']);
      await tester.tap(field('Materiaal of soort'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Zelf iets toevoegen'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(BottomSheet).last,
          matching: find.byType(TextField),
        ),
        'Slee',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Opslaan').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Op tijd'));
      await tester.pumpAndSettle();

      // It stands between the others, and is chosen.
      expect(tester.widget<ChoiceTile>(tile('Slee')).selected, isTrue);
      await tester.tap(find.text('Klaar'));
      await tester.pumpAndSettle();

      final row = await saved(tester, 'Sledepush');
      expect(row.customCategory, 'Slee');
      expect(row.category, 'duration');
      expect(row.equipment, isNull);
    });

    testWidgets('een eigen soort van vroeger staat er ook bij', (tester) async {
      await db.exercisesDao.addCustomCategory('Slee', 'duration');
      await pumpForm(tester);
      await choose(tester, 'Materiaal of soort', ['Slee'], done: 'Klaar');
      expect(find.text('Slee'), findsOneWidget);
    });

    testWidgets('niets veranderen verandert niets', (tester) async {
      // A pair the tiles would not make: weight on a bar, written as
      // body weight.
      const odd = ExerciseHow(
        CategoryChoice(ExerciseCategory.bodyweight),
        'halterstang',
      );
      ExerciseHow? picked;
      await tester.pumpWidget(
        wrapWithContainer(
          container,
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async =>
                    picked = await pickHow(context, current: odd),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceTile>(tile('Halterstang')).selected, isTrue);
      await tester.tap(find.text('Klaar'));
      await tester.pumpAndSettle();
      expect(picked, odd);
    });
  });

  testWidgets('Opslaan zegt bij het veld zelf wat er mist', (tester) async {
    await pumpForm(tester);
    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();
    expect(find.text('Geef de oefening een naam.'), findsOneWidget);
    expect(find.text('Kies een hoofdspier.'), findsOneWidget);
    expect(find.text('Kies waarmee je ze doet.'), findsOneWidget);
    expect(await db.exercisesDao.getExercises(), hasLength(2));

    await tester.enterText(find.byType(TextField).first, 'Fly');
    await tester.pumpAndSettle();
    expect(find.text('Geef de oefening een naam.'), findsNothing);
  });

  group('een tekening laten maken', () {
    /// Tekenen staat uit voor de app; deze tests zetten het aan, om de
    /// logica te bewaken die blijft.
    void drawingOn() {
      container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          appPathsProvider.overrideWith(
            (ref) => AppPaths(Directory.systemTemp),
          ),
          imageGenerationProvider.overrideWithValue(true),
        ],
      );
      addTearDown(container.dispose);
    }

    /// De fotovakken staan onderaan het formulier, buiten beeld.
    Future<void> openFrameSheet(WidgetTester tester) async {
      // Het label is niet het tikvlak; het vak eronder wel.
      await tester.ensureVisible(find.text('Beginhouding'));
      await tester.pump();
      await tester.tap(find.text('Beginhouding'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    testWidgets('staat er niet zonder token', (tester) async {
      await pumpForm(tester);

      await openFrameSheet(tester);

      expect(find.text('Nu een foto maken'), findsOneWidget);
      // Geen token, geen knop: er kan niets getekend worden en dus wordt het
      // ook niet aangeboden.
      expect(find.text('Laten tekenen'), findsNothing);
    });

    testWidgets('en ook niet met een token, zolang tekenen uit staat', (
      tester,
    ) async {
      await db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(imageApiKey: Value('hf_test')),
      );
      await pumpForm(tester);

      await openFrameSheet(tester);

      expect(find.text('Uit de galerij kiezen'), findsOneWidget);
      expect(find.text('Laten tekenen'), findsNothing);
    });

    testWidgets('en er wel zodra er een token staat', (tester) async {
      drawingOn();
      await db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(imageApiKey: Value('hf_test')),
      );
      await pumpForm(tester);

      await openFrameSheet(tester);

      expect(find.text('Laten tekenen'), findsOneWidget);
      expect(find.textContaining('Kost tegoed'), findsOneWidget);
    });

    testWidgets('en je ziet eerst wat er gevraagd wordt', (tester) async {
      // Geen enkele vaste formulering krijgt elke oefening goed - dus krijg je
      // de zin te zien voor er tegoed aan opgaat, en mag je ze herschrijven.
      drawingOn();
      await db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(imageApiKey: Value('hf_test')),
      );
      await pumpForm(tester);

      await tester.enterText(find.byType(TextField).first, 'Sledepush');
      await choose(tester, 'Hoofdspier', ['Borst']);

      await openFrameSheet(tester);
      await tester.tap(find.text('Laten tekenen'));
      await tester.pumpAndSettle();

      expect(find.text('Wat toont de beginhouding?'), findsOneWidget);
      expect(find.text('Tekenen'), findsOneWidget);
      final field_ = tester.widget<TextField>(
        find.descendant(
          of: find.byType(BottomSheet).last,
          matching: find.byType(TextField),
        ),
      );
      expect(field_.controller!.text, contains('Sledepush'));
      expect(field_.controller!.text, contains('Side view'));
      // En de stijl van de app staat er niet in; die is niet van jou.
      expect(field_.controller!.text, isNot(contains('no watermark')));
    });

    testWidgets('en zonder naam wordt er niets getekend', (tester) async {
      // Een tekening van "" is weggegooid tegoed.
      drawingOn();
      await db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(imageApiKey: Value('hf_test')),
      );
      await pumpForm(tester);

      await openFrameSheet(tester);
      await tester.tap(find.text('Laten tekenen'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Geef eerst een naam'), findsOneWidget);
    });
  });

  group('een tekening die je weghaalt', () {
    /// Een oefening zoals de coach ze aanmaakt: twee tekeningen, en het
    /// merkteken eronder dat zegt dat ze getekend zijn.
    Future<void> addDrawn() async {
      await db
          .into(db.exercisesTable)
          .insert(
            ExercisesTableCompanion.insert(
              id: 'ex-drawn',
              name: 'Sledepush',
              primaryMuscle: 'benen',
              category: 'duration',
              createdAt: 0,
              isCustom: const Value(true),
              startImageFile: const Value('start.jpg'),
              endImageFile: const Value('end.jpg'),
              imagesGenerated: const Value(true),
            ),
          );
    }

    Future<void> pumpEditor(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1100, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        wrapWithContainer(
          container,
          const CustomExerciseScreen(exerciseId: 'ex-drawn'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    /// Het eerste vak dat er nog een heeft; de knop van de oefening zelf staat
    /// verderop.
    Future<void> clearFirstFrame(WidgetTester tester) async {
      await tester.ensureVisible(find.text('Verwijderen').first);
      await tester.pump();
      await tester.tap(find.text('Verwijderen').first);
      await tester.pump();
    }

    testWidgets('neemt het merkteken mee als de laatste weg is', (
      tester,
    ) async {
      await addDrawn();
      await pumpEditor(tester);

      await clearFirstFrame(tester);
      await clearFirstFrame(tester);

      await tester.tap(find.text('Opslaan'));
      await tester.pumpAndSettle();

      final saved = (await db.exercisesDao.getById('ex-drawn'))!;
      expect(saved.startImageFile, isNull);
      expect(saved.endImageFile, isNull);
      // Er is geen tekening meer, dus er valt ook niets meer over te zeggen.
      expect(saved.imagesGenerated, isFalse);
    });

    testWidgets('maar blijft staan zolang er nog een tekening hangt', (
      tester,
    ) async {
      await addDrawn();
      await pumpEditor(tester);

      await clearFirstFrame(tester);

      await tester.tap(find.text('Opslaan'));
      await tester.pumpAndSettle();

      final saved = (await db.exercisesDao.getById('ex-drawn'))!;
      expect(saved.endImageFile, 'end.jpg');
      expect(saved.imagesGenerated, isTrue);
    });
  });

  group('de spieren', () {
    testWidgets('een tik op een tegel kiest de hoofdspier', (tester) async {
      await pumpForm(tester);
      expect(find.text('Kies een spier'), findsOneWidget);
      await tester.tap(field('Hoofdspier'));
      await tester.pumpAndSettle();
      expect(find.text('Welke spier werkt het hardst?'), findsOneWidget);
      await tester.tap(tile('Biceps'));
      await tester.pumpAndSettle();
      expect(find.text('Welke spier werkt het hardst?'), findsNothing);
      expect(find.text('Biceps'), findsOneWidget);
      expect(find.byType(MuscleFigure), findsOneWidget);
    });

    testWidgets('wat meewerkt mag er meer dan één zijn, niet de hoofdspier', (
      tester,
    ) async {
      await db.exercisesDao.addCustomMuscle('grip');
      await pumpForm(tester);
      await tester.enterText(find.byType(TextField).first, 'Curl');
      await choose(tester, 'Hoofdspier', ['Biceps']);
      await tester.tap(field('Werken mee'));
      await tester.pumpAndSettle();
      expect(tile('Biceps'), findsNothing);
      expect(tester.widget<ChoiceTile>(tile('Hoofdspier')).onTap, isNull);

      await tester.tap(tile('Borst'));
      await tester.pumpAndSettle();
      expect(find.text('Klaar met 1 spier'), findsOneWidget);
      await tester.tap(tile('Grip'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Klaar met 2 spieren'));
      await tester.pumpAndSettle();
      expect(find.text('Borst en grip'), findsOneWidget);

      // Made the main one, it no longer works along with itself.
      await choose(tester, 'Hoofdspier', ['Borst']);
      expect(find.text('Grip'), findsOneWidget);

      await choose(tester, 'Materiaal of soort', ['Kabel'], done: 'Klaar');
      final row = await saved(tester, 'Curl');
      expect(row.primaryMuscle, 'borst');
      expect(decodeSecondaryMuscles(row.secondaryMuscles), ['grip']);
    });

    testWidgets('een spier van jezelf toevoegen kiest ze meteen', (
      tester,
    ) async {
      await pumpForm(tester);
      await tester.tap(field('Hoofdspier'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nieuwe spier'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(BottomSheet).last,
          matching: find.byType(TextField),
        ),
        'Serratus',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Opslaan').last);
      await tester.pumpAndSettle();
      expect(find.text('Welke spier werkt het hardst?'), findsNothing);
      expect(find.text('Serratus'), findsOneWidget);
    });
  });
}
