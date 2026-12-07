import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/app/app_state.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/providers/core_providers.dart';
import 'package:fitlog/core/security/key_manager.dart';
import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/features/nutrition/presentation/nutrition_screen.dart';
import 'package:fitlog/features/settings/presentation/nutrition_settings_screen.dart';
import 'package:fitlog/routing/routes.dart';
import 'package:fitlog/routing/router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// Nutrition switched off is nowhere, a link to it included; on, the link
/// opens it (DECISIONS 320).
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

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        appControllerProvider.overrideWith(() => _Ready(db)),
      ],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container!,
        child: MaterialApp.router(
          routerConfig: container!.read(routerProvider),
          theme: AppTheme.dark,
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
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    // The redirect reads the settings as they are: have them loaded.
    container!.listen(settingsProvider, (_, _) {});
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(container!.read(settingsProvider).hasValue, isTrue);
  }

  testWidgets('off, a link to Voeding lands on Profiel', (tester) async {
    await pumpApp(tester);
    container!.read(routerProvider).go(Routes.nutrition);
    // Not pumpAndSettle: the tabs keep a spinner or two going.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(NutritionScreen), findsNothing);
    expect(
      container!.read(routerProvider).state.matchedLocation,
      Routes.profile,
    );
  });

  testWidgets('on, it opens', (tester) async {
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(trackNutrition: Value(true)),
    );
    await pumpApp(tester);
    container!.read(routerProvider).push(Routes.nutrition);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(NutritionScreen), findsOneWidget);
  });

  testWidgets('the gear on Vandaag opens its settings', (tester) async {
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(
        trackNutrition: Value(true),
        nutritionIntakeDone: Value(true),
      ),
    );
    await pumpApp(tester);
    container!.read(routerProvider).push(Routes.nutrition);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byTooltip('Doelen en instellingen'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);
    expect(find.byType(NutritionSettingsScreen), findsOneWidget);
    expect(find.text('Voeding bijhouden'), findsOneWidget);
  });
}

class _Ready extends AppController {
  _Ready(this._db);

  final AppDatabase _db;

  @override
  AppState build() => AppReady(
    db: _db,
    security: const SecurityStatus(
      initialised: true,
      mode: LockMode.none,
      biometricEnabled: false,
      hasRecoveryPhrase: false,
      consecutiveFailures: 0,
      lastFailureAt: null,
    ),
  );
}
