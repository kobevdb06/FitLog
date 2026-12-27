import 'package:fitlog/routing/open_workout.dart';
import 'package:fitlog/routing/routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// A tap on a notification opens its page once (DECISIONS 389).
void main() {
  Future<GoRouter> pump(WidgetTester tester) async {
    GoRoute page(String path) => GoRoute(
      path: path,
      builder: (_, state) => Scaffold(body: Text('${state.uri}')),
    );
    final router = GoRouter(
      initialLocation: Routes.dashboard,
      routes: [
        page(Routes.dashboard),
        page(Routes.cardioRunning),
        page(Routes.cardioEnd),
        page(Routes.weekReview),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    return router;
  }

  int pages(GoRouter router) =>
      router.routerDelegate.currentConfiguration.matches.length;

  testWidgets('not a second time over itself', (tester) async {
    final router = await pump(tester);
    openFromNotification(router, Routes.cardioRunning);
    await tester.pumpAndSettle();
    expect(pages(router), 2);

    openFromNotification(router, Routes.cardioRunning);
    await tester.pumpAndSettle();
    expect(pages(router), 2);
  });

  testWidgets('cardio being closed stays on its last page', (tester) async {
    final router = await pump(tester);
    router.push(Routes.cardioRunning);
    await tester.pumpAndSettle();
    router.push(Routes.cardioEnd);
    await tester.pumpAndSettle();

    openFromNotification(router, Routes.cardioRunning);
    await tester.pumpAndSettle();
    expect(pages(router), 3);
    expect(find.text(Routes.cardioEnd), findsOneWidget);
  });

  testWidgets('Stop opens Einde over the session, once', (tester) async {
    final router = await pump(tester);
    openCardioEnd(router);
    await tester.pumpAndSettle();
    expect(pages(router), 3);
    expect(openPath(router), Routes.cardioEnd);

    openCardioEnd(router);
    await tester.pumpAndSettle();
    expect(pages(router), 3);

    router.pop();
    await tester.pumpAndSettle();
    expect(openPath(router), Routes.cardioRunning);
  });

  testWidgets('another week is another page', (tester) async {
    final router = await pump(tester);
    openFromNotification(router, '${Routes.weekReview}?start=2026-12-14');
    await tester.pumpAndSettle();
    openFromNotification(router, '${Routes.weekReview}?start=2026-12-14');
    await tester.pumpAndSettle();
    expect(pages(router), 2);
    openFromNotification(router, '${Routes.weekReview}?start=2026-12-21');
    await tester.pumpAndSettle();
    expect(pages(router), 3);
  });
}
