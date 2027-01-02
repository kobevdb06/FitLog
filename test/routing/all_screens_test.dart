import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:fitlog/app.dart';
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/app/app_state.dart';
import 'package:fitlog/core/calc/cardio.dart';
import 'package:fitlog/core/calc/nutrition.dart' show Meal, nutritionDay;
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/db/past_workout.dart';
import 'package:fitlog/core/security/key_manager.dart';
import 'package:fitlog/core/security/secret_store.dart';
import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/core/util/paths.dart';
import 'package:fitlog/routing/router.dart';
import 'package:fitlog/routing/routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../widget/helpers.dart';

/// Every page of the app, opened by its address on a phone 360 dp wide with
/// text at 1.4, as the phone of the owner has it: it may not be blank, and
/// nothing may run over.
///
/// A route that is not in [_pages] fails the last test: add it there.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initialiseTestLocale();
    // The letters of the app itself: those of the tests are far wider, and
    // would run over where the phone does not.
    final geist = FontLoader('Geist');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      final bytes = File('assets/fonts/Geist-$weight.ttf').readAsBytesSync();
      geist.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await geist.load();
  });

  for (final MapEntry(key: pattern, value: page) in _pages.entries) {
    testWidgets(pattern, (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      tester.view.padding = const FakeViewPadding(top: 90, bottom: 60);
      tester.view.viewPadding = const FakeViewPadding(top: 90, bottom: 60);
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      // A phone without a fingerprint reader.
      const fingerprint = MethodChannel('plugins.flutter.io/local_auth');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        fingerprint,
        (call) async => call.method == 'getEnrolledBiometrics' ? [] : false,
      );
      addTearDown(() => messenger.setMockMethodCallHandler(fingerprint, null));

      final db = createTestDatabase();
      final ids = (await tester.runAsync(() => _fill(db, page.running)))!;
      final files = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('fitlog_screens'),
      ))!;
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          secretStoreProvider.overrideWithValue(InMemorySecretStore()),
          appPathsProvider.overrideWith((ref) => AppPaths(files)),
          appControllerProvider.overrideWith(() => _App(page.app, db)),
        ],
      );
      final router = container.read(routerProvider);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            routerConfig: router,
            builder: appBuilder,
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
      // Not pumpAndSettle: a running clock or a spinner never settles.
      Future<void> settle() async {
        for (var i = 0; i < 10; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 5)),
          );
          await tester.pump(const Duration(milliseconds: 90));
        }
      }

      await settle();
      if (page.address.isNotEmpty) {
        final location = page.location(ids);
        if (page.onTop) {
          router.go(Routes.train);
          await settle();
          unawaited(router.push<void>(location, extra: page.extra));
        } else {
          router.go(location, extra: page.extra);
        }
        await settle();
      }

      // The page that was asked for, and not one it was sent on to.
      expect(router.state.fullPath, pattern);
      // Text that can be seen and touched: a page under another one, or a
      // blank one, has none.
      expect(
        find.byType(RichText).hitTestable(),
        findsWidgets,
        reason: '$pattern is blank',
      );
      // And what lies below the edge of the screen, built as well.
      tester.view.physicalSize = const Size(1080, 9000);
      await settle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      container.dispose();
      await tester.pump(const Duration(minutes: 1));
      await tester.runAsync(() async {
        await db.close();
        await files.delete(recursive: true);
      });
    });
  }

  test('no route is missing from this list', () {
    final container = ProviderContainer(
      overrides: [appControllerProvider.overrideWith(() => _App(_loading))],
    );
    addTearDown(container.dispose);
    final found = <String>{};
    void walk(List<RouteBase> routes, String parent) {
      for (final route in routes) {
        var path = parent;
        if (route is GoRoute) {
          path = route.path.startsWith('/')
              ? route.path
              : '${parent == '/' ? '' : parent}/${route.path}';
          found.add(path);
        }
        walk(route.routes, path);
      }
    }

    walk(container.read(routerProvider).configuration.routes, '');
    expect(
      found.difference(_pages.keys.toSet()),
      isEmpty,
      reason: 'a new route: add it to _pages in this file',
    );
    expect(
      _pages.keys.toSet().difference(found),
      isEmpty,
      reason: 'these routes are gone: take them out of _pages',
    );
  });
}

