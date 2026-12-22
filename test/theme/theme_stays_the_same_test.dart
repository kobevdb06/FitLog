import 'package:fitlog/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The app builds its root again for all kinds of reasons, a session that
/// starts among them. A theme made anew each time counts as another one, and
/// Flutter fades to it for 200 ms: every frame of that rebuilds everything
/// that uses the theme, on every tab (DECISIONS 364).
void main() {
  testWidgets('building the app again does not fade to the same theme', (
    tester,
  ) async {
    var builds = 0;
    final page = Builder(
      builder: (context) {
        Theme.of(context);
        builds++;
        return const SizedBox();
      },
    );
    Widget app(int round) => MaterialApp(
      title: 'round $round',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.dark,
      home: page,
    );

    await tester.pumpWidget(app(1));
    await tester.pumpAndSettle();
    builds = 0;

    await tester.pumpWidget(app(2));
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(builds, 0);
  });

  test('light and dark are each made once', () {
    expect(AppTheme.dark, same(AppTheme.dark));
    expect(AppTheme.light, same(AppTheme.light));
  });
}
