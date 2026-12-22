import 'dart:async';

import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/features/workout/presentation/workout_providers.dart';
import 'package:fitlog/routing/app_shell.dart';
import 'package:fitlog/routing/pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'helpers.dart';

/// The blue bar that says a session is running.
///
/// Starting one pushes its own screen up over the shell, and the bar used to
/// appear underneath at that very moment: you saw it flash into the strip the
/// rising page had not covered yet. Ending one has to be the other way round.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late ProviderContainer container;
  late WorkoutController controller;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    controller = container.read(workoutControllerProvider);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  /// The shell on its own, with a throwaway branch, so the bar can be watched
  /// without the whole app around it.
  Future<void> pumpShell(
    WidgetTester tester, {
    Widget page = const SizedBox.shrink(),
  }) async {
    final router = GoRouter(
      initialLocation: '/een',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => AppShell(shell: shell),
          branches: [
            for (final path in ['/een', '/twee', '/drie', '/vier'])
              StatefulShellBranch(
                routes: [
                  GoRoute(path: path, builder: (context, state) => page),
                ],
              ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  final bar = find.text('Losse workout');

  testWidgets('no session, no bar', (tester) async {
    await pumpShell(tester);
    expect(bar, findsNothing);
  });

  testWidgets('starting one does not show it straight away', (tester) async {
    await pumpShell(tester);

    await controller.startEmpty(name: 'Losse workout');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // The session's own screen is still on its way up; the bar must not be
    // seen arriving in the strip it has not covered yet.
    expect(bar, findsNothing);
  });

  testWidgets('it is there once that screen is up', (tester) async {
    await pumpShell(tester);

    await controller.startEmpty(name: 'Losse workout');
    await tester.pump();
    await tester.pump(kSheetRise * 2 + const Duration(milliseconds: 50));

    expect(bar, findsOneWidget);
  });

  testWidgets('ending one takes it away at once', (tester) async {
    await pumpShell(tester);
    final id = await controller.startEmpty(name: 'Losse workout');
    await tester.pump();
    await tester.pump(kSheetRise * 2 + const Duration(milliseconds: 50));
    expect(bar, findsOneWidget);

    await controller.cancel(id);
    await tester.pump();

    // Gone before the page sinks away, so what it uncovers is already right.
    expect(bar, findsNothing);
  });

  testWidgets('a session thrown away during the wait never shows a bar', (
    tester,
  ) async {
    await pumpShell(tester);

    final id = await controller.startEmpty(name: 'Losse workout');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await controller.cancel(id);
    await tester.pump();

    // Long past when the arrival would have fired.
    await tester.pump(kSheetRise * 2);
    expect(bar, findsNothing);
  });

  testWidgets('opening on a session already running shows it at once', (
    tester,
  ) async {
    await controller.startEmpty(name: 'Losse workout');

    await pumpShell(tester);

    // Nothing to hide behind here: you did not just start it.
    expect(bar, findsOneWidget);
  });

  group('a tab stands still while a page moves over it (DECISIONS 364)', () {
    late int builds;
    late GoRouter router;

    Future<void> pumpApp(WidgetTester tester) async {
      builds = 0;
      router = GoRouter(
        initialLocation: '/een',
        routes: [
          GoRoute(
            path: '/boven',
            pageBuilder: (context, state) =>
                risingPage(const Scaffold(body: Text('boven'))),
          ),
          StatefulShellRoute.indexedStack(
            builder: (context, state, shell) => AppShell(shell: shell),
            branches: [
              for (final path in ['/een', '/twee', '/drie', '/vier'])
                StatefulShellBranch(
                  routes: [
                    GoRoute(
                      path: path,
                      builder: (context, state) => Consumer(
                        builder: (context, ref, _) {
                          builds++;
                          final on = ref.watch(activeWorkoutProvider).value;
                          return Text(on == null ? 'niets' : 'loopt');
                        },
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('while it sinks away, and up to date right after', (
      tester,
    ) async {
      final id = await controller.startEmpty(name: 'Losse workout');
      await pumpApp(tester);
      expect(find.text('loopt'), findsOneWidget);
      unawaited(router.push('/boven'));
      await tester.pumpAndSettle();

      builds = 0;
      router.pop();
      await controller.cancel(id);
      await tester.pump();
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 30));
      }
      expect(find.text('boven'), findsOneWidget, reason: 'still moving');
      expect(builds, 0);

      await tester.pumpAndSettle();
      expect(find.text('niets'), findsOneWidget);
    });

    testWidgets('while it rises', (tester) async {
      await pumpApp(tester);
      builds = 0;
      unawaited(router.push('/boven'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      await controller.startEmpty(name: 'Losse workout');
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 30));
      }
      expect(builds, 0);

      await tester.pumpAndSettle();
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('loopt'), findsOneWidget);
    });
  });

  group('de pagina loopt door achter de balk (DECISIONS 362)', () {
    const page = Key('pagina');
    late double under;
    final body = Builder(
      builder: (context) {
        under = MediaQuery.paddingOf(context).bottom;
        return const SizedBox.expand(key: page);
      },
    );

    testWidgets('tot aan het menu, en weet hoe hoog de balk is', (
      tester,
    ) async {
      await controller.startEmpty(name: 'Losse workout');
      await pumpShell(tester, page: body);

      final menu = tester.getTopLeft(find.byType(NavigationBar)).dy;
      final end = tester.getBottomLeft(find.byKey(page)).dy;
      expect(end, menu - 1, reason: 'the line above the menu');
      final pill = tester.getRect(
        find.ancestor(of: bar, matching: find.byType(InkWell)),
      );
      expect(pill.top, greaterThan(end - under));
      expect(pill.bottom, lessThan(end));
    });

    testWidgets('zonder training is er onderaan niets vrij te houden', (
      tester,
    ) async {
      await pumpShell(tester, page: body);
      final menu = tester.getTopLeft(find.byType(NavigationBar)).dy;
      expect(tester.getBottomLeft(find.byKey(page)).dy, menu - 1);
      expect(under, 0);
    });

    testWidgets('de tabbladen veranderen niet terwijl een pagina schuift', (
      tester,
    ) async {
      await pumpShell(tester, page: body);
      final id = await controller.startEmpty(name: 'Losse workout');
      await tester.pump();
      await tester.pump(kSheetRise + const Duration(milliseconds: 50));
      expect(under, 0, reason: 'the page has only just landed');
      await tester.pump(kSheetRise);
      expect(under, greaterThan(0));

      // Ending it: the bar is gone at once, its room only after the slide.
      final room = under;
      await controller.cancel(id);
      await tester.pump();
      expect(bar, findsNothing);
      expect(under, room);
      await tester.pump(kSheetRise * 2);
      await tester.pump();
      expect(under, 0);
    });

    testWidgets('ook boven de balk die Android tekent', (tester) async {
      tester.view.padding = const FakeViewPadding(bottom: 72);
      tester.view.viewPadding = const FakeViewPadding(bottom: 72);
      addTearDown(tester.view.reset);
      await pumpShell(tester, page: body);
      final menu = tester.getTopLeft(find.byType(NavigationBar)).dy;
      expect(tester.getBottomLeft(find.byKey(page)).dy, menu - 1);
      expect(under, 0);
    });
  });
}