enum _Running { nothing, workout, cardio }

/// How a page is opened: [address] with the ids of [_fill] between braces.
class _Page {
  const _Page(this.address, {this.running = _Running.nothing, this.extra})
    : onTop = true,
      app = null;

  /// Inside a tab, where the router goes rather than pushes.
  const _Page.tab(this.address)
    : running = _Running.nothing,
      onTop = false,
      extra = null,
      app = null;

  /// The page the app itself sends to while it is in [app].
  const _Page.state(AppState this.app, [this.address = ''])
    : running = _Running.nothing,
      onTop = false,
      extra = null;

  final String address;
  final _Running running;
  final bool onTop;
  final Object? extra;
  final AppState? app;

  String location(Map<String, String> ids) => address.replaceAllMapped(
    RegExp(r'\{(\w+)\}'),
    (m) => ids[m[1]] ?? (throw StateError('no id for ${m[0]}')),
  );
}

const _loading = AppLoading();

const _locked = AppLocked(
  SecurityStatus(
    initialised: true,
    mode: LockMode.pin,
    biometricEnabled: false,
    hasRecoveryPhrase: true,
    consecutiveFailures: 0,
    lastFailureAt: null,
  ),
);

final _pages = <String, _Page>{
  // Before the app is open.
  Routes.gate: const _Page.state(_loading),
  Routes.failure: const _Page.state(AppFailed('De database gaat niet open.')),
  Routes.keysLost: const _Page.state(
    AppNeedsRecovery(unreadable: true, canUsePhrase: true),
  ),
  Routes.databaseMissing: const _Page.state(AppDatabaseMissing()),
  Routes.onboarding: const _Page.state(AppNeedsOnboarding()),
  Routes.lock: const _Page.state(_locked),
  Routes.recovery: const _Page.state(_locked, Routes.recovery),

  // The tabs.
  for (final tab in [
    Routes.dashboard,
    Routes.train,
    Routes.progress,
    Routes.chat,
    Routes.profile,
    Routes.routineNew,
    Routes.history,
    Routes.health,
    Routes.heartRateWeeks,
    Routes.measurements,
    Routes.photos,
    Routes.photoCompare,
    Routes.records,
    Routes.settings,
    Routes.settingsCatalogue,
    Routes.settingsTraining,
    Routes.settingsDeload,
    Routes.settingsPulleys,
    Routes.settingsNotifications,
    Routes.settingsRecovery,
    Routes.settingsNutrition,
    Routes.settingsDisplay,
    Routes.settingsSecurity,
    Routes.settingsBackup,
    Routes.settingsAbout,
    Routes.news,
  ])
    tab: _Page.tab(tab),
  Routes.workoutAdd(): const _Page.tab(
    '/voortgang/geschiedenis/nieuw?routine={routine}',
  ),
  Routes.routineDetail(':id'): const _Page.tab('/trainen/routine/{routine}'),
  Routes.routineEdit(':id'): const _Page.tab(
    '/trainen/routine/{routine}/bewerken',
  ),
  Routes.workoutDetail(':id'): const _Page.tab(
    '/voortgang/geschiedenis/{workout}',
  ),
  Routes.workoutEdit(':id'): const _Page.tab(
    '/voortgang/geschiedenis/{workout}/bewerken',
  ),

  // Over the tabs.
  for (final page in [
    Routes.cardioSetup,
    Routes.settingsCoach,
    Routes.planNew,
    Routes.coachMemory,
    Routes.coachPrompts,
    Routes.coachKey,
    Routes.muscleRecovery,
    Routes.healthConnect,
    Routes.phoneSleep,
    Routes.sleepWeeks,
    Routes.reportWeeks,
    Routes.stepsWeeks,
    Routes.weekReview,
    Routes.monthReview,
    Routes.yearReview,
    Routes.nutrition,
    Routes.nutritionIntake,
    Routes.nutritionSettings,
    Routes.nutritionFoodNew,
    Routes.supplements,
    Routes.supplementNew,
    Routes.exercises,
    Routes.exerciseNew,
    Routes.notificationSettings,
  ])
    page: _Page(page),
  Routes.coachPrompt(':moment'): const _Page('/coach/prompts/workout'),
  Routes.tourExample(':id'): const _Page('/rondleiding/coach'),
  '/voeding/toevoegen': _Page(
    // real clock: the page shows whatever day it is given.
    Routes.nutritionAdd(nutritionDay(DateTime.now()), Meal.lunch.wire),
  ),
  '/voeding/foto': _Page(
    // real clock: the page shows whatever day it is given.
    Routes.nutritionPhoto(nutritionDay(DateTime.now()), Meal.lunch.wire),
    extra: _pixel,
  ),
  Routes.nutritionFood(':id'): const _Page('/voeding/product/{food}'),
  Routes.supplementDetail(':id'): const _Page('/supplementen/{supplement}'),
  Routes.supplementEdit(':id'): const _Page(
    '/supplementen/{supplement}/bewerken',
  ),
  Routes.exerciseDetail(':id'): const _Page('/oefeningen/ex-bench'),
  Routes.workoutLookBack(':id'): const _Page('/training/{workout}'),
  Routes.workoutSummary(':id'): const _Page('/workout/{workout}/samenvatting'),
  Routes.workout: const _Page(Routes.workout, running: _Running.workout),
  Routes.restTimer: const _Page(Routes.restTimer, running: _Running.workout),
  Routes.cardioMachine(':id'): const _Page('/cardio/toestel/{machine}'),
  Routes.cardioMachineEdit(':id'): const _Page(
    '/cardio/toestel/{machine}/aanpassen',
  ),
  Routes.cardioStart(':id'): const _Page('/cardio/toestel/{machine}/start'),
  for (final page in [
    Routes.cardioRunning,
    Routes.cardioCourse,
    Routes.cardioEnd,
  ])
    page: _Page(page, running: _Running.cardio),
  Routes.cardioDetail(':id'): const _Page('/cardio/sessie/{cardio}'),
  Routes.cardioNumbers(':id'): const _Page('/cardio/sessie/{cardio}/cijfers'),
  Routes.cardioSummary(':id'): const _Page(
    '/cardio/sessie/{cardio}/samenvatting',
  ),
};

