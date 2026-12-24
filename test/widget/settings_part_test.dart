import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/core/widgets/appear.dart';
import 'package:fitlog/core/widgets/common.dart';
import 'package:fitlog/core/widgets/settings_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// What comes and goes in a list of settings keeps its headings on the page
/// and its rows in cards, as if it had always been there.
void main() {
  Future<void> show(WidgetTester tester, {required bool on}) =>
      tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: SettingsList(
              children: [
                const ListTile(title: Text('Aan')),
                Reveal(
                  child: on
                      ? const SettingsRows(
                          children: [
                            ListTile(title: Text('Een')),
                            ListTile(title: Text('Twee')),
                          ],
                        )
                      : null,
                ),
                SettingsPart(
                  children: on
                      ? const [
                          SectionHeader('Doelen'),
                          ListTile(title: Text('Eiwit')),
                          SectionHeader('Water'),
                          ListTile(title: Text('Doel')),
                        ]
                      : null,
                ),
                const SectionHeader('Privacy'),
                const ListTile(title: Text('Wissen')),
              ],
            ),
          ),
        ),
      );

  Finder card(String row) => find.ancestor(
    of: find.text(row, skipOffstage: false),
    matching: find.byType(SettingsCard),
  );

  testWidgets('a part has headings on the page and cards of its own', (
    tester,
  ) async {
    await show(tester, on: true);
    expect(card('Doelen'), findsNothing);
    expect(card('Water'), findsNothing);
    expect(find.byType(SettingsCard), findsNWidgets(4));
    // The rows of the switch stay in its card.
    expect(tester.widget(card('Een')), same(tester.widget(card('Aan'))));
    expect(
      tester.widget(card('Eiwit')),
      isNot(same(tester.widget(card('Doel')))),
    );
  });

  testWidgets('it grows open and closes again', (tester) async {
    await show(tester, on: false);
    final shut = tester.getTopLeft(find.text('Privacy')).dy;
    await show(tester, on: true);
    await tester.pump(const Duration(milliseconds: 60));
    final halfway = tester.getTopLeft(find.text('Privacy')).dy;
    await tester.pumpAndSettle();
    final open = tester.getTopLeft(find.text('Privacy')).dy;
    expect(halfway, greaterThan(shut));
    expect(halfway, lessThan(open));
    await show(tester, on: false);
    await tester.pumpAndSettle();
    expect(find.text('Eiwit'), findsNothing);
    expect(tester.getTopLeft(find.text('Privacy')).dy, shut);
  });
}
