import 'package:fitlog/core/theme/app_spacing.dart';
import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/core/widgets/fields.dart';
import 'package:fitlog/core/widgets/rows.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// The fields of the whole app, and the menu that says what is chosen
/// (DECISIONS 397).
void main() {
  Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(body: Center(child: child)),
    ),
  );

  testWidgets('a number that may stay empty says so, until you type', (
    tester,
  ) async {
    final protein = TextEditingController();
    await pump(
      tester,
      NumberCard(
        children: [
          NumberRow(
            controller: protein,
            label: 'Eiwit',
            suffix: 'g',
            optional: true,
          ),
        ],
      ),
    );
    expect(find.text('mag leeg'), findsOneWidget);
    expect(find.text('g'), findsNothing);
    // Against the right edge, where the number will be.
    expect(
      tester.getRect(find.byType(NumberCard)).right -
          tester.getRect(find.byType(TextField)).right,
      AppSpacing.lg,
    );

    await tester.enterText(numberField('Eiwit'), '12,5');
    await tester.pumpAndSettle();
    expect(protein.text, '12,5');
    expect(find.text('mag leeg'), findsNothing);
    expect(find.text('g'), findsOneWidget);
  });

  testWidgets('tapping the name of a number is tapping the field', (
    tester,
  ) async {
    await pump(
      tester,
      NumberCard(
        children: [
          NumberRow(
            controller: TextEditingController(),
            label: 'Energie',
            suffix: 'kcal',
          ),
        ],
      ),
    );
    await tester.tap(find.text('Energie'));
    await tester.pumpAndSettle();
    final field = tester.widget<EditableText>(find.byType(EditableText));
    expect(field.focusNode.hasFocus, isTrue);
  });

  testWidgets('a number that has to be there shows its unit from the start', (
    tester,
  ) async {
    await pump(
      tester,
      NumberCard(
        children: [
          NumberRow(
            controller: TextEditingController(),
            label: 'Lengte',
            suffix: 'cm',
          ),
        ],
      ),
    );
    expect(find.text('cm'), findsOneWidget);
    expect(find.text('mag leeg'), findsNothing);
  });

  testWidgets('a menu has a check mark at what is chosen, and only there', (
    tester,
  ) async {
    await pump(
      tester,
      QuietPicker<int>(
        values: const [1, 2, 3],
        selected: 2,
        shown: 'Keuze 2',
        tooltip: 'Kies',
        label: (value) => 'Keuze $value',
        onChanged: (_) {},
      ),
    );
    await tester.tap(find.text('Keuze 2'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(
      find.descendant(
        of: find.widgetWithText(PopupMenuItem<int>, 'Keuze 2'),
        matching: find.byIcon(Icons.check),
      ),
      findsOneWidget,
    );
  });
}
