import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:fitlog/app.dart';
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/app/app_state.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/security/key_manager.dart';
import 'package:fitlog/core/widgets/tour_spot.dart';
import 'package:fitlog/features/health/data/screen_times.dart';
import 'package:fitlog/features/health/presentation/phone_sleep_providers.dart';
import 'package:fitlog/features/news/domain/news.dart';
import 'package:fitlog/features/news/presentation/tour_controller.dart';
import 'package:fitlog/routing/open_workout.dart';
import 'package:fitlog/routing/router.dart';
import 'package:fitlog/routing/routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../health/fake_screen_times.dart';
import '../widget/helpers.dart';

/// The tour after an update, on the real app and its real pages
/// (DECISIONS 406).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initialiseTestLocale();
    // The letters of the app itself, for what fits and what does not.
    final geist = FontLoader('Geist');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      final bytes = File('assets/fonts/Geist-$weight.ttf').readAsBytesSync();
      geist.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await geist.load();
  });

  late AppDatabase db;
  late FakeScreenTimes screen;
  late _Scripted controller;
  late ProviderContainer container;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    screen = FakeScreenTimes(answer: ScreenAccess.missing);
    for (final (id, name) in [
      (kTourExerciseId, 'Barbell Bench Press'),
      ('ex-fly', 'Butterfly'),
    ]) {
      await _exercise(db, id, name, 'borst');
    }
    await _exercise(db, 'ex-curl', 'Curl', 'biceps');
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> settle(WidgetTester tester, [int times = 8]) async {
    for (var i = 0; i < times; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 4)),
      );
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  /// The settings someone has who used FitLog before.
  Future<void> had(
    String? version, {
    String? before,
    String seen = '',
    bool running = false,
  }) => db.settingsDao.updateSettings(
    AppSettingsTableCompanion(
      onboardingDone: const Value(true),
      newsVersion: Value(version),
      newsBefore: Value(before),
      newsSeen: Value(seen),
      tourRunning: Value(running),
    ),
  );

  Future<AppSettingsRow> settings(WidgetTester tester) async =>
      (await tester.runAsync(db.settingsDao.getSettings))!;

  Future<void> start(
    WidgetTester tester, {
    double letters = 1,
    Size size = const Size(360, 800),
    bool still = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = letters;
    if (still) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
    }
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    controller = _Scripted();
    container = ProviderContainer(
      overrides: [
        appControllerProvider.overrideWith(() => controller),
        screenTimesProvider.overrideWithValue(screen),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const FitLogApp()),
    );
    await settle(tester, 2);
    controller.open(db);
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.pump(const Duration(minutes: 1));
    await settle(tester, 2);
  }

  String at() => openPath(container.read(routerProvider));

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).hitTestable());
    await settle(tester);
  }

  testWidgets('the first time: five stops, and what you can try', (
    tester,
  ) async {
    await had(null);
    await start(tester);
    expect(find.text('FitLog is vernieuwd'), findsOneWidget);
    expect(find.textContaining('de vijf grootste veranderingen'), findsOne);

    await tap(tester, 'Start de rondleiding');
    expect(at(), Routes.exercises);
    expect(find.text('Probeer het: tik op Borst'), findsOneWidget);

    // In the dark nothing can be tapped, in the light it can.
    final rug = find.descendant(
      of: find.byWidgetPredicate(
        (w) => w is TourSpot && w.id == 'oefeningen-spieren',
      ),
      matching: find.text('Buik'),
    );
    await tester.tap(rug, warnIfMissed: false);
    await settle(tester, 2);
    expect(find.text('Probeer het: tik op Borst'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byWidgetPredicate(
          (w) => w is TourSpot && w.id == 'oefeningen-borst',
        ),
        matching: find.text('Borst'),
      ),
    );
    await settle(tester);
    expect(find.text('Gelukt, 2 oefeningen voor je borst'), findsOneWidget);

    await tap(tester, 'Volgende');
    expect(at(), Routes.exerciseDetail(kTourExerciseId));
    expect(find.text('Oefeningen bewegen in 3D'), findsOneWidget);

    await tap(tester, 'Volgende');
    expect(at(), Routes.tourExample('coach'));
    await tap(tester, 'Toepassen');
    expect(find.textContaining('Gelukt. Zo zet je het'), findsOneWidget);

    await tap(tester, 'Volgende');
    expect(at(), Routes.muscleRecovery);
    expect(find.text('Zet het hier aan, of ga verder'), findsOneWidget);

    await tap(tester, 'Volgende');
    expect(at(), Routes.train);
    expect(find.text('Cardio hoort er nu bij'), findsOneWidget);
    expect(find.text('Stoppen'), findsNothing);
    expect((await settings(tester)).tourRunning, isTrue);

    await tap(tester, 'Klaar');
    expect(at(), Routes.dashboard);
    expect(find.text('Dat waren de vijf grootste'), findsOneWidget);
    await tap(tester, 'Aan de slag');

    final after = await settings(tester);
    expect(after.newsVersion, kNews.first.version);
    expect(after.tourRunning, isFalse);
    expect(after.newsSeen.split(','), hasLength(5));
    // And nothing of it is in the logbook.
    expect(await tester.runAsync(db.workoutsDao.getActiveWorkoutRow), isNull);
    expect(after.phoneSleepEnabled, isFalse);
    await close(tester);
  });

  testWidgets('a month behind: all of it, five at a time', (tester) async {
    await had('1.83.1');
    await start(tester);
    expect(find.text('14 nieuwe dingen'), findsOneWidget);
    await tap(tester, 'Start de rondleiding');
    for (var i = 0; i < 4; i++) {
      await tap(tester, 'Volgende');
    }
    await tap(tester, 'Klaar');
    expect(find.textContaining('Er zijn nog 9 nieuwe dingen'), findsOneWidget);

    await tap(tester, 'Nog 9 bekijken');
    for (final title in [
      'Eigen oefening met plaatjes',
      'Kies je materiaal met plaatjes',
      'Meldingen kennen je volgende set',
      'Een dropset hangt aan zijn set',
      'Je training op je beginscherm',
    ]) {
      expect(find.text(title).hitTestable(), findsOneWidget);
      if (title.startsWith('Een dropset')) {
        await tester.tap(find.byTooltip('Set 3 afvinken'));
        await settle(tester);
        expect(find.textContaining('Gelukt, de set'), findsOneWidget);
      }
      await tap(tester, title.startsWith('Je training') ? 'Klaar' : 'Volgende');
    }
    expect(find.text('Je bent weer helemaal mee'), findsOneWidget);
    expect(find.text('Gesprekken met een naam'), findsOneWidget);
    expect(find.text('Geschiedenis in kolommen'), findsOneWidget);
    await tap(tester, 'Aan de slag');
    expect(container.read(tourProvider), isNull);
    await close(tester);
  });

  testWidgets('one version behind: what came in it', (tester) async {
    await had('1.91.0');
    await start(tester);
    expect(find.text('FitLog is vernieuwd'), findsOneWidget);
    expect(find.textContaining('de grootste verandering'), findsOneWidget);
    await tap(tester, 'Start de rondleiding');
    await tap(tester, 'Klaar');
    expect(find.text('Je bent weer helemaal mee'), findsOneWidget);

    // A line brings you back to it, and then here again.
    await tap(tester, 'Je nacht vanzelf');
    expect(at(), Routes.muscleRecovery);
    await tap(tester, 'Klaar');
    expect(at(), Routes.dashboard);
    expect(find.text('Je bent weer helemaal mee'), findsOneWidget);
    await close(tester);
  });

  testWidgets('Niet nu: it does not come back by itself', (tester) async {
    await had('1.83.1');
    await start(tester);
    await tap(tester, 'Niet nu');
    expect(container.read(tourProvider), isNull);
    final after = await settings(tester);
    expect(after.newsVersion, kNews.first.version);
    expect(after.tourRunning, isFalse);

    controller.lock();
    await settle(tester);
    controller.open(db);
    await settle(tester);
    expect(find.text('Start de rondleiding'), findsNothing);
    await close(tester);
  });

  testWidgets('left halfway it asks once whether you go on', (tester) async {
    await had(null);
    await start(tester);
    await tap(tester, 'Start de rondleiding');
    await tap(tester, 'Volgende');
    await tap(tester, 'Volgende');
    await tap(tester, 'Stoppen');
    expect(container.read(tourProvider), isNull);
    // The example is gone with it.
    expect(at(), Routes.dashboard);

    controller.lock();
    await settle(tester);
    controller.open(db);
    await settle(tester);
    expect(
      find.text('Je was bij 3 van de 5: de coach past je training aan.'),
      findsOneWidget,
    );
    await tap(tester, 'Verder');
    expect(at(), Routes.tourExample('coach'));

    await tap(tester, 'Stoppen');
    controller.lock();
    await settle(tester);
    controller.open(db);
    await settle(tester);
    await tap(tester, 'Laat maar');
    controller.lock();
    await settle(tester);
    controller.open(db);
    await settle(tester);
    expect(find.text('Verder met de rondleiding?'), findsNothing);
    await close(tester);
  });

  testWidgets('back stops the tour, and not the page', (tester) async {
    await had(null);
    await start(tester);
    await tap(tester, 'Start de rondleiding');
    expect(container.read(tourProvider), isNotNull);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(container.read(tourProvider), isNull);
    expect(at(), Routes.exercises);
    expect((await settings(tester)).tourRunning, isTrue);
    await close(tester);
  });

  testWidgets('a lock in the middle does not leave it hanging', (tester) async {
    await had(null);
    await start(tester);
    await tap(tester, 'Start de rondleiding');
    controller.lock();
    await settle(tester, 20);
    expect(find.text('Probeer het: tik op Borst'), findsNothing);
    controller.open(db);
    await settle(tester);
    expect(find.text('Verder met de rondleiding?'), findsOneWidget);
    await close(tester);
  });

  testWidgets('it waits for a workout to end', (tester) async {
    await had('1.91.0');
    final id = await db.workoutsDao.startWorkout(
      name: 'Push',
      defaultRestSeconds: 90,
    );
    await start(tester);
    expect(find.text('FitLog is vernieuwd'), findsNothing);
    expect((await settings(tester)).newsVersion, '1.91.0');

    await tester.runAsync(() => db.workoutsDao.deleteWorkout(id));
    final router = container.read(routerProvider);
    router.go(Routes.train);
    await settle(tester);
    expect(find.text('FitLog is vernieuwd'), findsNothing);
    router.go(Routes.dashboard);
    await settle(tester);
    expect(find.text('FitLog is vernieuwd'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a first start has no tour, nor a version without news', (
    tester,
  ) async {
    await db.settingsDao.updateSettings(
      AppSettingsTableCompanion(newsVersion: Value(kNews.first.version)),
    );
    await start(tester);
    expect(find.text('Start de rondleiding'), findsNothing);
    await close(tester);
  });

  testWidgets('nor a backup that was put back, whatever it knew', (
    tester,
  ) async {
    await had('1.83.1', before: '1.80.0', running: true);
    await db.settingsDao.noNews(kNews.first.version);
    await start(tester);
    expect(find.text('Start de rondleiding'), findsNothing);
    expect(find.text('Verder met de rondleiding?'), findsNothing);
    await close(tester);
  });

  testWidgets('a version with only small things says nothing', (tester) async {
    await had('1.0.0');
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    controller = _Scripted();
    container = ProviderContainer(
      overrides: [
        appControllerProvider.overrideWith(() => controller),
        screenTimesProvider.overrideWithValue(screen),
        newsVersionProvider.overrideWithValue('1.1.0'),
        newsProvider.overrideWithValue([
          NewsVersion('1.1.0', DateTime(2026), const [
            NewsItem(id: 'klein', title: 'Iets kleins'),
          ]),
        ]),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const FitLogApp()),
    );
    controller.open(db);
    await settle(tester);
    expect(find.text('Start de rondleiding'), findsNothing);
    final after = await settings(tester);
    expect((after.newsVersion, after.newsBefore), ('1.1.0', '1.0.0'));
    await close(tester);
  });

  testWidgets('what is switched on already is left out', (tester) async {
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(phoneSleepEnabled: Value(true)),
    );
    await had('1.91.0');
    await start(tester);
    expect(find.text('Start de rondleiding'), findsNothing);
    await close(tester);
  });

  testWidgets('a place that is not there: the card stays, without light', (
    tester,
  ) async {
    await had(kNews.first.version);
    await start(tester);
    container
        .read(tourProvider.notifier)
        .visit(
          const NewsItem(
            id: 'weg',
            title: 'Iets dat weg is',
            stop: NewsStop(
              route: Routes.exercises,
              spot: 'bestaat-niet',
              ring: 'bestaat-niet',
              text: 'Uitleg',
            ),
          ),
          back: () async {},
        );
    await settle(tester, 20);
    expect(find.text('Iets dat weg is'), findsOneWidget);
    await tap(tester, 'Klaar');
    expect(container.read(tourProvider), isNull);
    await close(tester);
  });

  testWidgets('on another page it keeps out of the way', (tester) async {
    await had('1.91.0');
    await start(tester);
    await tap(tester, 'Start de rondleiding');
    // The row in the light opens the page where it is switched on.
    await tester.tap(find.text('Vanzelf, met je gsm').hitTestable());
    await settle(tester);
    expect(at(), Routes.phoneSleep);
    expect(find.text('Klaar'), findsNothing);
    container.read(routerProvider).pop();
    await settle(tester);
    expect(find.text('Klaar').hitTestable(), findsOneWidget);
    await close(tester);
  });

  testWidgets('Wat is er nieuw: dots to the version you had', (tester) async {
    await had(kNews.first.version, before: '1.83.1');
    await start(tester, size: const Size(360, 3000));
    container.read(routerProvider).go(Routes.news);
    await settle(tester);
    expect(find.text('14 nieuw sinds je vorige versie'), findsOneWidget);
    expect(find.text('Hierboven is nieuw voor jou'), findsOneWidget);
    final line = tester.getTopLeft(find.text('Hierboven is nieuw voor jou'));
    expect(
      tester.getCenter(find.text('Hierboven is nieuw voor jou')).dx,
      closeTo(180, 1),
    );
    expect(tester.getTopLeft(find.text('1.85.0')).dy, lessThan(line.dy));
    expect(tester.getTopLeft(find.text('1.83.1')).dy, greaterThan(line.dy));

    // A row goes to its stop, and back to this page.
    await tap(tester, 'Oefeningen bewegen in 3D');
    expect(at(), Routes.exerciseDetail(kTourExerciseId));
    await tap(tester, 'Klaar');
    expect(at(), Routes.news);
    await tap(tester, 'Start de rondleiding');
    expect(find.text('Probeer het: tik op Borst'), findsOneWidget);
    await close(tester);
  });

  // Every stop there is: on a phone 360 dp wide, in the letters of the
  // drawing and in the largest.
  for (final item in newsAfter(null)) {
    if (!item.isBig) continue;
    for (final letters in [1.0, 1.4]) {
      testWidgets('${item.id} has its place, letters $letters', (tester) async {
        await had(kNews.first.version);
        await start(tester, letters: letters, still: letters > 1);
        container.read(tourProvider.notifier).visit(item, back: () async {});
        await settle(tester, 12);
        final stop = item.stop!;
        final spot = TourSpot.find(stop.spot);
        expect(
          spot,
          isNotNull,
          reason: 'no TourSpot "${stop.spot}" on ${stop.route}',
        );
        if (stop.ring case final ring?) {
          expect(TourSpot.find(ring), isNotNull, reason: 'no "$ring"');
        }
        final light = MatrixUtils.transformRect(
          spot!.box.getTransformTo(null),
          Offset.zero & spot.box.size,
        );
        expect(light.top, greaterThan(0), reason: '${item.id} $light');
        expect(light.top, lessThan(700), reason: '${item.id} $light');

        // The card is whole on the screen, and not over the light.
        final button = tester.getRect(find.text('Klaar').hitTestable().last);
        final title = tester.getRect(
          find.text(stop.title ?? item.title).hitTestable().last,
        );
        expect(button.bottom, lessThan(800));
        expect(title.top, greaterThan(0));
        final card = Rect.fromLTRB(0, title.top - 16, 360, button.bottom + 12);
        expect(
          card.overlaps(light),
          isFalse,
          reason: '${item.id}: $card over $light',
        );
        if (stop.attempt != null) {
          expect(find.text(stop.attempt!), findsOneWidget);
        }
        await close(tester);
      });
    }
  }

  testWidgets('in the largest letters of Android it can go on', (tester) async {
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(largeText: Value(true)),
    );
    await had(null);
    await start(tester, letters: 2, size: const Size(360, 640));
    await tap(tester, 'Start de rondleiding');
    for (var i = 0; i < 4; i++) {
      await tap(tester, 'Volgende');
    }
    await tap(tester, 'Klaar');
    await tap(tester, 'Aan de slag');
    await close(tester);
  });
}

Future<void> _exercise(AppDatabase db, String id, String name, String muscle) =>
    db
        .into(db.exercisesTable)
        .insert(
          ExercisesTableCompanion.insert(
            id: id,
            name: name,
            primaryMuscle: muscle,
            category: 'barbell',
            createdAt: 0,
          ),
        );

class _Scripted extends AppController {
  @override
  AppState build() => const AppLoading();

  void open(AppDatabase db) => state = AppReady(db: db, security: _none);

  @override
  Future<void> lock() async => state = const AppLocked(_pin);
}

const _none = SecurityStatus(
  initialised: true,
  mode: LockMode.none,
  biometricEnabled: false,
  hasRecoveryPhrase: true,
  consecutiveFailures: 0,
  lastFailureAt: null,
);

const _pin = SecurityStatus(
  initialised: true,
  mode: LockMode.pin,
  biometricEnabled: false,
  hasRecoveryPhrase: true,
  consecutiveFailures: 0,
  lastFailureAt: null,
);
