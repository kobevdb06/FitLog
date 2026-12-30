import 'package:fitlog/core/widgets/day_picker.dart';
import 'package:fitlog/core/widgets/dialogs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Choosing, a day, an hour and a name: all from the bottom, and each in one
/// way in the whole app (DECISIONS 398).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  /// A screen of 360 wide with one button that asks something.
  Future<List<Object?>> open(
    WidgetTester tester,
    Future<Object?> Function(BuildContext context) ask,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final answers = <Object?>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async => answers.add(await ask(context)),
                child: const Text('Vraag'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Vraag'));
    await tester.pumpAndSettle();
    return answers;
  }

  group('kiezen', () {
    testWidgets('wat gekozen is, heeft een vlak en een vinkje', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                OptionRow(title: 'Een', selected: true, onTap: () {}),
                OptionRow(title: 'Twee', selected: false, onTap: () {}),
              ],
            ),
          ),
        ),
      );
      Finder inTile(String title, Finder what) => find.descendant(
        of: find.widgetWithText(OptionRow, title),
        matching: what,
      );
      expect(inTile('Een', find.byIcon(Icons.check)), findsOneWidget);
      expect(inTile('Twee', find.byIcon(Icons.check)), findsNothing);
      Color? plane(String title) => tester
          .widget<Material>(inTile(title, find.byType(Material)).first)
          .color;
      expect(plane('Een'), isNot(Colors.transparent));
      expect(plane('Twee'), Colors.transparent);
    });
  });

  group('een dag', () {
    testWidgets('één tik kiest hem en sluit het blad', (tester) async {
      final answers = await open(
        tester,
        (context) => showDayPicker(
          context,
          title: 'Wanneer trainde je?',
          chosen: DateTime(2026, 12, 27),
          first: DateTime(2000),
          last: DateTime(2026, 12, 29),
        ),
      );
      expect(find.text('Wanneer trainde je?'), findsOneWidget);
      expect(find.text('December 2026'), findsOneWidget);

      await tester.tap(find.text('30'));
      await tester.pumpAndSettle();
      expect(answers, isEmpty, reason: 'een dag die nog moet komen');

      await tester.tap(find.byTooltip('Vorige maand'));
      await tester.pumpAndSettle();
      expect(find.text('November 2026'), findsOneWidget);
      await tester.tap(find.text('30'));
      await tester.pumpAndSettle();
      expect(answers, [DateTime(2026, 11, 30)]);
    });

    testWidgets('na de laatste maand gaat het niet verder', (tester) async {
      await open(
        tester,
        (context) => showDayPicker(
          context,
          title: 'Dag',
          chosen: DateTime(2026, 12, 27),
          first: DateTime(2026, 12, 3),
          last: DateTime(2026, 12, 29),
        ),
      );
      IconButton arrow(String tip) => tester.widget<IconButton>(
        find.widgetWithIcon(
          IconButton,
          tip == 'Vorige maand' ? Icons.chevron_left : Icons.chevron_right,
        ),
      );
      expect(arrow('Vorige maand').onPressed, isNull);
      expect(arrow('Volgende maand').onPressed, isNull);
    });

    testWidgets('een geboortedatum begint bij het jaar', (tester) async {
      final answers = await open(
        tester,
        (context) => showDayPicker(
          context,
          title: 'Geboortedatum',
          chosen: DateTime(1995, 3, 3),
          first: DateTime(1926),
          last: DateTime(2026, 12, 29),
          fromYear: true,
        ),
      );
      expect(find.text('1995').hitTestable(), findsOneWidget);
      await tester.tap(find.text('1996'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('apr'));
      await tester.pumpAndSettle();
      expect(find.text('April 1996'), findsOneWidget);
      await tester.tap(find.text('12'));
      await tester.pumpAndSettle();
      expect(answers, [DateTime(1996, 4, 12)]);
    });

    testWidgets('via de naam van de maand kan je een ander jaar kiezen', (
      tester,
    ) async {
      final answers = await open(
        tester,
        (context) => showDayPicker(
          context,
          title: 'Dag',
          chosen: DateTime(2026, 12, 27),
          first: DateTime(2000),
          last: DateTime(2026, 12, 29),
        ),
      );
      await tester.tap(find.text('December 2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2025'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('jan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('9'));
      await tester.pumpAndSettle();
      expect(answers, [DateTime(2025, 1, 9)]);
    });
  });

  group('een uur', () {
    Future<List<Object?>> ask(WidgetTester tester) => open(
      tester,
      (context) => showDayTimePicker(
        context: context,
        initialTime: const TimeOfDay(hour: 18, minute: 0),
        helpText: 'Hoe laat begon je?',
      ),
    );

    Future<void> type(WidgetTester tester, String digits) async {
      for (final digit in digits.split('')) {
        await tester.tap(find.widgetWithText(InkWell, digit));
        await tester.pump();
      }
    }

    testWidgets('vier cijfers en het vinkje', (tester) async {
      final answers = await ask(tester);
      expect(find.text('18:00'), findsOneWidget);
      await type(tester, '1745');
      expect(find.text('17:45'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.check));
      await tester.pumpAndSettle();
      expect(answers, [const TimeOfDay(hour: 17, minute: 45)]);
    });

    testWidgets('een 7 is zeven uur', (tester) async {
      final answers = await ask(tester);
      await type(tester, '7');
      await tester.tap(find.byIcon(Icons.check));
      await tester.pumpAndSettle();
      expect(answers, [const TimeOfDay(hour: 7, minute: 0)]);
    });

    testWidgets('wat geen uur is, komt er niet in', (tester) async {
      final answers = await ask(tester);
      // 26 uur bestaat niet, en 70 minuten ook niet.
      await type(tester, '26');
      await type(tester, '3');
      await type(tester, '7');
      await type(tester, '59');
      await tester.tap(find.byIcon(Icons.check));
      await tester.pumpAndSettle();
      expect(answers, [const TimeOfDay(hour: 23, minute: 59)]);
    });

    testWidgets('de stappen gaan over middernacht', (tester) async {
      final answers = await ask(tester);
      await type(tester, '2350');
      await tester.tap(find.text('+15'));
      await tester.pump();
      expect(find.text('00:05'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.check));
      await tester.pumpAndSettle();
      expect(answers, [const TimeOfDay(hour: 0, minute: 5)]);
    });

    testWidgets('leeggemaakt is er niets om te bewaren', (tester) async {
      final answers = await ask(tester);
      await tester.tap(find.byTooltip('Leegmaken'));
      await tester.pump();
      await tester.tap(find.byIcon(Icons.check), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(answers, isEmpty);
    });
  });

  group('een naam', () {
    testWidgets('komt van onderaan, met de knop over de breedte', (
      tester,
    ) async {
      final answers = await open(
        tester,
        (context) => promptForText(
          context,
          title: 'Naam van de map',
          label: 'Naam',
          initialValue: 'Push',
        ),
      );
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(BottomSheet), findsOneWidget);
      final button = find.widgetWithText(FilledButton, 'Opslaan');
      expect(tester.getSize(button).width, greaterThan(300));
      await tester.enterText(find.byType(TextField), 'Pull');
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(answers, ['Pull']);
    });
  });
}
