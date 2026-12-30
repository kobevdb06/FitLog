import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:fitlog/app.dart';
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/calc/nutrition.dart';
import 'package:fitlog/core/camera/fit_camera.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/theme/app_colors.dart';
import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/features/chat/data/ai_client.dart';
import 'package:fitlog/features/chat/presentation/food_lookup_provider.dart';
import 'package:fitlog/features/nutrition/domain/nutrition_format.dart';
import 'package:fitlog/features/nutrition/presentation/add_food_screen.dart';
import 'package:fitlog/features/nutrition/presentation/food_edit_screen.dart';
import 'package:fitlog/features/nutrition/data/photo_estimator.dart';
import 'package:fitlog/features/nutrition/domain/photo_estimate.dart';
import 'package:fitlog/features/nutrition/presentation/nutrition_screen.dart';
import 'package:fitlog/features/nutrition/presentation/photo_estimate_screen.dart';
import 'package:fitlog/features/settings/presentation/nutrition_settings_screen.dart';
import 'package:fitlog/routing/routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'helpers.dart';

/// The Voeding screens without the internet: a day, adding to it, changing
/// and deleting what is in it, a food of your own, and the targets - on a
/// 360 dp phone with large text (DECISIONS 320, 321).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  ProviderContainer? container;
  late int today;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(
        trackNutrition: Value(true),
        // The intake has its own tests; here it is done.
        nutritionIntakeDone: Value(true),
      ),
    );
    today = nutritionDay(DateTime.now());
  });

  tearDown(() async {
    container?.dispose();
    container = null;
    await db.close();
  });

  /// Scrolls [finder] into view first: the long forms run past the screen
  /// at large text.
  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    // Not built yet below the fold: scrolled to first.
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await settleAll(tester);
    await tester.tap(finder);
    await settleAll(tester);
  }

  /// The tabs scroll sideways on a narrow phone.
  Future<void> tapTab(WidgetTester tester, String name) async {
    await tester.ensureVisible(find.widgetWithText(Tab, name));
    await settleAll(tester);
    await tester.tap(find.widgetWithText(Tab, name));
  }

  Future<FoodRow> kwark({bool favorite = false}) async {
    final id = await db.nutritionDao.saveFood(
      const FoodDraft(
        name: 'Magere kwark',
        kcal100g: 60,
        protein100g: 10,
        carbs100g: 4,
        fat100g: 0.2,
        servingGrams: 250,
        servingName: '1 pot',
      ),
    );
    if (favorite) await db.nutritionDao.setFavorite(id, favorite: true);
    return (await db.nutritionDao.foodById(id))!;
  }

  Future<void> pump(
    WidgetTester tester, {
    required String at,
    double scale = 1.4,
    List<Override> overrides = const [],
  }) async {
    // A phone of 360 dp with its text made larger, like the owner's.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db), ...overrides],
    );
    final router = GoRouter(
      initialLocation: at,
      routes: [
        GoRoute(
          path: Routes.nutrition,
          builder: (context, state) => NutritionScreen(
            day: int.tryParse(state.uri.queryParameters['dag'] ?? ''),
          ),
          routes: [
            GoRoute(
              path: 'toevoegen',
              builder: (context, state) => AddFoodScreen(
                day: int.parse(state.uri.queryParameters['dag']!),
                meal: Meal.fromWire(state.uri.queryParameters['maaltijd']!),
                tab: LogTab.fromWire(state.uri.queryParameters['tab']),
              ),
            ),
            GoRoute(
              path: 'foto',
              builder: (context, state) => PhotoEstimateScreen(
                photo: state.extra is Uint8List
                    ? state.extra! as Uint8List
                    : _pixel,
                day: int.parse(state.uri.queryParameters['dag']!),
                meal: Meal.fromWire(state.uri.queryParameters['maaltijd']!),
                scan: state.uri.queryParameters['scan'] == '1',
              ),
            ),
            GoRoute(
              path: 'product/nieuw',
              builder: (context, state) => FoodEditScreen(
                barcode: state.uri.queryParameters['barcode'],
                name: state.uri.queryParameters['naam'],
              ),
            ),
            GoRoute(
              path: 'product/:id',
              builder: (context, state) =>
                  FoodEditScreen(foodId: state.pathParameters['id']),
            ),
          ],
        ),
        GoRoute(
          path: Routes.settingsNutrition,
          builder: (context, state) => const NutritionSettingsScreen(),
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container!,
        child: MaterialApp.router(
          routerConfig: router,
          builder: (context, child) => appBuilder(context, child),
          theme: AppTheme.light,
          locale: const Locale('nl'),
          supportedLocales: const [Locale('nl')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
        ),
      ),
    );
    await settleAll(tester);
  }

  testWidgets('saves a meal from the day, logs it via Maaltijden and undoes', (
    tester,
  ) async {
    final dao = db.nutritionDao;
    final food = await kwark();
    final original = await dao.logFood(
      food: food,
      grams: 125,
      day: today,
      meal: Meal.lunch,
    );
    await pump(tester, at: Routes.nutrition);

    await tester.tap(find.byTooltip('Middag: opties'));
    await settleAll(tester);
    await tester.tap(find.text('Bewaar als maaltijd'));
    await settleAll(tester);
    await tester.enterText(find.byType(TextField), 'Kwarkmaaltijd');
    await tester.tap(find.text('Opslaan'));
    await settleAll(tester);
    await tester.tap(find.byTooltip('Middag: toevoegen'));
    await settleAll(tester);

    await tapTab(tester, 'Maaltijden');
    await settleAll(tester);
    await tester.tap(find.text('Kwarkmaaltijd'));
    await settleAll(tester);
    expect(find.byTooltip('Ander moment'), findsNothing);
    expect(find.text('Magere kwark'), findsNWidgets(2));
    final rows = await dao.entries(from: today, to: today);
    final saved = rows.singleWhere((row) => row.id != original);
    expect(saved.meal, Meal.lunch.wire);
    expect(saved.source, EntrySource.meal);

    await tester.tap(find.text('Zet terug'));
    await settleAll(tester);
    expect(find.text('Magere kwark'), findsOneWidget);
    expect((await dao.entries(from: today, to: today)).single.id, original);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an empty meal can be made and filled from local search', (
    tester,
  ) async {
    await kwark();
    await pump(tester, at: Routes.nutritionLog(today, Meal.lunch.wire));
    await tapTab(tester, 'Maaltijden');
    await settleAll(tester);
    await tester.tap(find.text('Nieuwe maaltijd'));
    await settleAll(tester);
    await tester.enterText(find.byType(TextField), 'Mijn ontbijt');
    await tester.tap(find.text('Opslaan'));
    await settleAll(tester);

    // Throwing the meal away is red, like every other delete.
    final delete = find.text('Maaltijd verwijderen');
    expect(
      DefaultTextStyle.of(tester.element(delete)).style.color,
      AppColors.dangerOf(tester.element(delete)),
    );

    await tester.tap(find.text('Product toevoegen'));
    await settleAll(tester);
    await tester.enterText(find.byType(TextField), 'kwark');
    await settleAll(tester);
    await tester.tap(find.text('Magere kwark'));
    await settleAll(tester);
    await typeOnPad(tester, '150');

    expect(find.text('150 g, 90 kcal'), findsOneWidget);
    expect(await db.nutritionDao.entries(from: today, to: today), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Zelfde als gisteren copies an empty meal and offers undo', (
    tester,
  ) async {
    final dao = db.nutritionDao;
    final yesterday = shiftDay(today, -1);
    await dao.logFood(
      food: await kwark(),
      grams: 100,
      day: yesterday,
      meal: Meal.breakfast,
    );
    await pump(tester, at: Routes.nutrition);

    expect(find.text('Zelfde als gisteren'), findsOneWidget);
    await tester.tap(find.text('Zelfde als gisteren'));
    await settleAll(tester);
    expect(find.text('Zelfde als gisteren'), findsNothing);
    expect(find.text('Magere kwark'), findsOneWidget);
    expect(
      (await dao.entries(from: today, to: today)).single.meal,
      Meal.breakfast.wire,
    );

    await tester.tap(find.text('Zet terug'));
    await settleAll(tester);
    expect(find.text('Zelfde als gisteren'), findsOneWidget);
    expect(await dao.entries(from: today, to: today), isEmpty);
    expect(await dao.entries(from: yesterday, to: yesterday), hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a day says what is left of the target, and a total with an '
      'unknown part is a lower bound', (tester) async {
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(
        targetKcal: Value(2400),
        targetProtein: Value(150),
      ),
    );
    await db.nutritionDao.logFood(
      food: await kwark(),
      grams: 250,
      day: today,
      meal: Meal.breakfast,
    );
    await db.nutritionDao.logEntries(
      const [EntryDraft(name: 'Taart', macros: Macros(kcal: 350))],
      day: today,
      meal: Meal.snack,
      source: EntrySource.quick,
    );

    await pump(tester, at: Routes.nutrition);

    expect(find.text('Voeding'), findsOneWidget);
    expect(
      find.textContaining('1.900 kcal mag je nog', findRichText: true),
      findsOneWidget,
      reason: 'Je mag nog eten: 2400 - 150 - 350',
    );
    expect(find.text('500 gegeten'), findsOneWidget);
    expect(find.text('doel 2.400'), findsOneWidget);
    // Protein: 25 g known of 150, one entry without: a lower bound.
    expect(find.text('≥ 25 / 150', findRichText: true), findsOneWidget);
    // No target for carbs: grams only.
    expect(
      find.bySemanticsLabel(RegExp(r'^Koolhydraten: ≥ \d+ gram$')),
      findsOneWidget,
    );
    expect(find.text('Magere kwark'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is Text && w.semanticsLabel == '250 g, 150 kcal',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a favourite is two taps and an amount away', (tester) async {
    await kwark(favorite: true);
    await pump(tester, at: Routes.nutritionAdd(today, Meal.lunch.wire));

    await tapTab(tester, 'Favoriet');
    await settleAll(tester);
    await tester.tap(find.text('Magere kwark'));
    await settleAll(tester);

    // A portion by default: one pot of 250 g.
    expect(find.bySemanticsLabel('Energie: 150'), findsOneWidget);
    await typeOnPad(tester, '2', done: false);
    expect(find.bySemanticsLabel('Energie: 300'), findsOneWidget);
    expect(find.bySemanticsLabel('Eiwit: 50 g'), findsOneWidget);
    await typeOnPad(tester, '');

    final rows = await db.nutritionDao.entries(from: today, to: today);
    expect(rows.single.grams, 500);
    expect(rows.single.kcal, 300);
    expect(rows.single.meal, Meal.lunch.wire);
  });

  testWidgets('the moment is in the title, and goes with what you add', (
    tester,
  ) async {
    final food = await kwark(favorite: true);
    await db.nutritionDao.logFood(
      food: food,
      grams: 250,
      day: today,
      meal: Meal.breakfast,
    );
    await pump(tester, at: Routes.nutritionAdd(today, Meal.lunch.wire));
    expect(find.text('Middag'), findsOneWidget);
    expect(find.text(fullDay(today)), findsOneWidget);

    await tester.tap(find.byTooltip('Ander moment'));
    await settleAll(tester);
    expect(find.text('Voor welk moment?'), findsOneWidget);
    expect(find.text('150 kcal'), findsOneWidget, reason: 'the breakfast');
    await tester.tap(find.text('Avond'));
    await settleAll(tester);
    expect(find.text('Middag'), findsNothing);

    await tapTab(tester, 'Favoriet');
    await settleAll(tester);
    await tester.tap(find.text('Magere kwark'));
    await settleAll(tester);
    await typeOnPad(tester, '');
    final rows = await db.nutritionDao.entries(from: today, to: today);
    expect(rows.last.meal, Meal.dinner.wire);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the pencil by the amount opens the product, and the amount '
      'goes by what it became', (tester) async {
    await kwark(favorite: true);
    await pump(tester, at: Routes.nutritionAdd(today, Meal.lunch.wire));
    await tapTab(tester, 'Favoriet');
    await settleAll(tester);
    await tester.tap(find.text('Magere kwark'));
    await settleAll(tester);
    await tester.tap(find.byTooltip('Product aanpassen'));
    await settleAll(tester);
    await tester.enterText(numberField('Energie'), '80');
    await tapVisible(tester, find.text('Opslaan'));
    expect(find.bySemanticsLabel('Energie: 200'), findsOneWidget);
    await typeOnPad(tester, '');
    final rows = await db.nutritionDao.entries(from: today, to: today);
    expect(rows.single.kcal, 200);
  });

  testWidgets('a quick entry needs only kcal', (tester) async {
    await pump(tester, at: Routes.nutritionAdd(today, Meal.dinner.wire));

    await tester.tap(find.byTooltip('Nieuw'));
    await settleAll(tester);
    await tester.tap(find.text('Snel toevoegen'));
    await settleAll(tester);
    final add = find.widgetWithText(FilledButton, 'Toevoegen');
    expect(tester.widget<FilledButton>(add).onPressed, isNull);

    await tester.enterText(
      find.widgetWithText(TextField, 'Naam, mag leeg'),
      'Pizza',
    );
    await tester.enterText(numberField('Energie'), '850');
    await settleAll(tester);
    await tester.tap(add);
    await settleAll(tester);

    final row = (await db.nutritionDao.entries(from: today, to: today)).single;
    expect(row.name, 'Pizza');
    expect(row.kcal, 850);
    expect(row.protein, isNull, reason: 'not known, not 0');
    expect(row.source, EntrySource.quick);
  });

  testWidgets('a food of your own, made while adding, is logged right after', (
    tester,
  ) async {
    await pump(tester, at: Routes.nutritionAdd(today, Meal.breakfast.wire));

    await tester.enterText(find.byType(TextField).first, 'Havermout');
    await settleAll(tester);
    expect(find.textContaining('Niets gevonden'), findsOneWidget);
    await tester.tap(find.text('Maak "Havermout" zelf aan'));
    await settleAll(tester);

    expect(find.text('Havermout'), findsOneWidget, reason: 'the search');
    await tester.enterText(numberField('Energie'), '370');
    await tester.enterText(numberField('Eiwit'), '13,5');
    await tapVisible(tester, find.text('Opslaan'));

    // Straight on to the amount.
    await typeOnPad(tester, '60');

    final row = (await db.nutritionDao.entries(from: today, to: today)).single;
    expect(row.name, 'Havermout');
    expect(row.kcal, closeTo(222, 1e-9));
    expect(row.protein, closeTo(8.1, 1e-9));
    expect(row.carbs, isNull);
  });

  testWidgets('a wrong barcode on a food of your own is refused', (
    tester,
  ) async {
    await pump(tester, at: Routes.nutritionFoodNew);
    await tester.enterText(find.widgetWithText(TextField, 'Naam'), 'Cola');
    await tester.enterText(numberField('Energie'), '42');
    await tester.enterText(
      find.widgetWithText(TextField, 'Barcode, mag leeg'),
      '5449000000997',
    );
    await tapVisible(tester, find.text('Opslaan'));
    expect(find.text('Die barcode klopt niet.'), findsOneWidget);
    expect(await db.nutritionDao.searchFoods('cola'), isEmpty);
  });

  testWidgets('an entry changes its amount, and comes back after a delete', (
    tester,
  ) async {
    await db.nutritionDao.logFood(
      food: await kwark(),
      grams: 250,
      day: today,
      meal: Meal.breakfast,
    );
    await pump(tester, at: Routes.nutrition);

    await tester.tap(find.text('Magere kwark'));
    await settleAll(tester);
    await tester.tap(find.text('Hoeveel'));
    await settleAll(tester);
    await typeOnPad(tester, '100');
    expect(find.bySemanticsLabel('Energie: 60'), findsOneWidget);
    await tester.tap(find.text('Opslaan'));
    await settleAll(tester);
    expect(find.text('60'), findsNWidgets(2), reason: 'entry and meal');

    await tester.drag(find.text('Magere kwark'), const Offset(-600, 0));
    await settleAll(tester);
    expect(find.text('Magere kwark'), findsNothing);
    await tester.tap(find.text('Zet terug'));
    await settleAll(tester);
    expect(find.text('60'), findsNWidgets(2), reason: 'entry and meal');
  });

  testWidgets('Log voeding: the base list under Alles, your own under '
      'Eigen, and the AI-scan tab without a coach', (tester) async {
    await db.nutritionDao.saveFood(
      const FoodDraft(
        name: 'Ei',
        kcal100g: 143,
        protein100g: 12.6,
        servingGrams: 50,
        servingName: '1 stuk',
        source: FoodSource.base,
      ),
    );
    await kwark();
    await pump(tester, at: Routes.nutritionLog(today, Meal.lunch.wire));

    expect(find.text('Ei'), findsOneWidget, reason: 'the base list');
    expect(find.text('13 g eiwit'), findsOneWidget);
    expect(find.text('143 kcal', findRichText: true), findsOneWidget);
    await tapTab(tester, 'Eigen');
    await settleAll(tester);
    await tester.enterText(find.byType(TextField).first, 'e');
    await settleAll(tester);
    expect(find.text('Magere kwark'), findsOneWidget);
    expect(find.text('Ei'), findsNothing);

    await tester.tap(find.text('AI-scan'));
    await settleAll(tester);
    expect(find.text('Coach aanzetten'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the calendar opens another day', (tester) async {
    await pump(tester, at: Routes.nutrition);
    expect(find.text('Voeding'), findsOneWidget);
    await tester.tap(find.byTooltip('Kalender'));
    await settleAll(tester);
    await tester.tap(find.byTooltip('Vorige maand'));
    await settleAll(tester);
    // One tap: the day opens and the sheet closes (DECISIONS 368).
    await tester.tap(find.text('15'));
    await settleAll(tester);
    expect(find.byTooltip('Vorige maand'), findsNothing);
    expect(find.text('Vandaag'), findsNothing);
    expect(find.text('Niets ingevoerd op deze dag'), findsOneWidget);
  });

  testWidgets('yesterday is one tap away, and today again', (tester) async {
    await pump(tester, at: Routes.nutrition);
    expect(find.text('Vandaag'), findsOneWidget);
    await tester.tap(find.byTooltip('Vorige dag'));
    await settleAll(tester);
    expect(find.text('Gisteren'), findsOneWidget);
    expect(find.text('Niets ingevoerd op deze dag'), findsOneWidget);
    await tester.tap(find.byTooltip('Volgende dag'));
    await settleAll(tester);
    expect(find.text('Vandaag'), findsOneWidget);
  });

  testWidgets('targets are yours to fill in, and empty is none', (
    tester,
  ) async {
    await pump(tester, at: Routes.settingsNutrition);
    await tester.scrollUntilVisible(
      find.text('Eiwit'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await settleAll(tester);
    expect(find.text('Geen doel'), findsWidgets);
    await tester.tap(find.text('Eiwit'));
    await settleAll(tester);
    await typeOnPad(tester, '150');
    expect(find.text('150 g'), findsOneWidget);
    expect((await db.settingsDao.ensureInitialized()).targetProtein, 150);

    // Off hides the targets; what you entered stays.
    await tester.scrollUntilVisible(
      find.text('Voeding bijhouden'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await settleAll(tester);
    await tester.tap(find.text('Voeding bijhouden'));
    await settleAll(tester);
    expect(find.text('Doelen per dag'), findsNothing);
    final settings = await db.settingsDao.ensureInitialized();
    expect(settings.trackNutrition, isFalse);
    expect(settings.targetProtein, 150);
  });

  test('a day is named as people say it', () {
    expect(dayTitle(20261205, 20261205), 'Vandaag');
    expect(dayTitle(20261204, 20261205), 'Gisteren');
    expect(dayTitle(20261206, 20261205), 'Morgen');
    // Over the clock change of the last Sunday of March.
    expect(dayTitle(20270328, 20270329), 'Gisteren');
    expect(shiftDay(20261231, 1), 20270101);
  });

  group('online', () {
    late List<http.Request> sent;
    late http.Response Function(http.Request) answer;

    setUp(() {
      sent = [];
      answer = (_) => http.Response(
        jsonEncode({
          'products': [
            {
              'code': '5449000000996',
              'product_name': 'Coca-Cola',
              'brands': 'Coca-Cola',
              'nutriments': {'energy-kcal_100g': 42, 'proteins_100g': 0},
            },
          ],
        }),
        200,
      );
    });

    List<Override> fake() => [
      foodLookupFactoryProvider.overrideWithValue(
        () => FoodLookup(
          appVersion: 'test',
          client: MockClient((request) async {
            sent.add(request);
            return answer(request);
          }),
        ),
      ),
    ];

    /// The spinner keeps turning while a search runs, so pumpAndSettle
    /// would wait for ever: pump until the answer is in.
    Future<void> searched(WidgetTester tester) async {
      await tester.tap(find.text('Zoek online'));
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await settleAll(tester);
    }

    Future<void> online() => db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(nutritionOnline: Value(true)),
    );

    testWidgets('switching it on says first what goes where, and No is no', (
      tester,
    ) async {
      await pump(tester, at: Routes.settingsNutrition, overrides: fake());

      await tester.tap(find.text('Producten online opzoeken'));
      await settleAll(tester);
      expect(find.text('Online opzoeken?'), findsOneWidget);
      expect(find.textContaining('je IP-adres'), findsOneWidget);
      await tester.tap(find.text('Annuleren'));
      await settleAll(tester);
      expect(
        (await db.settingsDao.ensureInitialized()).nutritionOnline,
        isFalse,
      );

      await tester.tap(find.text('Producten online opzoeken'));
      await settleAll(tester);
      await tester.tap(find.text('Aanzetten'));
      await settleAll(tester);
      expect(
        (await db.settingsDao.ensureInitialized()).nutritionOnline,
        isTrue,
      );

      // Off asks nothing.
      await tester.tap(find.text('Producten online opzoeken'));
      await settleAll(tester);
      expect(find.text('Online opzoeken?'), findsNothing);
      expect(
        (await db.settingsDao.ensureInitialized()).nutritionOnline,
        isFalse,
      );
      expect(sent, isEmpty);
    });

    testWidgets('off, there is no Zoek online, and typing goes nowhere', (
      tester,
    ) async {
      await pump(
        tester,
        at: Routes.nutritionAdd(today, Meal.lunch.wire),
        overrides: fake(),
      );
      await tester.enterText(find.byType(TextField).first, 'cola');
      await settleAll(tester);
      expect(find.text('Zoek online'), findsNothing);
      expect(sent, isEmpty);
    });

    testWidgets('on, typing still goes nowhere; one tap is one search, and '
        'only what you add is kept', (tester) async {
      await online();
      await pump(
        tester,
        at: Routes.nutritionAdd(today, Meal.lunch.wire),
        overrides: fake(),
      );
      await tester.enterText(find.byType(TextField).first, 'cola');
      await settleAll(tester);
      expect(sent, isEmpty, reason: 'not search-as-you-type');

      await searched(tester);
      expect(sent, hasLength(1));
      expect(find.text('Open Food Facts'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('Open Database License'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Open Database License'), findsOneWidget);
      expect(await db.nutritionDao.foodByBarcode('5449000000996'), isNull);

      // The same term again is not asked again.
      await tester.tap(find.text('Zoek online'));
      await settleAll(tester);
      expect(sent, hasLength(1));

      await tester.tap(find.text('Coca-Cola'));
      await settleAll(tester);
      await typeOnPad(tester, '330');

      final food = (await db.nutritionDao.foodByBarcode('5449000000996'))!;
      expect(food.source, FoodSource.openFoodFacts);
      final row = (await db.nutritionDao.entries(
        from: today,
        to: today,
      )).single;
      expect(row.foodId, food.id);
      expect(row.kcal, closeTo(138.6, 1e-9));
    });

    testWidgets('busy is said as busy', (tester) async {
      await online();
      answer = (_) => http.Response('', 429);
      await pump(
        tester,
        at: Routes.nutritionAdd(today, Meal.lunch.wire),
        overrides: fake(),
      );
      await tester.enterText(find.byType(TextField).first, 'cola');
      await settleAll(tester);
      await searched(tester);
      expect(find.textContaining('even niet bereikbaar'), findsOneWidget);
    });
    testWidgets('a barcode you already have is yours: what is shown is what '
        'is logged', (tester) async {
      await online();
      await db.nutritionDao.saveFood(
        const FoodDraft(
          name: 'Mijn cola',
          barcode: '5449000000996',
          kcal100g: 20,
        ),
      );
      await pump(
        tester,
        at: Routes.nutritionAdd(today, Meal.lunch.wire),
        overrides: fake(),
      );
      await tester.enterText(find.byType(TextField).first, 'cola');
      await settleAll(tester);
      await searched(tester);
      await tester.scrollUntilVisible(
        find.text('Coca-Cola'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      // Clear of the button that stays at the bottom.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -120));
      await settleAll(tester);
      await tester.tap(find.text('Coca-Cola'));
      await settleAll(tester);
      expect(find.text('Mijn cola'), findsWidgets, reason: 'your own');
      await typeOnPad(tester, '100');
      final row = (await db.nutritionDao.entries(
        from: today,
        to: today,
      )).single;
      expect(row.kcal, 20);
    });

    testWidgets('an answer for a term you changed meanwhile is not shown', (
      tester,
    ) async {
      await online();
      final gate = Completer<void>();
      final normal = answer;
      answer = (request) => normal(request);
      final overrides = [
        foodLookupFactoryProvider.overrideWithValue(
          () => FoodLookup(
            appVersion: 'test',
            client: MockClient((request) async {
              sent.add(request);
              await gate.future;
              return answer(request);
            }),
          ),
        ),
      ];
      await pump(
        tester,
        at: Routes.nutritionAdd(today, Meal.lunch.wire),
        overrides: overrides,
      );
      await tester.enterText(find.byType(TextField).first, 'cola');
      await settleAll(tester);
      await tester.tap(find.text('Zoek online'));
      await tester.pump();
      await tester.enterText(find.byType(TextField).first, 'yoghurt');
      await tester.pump();
      gate.complete();
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await settleAll(tester);
      expect(sent, hasLength(1));
      expect(find.text('Coca-Cola'), findsNothing);
      expect(find.text('Open Food Facts'), findsNothing);
    });
  });

  group('a photo', () {
    late int asked;

    Future<void> tapEstimate(WidgetTester tester) async {
      await tester.tap(find.text('Schat met Gemini'));
      await settleAll(tester);
    }

    List<Override> fake(PhotoEstimate estimate) => [
      photoEstimatorProvider.overrideWithValue(
        _FakeEstimator(db, () {
          asked++;
          return estimate;
        }),
      ),
    ];

    const plate = PhotoEstimate(
      items: [
        PhotoItem(
          name: 'Rijst',
          grams: 200,
          macros: Macros(kcal: 260, protein: 5, carbs: 56, fat: 1),
        ),
        PhotoItem(
          name: 'Kip',
          grams: 150,
          macros: Macros(kcal: 240, protein: 45, fat: 5),
        ),
      ],
      confidence: 'medium',
    );

    setUp(() => asked = 0);

    testWidgets(
      'the camera of FitLog is open on AI-scan: a shot, Scan, and the '
      'estimate starts by itself',
      (tester) async {
        final camera = _FakeCamera();
        await db.settingsDao.updateSettings(
          const AppSettingsTableCompanion(nutritionPhotoOk: Value(true)),
        );
        await pump(
          tester,
          at: Routes.nutritionLog(today, Meal.dinner.wire, tab: 'foto'),
          overrides: [
            ...fake(plate),
            photoEstimateAvailableProvider.overrideWithValue(true),
            fitCameraProvider.overrideWithValue(() => camera),
            photoPreparerProvider.overrideWithValue((_, _) async => _pixel),
          ],
        );
        expect(camera.opened, isTrue, reason: 'open without a tap');
        expect(find.text('Zet je bord in het kader'), findsOneWidget);
        expect(find.text('Scan'), findsNothing);
        expect(tester.takeException(), isNull);

        await tester.tap(find.bySemanticsLabel('Foto maken'));
        await settleAll(tester);
        expect(camera.shots, 1);
        expect(camera.closed, isTrue, reason: 'the shot is what is looked at');
        expect(asked, 0, reason: 'nothing goes before Scan');
        expect(find.text('Opnieuw'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Scan'));
        await settleAll(tester);
        expect(asked, 1);
        expect(find.textContaining('Schatting door AI'), findsOneWidget);
        expect(await db.nutritionDao.entries(from: today, to: today), isEmpty);
      },
    );

    testWidgets('a camera that may not open says so, with the gallery', (
      tester,
    ) async {
      await pump(
        tester,
        at: Routes.nutritionLog(today, Meal.dinner.wire, tab: 'foto'),
        overrides: [
          ...fake(plate),
          photoEstimateAvailableProvider.overrideWithValue(true),
          fitCameraProvider.overrideWithValue(
            () => _FakeCamera(problem: FitCameraProblem.denied),
          ),
        ],
      );
      expect(
        find.textContaining('mag de camera niet gebruiken'),
        findsOneWidget,
      );
      expect(find.byTooltip('Uit je galerij'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('asks first, then estimates; nothing is kept until you add '
        'it, and what you change is what is kept', (tester) async {
      await pump(
        tester,
        at: Routes.nutritionPhoto(today, Meal.dinner.wire),
        overrides: fake(plate),
      );
      expect(find.textContaining('gaat naar Google Gemini'), findsOneWidget);

      // The first time: the agreement. No is no, and nothing goes.
      await tapEstimate(tester);
      expect(find.text('Foto naar Google?'), findsOneWidget);
      await tester.tap(find.text('Annuleren'));
      await settleAll(tester);
      expect(asked, 0);

      await tapEstimate(tester);
      await tester.tap(find.text('Akkoord'));
      await settleAll(tester);
      expect(asked, 1);
      expect((await db.settingsDao.getSettings()).nutritionPhotoOk, isTrue);
      expect(find.textContaining('Schatting door AI'), findsOneWidget);
      expect(await db.nutritionDao.entries(from: today, to: today), isEmpty);

      // More rice: its values follow.
      await tester.tap(find.text('Rijst'));
      await settleAll(tester);
      await typeOnPad(tester, '300');
      expect(find.textContaining('390 kcal'), findsOneWidget);

      // No chicken after all.
      await tester.tap(find.byTooltip('Kip schrappen'));
      await settleAll(tester);

      final add = find.text('Toevoegen aan Avond');
      await tester.scrollUntilVisible(
        add,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await settleAll(tester);
      await tester.tap(add);
      await settleAll(tester);

      final row = (await db.nutritionDao.entries(
        from: today,
        to: today,
      )).single;
      expect(row.name, 'Rijst');
      expect(row.grams, 300);
      expect(row.kcal, 390);
      expect(row.source, EntrySource.photo);
      expect(row.meal, Meal.dinner.wire);
    });

    testWidgets('with the agreement given, a failure is said and nothing '
        'is kept', (tester) async {
      await db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(nutritionPhotoOk: Value(true)),
      );
      await pump(
        tester,
        at: Routes.nutritionPhoto(today, Meal.lunch.wire),
        overrides: [
          photoEstimatorProvider.overrideWithValue(
            _FakeEstimator(db, () {
              throw const PhotoEstimateException('Kon niet.');
            }),
          ),
        ],
      );
      await tapEstimate(tester);
      expect(find.text('Foto naar Google?'), findsNothing);
      expect(find.text('Kon niet.'), findsOneWidget);
      expect(await db.nutritionDao.entries(from: today, to: today), isEmpty);
    });
  });
}

class _FakeEstimator extends PhotoEstimator {
  _FakeEstimator(AppDatabase db, this._answer)
    : super(db: db, newClient: (_, _) => throw UnimplementedError(), model: '');

  final PhotoEstimate Function() _answer;

  @override
  Future<PhotoEstimate> estimate(
    Uint8List jpeg, {
    bool Function()? stillWanted,
  }) async => _answer();
}

/// One transparent pixel: a real image, so it can be shown.
final Uint8List _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk'
  'YAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

/// A camera without a camera: a grey preview, and a path for a photo.
class _FakeCamera implements FitCamera {
  _FakeCamera({this.problem});

  final FitCameraProblem? problem;
  bool opened = false;
  bool closed = false;
  int shots = 0;

  @override
  Future<void> open({bool front = false}) async {
    if (problem case final p?) throw FitCameraException(p);
    opened = true;
  }

  @override
  double get aspectRatio => 3 / 4;

  @override
  Widget preview() => const ColoredBox(color: Colors.grey);

  @override
  bool get hasTorch => true;

  @override
  Future<void> setTorch(bool on) async {}

  @override
  bool get canSwitch => false;

  @override
  Future<String> takePicture() async {
    shots++;
    return 'fake-shot-$shots.jpg';
  }

  @override
  Future<void> close() async => closed = true;
}
