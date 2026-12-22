import 'package:fitlog/routing/tab_pager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Swiping between the tabs.
///
/// Driven through a real [StatefulShellRoute] with four throwaway tabs, so the
/// pager is tested where it actually lives: between go_router's branch
/// navigators.
void main() {
  /// A tab that counts how often it is built, so losing its state shows up.
  Widget tab(String name, GlobalKey<_CounterState> key) => Scaffold(
    body: _Counter(key: key, name: name),
  );

  late GlobalKey<_CounterState> firstKey;
  late GlobalKey<_CounterState> secondKey;
  late GoRouter router;

  setUp(() {
    _CounterState.starts.clear();
    firstKey = GlobalKey<_CounterState>();
    secondKey = GlobalKey<_CounterState>();
    router = GoRouter(
      initialLocation: '/een',
      routes: [
        StatefulShellRoute(
          builder: (context, state, shell) => Scaffold(body: shell),
          navigatorContainerBuilder: (context, shell, children) =>
              TabPager(shell: shell, branches: children),
          branches: [
            StatefulShellBranch(
              preload: true,
              routes: [
                GoRoute(
                  path: '/een',
                  builder: (context, state) => tab('Een', firstKey),
                  routes: [
                    GoRoute(
                      path: 'onder',
                      builder: (context, state) =>
                          const Scaffold(body: Center(child: Text('Onder'))),
                    ),
                  ],
                ),
              ],
            ),
            StatefulShellBranch(
              preload: true,
              routes: [
                GoRoute(
                  path: '/twee',
                  builder: (context, state) => tab('Twee', secondKey),
                ),
              ],
            ),
            StatefulShellBranch(
              preload: true,
              routes: [
                GoRoute(
                  path: '/drie',
                  builder: (context, state) =>
                      Scaffold(body: _Counter(name: 'Drie')),
                ),
              ],
            ),
            StatefulShellBranch(
              preload: true,
              routes: [
                GoRoute(
                  path: '/vier',
                  builder: (context, state) =>
                      Scaffold(body: _Counter(name: 'Vier')),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)),
    );
    await tester.pumpAndSettle();
  }

  /// A flick from right to left, the way you move forward.
  Future<void> swipeForward(WidgetTester tester) async {
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
    await tester.pumpAndSettle();
  }

  Future<void> swipeBack(WidgetTester tester) async {
    await tester.fling(find.byType(PageView), const Offset(400, 0), 1000);
    await tester.pumpAndSettle();
  }

  testWidgets('the tabs lie side by side in a pager', (tester) async {
    await pump(tester);
    expect(find.byType(PageView), findsOneWidget);
    expect(find.text('Een'), findsOneWidget);
  });

  testWidgets('swiping moves to the next tab and tells the router', (
    tester,
  ) async {
    await pump(tester);

    await swipeForward(tester);

    expect(find.text('Twee'), findsOneWidget);
    expect(
      router.routerDelegate.currentConfiguration.uri.path,
      '/twee',
      reason: 'de route volgt de pagina, niet alleen het beeld',
    );
  });

  testWidgets('on a page under a tab, a swipe stays on that page', (
    tester,
  ) async {
    // It moved to the next tab, with the page under it still open there,
    // and fought a row that is swiped away (DECISIONS 294).
    await pump(tester);
    router.go('/een/onder');
    await tester.pumpAndSettle();

    await swipeForward(tester);

    expect(find.text('Onder'), findsOneWidget);
    expect(router.routerDelegate.currentConfiguration.uri.path, '/een/onder');
  });

  testWidgets('swiping the other way goes back', (tester) async {
    await pump(tester);
    await swipeForward(tester);
    await swipeBack(tester);

    expect(find.text('Een'), findsOneWidget);
    expect(router.routerDelegate.currentConfiguration.uri.path, '/een');
  });

  testWidgets('there is nothing before the first tab', (tester) async {
    await pump(tester);

    await swipeBack(tester);

    expect(find.text('Een'), findsOneWidget);
    expect(router.routerDelegate.currentConfiguration.uri.path, '/een');
  });

  testWidgets('and nothing after the last, so it does not wrap', (
    tester,
  ) async {
    await pump(tester);
    for (var i = 0; i < 5; i++) {
      await swipeForward(tester);
    }

    expect(find.text('Vier'), findsOneWidget);
    expect(router.routerDelegate.currentConfiguration.uri.path, '/vier');
  });

  testWidgets('a tab keeps its state while you are away', (tester) async {
    await pump(tester);

    firstKey.currentState!.bump();
    await tester.pump();
    expect(find.text('Een 1'), findsOneWidget);

    // All the way to the far end, well outside what a pager keeps in hand
    // by itself, and back again.
    router.go('/vier');
    await tester.pumpAndSettle();
    router.go('/een');
    await tester.pumpAndSettle();

    // The counter is still where it was: the tab was kept alive rather than
    // thrown away and rebuilt.
    expect(find.text('Een 1'), findsOneWidget);
    expect(
      _CounterState.starts['Een'],
      1,
      reason: 'het tabblad is nooit opnieuw opgebouwd',
    );
  });

  testWidgets('a tab you are not looking at is not on screen', (tester) async {
    await pump(tester);
    expect(find.text('Een'), findsOneWidget);

    await swipeForward(tester);

    expect(find.text('Een'), findsNothing);
    expect(find.text('Vier'), findsNothing);
  });

  /// Long enough for the pager to have built every tab ahead.
  Future<void> lookAhead(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(kTabLookAheadStep);
    }
  }

  testWidgets('the tab on screen is built first, and alone', (tester) async {
    await pump(tester);

    expect(_CounterState.starts.keys, ['Een']);
  });

  testWidgets('then every other tab, before you go there', (tester) async {
    await pump(tester);
    await lookAhead(tester);

    // Built once each, without a swipe, and you are still on the first.
    expect(_CounterState.starts, {'Een': 1, 'Twee': 1, 'Drie': 1, 'Vier': 1});
    expect(router.routerDelegate.currentConfiguration.uri.path, '/een');
    expect(find.text('Een'), findsOneWidget);

    // Going there finds it as it was, rather than building it again.
    router.go('/vier');
    await tester.pumpAndSettle();
    expect(find.text('Vier'), findsOneWidget);
    expect(_CounterState.starts['Vier'], 1);
  });

  testWidgets('a screen reader finds the tab you are on', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    await lookAhead(tester);

    expect(find.semantics.byLabel(RegExp('Een')), findsOne);
    semantics.dispose();
  });

  testWidgets('a tab out of sight does not animate', (tester) async {
    await pump(tester);
    await lookAhead(tester);

    bool ticking(String name) => TickerMode.valuesOf(
      tester.element(find.text(name, skipOffstage: false)),
    ).enabled;

    expect(ticking('Een'), isTrue);
    expect(ticking('Drie'), isFalse);

    // Halfway to the second, both are in sight.
    final drag = await tester.startGesture(
      tester.getCenter(find.byType(PageView)),
    );
    await drag.moveBy(const Offset(-400, 0));
    await tester.pump();
    expect(ticking('Een'), isTrue);
    expect(ticking('Twee'), isTrue);

    await drag.up();
    await tester.pumpAndSettle();
    expect(ticking('Een'), isFalse);
    expect(ticking('Twee'), isTrue);
  });

  testWidgets('going to a tab from elsewhere brings the page along', (
    tester,
  ) async {
    await pump(tester);

    router.go('/drie');
    await tester.pumpAndSettle();

    expect(find.text('Drie'), findsOneWidget);

    // And swiping carries on from there rather than from where it was.
    await swipeBack(tester);
    expect(find.text('Twee'), findsOneWidget);
  });

  testWidgets('the position is reported as a fraction while you drag', (
    tester,
  ) async {
    // What the navigation bar reads so its highlight can move with your
    // finger instead of waiting for the page to land.
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    final position = container.read(tabPositionProvider);
    expect(position.value, 0);

    // Halfway across, held there.
    final drag = await tester.startGesture(
      tester.getCenter(find.byType(PageView)),
    );
    await drag.moveBy(const Offset(-400, 0));
    await tester.pump();

    expect(position.value, greaterThan(0.4));
    expect(position.value, lessThan(0.6), reason: 'nog niet aangekomen');

    await drag.up();
    await tester.pumpAndSettle();
    expect(position.value, 1);
  });

  testWidgets('what scrolls sideways itself keeps the gesture', (tester) async {
    await pump(tester);

    final controller = secondKey;
    router.go('/twee');
    await tester.pumpAndSettle();
    expect(controller.currentState, isNotNull);

    // The row inside the tab scrolls; the pager stays where it is.
    await tester.fling(find.byType(ListView), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();

    expect(find.text('Twee'), findsOneWidget);
    expect(router.routerDelegate.currentConfiguration.uri.path, '/twee');
  });
}

/// A tab with something to lose: a number, and a row that scrolls sideways.
class _Counter extends StatefulWidget {
  const _Counter({super.key, required this.name});

  final String name;

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  /// How often a tab has been started from scratch, per name.
  static final Map<String, int> starts = {};

  int _count = 0;

  @override
  void initState() {
    super.initState();
    starts[widget.name] = (starts[widget.name] ?? 0) + 1;
  }

  void bump() => setState(() => _count++);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(_count == 0 ? widget.name : '${widget.name} $_count'),
        SizedBox(
          height: 60,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (var i = 0; i < 30; i++)
                SizedBox(width: 80, child: Center(child: Text('chip $i'))),
            ],
          ),
        ),
      ],
    );
  }
}
