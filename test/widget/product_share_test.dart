import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/calc/nutrition.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/features/nutrition/presentation/add_food_screen.dart';
import 'package:fitlog/features/nutrition/presentation/food_edit_screen.dart';
import 'package:fitlog/features/share/domain/product_code.dart';
import 'package:fitlog/features/share/domain/scanned_qr.dart';
import 'package:fitlog/features/share/presentation/qr_view.dart';
import 'package:fitlog/routing/routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  const barcode = '0036000291452';
  const product = SharedProduct(
    name: 'Yoghurt',
    brand: 'Huismerk',
    barcode: barcode,
    kcal100g: 75.125,
    protein100g: 8.5,
    fat100g: 0,
    fiber100g: 1.3,
    servingName: '1 potje',
    servingGrams: 125.25,
  );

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

  Future<void> pumpApp(WidgetTester tester, {String? foodId}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    // The test feeds detections to the scanner without opening a native camera.
    const channel = 'dev.steenbakker.mobile_scanner/scanner';
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('$channel/method'),
      (call) async => switch (call.method) {
        'state' => 0,
        'request' => false,
        _ => null,
      },
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('$channel/event'),
      (_) async => null,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('$channel/deviceOrientation'),
      (_) async => null,
    );

    final router = GoRouter(
      initialLocation: foodId == null ? '/scan' : Routes.nutritionFood(foodId),
      routes: [
        GoRoute(
          path: '/scan',
          builder: (context, state) => AddFoodScreen(
            day: nutritionDay(DateTime.now()),
            meal: Meal.breakfast,
            tab: LogTab.barcode,
          ),
        ),
        GoRoute(
          path: Routes.nutritionFoodNew,
          builder: (context, state) =>
              FoodEditScreen(draft: state.extra as FoodDraft?),
        ),
        GoRoute(
          path: Routes.nutritionFood(':id'),
          builder: (context, state) =>
              FoodEditScreen(foodId: state.pathParameters['id']),
        ),
      ],
    );
    addTearDown(router.dispose);
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container!,
        child: MaterialApp.router(
          routerConfig: router,
          theme: AppTheme.light,
          locale: const Locale('nl'),
          supportedLocales: const [Locale('nl')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> scan(WidgetTester tester) async {
    final camera = tester.widget<MobileScanner>(find.byType(MobileScanner));
    expect(camera.controller!.formats, contains(BarcodeFormat.qrCode));
    final capture = BarcodeCapture(
      barcodes: [
        Barcode(
          format: BarcodeFormat.qrCode,
          rawValue: encodeProductQr(product),
        ),
      ],
    );
    camera.onDetect!(capture);
    camera.onDetect!(capture);
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    final button = find.text('Opslaan');
    await tester.scrollUntilVisible(
      button,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets('Delen draws the saved product QR at 360 dp and 1.4 text', (
    tester,
  ) async {
    final id = await db.nutritionDao.saveFood(
      const FoodDraft(name: 'Yoghurt', barcode: barcode, kcal100g: 75.125),
    );
    await pumpApp(tester, foodId: id);
    await tester.tap(find.byTooltip('Meer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delen'));
    await tester.pumpAndSettle();

    final qr = tester.widget<QrView>(find.byType(QrView));
    final encoded = (decodeScannedQr(qr.data) as ScannedProduct).product;
    expect(encoded.name, 'Yoghurt');
    expect(encoded.barcode, barcode);
    expect(encoded.kcal100g, 75.125);
    expect(
      find.text('Scan deze code bij Log voeding → Barcode.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'scanning fills a draft and saves only when asked at 360 dp and 1.4 text',
    (tester) async {
      await pumpApp(tester);
      await scan(tester);

      expect(find.byType(FoodEditScreen), findsOneWidget);
      expect(find.text('Yoghurt'), findsOneWidget);
      expect(find.text('Huismerk'), findsOneWidget);
      expect(find.text(barcode), findsOneWidget);
      expect(find.text('75,125'), findsOneWidget);
      expect(await db.nutritionDao.foodByBarcode(barcode), isNull);

      await save(tester);

      final saved = (await db.nutritionDao.foodByBarcode(barcode))!;
      expect(saved.source, FoodSource.own);
      expect(saved.kcal100g, product.kcal100g);
      expect(saved.protein100g, product.protein100g);
      expect(saved.carbs100g, isNull);
      expect(saved.fat100g, 0);
      expect(saved.fiber100g, product.fiber100g);
      expect(saved.servingName, product.servingName);
      expect(saved.servingGrams, product.servingGrams);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('saving a duplicate barcode names the existing product', (
    tester,
  ) async {
    final id = await db.nutritionDao.saveFood(
      const FoodDraft(name: 'Eigen yoghurt', barcode: barcode, kcal100g: 60),
    );
    await pumpApp(tester);
    await scan(tester);
    expect(find.text('Yoghurt'), findsOneWidget);

    await save(tester);

    expect(
      find.text('Die barcode hoort al bij "Eigen yoghurt".'),
      findsOneWidget,
    );
    expect((await db.nutritionDao.foodByBarcode(barcode))?.id, id);
    expect(tester.takeException(), isNull);
  });
}