/// A picture of one pixel, for the page that shows a photo.
final _pixel = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

/// Long names and big numbers, the ones that run over first.
Future<Map<String, String>> _fill(AppDatabase db, _Running running) async {
  // real clock: the pages look back from today, and no date is checked.
  final now = DateTime.now();
  await db.settingsDao.ensureInitialized();
  await db.settingsDao.updateSettings(
    const AppSettingsTableCompanion(
      onboardingDone: Value(true),
      trackNutrition: Value(true),
      nutritionIntakeDone: Value(true),
      targetKcal: Value(2600),
      targetProtein: Value(160),
      targetCarbs: Value(300),
      targetFat: Value(80),
    ),
  );
  await db.settingsDao.setApiKey('test');
  await db.settingsDao.upsertProfile(displayName: const Value('Sam'));
  for (final (id, name) in [
    ('ex-bench', 'Barbell Bench Press'),
    ('ex-long', 'Single Arm Dumbbell Overhead Triceps Extension'),
  ]) {
    await db
        .into(db.exercisesTable)
        .insert(
          ExercisesTableCompanion.insert(
            id: id,
            name: name,
            primaryMuscle: 'borst',
            category: 'barbell',
            createdAt: now.millisecondsSinceEpoch,
          ),
        );
  }

  final ids = <String, String>{};
  ids['routine'] = await db.routinesDao.createRoutine(
    RoutineDraft(
      name: 'Push, borst en schouders',
      exercises: [
        for (final id in ['ex-bench', 'ex-long'])
          RoutineExerciseDraft(
            exerciseId: id,
            sets: [
              for (var i = 0; i < 3; i++)
                const RoutineSetDraft(targetReps: 8, targetWeightKg: 102.5),
            ],
          ),
      ],
    ),
  );
  for (var ago = 9; ago > 0; ago -= 2) {
    final workout = await db.workoutsDao.savePastWorkout(
      PastWorkout(
        routineId: ids['routine'],
        colorIndex: 0,
        name: 'Push, borst en schouders',
        startedAt: DateTime(now.year, now.month, now.day - ago, 18),
        durationSeconds: 4000,
        exercises: [
          for (final id in ['ex-bench', 'ex-long'])
            PastExercise(
              exercise: (await db.exercisesDao.getById(id))!,
              sets: [
                for (var i = 0; i < 3; i++)
                  PastSet(weightKg: 112.5 - ago, reps: 12 - i, isDone: true),
              ],
            ),
        ],
      ),
      defaultRestSeconds: 90,
    );
    ids['workout'] = workout.id;
  }
  await db.recordsDao.addMeasurement(
    type: MeasurementType.weight,
    value: 102.4,
    measuredAt: now.subtract(const Duration(days: 1)),
  );

  ids['food'] = await db.nutritionDao.saveFood(
    FoodDraft(
      name: 'Magere kwark met bosvruchten en granola',
      kcal100g: 160,
      protein100g: 10,
      carbs100g: 12,
      fat100g: 4,
    ),
  );
  await db.nutritionDao.logFood(
    food: (await db.nutritionDao.foodById(ids['food']!))!,
    grams: 1250,
    day: nutritionDay(now),
    meal: Meal.lunch,
  );
  ids['supplement'] = await db.supplementsDao.save(
    name: 'Creatine monohydraat',
    unit: 'g',
    withFood: 'any',
    stock: 60,
    moments: [SupplementMomentDraft(kind: 'time', minuteOfDay: 480, amount: 5)],
  );

  final cardio = db.cardioDao;
  const kind = CardioMachineKind.treadmill;
  final machineId = ids['machine'] = await cardio.saveMachine(
    kind: kind,
    name: kind.label,
    values: [for (final p in kind.presets) CardioValueDraft.preset(p)],
  );
  final machine = (await cardio.machine(machineId))!;
  final speed = machine.values.firstWhere((v) => v.what == CardioRole.speed).id;
  final start = now.subtract(const Duration(days: 2));
  ids['cardio'] = await cardio.start(
    machineId: machineId,
    starts: {speed: 8.5},
    now: start,
  );
  await cardio.finish(ids['cardio']!, {
    for (final v in machine.atEnd)
      if (v.isOn) v.id: v.what == CardioRole.distance ? 12.4 : 1310,
  }, now: start.add(const Duration(minutes: 72)));

  switch (running) {
    case _Running.nothing:
      break;
    case _Running.workout:
      await db.workoutsDao.startWorkout(
        routineId: ids['routine'],
        defaultRestSeconds: 90,
      );
    case _Running.cardio:
      await cardio.start(
        machineId: machineId,
        starts: {speed: 9},
        now: now.subtract(const Duration(minutes: 72)),
      );
  }
  return ids;
}

/// The app in [_state], or open on [_db].
class _App extends AppController {
  _App(this._state, [this._db]);

  final AppState? _state;
  final AppDatabase? _db;

  @override
  AppState build() =>
      _state ??
      AppReady(
        db: _db!,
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
