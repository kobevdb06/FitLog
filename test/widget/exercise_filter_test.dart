import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/calc/muscle_groups.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/providers/core_providers.dart';
import 'package:fitlog/core/widgets/exercise_image.dart';
import 'package:fitlog/core/widgets/kit_figure.dart';
import 'package:fitlog/core/widgets/muscle_figure.dart';
import 'package:fitlog/features/exercises/presentation/exercise_library_screen.dart';
import 'package:fitlog/features/exercises/presentation/exercise_pickers.dart';
import 'package:fitlog/features/exercises/presentation/exercise_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Finding an exercise by its muscle and the kit you have (DECISIONS 392).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  test('elke spier zit in één groep, en een eigen spier in Andere', () {
    final all = [for (final group in MuscleGroup.values) ...group.muscles];
    expect(all.toSet(), hasLength(all.length));
    expect(MuscleGroup.forMuscle('lats'), MuscleGroup.back);
    expect(MuscleGroup.forMuscle('grip'), MuscleGroup.other);
    expect(MuscleGroup.other.of(['lats', 'grip']), ['grip']);
    expect(all.every(MuscleFigure.knows), isTrue);
    expect(MuscleFigure.knows('grip'), isFalse);
  });

  test('elk materiaal uit de catalogus heeft een eigen plaatje', () {
    final catalogue = jsonDecode(
      File('assets/data/exercises.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final kit = {
      for (final exercise in catalogue['exercises'] as List)
        if (exercise case {'equipment': final String name}) name,
    };
    expect(kit, contains('halterstang'));
    expect(kit.where((name) => !KitFigure.knows(name)), isEmpty);
    expect([
      for (final kind in ExerciseCategory.values)
        if (!kitOfCategory.containsKey(kind) && !KitFigure.knows(kind.wire))
          kind.wire,
    ], isEmpty);
    expect(KitFigure.knows('ringen van thuis'), isFalse);
  });

  group('met oefeningen', () {
    late AppDatabase db;
    late ProviderContainer container;

    Future<void> add(
      String name,
      String muscle, {
      String? kit,
      String category = 'barbell',
      String also = '[]',
      bool custom = false,
    }) => db
        .into(db.exercisesTable)
        .insert(
          ExercisesTableCompanion.insert(
            id: name,
            name: name,
            primaryMuscle: muscle,
            secondaryMuscles: Value(also),
            equipment: Value(kit),
            category: category,
            isCustom: Value(custom),
            createdAt: 0,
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
              withoutImages: {},
            ),
          ),
        ],
      );
      await add('Bench Press', 'borst', kit: 'halterstang');
      await add('Lat Pulldown', 'lats', kit: 'kabel', category: 'cable');
      await add('Shrug', 'trapezius', kit: 'dumbbells', category: 'dumbbell');
      await add(
        'Curl',
        'biceps',
        kit: 'dumbbells',
        category: 'dumbbell',
        also: '["lats"]',
      );
      // Made by hand: the category says barbell, the kit was left open.
      await add('Eigen Row', 'lats', custom: true);
      await add('Plank', 'buik', category: 'duration');
    });

    tearDown(() async {
      container.dispose();
      await db.close();
    });

    Future<void> pump(
      WidgetTester tester, {
      Size size = const Size(360, 1400),
      double text = 1.4,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        wrapWithContainer(container, const ExerciseLibraryScreen()),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, Finder finder) async {
      // Its own row only: the page must not scroll along.
      final element = tester.element(finder);
      await Scrollable.maybeOf(element)?.position
          .ensureVisible(element.renderObject!, alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    /// In the sheet: what you chose stands above the list behind it too.
    Finder inSheet(String text) => find.descendant(
      of: find.byType(BottomSheet),
      matching: find.text(text),
    );

    List<String> shown(WidgetTester tester) => [
      for (final tile in tester.widgetList<ListTile>(find.byType(ListTile)))
        (tile.title! as Text).data!,
    ];

    testWidgets('een spiergroep, en daarbinnen één spier', (tester) async {
      await pump(tester);
      expect(find.text('6 oefeningen'), findsOneWidget);
      expect(find.text('Lats'), findsNothing);

      // What only helps along is not an exercise for your back.
      await tap(tester, find.text('Rug'));
      expect(shown(tester), ['Eigen Row', 'Lat Pulldown', 'Shrug']);

      await tap(tester, find.text('Trapezius'));
      expect(shown(tester), ['Shrug']);
      await tap(tester, find.text('Trapezius'));
      expect(shown(tester), hasLength(3));

      // One at a time, and a second tap turns it off.
      await tap(tester, find.text('Armen'));
      expect(shown(tester), ['Curl']);
      await tap(tester, find.text('Armen'));
      expect(shown(tester), hasLength(6));
      expect(find.text('Biceps'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('materiaal kiezen, zien en weer weghalen', (tester) async {
      await pump(tester);
      await tap(tester, find.byTooltip('Materiaal kiezen'));
      expect(find.text('Waarmee train je?'), findsOneWidget);

      await tap(tester, inSheet('Halterstang'));
      expect(find.text('Toon 2 oefeningen'), findsOneWidget);
      await tap(tester, inSheet('Kabel'));
      await tap(tester, find.text('Toon 3 oefeningen'));
      expect(shown(tester), ['Bench Press', 'Eigen Row', 'Lat Pulldown']);

      await tap(tester, find.byTooltip('Halterstang weghalen'));
      expect(shown(tester), ['Lat Pulldown']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('elk materiaal is een tegel, die zegt of hij aan is', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await add('Push-Up', 'borst', kit: 'lichaamsgewicht');
      await add('Pull Apart', 'schouders', kit: 'weerstandsbanden');
      await add('Ring Row', 'lats', kit: 'ringen van thuis', custom: true);
      await pump(tester, size: const Size(360, 1000), text: 1);
      await tap(tester, find.byTooltip('Materiaal kiezen'));

      // Three next to each other, and the names fit on them.
      final top = tester.getTopLeft(inSheet('Halterstang')).dy;
      expect(tester.getTopLeft(inSheet('Kabel')).dy, top);
      expect(tester.getTopLeft(inSheet('Machine')).dy, greaterThan(top));
      expect(inSheet('Eigen gewicht'), findsOneWidget);
      expect(inSheet('Banden'), findsOneWidget);
      expect(inSheet('Ringen van thuis'), findsOneWidget);

      Matcher chosen(bool on) => isSemantics(isButton: true, isSelected: on);
      expect(tester.getSemantics(inSheet('Op tijd')), chosen(false));
      await tap(tester, inSheet('Op tijd'));
      expect(tester.getSemantics(inSheet('Op tijd')), chosen(true));
      expect(find.text('Toon 1 oefening'), findsOneWidget);
      await tap(tester, find.text('Wissen'));
      expect(tester.getSemantics(inSheet('Op tijd')), chosen(false));
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('met grote letters schuiven de tegels, de knoppen niet', (
      tester,
    ) async {
      await pump(tester, size: const Size(360, 700));
      await tap(tester, find.byTooltip('Materiaal kiezen'));
      final top = tester.getTopLeft(inSheet('Halterstang')).dy;
      expect(tester.getTopLeft(inSheet('Dumbbells')).dy, top);
      expect(tester.getTopLeft(inSheet('Kabel')).dy, greaterThan(top));
      expect(inSheet('Cardio').hitTestable(), findsNothing);

      final button = find.text('Toon 6 oefeningen');
      final place = tester.getCenter(button);
      expect(button.hitTestable(), findsOneWidget);
      await tap(tester, inSheet('Cardio'));
      expect(tester.getCenter(find.text('Geen oefeningen')), place);
      expect(tester.takeException(), isNull);
    });

    testWidgets('niets bij die spier: zoek dan overal', (tester) async {
      await pump(tester);
      await tap(tester, find.text('Rug'));
      await tester.enterText(find.byType(TextField), 'curl');
      await tester.pumpAndSettle();
      expect(find.text('Geen "curl" bij Rug'), findsOneWidget);

      await tap(tester, find.text('Zoek in alle oefeningen'));
      expect(shown(tester), ['Curl']);
      expect(find.text('curl'), findsOneWidget);
    });

    testWidgets('met het toetsenbord open blijft er plaats voor de lijst', (
      tester,
    ) async {
      await pump(tester, size: const Size(360, 800));
      await tap(tester, find.text('Rug'));
      expect(find.byType(MuscleFigure), findsWidgets);

      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(find.byType(MuscleFigure), findsNothing);
      expect(find.text('Rug').hitTestable(), findsOneWidget);
      expect(find.text('Eigen Row').hitTestable(), findsOneWidget);

      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(find.byType(MuscleFigure), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('onder een andere bladzijde, nog nooit getoond', (
      tester,
    ) async {
      // What /oefeningen/nieuw does: the list is built, but not laid out.
      await tester.pumpWidget(
        wrapWithContainer(
          container,
          const Offstage(child: ExerciseLibraryScreen()),
        ),
      );
      await tester.pumpAndSettle();
      container.read(exerciseFilterControllerProvider.notifier).setMuscles([
        'lats',
      ]);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('de tab Eigen, en een spier van jezelf bij Andere', (
      tester,
    ) async {
      await add('Knijper', 'grip', custom: true);
      await pump(tester);
      await tap(tester, find.widgetWithText(Tab, 'Eigen'));
      expect(shown(tester), ['Eigen Row', 'Knijper']);
      await tap(tester, find.text('Andere'));
      expect(shown(tester), ['Knijper']);
    });

    testWidgets('gescrold blijft zoeken staan, met één rij woorden', (
      tester,
    ) async {
      for (var i = 10; i < 50; i++) {
        await add('Row $i', 'lats');
      }
      await pump(tester, size: const Size(360, 700));
      await tap(tester, find.text('Rug'));
      final open = tester.getTopLeft(find.byType(ListTile).first).dy;
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
      await tester.pumpAndSettle();

      expect(find.byType(TextField).hitTestable(), findsOneWidget);
      expect(find.text('Lats').hitTestable(), findsNothing);
      expect(find.byType(MuscleFigure), findsNothing);
      final words = tester.getBottomLeft(find.text('Rug').hitTestable()).dy;
      expect(words, lessThan(open - 100));

      // Another choice starts at the top of its list.
      await tester.tap(find.text('Rug').hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('Bench Press').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('een spiergroep kiezen, op tegels', (tester) async {
    tester.view.physicalSize = const Size(360, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => picked = await pickMuscle(
                context,
                current: null,
                muscles: const ['borst', 'grip', 'lats', 'trapezius'],
                onAddNew: (_) async => null,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    // Along the body, your own at the end, and then the way to add one.
    final names = [
      for (final name in ['Borst', 'Lats', 'Trapezius', 'Grip', 'Nieuwe spier'])
        tester.getCenter(find.text(name)),
    ];
    for (var i = 1; i < names.length; i++) {
      final (before, after) = (names[i - 1], names[i]);
      expect(
        after.dy > before.dy || (after.dy == before.dy && after.dx > before.dx),
        isTrue,
      );
    }
    expect(find.text('Biceps'), findsNothing);
    await tester.tap(find.text('Lats'));
    await tester.pumpAndSettle();
    expect(picked, 'lats');
  });
}
