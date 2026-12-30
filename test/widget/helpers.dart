import 'package:drift/native.dart';
import 'package:fitlog/app.dart';
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/core/widgets/fields.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:fitlog/core/widgets/numeric_keypad.dart';
import 'package:flutter_test/flutter_test.dart' show Finder, WidgetTester, find;
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

/// Shared setup for the widget tests: a real drift database on an unencrypted
/// in-memory connection (the encryption itself is covered by
/// `test/db/encryption_test.dart`) and the same theme and locale the app uses.
Future<void> initialiseTestLocale() async {
  Intl.defaultLocale = 'nl';
  await initializeDateFormatting('nl');
}

AppDatabase createTestDatabase() => AppDatabase(NativeDatabase.memory());

/// The MaterialApp the screens expect, without a ProviderScope of its own.
///
/// With the app's own builder, so a screen behaves here as it does on the
/// phone - letting go of a text field included.
///
/// Dark, as the app starts, unless [theme] says otherwise; text up to 1.4,
/// or up to 2.0 with [largeText] (DECISIONS 307).
Widget appFrame(Widget child, {ThemeData? theme, bool largeText = false}) {
  return MaterialApp(
    builder: (context, child) =>
        appBuilder(context, child, largeText: largeText),
    theme: theme ?? AppTheme.dark,
    locale: const Locale('nl'),
    supportedLocales: const [Locale('nl')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: child,
  );
}

/// Wraps [child] in a single ProviderScope plus the MaterialApp.
///
/// Nesting two scopes would give the widget under test a different container
/// than the test holds, so there is exactly one here.
Widget wrapForTest(
  Widget child, {
  AppDatabase? database,
  List<Override> overrides = const [],
  bool largeText = false,
}) {
  return ProviderScope(
    overrides: [
      if (database != null) databaseProvider.overrideWithValue(database),
      ...overrides,
    ],
    child: appFrame(child, largeText: largeText),
  );
}

/// Same as [wrapForTest], but driven by a container the test owns so it can
/// read providers directly.
Widget wrapWithContainer(
  ProviderContainer container,
  Widget child, {
  ThemeData? theme,
  bool largeText = false,
}) {
  return UncontrolledProviderScope(
    container: container,
    child: appFrame(child, theme: theme, largeText: largeText),
  );
}

/// [WidgetTester.pumpAndSettle], and what a database stream leaves behind
/// when nobody listens any more: drift puts it away a timer later, and
/// nothing on screen asks for the frame that would run it.
Future<void> settleAll(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 1));
  await tester.pumpAndSettle();
}

/// The field of a [NumberRow], by the name in front of it.
Finder numberField(String label) => find.descendant(
  of: find.widgetWithText(NumberRow, label),
  matching: find.byType(TextField),
);

/// Types [number] on the pad of the app, and with [done] taps its tick.
Future<void> typeOnPad(
  WidgetTester tester,
  String number, {
  bool done = true,
}) async {
  Finder on(Finder what) => find.descendant(
    of: find.byWidgetPredicate((w) => w is NumericKeypad || w is TimeKeypad),
    matching: what,
  );
  for (final digit in number.split('')) {
    await tester.tap(on(find.widgetWithText(InkWell, digit)).last);
    await tester.pump();
  }
  if (done) {
    await tester.tap(on(find.byIcon(Icons.check)));
    await settleAll(tester);
  }
}
