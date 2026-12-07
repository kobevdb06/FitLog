import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/calc/nutrition.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/features/health/data/nutrition_health_sync.dart';
import 'package:fitlog/features/health/presentation/nutrition_health_providers.dart';
import 'package:fitlog/features/settings/presentation/nutrition_settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

class _PermissionClient implements NutritionHealthClient {
  bool granted = false;
  int requests = 0;

  @override
  Future<bool> requestWriteAccess() async {
    requests++;
    return granted;
  }

  @override
  Future<bool> hasWriteAccess() async => granted;

  @override
  Future<bool> upsert({
    required String id,
    required int version,
    required DateTime at,
    required Meal meal,
    required Macros macros,
  }) async => true;

  @override
  Future<bool> deleteByClientRecordId(String id) async => true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(trackNutrition: Value(true)),
    );
  });
  tearDown(() => db.close());

  testWidgets('nutrition writing asks permission and fits 360 dp at 1.4', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final client = _PermissionClient();
    final sync = NutritionHealthSync(db, client, () => true);
    addTearDown(sync.dispose);

    await tester.pumpWidget(
      wrapForTest(
        const NutritionSettingsScreen(),
        database: db,
        overrides: [nutritionHealthSyncProvider.overrideWithValue(sync)],
      ),
    );
    await tester.pumpAndSettle();
    final title = find.text('Naar Health Connect schrijven');
    final tile = find.ancestor(
      of: title,
      matching: find.byType(SwitchListTile),
    );
    await tester.scrollUntilVisible(title, 120);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(tile).onChanged, isNull);
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);

    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(healthConnectEnabled: Value(true)),
    );
    await tester.pumpAndSettle();
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(client.requests, 1);
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);

    client.granted = true;
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(client.requests, 2);
    expect(tester.widget<SwitchListTile>(tile).value, isTrue);
    expect(
      find.textContaining('Wat er al staat, blijft staan'),
      findsOneWidget,
    );

    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(client.requests, 2);
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    sync.dispose();
    await tester.pump(const Duration(milliseconds: 1));
  });
}
