import 'dart:io';

import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/util/supplement_ticks.dart';
import 'package:fitlog/features/dashboard/domain/home_layout.dart';
import 'package:fitlog/features/dashboard/presentation/dashboard_screen.dart';
import 'package:fitlog/features/dashboard/presentation/today_providers.dart';
import 'package:fitlog/features/routines/presentation/routine_providers.dart';
import 'package:fitlog/features/supplements/data/supplement_reminders.dart';
import 'package:fitlog/features/supplements/domain/reminder_plan.dart';
import 'package:fitlog/features/supplements/presentation/supplement_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// The Supplementen block on Start, and the question whether it goes there
/// when you add your first supplement (DECISIONS 318).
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
    withFood: 'any',
    moments: const [
      SupplementMomentDraft(kind: 'time', minuteOfDay: 480, amount: 5),
      SupplementMomentDraft(kind: 'time', minuteOfDay: 1260, amount: 5),
    ],
    now: DateTime.now().subtract(const Duration(days: 3)),
  );

  Future<void> pump(
    WidgetTester tester, {
    HomeLayout? layout,
    double scale = 1.0,
    bool largeText = false,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        if (layout != null) homeLayoutProvider.overrideWithValue(layout),
        scheduledRoutinesProvider.overrideWith((ref) => Stream.value([])),
        favouriteRoutinesProvider.overrideWith((ref) => Stream.value([])),
        suggestedRoutineProvider.overrideWith((ref) => Stream.value(null)),
        supplementRemindersProvider.overrideWith(
          (ref) => SupplementReminders(
            db: db,
            notices: _Quiet(),
            ticks: () async => PendingSupplementTicks(
              File('${Directory.systemTemp.path}/fitlog-block-ticks.json'),
            ),
            hasPin: () async => false,
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      wrapWithContainer(
        container!,
        const DashboardScreen(),
        largeText: largeText,
      ),
    );
    await tester.pumpAndSettle();
  }

  test('a layout that never heard of it does not show it', () {
    expect(defaultHomeLayout().shows(HomeBlock.supplements), isFalse);
    expect(
      parseHomeLayout(encodeHomeLayout(defaultHomeLayout()))
          .shows(HomeBlock.supplements),
      isFalse,
    );
  });

  testWidgets('one row: how far you are, and the next hour', (tester) async {
    await tester.runAsync(creatine);
    await pump(
      tester,
      layout: const HomeLayout({HomeBlock.supplements: HomeSpot(0, 0, 4, 1)}),
    );
    expect(find.textContaining('Supplementen · 0 van 2'), findsOneWidget);
  });

  testWidgets('a small block takes the next hour with one tap', (tester) async {
    late final String id;
    await tester.runAsync(() async => id = await creatine());
    await pump(
      tester,
      layout: const HomeLayout({HomeBlock.supplements: HomeSpot(0, 0, 2, 3)}),
    );
    expect(find.text('0 van 2'), findsOneWidget);
    expect(find.text('Volgende 08:00'), findsOneWidget);

    await tester.tap(find.text('08:00 genomen'));
    await tester.pumpAndSettle();
    expect(find.text('1 van 2'), findsOneWidget);
    expect(find.text('Volgende 21:00'), findsOneWidget);
    final taken = await tester.runAsync(
      () => db.supplementsDao.intakes(from: 0, to: 99999999),
    );
    expect(taken!.single.supplementId, id);
  });

  testWidgets('a wide block of two rows sums up, with the button beside', (
    tester,
  ) async {
    await tester.runAsync(creatine);
    await pump(
      tester,
      layout: const HomeLayout({HomeBlock.supplements: HomeSpot(0, 0, 4, 2)}),
    );
    expect(find.text('0 van 2'), findsOneWidget);
    expect(find.text('08:00 genomen'), findsOneWidget);
    expect(find.text('Ochtend · 08:00'), findsNothing);
  });

  testWidgets('a wide block lists the doses, to tick off', (tester) async {
    await tester.runAsync(creatine);
    await pump(
      tester,
      layout: const HomeLayout({HomeBlock.supplements: HomeSpot(0, 0, 4, 4)}),
    );
    expect(find.text('SUPPLEMENTEN · 0 VAN 2'), findsOneWidget);
    expect(find.text('Ochtend · 08:00'), findsOneWidget);
    expect(find.byTooltip('Creatine: genomen'), findsWidgets);
  });

  testWidgets('without supplements it invites you to add one', (tester) async {
    await pump(
      tester,
      layout: const HomeLayout({HomeBlock.supplements: HomeSpot(0, 0, 4, 2)}),
    );
    expect(find.textContaining('Tik om er een toe te voegen'), findsOneWidget);
  });

  testWidgets('your first supplement asks whether it goes on Start', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('Ook op Start?'), findsNothing);

    await tester.runAsync(creatine);
    await tester.pumpAndSettle();
    expect(find.text('Ook op Start?'), findsOneWidget);

    await tester.tap(find.text('Op Start zetten'));
    await tester.pumpAndSettle();
    final stored = await tester.runAsync(() => db.settingsDao.getSettings());
    expect(
      parseHomeLayout(stored!.homeLayout).shows(HomeBlock.supplements),
      isTrue,
    );
  });

  for (final (scale, large) in [(1.4, false), (2.0, true)]) {
    for (final (w, h) in [(4, 1), (2, 2), (2, 3), (4, 2), (4, 4)]) {
      testWidgets('it fits $w by $h at text $scale', (tester) async {
        await tester.runAsync(creatine);
        await pump(
          tester,
          layout: HomeLayout({HomeBlock.supplements: HomeSpot(0, 0, w, h)}),
          scale: scale,
          largeText: large,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }
}

class _Quiet implements SupplementNotices {
  @override
  Future<void> cancelPlanned({bool Function(int id)? settled}) async {}

  @override
  Future<void> plan(PlannedReminder reminder, {required bool pin}) async {}

  @override
  Future<void> lowStock({
    required int id,
    required String title,
    required String body,
  }) async {}
}
