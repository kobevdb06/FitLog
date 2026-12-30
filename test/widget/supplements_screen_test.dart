import 'dart:io';

import 'package:fitlog/app.dart';
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/core/util/supplement_ticks.dart';
import 'package:fitlog/features/supplements/data/supplement_reminders.dart';
import 'package:fitlog/features/supplements/domain/reminder_plan.dart';
import 'package:fitlog/features/workout/presentation/after_workout_food.dart';
import 'package:fitlog/features/supplements/presentation/supplement_detail_screen.dart';
import 'package:fitlog/features/supplements/presentation/supplement_edit_screen.dart';
import 'package:fitlog/features/supplements/presentation/supplement_providers.dart';
import 'package:fitlog/features/supplements/presentation/supplements_screen.dart';
import 'package:fitlog/routing/routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'helpers.dart';

/// The Supplementen screens: adding one, ticking it off, and following it
/// up - also on a narrow phone with large text (DECISIONS 314-316).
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

  Future<String> creatine() => db.supplementsDao.save(
    name: 'Creatine',
    unit: 'g',
    withFood: 'food',
    stock: 115,
    moments: const [
      SupplementMomentDraft(kind: 'time', minuteOfDay: 480, amount: 5),
    ],
    now: DateTime.now().subtract(const Duration(days: 40)),
  );

  Future<void> pump(
    WidgetTester tester, {
    String at = Routes.supplements,
    double scale = 1.0,
    bool largeText = false,
  }) async {
    // A phone of 360 dp, like the owner's with its display made larger.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        supplementRemindersProvider.overrideWith(
          (ref) => SupplementReminders(
            db: db,
            notices: _Quiet(),
            ticks: () async => PendingSupplementTicks(
              File('${Directory.systemTemp.path}/fitlog-no-ticks.json'),
            ),
            hasPin: () async => false,
          ),
        ),
      ],
    );
    final router = GoRouter(
      initialLocation: at,
      routes: [
        GoRoute(
          path: Routes.supplements,
          builder: (context, state) => const SupplementsScreen(),
          routes: [
            GoRoute(
              path: 'nieuw',
              builder: (context, state) => const SupplementEditScreen(),
            ),
            GoRoute(
              path: ':id',
              builder: (context, state) => SupplementDetailScreen(
                supplementId: state.pathParameters['id']!,
              ),
              routes: [
                GoRoute(
                  path: 'bewerken',
                  builder: (context, state) => SupplementEditScreen(
                    supplementId: state.pathParameters['id'],
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container!,
        child: MaterialApp.router(
          routerConfig: router,
          builder: (context, child) =>
              appBuilder(context, child, largeText: largeText),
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

  testWidgets('without supplements it invites you to add one', (tester) async {
    await pump(tester);

    expect(find.text('Houd je supplementen bij'), findsOneWidget);
    await tester.tap(find.text('Supplement toevoegen'));
    await tester.pumpAndSettle();
    expect(find.text('Supplement'), findsOneWidget);
  });

  testWidgets('adding one: a name, a dose, and every day at eight', (
    tester,
  ) async {
    await pump(tester, at: Routes.supplementNew);

    await tester.tap(find.widgetWithText(ActionChip, 'Creatine'));
    await tester.pumpAndSettle();
    expect(find.byType(ActionChip), findsNothing, reason: 'it has a name');
    expect(find.text('Elke dag'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Dosis'), '5');
    await tester.pumpAndSettle();
    expect(find.text('08:00'), findsOneWidget);
    expect(find.text('5 g'), findsOneWidget);

    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();

    final saved = await db.supplementsDao.supplements();
    expect(saved.single.name, 'Creatine');
    final moment = (await db.supplementsDao.moments()).single;
    expect(moment.minuteOfDay, 480);
    expect(moment.amount, 5);
    expect(moment.weekdays, 0x7F);
    // On to the new one's own page.
    expect(find.text('5 g, elke dag om 08:00'), findsOneWidget);
  });

  testWidgets('a moment has a sheet of its own', (tester) async {
    await pump(tester, at: Routes.supplementNew);
    await tester.enterText(find.widgetWithText(TextField, 'Naam'), 'Zink');
    await tester.enterText(find.widgetWithText(TextField, 'Dosis'), '1');
    await tester.pumpAndSettle();

    // The only one stays.
    await tester.tap(find.text('08:00'));
    await tester.pumpAndSettle();
    expect(find.text('Moment verwijderen'), findsNothing);
    await tester.tap(find.text('Klaar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Moment toevoegen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Op een vast uur'));
    await tester.pumpAndSettle();
    expect(find.text('Welke dagen?'), findsOneWidget);
    await tester.tap(find.text('Uur'), warnIfMissed: false);
    await tester.pumpAndSettle();
    await typeOnPad(tester, '2130');
    await tester.tap(find.text('Hoeveel'), warnIfMissed: false);
    await tester.pumpAndSettle();
    await typeOnPad(tester, '2');
    await tester.tap(find.text('za'));
    await tester.tap(find.text('zo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Klaar'));
    await tester.pumpAndSettle();
    expect(find.text('21:30'), findsOneWidget);
    expect(find.text('Ma, di, wo, do, vr'), findsOneWidget);

    await tester.tap(find.text('Moment toevoegen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Na je workout'));
    await tester.pumpAndSettle();
    expect(find.text('Op trainingsdagen'), findsOneWidget);
    await tester.tap(find.text('08:00'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Moment verwijderen'));
    await tester.pumpAndSettle();
    expect(find.text('08:00'), findsNothing);

    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();
    final moments = await db.supplementsDao.moments();
    expect(moments, hasLength(2));
    final late = moments.firstWhere((m) => m.kind == 'time');
    expect(late.minuteOfDay, 21 * 60 + 30);
    expect(late.amount, 2);
    expect(late.weekdays, 0x1F);
    expect(moments.firstWhere((m) => m.kind != 'time').amount, 1);
  });

  testWidgets('Bijgekocht takes the new stock on the pad', (tester) async {
    final id = await creatine();
    await pump(tester, at: Routes.supplementDetail(id));
    await tester.ensureVisible(find.text('Bijgekocht'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bijgekocht'));
    await tester.pumpAndSettle();
    expect(find.text('Hoeveel heb je nu?'), findsOneWidget);
    await typeOnPad(tester, '300');
    final row = (await db.supplementsDao.supplements()).single;
    expect(row.stock, 300);
  });

  testWidgets('without a name or a dose it says what is missing', (
    tester,
  ) async {
    await pump(tester, at: Routes.supplementNew);

    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();
    expect(find.text('Geef het een naam'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Naam'), 'Zink');
    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();
    expect(find.text('Een getal boven nul'), findsOneWidget);
    expect(await db.supplementsDao.supplements(), isEmpty);
  });

  testWidgets('a tap on the circle takes today\'s dose, and the stock goes '
      'down', (tester) async {
    final id = await creatine();
    await pump(tester);

    expect(find.text('Vandaag, 0 van 1'), findsOneWidget);
    expect(find.text('Ochtend, 08:00, bij het eten'), findsOneWidget);

    await tester.tap(find.byTooltip('Creatine: genomen'));
    await tester.pumpAndSettle();

    expect(find.text('Vandaag, 1 van 1'), findsOneWidget);
    expect(find.textContaining('genomen om'), findsOneWidget);
    expect((await db.supplementsDao.byId(id))!.stock, 110);

    // And again: not taken after all.
    await tester.tap(find.byTooltip('Creatine: niet genomen'));
    await tester.pumpAndSettle();
    expect(find.text('Vandaag, 0 van 1'), findsOneWidget);
    expect((await db.supplementsDao.byId(id))!.stock, 115);
  });

  testWidgets('its page shows the thirty days and how long the stock lasts', (
    tester,
  ) async {
    final id = await creatine();
    await pump(tester, at: Routes.supplementDetail(id));

    expect(find.text('Laatste 30 dagen'), findsOneWidget);
    expect(find.text('Nog 115 g, 23 dagen'), findsOneWidget);
    expect(find.textContaining('niet genomen'), findsWidgets);
    expect(find.text('Bijgekocht'), findsOneWidget);
  });

  group('after a workout', () {
    Future<void> pumpSummaryPart(
      WidgetTester tester,
      DateTime startedAt,
    ) async {
      container = ProviderContainer(
        overrides: [databaseProvider.overrideWithValue(db)],
      );
      await tester.pumpWidget(
        wrapWithContainer(
          container!,
          Scaffold(
            body: ListView(
              children: [
                AfterWorkoutFood(
                  startedAt: startedAt.millisecondsSinceEpoch,
                  endedAt: startedAt.millisecondsSinceEpoch,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('the summary of a workout today lists what you take after '
        'one', (tester) async {
      await tester.runAsync(() async {
        await db.supplementsDao.save(
          name: 'Eiwitshake',
          unit: 'scoop',
          withFood: 'any',
          moments: const [
            SupplementMomentDraft(kind: 'after_workout', amount: 1),
          ],
          now: DateTime.now().subtract(const Duration(days: 3)),
        );
        await db.workoutsDao.startWorkout(
          name: 'Push A',
          defaultRestSeconds: 90,
        );
      });
      await pumpSummaryPart(tester, DateTime.now());

      expect(find.text('Supplementen'), findsOneWidget);
      expect(find.text('Eiwitshake'), findsOneWidget);
      expect(find.text('1 schep'), findsOneWidget);
    });

    testWidgets('and the summary of an older workout does not', (tester) async {
      await tester.runAsync(() async {
        await db.supplementsDao.save(
          name: 'Eiwitshake',
          unit: 'scoop',
          withFood: 'any',
          moments: const [
            SupplementMomentDraft(kind: 'after_workout', amount: 1),
          ],
        );
      });
      await pumpSummaryPart(
        tester,
        DateTime.now().subtract(const Duration(days: 3)),
      );

      expect(find.text('Supplementen'), findsNothing);
    });
  });

  for (final (scale, large) in [(1.4, false), (2.0, true)]) {
    for (final (name, route) in [
      ('the list', (String id) => Routes.supplements),
      ('a new one', (String id) => Routes.supplementNew),
      ('its page', Routes.supplementDetail),
      ('changing it', Routes.supplementEdit),
    ]) {
      testWidgets('$name fits a phone of 360 dp at text $scale', (
        tester,
      ) async {
        // Outside the test's own clock: a second write waits on a timer.
        late final String id;
        await tester.runAsync(() async {
          id = await creatine();
          await db.supplementsDao.save(
            name: 'Magnesiumbisglycinaat met vitamine B6',
            unit: 'capsule',
            withFood: 'empty',
            moments: const [
              SupplementMomentDraft(
                kind: 'time',
                minuteOfDay: 1260,
                amount: 2,
                weekdays: 0x15,
              ),
              SupplementMomentDraft(kind: 'after_workout', amount: 1),
            ],
          );
        });

        await pump(tester, at: route(id), scale: scale, largeText: large);
        expect(tester.takeException(), isNull);
      });
    }
  }
}

class _Quiet implements SupplementNotices {
  @override
  Future<void> cancelPlanned({
    bool Function(int id)? settled,
    bool Function(int id)? keepSnoozed,
  }) async {}

  @override
  Future<void> plan(PlannedReminder reminder, {required bool pin}) async {}

  @override
  Future<void> lowStock({
    required int id,
    required String title,
    required String body,
  }) async {}
}
