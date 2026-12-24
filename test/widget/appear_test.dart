import 'dart:io';

import 'package:fitlog/core/theme/app_motion.dart';
import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/core/widgets/appear.dart';
import 'package:fitlog/core/widgets/settled.dart';
import 'package:fitlog/core/widgets/tick_box.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Nothing is suddenly there, and nothing suddenly gone: what the whole app
/// uses for that (DECISIONS 378).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> show(WidgetTester tester, Widget child, {bool still = false}) =>
      tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: still),
            child: Scaffold(
              body: Align(alignment: Alignment.topLeft, child: child),
            ),
          ),
        ),
      );

  /// What the widget of [of] is seen through, all fades around it together.
  double opacity(WidgetTester tester, Finder of) => tester
      .widgetList<FadeTransition>(
        find.ancestor(of: of, matching: find.byType(FadeTransition)),
      )
      .fold(1, (seen, fade) => seen * fade.opacity.value);

  const box = SizedBox(key: Key('box'), width: 50, height: 100);
  final theBox = find.byKey(const Key('box'));
  double height(WidgetTester tester) =>
      tester.getSize(find.byType(Reveal).first).height;

  group('Reveal', () {
    testWidgets('wat er bij het openen al is, beweegt niet', (tester) async {
      await show(tester, const Reveal(child: box));
      expect(height(tester), 100);
      expect(opacity(tester, theBox), 1);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('gaat open en weer dicht, met wat het toonde', (tester) async {
      await show(tester, const Reveal(child: null));
      expect(height(tester), 0);

      await show(tester, const Reveal(child: box));
      expect(height(tester), 0);
      await tester.pump(AppMotion.enter ~/ 2);
      expect(height(tester), inExclusiveRange(0, 100));
      await tester.pumpAndSettle();
      expect(height(tester), 100);

      await show(tester, const Reveal(child: null));
      expect(theBox, findsOneWidget);
      await tester.pump(AppMotion.exit ~/ 2);
      expect(height(tester), inExclusiveRange(0, 100));
      await tester.pumpAndSettle();
      expect(theBox, findsNothing);
      expect(height(tester), 0);
    });

    testWidgets('komt het terug terwijl het dichtgaat, dan gaat het weer '
        'open', (tester) async {
      await show(tester, const Reveal(child: box));
      await show(tester, const Reveal(child: null));
      await tester.pump();
      await tester.pump(AppMotion.exit ~/ 2);
      await show(tester, const Reveal(child: box));
      await tester.pumpAndSettle();
      expect(height(tester), 100);
      expect(theBox, findsOneWidget);
    });

    testWidgets('op weg naar buiten is er niets meer aan te tikken', (
      tester,
    ) async {
      var taps = 0;
      final button = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => taps++,
        child: box,
      );
      await show(tester, Reveal(child: button));
      await show(tester, const Reveal(child: null));
      await tester.tapAt(const Offset(10, 10));
      expect(taps, 0);
      await tester.pumpAndSettle();
    });

    testWidgets('met minder beweging is het er gewoon, en gewoon weg', (
      tester,
    ) async {
      await show(tester, const Reveal(child: null), still: true);
      await show(tester, const Reveal(child: box), still: true);
      expect(height(tester), 100);
      expect(opacity(tester, theBox), 1);
      await show(tester, const Reveal(child: null), still: true);
      expect(height(tester), 0);
      await tester.pump();
      expect(theBox, findsNothing);
    });
  });

  group('MovingRows', () {
    Widget rows(List<String> items, {Object? of}) => MovingRows<String>(
      items: items,
      of: of,
      idOf: (item) => item,
      builder: (context, index, item) =>
          SizedBox(height: 40, child: Text('$index $item')),
    );
    double tall(WidgetTester tester) =>
        tester.getSize(find.byType(MovingRows<String>)).height;

    testWidgets('een rij erbij schuift open, een rij weg schuift dicht', (
      tester,
    ) async {
      await show(tester, rows(['a', 'b']));
      expect(tall(tester), 80);
      expect(tester.hasRunningAnimations, isFalse);

      await show(tester, rows(['a', 'c', 'b']));
      expect(tall(tester), 80);
      await tester.pumpAndSettle();
      expect(tall(tester), 120);
      expect(
        tester.getTopLeft(find.text('1 c')).dy,
        lessThan(tester.getTopLeft(find.text('2 b')).dy),
      );

      await show(tester, rows(['a', 'b']));
      expect(tall(tester), 120);
      await tester.pumpAndSettle();
      expect(tall(tester), 80);
      expect(find.textContaining('c'), findsNothing);
      expect(find.text('1 b'), findsOneWidget);
    });

    testWidgets('teruggezet terwijl hij dichtgaat staat hij er weer een keer', (
      tester,
    ) async {
      await show(tester, rows(['a', 'b']));
      await show(tester, rows(['b']));
      await tester.pump();
      await tester.pump(AppMotion.exit ~/ 2);
      await show(tester, rows(['a', 'b']));
      await tester.pumpAndSettle();
      expect(tall(tester), 80);
      expect(find.text('0 a'), findsOneWidget);
    });

    testWidgets('een andere lijst staat er meteen', (tester) async {
      await show(tester, rows(['a', 'b'], of: 'maandag'));
      await show(tester, rows(['c'], of: 'dinsdag'));
      expect(tall(tester), 40);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('allemaal weg en alles nieuw tegelijk', (tester) async {
      await show(tester, rows(['a', 'b', 'c']));
      await show(tester, rows(['d', 'e']));
      await tester.pumpAndSettle();
      expect(tall(tester), 80);
    });
  });

  group('laden', () {
    testWidgets('de cirkel laat even op zich wachten', (tester) async {
      await show(tester, const PageLoading());
      final circle = find.byType(CircularProgressIndicator);
      await tester.pump(const Duration(milliseconds: 280));
      expect(opacity(tester, circle), 0);
      await tester.pump(const Duration(milliseconds: 300));
      expect(opacity(tester, circle), 1);
    });

    testWidgets('waar op gewacht werd, komt zacht binnen', (tester) async {
      Widget page({required bool there}) => Arriving(
        child: Column(children: [if (there) box else const PageLoading()]),
      );
      await show(tester, page(there: false));
      await show(tester, page(there: true));
      expect(opacity(tester, theBox), 0);
      await tester.pump(AppMotion.enter ~/ 2);
      expect(opacity(tester, theBox), inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(opacity(tester, theBox), 1);
    });

    testWidgets('was het er meteen, dan staat het er meteen', (tester) async {
      await show(tester, const Arriving(child: box));
      expect(opacity(tester, theBox), 1);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('met minder beweging ook', (tester) async {
      await show(tester, const Arriving(child: PageLoading()), still: true);
      await show(tester, const Arriving(child: box), still: true);
      expect(opacity(tester, theBox), 1);
    });

    testWidgets('Settled toont niets half: pas als alles er is', (
      tester,
    ) async {
      Widget page({required bool second}) => ProviderScope(
        child: Settled<int>(
          wanted: 1,
          needs: (ref, wanted) => [
            const AsyncData(1),
            if (second) const AsyncData(2) else const AsyncLoading<int>(),
          ],
          builder: (context, ref, shown) => box,
        ),
      );
      await show(tester, page(second: false));
      expect(theBox, findsNothing);
      await show(tester, page(second: true));
      await tester.pumpAndSettle();
      expect(theBox, findsOneWidget);
    });
  });

  testWidgets('Swap: het nieuwe komt binnen, het oude ligt er niet onder', (
    tester,
  ) async {
    Widget swap({required bool done}) =>
        Swap(shown: done, child: Text(done ? 'Toegevoegd' : 'Toevoegen'));
    await show(tester, swap(done: false));
    await show(tester, swap(done: true));
    expect(find.text('Toevoegen'), findsNothing);
    await tester.pumpAndSettle();
    expect(opacity(tester, find.text('Toegevoegd')), 1);
  });

  testWidgets('een balk schuift naar zijn nieuwe waarde', (tester) async {
    double value() => tester
        .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
        .value!;
    await show(tester, const MovingBar(value: 0.2));
    expect(value(), 0.2);
    await show(tester, const MovingBar(value: 0.8));
    await tester.pump(AppMotion.move ~/ 2);
    expect(value(), inExclusiveRange(0.2, 0.8));
    await tester.pumpAndSettle();
    expect(value(), 0.8);
  });

  testWidgets('het vinkje komt en gaat', (tester) async {
    await show(tester, const TickBox(done: false));
    expect(find.byIcon(Icons.check), findsNothing);
    await show(tester, const TickBox(done: true));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(tester.getSize(find.byType(TickBox)), const Size(32, 32));
    await show(tester, const TickBox(done: false, skipped: true));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check), findsNothing);
    expect(find.byIcon(Icons.close), findsOneWidget);
  });

  group('overal hetzelfde', () {
    final files = {
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            !file.path.endsWith('.g.dart') &&
            !file.path.replaceAll(r'\', '/').endsWith('widgets/appear.dart'))
          file.path: file.readAsStringSync(),
    };
    List<String> places(RegExp pattern, {String? without}) => [
      for (final MapEntry(key: path, value: text) in files.entries)
        for (final match in pattern.allMatches(text))
          if (without == null ||
              !text
                  .substring(
                    match.start,
                    (match.start + 400).clamp(0, text.length),
                  )
                  .contains(without))
            '$path:${'\n'.allMatches(text.substring(0, match.start)).length + 1}',
    ];

    test('een pagina die laadt gebruikt PageLoading', () {
      expect(
        places(RegExp(r'Center\(\s*child: (const )?CircularProgressIndicator')),
        isEmpty,
      );
    });

    test('een balk met een waarde is een MovingBar', () {
      expect(places(RegExp(r'LinearProgressIndicator\(\s*value:')), isEmpty);
    });

    test('elk menu en elke vraag gaat open en dicht als de andere', () {
      expect(
        places(
          RegExp(r'\b(PopupMenuButton|showMenu|showDialog)(<[^\n(]*>)?\('),
          without: 'AppMotion.popup',
        ),
        isEmpty,
      );
    });
  });

  test('een rij die uitklapt duurt even lang als de rest', () {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      expect(
        theme.expansionTileTheme.expansionAnimationStyle?.duration,
        AppMotion.move,
      );
    }
  });
}
