import 'dart:async';

import 'package:fitlog/core/theme/app_motion.dart';
import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/core/widgets/appear.dart';
import 'package:fitlog/core/widgets/rows.dart';
import 'package:fitlog/core/widgets/settled.dart';
import 'package:fitlog/core/widgets/week_navigator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// A choice slides to where it goes, and what it changes does not leave the
/// screen empty on the way (DECISIONS 367).
void main() {
  group('the pill', () {
    /// A bar of three that keeps its own choice, and every choice it made.
    Future<List<String>> pump(
      WidgetTester tester, {
      String? selected = 'b',
      bool reduced = false,
      bool enabled = true,
    }) async {
      final chosen = <String>[];
      var now = selected;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(360, 780),
              disableAnimations: reduced,
            ),
            child: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 300,
                  child: StatefulBuilder(
                    builder: (context, setState) => ChoiceBar<String?>(
                      values: const ['a', 'b', 'c'],
                      selected: now,
                      label: (value) => value!,
                      onChanged: !enabled
                          ? null
                          : (value) => setState(() {
                              now = value;
                              chosen.add(value!);
                            }),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      return chosen;
    }

    final pill = find.descendant(
      of: find.byType(ChoiceBar<String?>),
      matching: find.byType(FractionallySizedBox),
    );

    testWidgets('slides to what you tap', (tester) async {
      final chosen = await pump(tester);
      final before = tester.getCenter(pill).dx;
      await tester.tap(find.text('c'));
      await tester.pump();
      await tester.pump(AppMotion.move ~/ 2);
      final halfway = tester.getCenter(pill).dx;
      await tester.pumpAndSettle();
      final after = tester.getCenter(pill).dx;

      expect(chosen, ['c']);
      expect(halfway, greaterThan(before));
      expect(halfway, lessThan(after));
      expect(after, moreOrLessEquals(tester.getCenter(find.text('c')).dx));
    });

    testWidgets('is there at once with less motion', (tester) async {
      await pump(tester, reduced: true);
      await tester.tap(find.text('a'));
      await tester.pump();
      await tester.pump();
      expect(
        tester.getCenter(pill).dx,
        moreOrLessEquals(tester.getCenter(find.text('a')).dx),
      );
    });

    testWidgets('can be dragged, and chooses only where you let go', (
      tester,
    ) async {
      final chosen = await pump(tester, selected: 'a');
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a')),
      );
      for (var i = 0; i < 11; i++) {
        await gesture.moveBy(const Offset(20, 0));
        await tester.pump();
      }
      expect(chosen, isEmpty);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(chosen, ['c']);
    });

    testWidgets('is not there without a choice, and stands when fixed', (
      tester,
    ) async {
      await pump(tester, selected: null);
      expect(pill, findsNothing);

      final chosen = await pump(tester, enabled: false);
      await tester.drag(find.text('b'), const Offset(100, 0));
      await tester.tap(find.text('c'));
      await tester.pumpAndSettle();
      expect(chosen, isEmpty);
    });
  });

  group('what the choice changes', () {
    late Map<int, Completer<String>> answers;
    late FutureProvider<String> Function(int) page;

    // Made in the test itself: an answer completed outside its clock never
    // arrives in it.
    void prepare() {
      answers = {for (var i = 1; i <= 3; i++) i: Completer<String>()};
      final pages = {
        for (final MapEntry(key: i, value: answer) in answers.entries)
          i: FutureProvider<String>((ref) => answer.future),
      };
      page = (i) => pages[i]!;
    }

    Future<void> show(WidgetTester tester, int wanted) => tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: MaterialApp(
          home: Settled<int>(
            wanted: wanted,
            needs: (ref, i) => [ref.watch(page(i))],
            builder: (context, ref, i) => switch (ref.watch(page(i))) {
              AsyncValue(hasError: true) => Text('fout $i'),
              AsyncValue(:final value?) => Text(value),
              _ => Text('laden $i'),
            },
          ),
        ),
      ),
    );

    testWidgets('stays until the new one is there', (tester) async {
      prepare();
      await show(tester, 1);
      // Nothing to keep yet, so it waits as a page does.
      expect(find.byType(PageLoading), findsOneWidget);
      answers[1]!.complete('een');
      await tester.pumpAndSettle();
      expect(find.text('een'), findsOneWidget);

      await show(tester, 2);
      await tester.pump();
      expect(find.text('een'), findsOneWidget);
      answers[2]!.complete('twee');
      await tester.pumpAndSettle();
      expect(find.text('twee'), findsOneWidget);
    });

    testWidgets('skips one you already passed', (tester) async {
      prepare();
      answers[1]!.complete('een');
      await show(tester, 1);
      await tester.pumpAndSettle();
      await show(tester, 2);
      await show(tester, 3);
      answers[2]!.complete('twee');
      await tester.pumpAndSettle();
      expect(find.text('een'), findsOneWidget);
      answers[3]!.complete('drie');
      await tester.pumpAndSettle();
      expect(find.text('drie'), findsOneWidget);
    });

    testWidgets('shows an error rather than waiting for ever', (tester) async {
      prepare();
      answers[1]!.complete('een');
      await show(tester, 1);
      await tester.pumpAndSettle();
      await show(tester, 2);
      answers[2]!.completeError(StateError('stuk'));
      await tester.pumpAndSettle();
      expect(find.text('fout 2'), findsOneWidget);
    });
  });

  group('PeriodSwipe', () {
    Future<List<String>> swipe(
      WidgetTester tester,
      Offset by, {
      bool last = false,
    }) async {
      final went = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: PeriodSwipe(
            onPrevious: () => went.add('previous'),
            onNext: last ? null : () => went.add('next'),
            child: const SizedBox.expand(child: Text('week')),
          ),
        ),
      );
      await tester.timedDrag(
        find.byType(PeriodSwipe),
        by,
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('week')).dx, 0);
      return went;
    }

    testWidgets('right is before, left is after', (tester) async {
      expect(await swipe(tester, const Offset(200, 0)), ['previous']);
      expect(await swipe(tester, const Offset(-200, 0)), ['next']);
    });

    testWidgets('never past the last, and not on a small slip', (tester) async {
      expect(await swipe(tester, const Offset(-200, 0), last: true), isEmpty);
      expect(await swipe(tester, const Offset(50, 0)), isEmpty);
    });
  });
}
