import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/core/widgets/rows.dart';
import 'package:fitlog/features/routines/presentation/routines_screen.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Pressing a tab: no grey plane, the word itself lights up (DECISIONS 401).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  Color colourOf(WidgetTester tester, String word) => tester
      .renderObject<RenderParagraph>(
        find.descendant(of: find.text(word), matching: find.byType(RichText)),
      )
      .text
      .style!
      .color!;

  Future<void> pumpBar(WidgetTester tester, ThemeData theme) =>
      tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const DefaultTabController(
            length: 3,
            child: Scaffold(
              appBar: PreferredSize(
                preferredSize: Size.fromHeight(48),
                child: EvenTabBar(names: ['Een', 'Twee', 'Drie']),
              ),
            ),
          ),
        ),
      );

  for (final (name, theme) in [
    ('donker', AppTheme.dark),
    ('licht', AppTheme.light),
  ]) {
    testWidgets('het woord licht meteen op, $name', (tester) async {
      await pumpBar(tester, theme);
      final bright = colourOf(tester, 'Een');
      expect(colourOf(tester, 'Twee'), isNot(bright));

      final finger = await tester.startGesture(
        tester.getCenter(find.text('Twee')),
      );
      await tester.pump();

      expect(colourOf(tester, 'Twee'), bright);
      expect(colourOf(tester, 'Drie'), isNot(bright));

      await finger.up();
      await tester.pumpAndSettle();
      expect(colourOf(tester, 'Twee'), bright);
      expect(colourOf(tester, 'Een'), isNot(bright));
    });
  }

  testWidgets('wie wegveegt, laat niets oplichten', (tester) async {
    await pumpBar(tester, AppTheme.dark);
    final muted = colourOf(tester, 'Twee');
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Twee')),
    );
    await tester.pump();

    await finger.moveBy(const Offset(0, kTouchSlop * 3));
    await tester.pumpAndSettle();

    expect(colourOf(tester, 'Twee'), muted);
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('er komt geen vlak achter een tabblad', (tester) async {
    await pumpBar(tester, AppTheme.dark);

    for (final ink in tester.widgetList<InkWell>(
      find.descendant(of: find.byType(TabBar), matching: find.byType(InkWell)),
    )) {
      expect(ink.overlayColor!.resolve({WidgetState.pressed})!.a, 0);
      expect(ink.overlayColor!.resolve({WidgetState.focused})!.a, isPositive);
      expect(ink.splashFactory, NoSplash.splashFactory);
    }
  });

  testWidgets('bij Trainen ook, en net naast het woord telt mee', (
    tester,
  ) async {
    final AppDatabase db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    await tester.pumpWidget(wrapForTest(const RoutinesScreen(), database: db));
    await settleAll(tester);
    final bright = colourOf(tester, 'Workouts');
    final beside =
        tester.getRect(find.text('Cardio')).centerRight + const Offset(8, 0);

    final finger = await tester.startGesture(beside);
    await tester.pump();
    expect(colourOf(tester, 'Cardio'), bright);

    await finger.up();
    await settleAll(tester);
    expect(colourOf(tester, 'Cardio'), bright);
    expect(colourOf(tester, 'Workouts'), isNot(bright));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    await db.close();
  });

  group('de ronde schakelaar', () {
    Future<List<String>> pumpChoice(
      WidgetTester tester,
      ThemeData theme, {
      bool fixed = false,
    }) async {
      final chosen = <String>[];
      var now = 'Een';
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: StatefulBuilder(
                builder: (context, setState) => ChoiceBar<String>(
                  values: const ['Een', 'Twee', 'Drie'],
                  selected: now,
                  label: (value) => value,
                  onChanged: fixed
                      ? null
                      : (value) => setState(() {
                          chosen.add(value);
                          now = value;
                        }),
                ),
              ),
            ),
          ),
        ),
      );
      return chosen;
    }

    for (final (name, theme) in [
      ('donker', AppTheme.dark),
      ('licht', AppTheme.light),
    ]) {
      testWidgets('licht het woord op zonder vlak, $name', (tester) async {
        final chosen = await pumpChoice(tester, theme);
        final bright = colourOf(tester, 'Een');
        expect(colourOf(tester, 'Twee'), isNot(bright));
        for (final ink in tester.widgetList<InkWell>(
          find.descendant(
            of: find.byType(ChoiceBar<String>),
            matching: find.byType(InkWell),
          ),
        )) {
          expect(ink.overlayColor!.resolve({WidgetState.pressed})!.a, 0);
          expect(
            ink.overlayColor!.resolve({WidgetState.focused})!.a,
            isPositive,
          );
          expect(ink.splashFactory, NoSplash.splashFactory);
        }

        final finger = await tester.startGesture(
          tester.getCenter(find.text('Twee')),
        );
        await tester.pump();
        expect(colourOf(tester, 'Twee'), bright);
        expect(chosen, isEmpty);

        await finger.up();
        await tester.pumpAndSettle();
        expect(chosen, ['Twee']);
        expect(colourOf(tester, 'Twee'), bright);
        expect(colourOf(tester, 'Een'), isNot(bright));
      });
    }

    testWidgets('wie wegveegt, kiest niets', (tester) async {
      final chosen = await pumpChoice(tester, AppTheme.dark);
      final muted = colourOf(tester, 'Twee');
      final finger = await tester.startGesture(
        tester.getCenter(find.text('Twee')),
      );
      await tester.pump();
      await finger.moveBy(const Offset(0, kTouchSlop * 3));
      await tester.pumpAndSettle();
      expect(colourOf(tester, 'Twee'), muted);
      await finger.up();
      await tester.pumpAndSettle();
      expect(chosen, isEmpty);
    });

    testWidgets('die vaststaat, licht niet op', (tester) async {
      await pumpChoice(tester, AppTheme.dark, fixed: true);
      final muted = colourOf(tester, 'Twee');
      final finger = await tester.startGesture(
        tester.getCenter(find.text('Twee')),
      );
      await tester.pump();
      expect(colourOf(tester, 'Twee'), muted);
      await finger.up();
      await tester.pumpAndSettle();
    });
  });
}
