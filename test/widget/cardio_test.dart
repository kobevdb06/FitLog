import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/calc/cardio.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/core/widgets/line_icon.dart';
import 'package:fitlog/features/cardio/presentation/cardio_end_screen.dart';
import 'package:fitlog/features/cardio/presentation/cardio_icons.dart';
import 'package:fitlog/features/cardio/presentation/cardio_result_screens.dart';
import 'package:fitlog/features/cardio/presentation/cardio_session_screen.dart';
import 'package:fitlog/features/cardio/presentation/cardio_setup_screen.dart';
import 'package:fitlog/features/cardio/presentation/cardio_start_screen.dart';
import 'package:fitlog/features/cardio/presentation/cardio_view.dart';
import 'package:fitlog/features/history/presentation/history_screen.dart';
import 'package:fitlog/routing/routes.dart';
import 'package:fitlog/core/widgets/number_columns.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'helpers.dart';

/// Cardio, from choosing the machines to the summary (DECISIONS 384), on a
/// narrow phone with large text: nothing may run off the screen.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<GoRouter> pump(WidgetTester tester, {String at = '/'}) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    String id(GoRouterState s) => s.pathParameters['id']!;
    final router = GoRouter(
      initialLocation: at,
      routes: [
        for (final path in ['/', Routes.dashboard, Routes.train])
          GoRoute(
            path: path,
            builder: (_, _) => const Scaffold(body: CardioView()),
          ),
        GoRoute(path: Routes.history, builder: (_, _) => const HistoryScreen()),
        GoRoute(
          path: Routes.cardioSetup,
          builder: (_, _) => const CardioSetupScreen(),
        ),
        GoRoute(
          path: '/cardio/toestel/:id',
          builder: (_, s) => CardioMachineScreen(machineId: id(s)),
        ),
        GoRoute(
          path: '/cardio/toestel/:id/aanpassen',
          builder: (_, s) => CardioMachineEditScreen(machineId: id(s)),
        ),
        GoRoute(
          path: '/cardio/toestel/:id/start',
          builder: (_, s) => CardioStartScreen(machineId: id(s)),
        ),
        GoRoute(
          path: Routes.cardioRunning,
          builder: (_, _) => const CardioSessionScreen(),
        ),
        GoRoute(
          path: Routes.cardioCourse,
          builder: (_, _) => const CardioCourseScreen(),
        ),
        GoRoute(
          path: Routes.cardioEnd,
          builder: (_, _) => const CardioEndScreen(),
        ),
        GoRoute(
          path: '/cardio/sessie/:id',
          builder: (_, s) => CardioDetailScreen(sessionId: id(s)),
        ),
        GoRoute(
          path: '/cardio/sessie/:id/samenvatting',
          builder: (_, s) => CardioSummaryScreen(sessionId: id(s)),
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 780),
            textScaler: TextScaler.linear(1.4),
          ),
          child: MaterialApp.router(
            theme: AppTheme.dark,
            locale: const Locale('nl'),
            supportedLocales: const [Locale('nl')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            routerConfig: router,
          ),
        ),
      ),
    );
    await settleAll(tester);
    return router;
  }

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await settleAll(tester);
    await tester.tap(what);
    await settleAll(tester);
  }

  Future<CardioMachine> treadmill() async {
    const kind = CardioMachineKind.treadmill;
    final id = await db.cardioDao.saveMachine(
      kind: kind,
      name: kind.label,
      values: [for (final p in kind.presets) CardioValueDraft.preset(p)],
    );
    return (await db.cardioDao.machine(id))!;
  }

  Future<void> done(
    CardioMachine m,
    DateTime at,
    int minutes,
    double km,
  ) async {
    final id = await db.cardioDao.start(
      machineId: m.id,
      starts: {
        for (final v in m.during) v.id: v.what == CardioRole.speed ? 9.5 : 1,
      },
      now: at,
    );
    await db.cardioDao.finish(id, {
      for (final v in m.atEnd) v.id: v.what == CardioRole.distance ? km : 372,
    }, now: at.add(Duration(minutes: minutes)));
  }

  test('elk icoon is te tekenen, binnen zijn vierkant', () {
    for (final icon in CardioIcons.values) {
      // Along the line itself: the bounds of an arc take in the points that
      // steer it.
      final points = [
        for (final part in strokePath(icon.data).computeMetrics())
          for (var at = 0.0; at <= part.length; at += part.length / 40)
            part.getTangentForOffset(at)!.position,
      ];
      var box = points.first & Size.zero;
      for (final p in points) {
        box = box.expandToInclude(p & Size.zero);
      }
      expect(box.isEmpty, isFalse, reason: icon.name);
      expect(
        const Rect.fromLTRB(0, 0, 24, 24).contains(box.topLeft) &&
            const Rect.fromLTRB(0, 0, 24.01, 24.01).contains(box.bottomRight),
        isTrue,
        reason: '${icon.name}: $box',
      );
    }
    for (final kind in CardioMachineKind.values) {
      for (final preset in kind.presets) {
        expect(CardioIcons.fromWire(preset.icon).wire, preset.icon);
      }
    }
  });

  testWidgets('de eerste keer: toestellen kiezen en zeggen wat ze tonen', (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, find.text('Toestellen kiezen'));
    await tap(tester, find.text('Loopband'));
    await tap(tester, find.text('Fiets'));
    await tap(tester, find.text('Verder met 2 toestellen'));

    expect(find.text('Verander je onderweg'), findsOneWidget);
    await tap(tester, find.text('Eigen waarde'));
    await tester.enterText(find.byType(TextField).first, 'Gewichtsvest');
    await tester.enterText(find.byType(TextField).last, 'kg');
    await tap(tester, find.text('Icoon'));
    await tap(tester, find.bySemanticsLabel('Gewicht'));
    await tap(tester, find.text('Klaar'));
    await tap(tester, find.text('Toevoegen'));
    expect(find.textContaining('Gewichtsvest'), findsOneWidget);
    await tap(tester, find.text('Volgende: Fiets'));
    await tap(tester, find.text('Opslaan'));

    expect(find.text('Jouw toestellen'), findsOneWidget);
    final machines = await db.cardioDao.machines();
    expect(machines.map((m) => m.name), ['Loopband', 'Fiets']);
    final own = machines.first.values.last;
    expect(
      (own.name, own.unit, own.icon, own.isDuring),
      ('Gewichtsvest', 'kg', 'weight', true),
    );
  });

  testWidgets('een sessie: starten, een stand veranderen, stoppen en '
      'bewaren', (tester) async {
    final m = await treadmill();
    await done(m, DateTime.now().subtract(const Duration(days: 2)), 30, 0.01);
    final router = await pump(tester);
    expect(find.text('30\u00a0min, 0,01\u00a0km'), findsOneWidget);

    router.push(Routes.cardioStart(m.id)).ignore();
    await settleAll(tester);
    // The settings of last time stand ready.
    expect(find.text('9,5'), findsOneWidget);
    await tap(tester, find.text('Afstand'));
    expect(find.textContaining('op 9,5 km/u'), findsOneWidget);
    await tap(tester, find.text('Tijd'));
    await tap(tester, find.text('Start'));

    expect(find.text('van 30 minuten'), findsOneWidget);
    await tap(tester, find.bySemanticsLabel('Snelheid hoger'));
    expect(find.textContaining('9,6'), findsWidgets);
    await tap(tester, find.text('Pauze'));
    expect(find.text('Gepauzeerd'), findsOneWidget);
    await tap(tester, find.text('Verder'));
    await tap(tester, find.text('Stop'));

    expect(find.text('Einde'), findsOneWidget);
    expect(find.text('Wat staat er op het scherm?'), findsOneWidget);
    // It stands still from the moment you stopped.
    expect((await db.cardioDao.runningRow())!.pausedAt, isNotNull);
    await tap(tester, find.byType(CardioField).first);
    // After two seconds there is an estimate in it already, and digits go
    // on behind that.
    await tap(tester, find.byTooltip('Leegmaken').last);
    for (final digit in ['5', '2']) {
      await tester.tap(find.widgetWithText(InkWell, digit).last);
      await tester.pump();
    }
    await tap(tester, find.byIcon(Icons.check).last);
    await tap(tester, find.text('Opslaan'));

    expect(find.text('Je verste op de loopband'), findsOneWidget);
    expect(find.text('52,00 km'), findsWidgets);
    expect(find.text('Hoe zwaar was het?'), findsOneWidget);
    expect(await db.cardioDao.runningRow(), isNull);
    await tap(tester, find.text('Klaar'));
    expect(find.text('Jouw toestellen'), findsOneWidget);
  });

  testWidgets('terugkijken: per toestel en per sessie', (tester) async {
    final m = await treadmill();
    final now = DateTime.now();
    await done(m, now.subtract(const Duration(days: 9)), 30, 4.8);
    await done(m, now.subtract(const Duration(days: 2)), 32, 5.2);
    await pump(tester, at: Routes.cardioMachine(m.id));
    expect(find.text('Eerdere keren'), findsOneWidget);
    // The dates may lie on both sides of the first of the month.
    final rows = tester.widgetList<ColumnNumbers>(find.byType(ColumnNumbers));
    expect(rows.map((r) => r.values), [
      ['5,20', '32:00', '372'],
      ['4,80', '30:00', '372'],
    ]);
    expect(rows.map((r) => r.best), [0, null]);
    expect(rows.first.said, endsWith('5,20 km, 32:00, 372 kcal, je verste'));
    for (final (name, value) in [('Km', '4,80'), ('Tijd', '30:00')]) {
      expect(
        tester.getCenter(find.text(value)).dx,
        closeTo(tester.getCenter(find.text(name)).dx, 0.5),
      );
    }
    await tap(tester, find.text('5,20').last);
    expect(find.text('Je verste op de loopband'), findsOneWidget);
    expect(find.text('Gemiddeld 9,5 km/u'), findsOneWidget);
    expect(find.text('6:09'), findsOneWidget);
  });

  testWidgets('eerdere keren: één keer heeft geen verste, en het past met '
      'grote letters', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final m = await treadmill();
    await done(m, DateTime.now().subtract(const Duration(days: 2)), 92, 15.2);
    await pump(tester, at: Routes.cardioMachine(m.id));
    expect(tester.takeException(), isNull);
    final row = tester.widget<ColumnNumbers>(find.byType(ColumnNumbers));
    expect(row.values, ['15,20', '1:32:00', '372']);
    expect(row.best, isNull);
  });

  testWidgets('geschiedenis toont een sessie tussen de workouts', (
    tester,
  ) async {
    final m = await treadmill();
    final now = DateTime.now();
    await done(m, now.subtract(const Duration(minutes: 90)), 32, 5.2);
    await pump(tester, at: Routes.history);
    expect(find.textContaining('5,20'), findsOneWidget);
    expect(tester.getSize(find.text('Loopband')).height, greaterThan(10));
    await tap(tester, find.text('Loopband'));
    expect(find.text('Gemiddeld 9,5 km/u'), findsOneWidget);
  });

  testWidgets('het verloop leest af waar je vinger is', (tester) async {
    final m = await treadmill();
    final speed = m.during.first;
    final id = await db.cardioDao.start(
      machineId: m.id,
      starts: {speed.id: 9},
      now: DateTime.now().subtract(const Duration(minutes: 20)),
    );
    await db.cardioDao.changeValue(id, speed.id, (_) => 11);
    await db.cardioDao.changeValue(
      id,
      speed.id,
      (_) => 12,
      now: DateTime.now().subtract(const Duration(minutes: 5)),
    );
    await pump(tester, at: Routes.cardioCourse);
    expect(find.textContaining('12 km/u'), findsOneWidget);
    await tester.tapAt(const Offset(60, 330));
    await settleAll(tester);
    expect(find.text('9 km/u'), findsOneWidget);
  });
}
