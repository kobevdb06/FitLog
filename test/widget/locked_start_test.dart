import 'package:drift/drift.dart' show Value;
import 'package:fitlog/app.dart';
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/app/app_state.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/security/key_manager.dart';
import 'package:fitlog/features/workout/presentation/active_workout_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// A cold start, from before the database is open to the moment it is.
///
/// The root widget keeps the workout notification, the home-screen shortcuts
/// and the theme in step with the database. It watched those on every build,
/// also before the database was open, which left the database provider stuck
/// on "De database is nog niet geopend". The moment the app opened, the
/// Health Connect import - started from that same widget - was handed that
/// stale error, and every cold start logged it as an unhandled exception.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late _Scripted controller;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> pumpApp(WidgetTester tester, AppState initial) async {
    tester.view.physicalSize = const Size(1100, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    controller = _Scripted(initial);
    // The real database provider, deliberately: it is the one that refuses
    // to answer before the app is open.
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appControllerProvider.overrideWith(() => controller)],
        child: const FitLogApp(),
      ),
    );
    await settle(tester);
  }

  Future<void> tearDownApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  }

  testWidgets('unlocking with a PIN', (tester) async {
    await pumpApp(tester, _locked);

    controller.open(db);
    await settle(tester);

    expect(tester.takeException(), isNull);
    await tearDownApp(tester);
  });

  testWidgets('opening straight through, without a PIN', (tester) async {
    await pumpApp(tester, const AppLoading());

    controller.open(db);
    await settle(tester);

    expect(tester.takeException(), isNull);
    await tearDownApp(tester);
  });

  testWidgets('and unlocking again after the auto-lock', (tester) async {
    await pumpApp(tester, _locked);
    controller.open(db);
    await settle(tester);

    await controller.lock();
    await settle(tester);
    controller.open(db);
    await settle(tester);

    expect(tester.takeException(), isNull);
    await tearDownApp(tester);
  });

  testWidgets('the lock screen keeps the theme you chose', (tester) async {
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(themeMode: Value('light')),
    );
    await pumpApp(tester, _locked);
    controller.open(db);
    await settle(tester);
    expect(themeMode(tester), ThemeMode.light);

    await controller.lock();
    await settle(tester);

    expect(themeMode(tester), ThemeMode.light);
    await tearDownApp(tester);
  });

  group('opened from a widget on the home screen (DECISIONS 377)', () {
    void openedWith(WidgetTester tester, String target) {
      const channel = MethodChannel('be.fitlog.app/widgets');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) async => call.method == 'launchTarget' ? target : null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
    }

    testWidgets('Start begins after the unlock, not before', (tester) async {
      final id = await db.routinesDao.createRoutine(
        const RoutineDraft(name: 'Push', exercises: []),
      );
      openedWith(tester, 'start:$id');
      await pumpApp(tester, _locked);
      expect(await tester.runAsync(db.workoutsDao.getActiveWorkoutRow), isNull);

      controller.open(db);
      await settle(tester);
      await settle(tester);
      expect(
        (await tester.runAsync(db.workoutsDao.getActiveWorkoutRow))?.routineId,
        id,
      );
      expect(find.byType(ActiveWorkoutScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tearDownApp(tester);
    });

    testWidgets('Verder opens the workout that runs', (tester) async {
      await db.workoutsDao.startWorkout(name: 'Push', defaultRestSeconds: 90);
      openedWith(tester, 'resume');
      await pumpApp(tester, _locked);
      controller.open(db);
      await settle(tester);
      await settle(tester);

      expect(find.byType(ActiveWorkoutScreen), findsOneWidget);
      await tearDownApp(tester);
    });

    testWidgets('and nothing when it was finished in the meantime', (
      tester,
    ) async {
      openedWith(tester, 'resume');
      await pumpApp(tester, _locked);
      controller.open(db);
      await settle(tester);
      await settle(tester);

      expect(find.byType(ActiveWorkoutScreen), findsNothing);
      expect(tester.takeException(), isNull);
      await tearDownApp(tester);
    });
  });

  group('text above 1.4 (DECISIONS 307)', () {
    /// How large text is on screen, with Android asking for 2.0.
    double scale(WidgetTester tester) =>
        MediaQuery.textScalerOf(tester.element(find.byType(Scaffold).first))
            .scale(10) /
        10;

    testWidgets('stops at 1.4 without the setting', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpApp(tester, _locked);
      controller.open(db);
      await settle(tester);

      expect(scale(tester), 1.4);
      await tearDownApp(tester);
    });

    testWidgets('follows Android with it, on the lock screen too', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(largeText: Value(true)),
      );
      await pumpApp(tester, _locked);
      controller.open(db);
      await settle(tester);
      expect(scale(tester), 2.0);

      await controller.lock();
      await settle(tester);

      expect(scale(tester), 2.0);
      await tearDownApp(tester);
    });
  });
}

ThemeMode? themeMode(WidgetTester tester) =>
    tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode;

/// A few frames, without waiting for the dashboard's animations to stop.
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

const _security = SecurityStatus(
  initialised: true,
  mode: LockMode.pin,
  biometricEnabled: false,
  hasRecoveryPhrase: false,
  consecutiveFailures: 0,
  lastFailureAt: null,
);

const _locked = AppLocked(_security);

/// An app controller the test moves from state to state by hand.
class _Scripted extends AppController {
  _Scripted(this._initial);

  final AppState _initial;

  @override
  AppState build() => _initial;

  void open(AppDatabase db) => state = AppReady(db: db, security: _security);

  /// What the auto-lock does, without asking the key store first.
  @override
  Future<void> lock() async => state = _locked;
}
