import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:fitlog/app.dart';
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/calc/nutrition.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/features/chat/data/ai_client.dart';
import 'package:fitlog/features/chat/presentation/food_lookup_provider.dart';
import 'package:fitlog/features/nutrition/domain/nutrition_format.dart';
import 'package:fitlog/features/nutrition/presentation/add_food_screen.dart';
import 'package:fitlog/features/nutrition/presentation/food_edit_screen.dart';
import 'package:fitlog/features/nutrition/presentation/nutrition_screen.dart';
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
      const AppSettingsTableCompanion(trackNutrition: Value(true)),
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
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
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
    await tester.pumpAndSettle();
  }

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

    expect(find.text('Vandaag'), findsOneWidget);
    expect(find.text('1.900'), findsOneWidget, reason: '2400 - 150 - 350');
    expect(find.text('kcal over van 2.400'), findsOneWidget);
    expect(find.text('≥ 25 g / 150 g'), findsOneWidget);
    expect(find.textContaining('1 regel zonder'), findsOneWidget);
    expect(find.text('Magere kwark'), findsOneWidget);
    expect(find.text('250 g · 150 kcal'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a favourite is two taps and an amount away', (tester) async {
    await kwark(favorite: true);
    await pump(tester, at: Routes.nutritionAdd(today, Meal.lunch.wire));

    expect(find.text('FAVORIETEN'), findsOneWidget);
    await tester.tap(find.text('Magere kwark'));
    await tester.pumpAndSettle();

    // A portion by default: one pot of 250 g.
    expect(find.textContaining('150 kcal'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '2');
    await tester.pumpAndSettle();
    expect(find.textContaining('300 kcal'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Toevoegen'));
    await tester.pumpAndSettle();

    final rows = await db.nutritionDao.entries(from: today, to: today);
    expect(rows.single.grams, 500);
    expect(rows.single.kcal, 300);
    expect(rows.single.meal, Meal.lunch.wire);
  });

  testWidgets('a quick entry needs only kcal', (tester) async {
    await pump(tester, at: Routes.nutritionAdd(today, Meal.dinner.wire));

    await tester.tap(find.text('Snel'));
    await tester.pumpAndSettle();
    final add = find.widgetWithText(FilledButton, 'Toevoegen');
    expect(tester.widget<FilledButton>(add).onPressed, isNull);

    await tester.enterText(
      find.widgetWithText(TextField, 'Naam (mag leeg)'),
      'Pizza',
    );
    await tester.enterText(find.widgetWithText(TextField, 'Energie'), '850');
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();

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
    await tester.pumpAndSettle();
    expect(find.textContaining('Niets gevonden'), findsOneWidget);
    await tester.tap(find.text('Nieuw product'));
    await tester.pumpAndSettle();

    expect(find.text('Havermout'), findsOneWidget, reason: 'the search');
    await tester.enterText(find.widgetWithText(TextField, 'Energie'), '370');
    await tester.enterText(
      find.widgetWithText(TextField, 'Eiwit (mag leeg)'),
      '13,5',
    );
    await tapVisible(tester, find.text('Opslaan'));

    // Straight on to the amount.
    await tester.enterText(find.byType(TextField).last, '60');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Toevoegen'));
    await tester.pumpAndSettle();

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
    await tester.enterText(find.widgetWithText(TextField, 'Energie'), '42');
    await tester.enterText(
      find.widgetWithText(TextField, 'Barcode (mag leeg)'),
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
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Hoeveel'), '100');
    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();
    expect(find.text('100 g · 60 kcal'), findsOneWidget);

    await tester.drag(find.text('Magere kwark'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('Magere kwark'), findsNothing);
    await tester.tap(find.text('Zet terug'));
    await tester.pumpAndSettle();
    expect(find.text('100 g · 60 kcal'), findsOneWidget);
  });

  testWidgets('the arrows go to another day', (tester) async {
    await pump(tester, at: Routes.nutrition);
    await tester.tap(find.byTooltip('Vorige dag'));
    await tester.pumpAndSettle();
    expect(find.text('Gisteren'), findsOneWidget);
    await tester.tap(find.byTooltip('Volgende dag'));
    await tester.tap(find.byTooltip('Volgende dag'));
    await tester.pumpAndSettle();
    expect(find.text('Morgen'), findsOneWidget);
  });

  testWidgets('targets are yours to fill in, and empty is none', (
    tester,
  ) async {
    await pump(tester, at: Routes.settingsNutrition);
    expect(find.text('Geen doel'), findsWidgets);

    await tester.ensureVisible(find.text('Eiwit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eiwit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '150');
    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();
    expect(find.text('150 g'), findsOneWidget);
    expect((await db.settingsDao.ensureInitialized()).targetProtein, 150);

    // Off hides the targets; what you entered stays.
    await tester.scrollUntilVisible(
      find.text('Voeding bijhouden'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voeding bijhouden'));
    await tester.pumpAndSettle();
    expect(find.text('DOELEN PER DAG'), findsNothing);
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
      await tester.pumpAndSettle();
    }

    Future<void> online() => db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(nutritionOnline: Value(true)),
    );

    testWidgets('switching it on says first what goes where, and No is no', (
      tester,
    ) async {
      await pump(tester, at: Routes.settingsNutrition, overrides: fake());

      await tester.tap(find.text('Producten online opzoeken'));
      await tester.pumpAndSettle();
      expect(find.text('Online opzoeken?'), findsOneWidget);
      expect(find.textContaining('je IP-adres'), findsOneWidget);
      await tester.tap(find.text('Annuleren'));
      await tester.pumpAndSettle();
      expect(
        (await db.settingsDao.ensureInitialized()).nutritionOnline,
        isFalse,
      );

      await tester.tap(find.text('Producten online opzoeken'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aanzetten'));
      await tester.pumpAndSettle();
      expect(
        (await db.settingsDao.ensureInitialized()).nutritionOnline,
        isTrue,
      );

      // Off asks nothing.
      await tester.tap(find.text('Producten online opzoeken'));
      await tester.pumpAndSettle();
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
      await tester.pumpAndSettle();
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
      await tester.pumpAndSettle();
      expect(sent, isEmpty, reason: 'not search-as-you-type');

      await searched(tester);
      expect(sent, hasLength(1));
      expect(find.text('OPEN FOOD FACTS'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('Open Database License'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Open Database License'), findsOneWidget);
      expect(await db.nutritionDao.foodByBarcode('5449000000996'), isNull);

      // The same term again is not asked again.
      await tester.tap(find.text('Zoek online'));
      await tester.pumpAndSettle();
      expect(sent, hasLength(1));

      await tester.tap(find.text('Coca-Cola'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '330');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Toevoegen'));
      await tester.pumpAndSettle();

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
      await tester.pumpAndSettle();
      await searched(tester);
      expect(find.textContaining('even niet bereikbaar'), findsOneWidget);
    });
  });
}
