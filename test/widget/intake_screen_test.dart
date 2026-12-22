import 'package:drift/drift.dart' show Value;
import 'package:fitlog/app.dart';
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/features/nutrition/presentation/intake_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'helpers.dart';

/// The intake on a 360 dp phone with large text: filled in from what FitLog
/// knows, and Overnemen writes the targets; with a worry, no target
/// (DECISIONS 327).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  ProviderContainer? container;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(trackNutrition: Value(true)),
    );
    await db.settingsDao.upsertProfile(
      birthDate: Value(DateTime(1996, 3, 1).millisecondsSinceEpoch),
      sex: const Value('male'),
      heightCm: const Value(180),
    );
    await db.recordsDao.addMeasurement(
      type: MeasurementType.weight,
      value: 80,
      measuredAt: DateTime(2026, 12, 1),
    );
  });

  tearDown(() async {
    container?.dispose();
    container = null;
    await db.close();
  });

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    final router = GoRouter(
      initialLocation: '/intake',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const Scaffold(body: Text('Thuis')),
        ),
        GoRoute(
          path: '/intake',
          builder: (context, state) => const IntakeScreen(),
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container!,
        child: MaterialApp.router(
          routerConfig: router,
          builder: (context, child) => appBuilder(context, child),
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
    await tester.pumpAndSettle();
    // The router pushes; a pop needs somewhere to go back to.
    router.go('/');
    await tester.pumpAndSettle();
    router.push('/intake');
    await tester.pumpAndSettle();
  }

  Future<void> next(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Volgende'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Volgende'));
    await tester.pumpAndSettle();
  }

  testWidgets('filled in, and Overnemen writes the targets', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Beginnen'));
    await tester.pumpAndSettle();
    // About you: from the profile and the last weighing.
    expect(find.text('180'), findsOneWidget);
    expect(find.text('80'), findsOneWidget);
    await next(tester);
    // Two questions, answered before going on.
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Volgende'))
          .onPressed,
      isNull,
    );
    await tester.ensureVisible(find.text('Nee').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nee').first);
    await tester.ensureVisible(find.text('Nee').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nee').last);
    await tester.pumpAndSettle();
    await next(tester);
    await next(tester); // training
    await next(tester); // goal: keep
    expect(find.text('Je doelen per dag'), findsOneWidget);
    expect(find.textContaining('kcal'), findsWidgets);
    await tester.ensureVisible(find.text('Overnemen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Overnemen'));
    await tester.pumpAndSettle();

    final s = await db.settingsDao.getSettings();
    expect(s.nutritionIntakeDone, isTrue);
    expect(s.targetKcal, isNotNull);
    expect(s.targetProtein, 144);
    expect(find.text('Thuis'), findsOneWidget, reason: 'back where it was');
    expect(tester.takeException(), isNull);
  });

  testWidgets('with a worry about eating, no target - and no coach', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('Beginnen'));
    await tester.pumpAndSettle();
    await next(tester);
    await tester.ensureVisible(find.text('Nee').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nee').first);
    await tester.ensureVisible(find.text('Ja').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ja').last);
    await tester.pumpAndSettle();
    await next(tester);
    await next(tester);
    await next(tester);
    expect(find.text('Geen doel'), findsOneWidget);
    expect(find.text('Vraag de coach'), findsNothing);
    await tester.tap(find.text('Naar je logboek'));
    await tester.pumpAndSettle();
    final s = await db.settingsDao.getSettings();
    expect(s.nutritionIntakeDone, isTrue);
    expect(s.targetKcal, isNull);
  });

  testWidgets('backing out writes nothing', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Beginnen'));
    await tester.pumpAndSettle();
    // Android's back.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    final s = await db.settingsDao.getSettings();
    expect(s.nutritionIntakeDone, isFalse);
    expect(s.targetKcal, isNull);
  });
}
