import 'package:drift/drift.dart' show Value;
import 'package:fitlog/app.dart';
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/calc/nutrition.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/features/nutrition/data/day_plan.dart';
import 'package:fitlog/features/nutrition/presentation/nutrition_screen.dart';
import 'package:fitlog/features/settings/presentation/nutrition_settings_screen.dart';
import 'package:fitlog/routing/routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'helpers.dart';

/// Vandaag with water, a training day and the weekly proposal, and their
/// settings - on a 360 dp phone with large text (DECISIONS 330-333).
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

  Future<void> pump(WidgetTester tester, String at) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    final router = GoRouter(
      initialLocation: at,
      routes: [
        GoRoute(
          path: Routes.nutrition,
          builder: (context, state) => const NutritionScreen(),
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

  testWidgets('water: a glass more and less, against the target', (
    tester,
  ) async {
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(waterTargetMl: Value(2000)),
    );
    await pump(tester, Routes.nutrition);
    expect(find.text('Water: 0 ml van 2 l'), findsOneWidget);
    await tester.tap(find.byTooltip('Water: 250 ml erbij'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Water: 250 ml erbij'));
    await tester.pumpAndSettle();
    expect(find.text('Water: 500 ml van 2 l'), findsOneWidget);
    await tester.tap(find.byTooltip('Water: 250 ml minder'));
    await tester.pumpAndSettle();
    expect(find.text('Water: 250 ml van 2 l'), findsOneWidget);
    expect(await watchWater(db, today).first, 250);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a training day gets more, and says so', (tester) async {
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(
        targetKcal: Value(2400),
        targetCarbs: Value(300),
        nutritionTrainExtra: Value(200),
      ),
    );
    final start = DateTime.now().subtract(const Duration(minutes: 70));
    await db.customStatement(
      'INSERT INTO workouts (id, name, started_at, ended_at, '
      'duration_seconds) VALUES (?, ?, ?, ?, ?)',
      [
        'w',
        'Push',
        start.millisecondsSinceEpoch,
        start.add(const Duration(hours: 1)).millisecondsSinceEpoch,
        3600,
      ],
    );
    await pump(tester, Routes.nutrition);
    // A workout from before four in the night is yesterday's: only check
    // when it is today's.
    if (nutritionDay(start) == today) {
      expect(find.text('Trainingsdag: +200 kcal'), findsOneWidget);
      expect(find.text('doel 2.600'), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('the weekly proposal: Niet nu sends it away for the week', (
    tester,
  ) async {
    final now = DateTime.now();
    final day0 = trainingDayOf(now);
    await db.settingsDao.upsertProfile(
      birthDate: Value(DateTime(1996, 3, 1).millisecondsSinceEpoch),
      sex: const Value('male'),
      heightCm: const Value(180),
    );
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(
        nutritionIntakeSafe: Value(true),
        nutritionGoal: Value('keep'),
        targetKcal: Value(2200),
      ),
    );
    for (var i = 1; i <= 21; i++) {
      final date = DateTime(day0.year, day0.month, day0.day - i);
      await db.nutritionDao.logEntries(
        const [EntryDraft(name: 'Eten', macros: Macros(kcal: 2840))],
        day: dayKeyOf(date),
        meal: Meal.lunch,
        source: EntrySource.quick,
      );
      if (i % 3 == 0) {
        await db.recordsDao.addMeasurement(
          type: MeasurementType.weight,
          value: 81 - 0.3 / 7 * i,
          measuredAt: DateTime(date.year, date.month, date.day, 8),
        );
      }
    }
    await pump(tester, Routes.nutrition);
    expect(find.text('Doel bijstellen?'), findsOneWidget);
    expect(find.textContaining('2.400 kcal'), findsOneWidget);
    await tester.tap(find.text('Niet nu'));
    await tester.pumpAndSettle();
    expect(find.text('Doel bijstellen?'), findsNothing);
    expect((await db.settingsDao.getSettings()).targetKcal, 2200);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the settings with everything on, Health Connect connected', (
    tester,
  ) async {
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(
        healthConnectEnabled: Value(true),
        nutritionHealthWrite: Value(true),
        nutritionReminder: Value(true),
        nutritionOnline: Value(true),
        nutritionPhotoOk: Value(true),
        nutritionTrainExtra: Value(200),
        waterTargetMl: Value(2000),
        targetKcal: Value(2400),
      ),
    );
    await pump(tester, Routes.settingsNutrition);
    expect(find.text('Voeding bijhouden'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the settings for training days, water and the reminder', (
    tester,
  ) async {
    await pump(tester, Routes.settingsNutrition);
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Meer op trainingsdagen'),
      200,
      scrollable: list,
    );
    await tester.ensureVisible(find.text('Meer op trainingsdagen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Meer op trainingsdagen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+200 kcal'));
    await tester.pumpAndSettle();
    expect((await db.settingsDao.getSettings()).nutritionTrainExtra, 200);
    await tester.scrollUntilVisible(
      find.text('Herinnering om te loggen'),
      200,
      scrollable: list,
    );
    expect(find.text('Doel per dag'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

/// The date of the training day [now] is in.
DateTime trainingDayOf(DateTime now) => now.hour < 4
    ? DateTime(now.year, now.month, now.day - 1)
    : DateTime(now.year, now.month, now.day);
