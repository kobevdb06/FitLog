import 'dart:async';

import 'package:fitlog/core/theme/app_colors.dart';
import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/core/widgets/ask_sheet.dart';
import 'package:fitlog/core/widgets/dialogs.dart';
import 'package:fitlog/core/widgets/messages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// The one bar every message of the app is said in, and the one sheet every
/// question is asked in (DECISIONS 358, 359).
void main() {
  setUpAll(initialiseTestLocale);

  late BuildContext page;

  Future<void> pump(
    WidgetTester tester, {
    ThemeData? theme,
    Widget? bottom,
  }) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      appFrame(
        Scaffold(
          bottomNavigationBar: bottom,
          body: Builder(
            builder: (context) {
              page = context;
              return const SizedBox.expand();
            },
          ),
        ),
        theme: theme,
      ),
    );
  }

  Future<void> shown(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('iets weggehaald: terugzetten kan vijf seconden', (tester) async {
    await pump(tester);
    var back = 0;
    showUndo(
      ScaffoldMessenger.of(page),
      'Set verwijderd',
      onUndo: () => back++,
    );
    await shown(tester);
    expect(find.text('Set verwijderd'), findsOneWidget);

    // Next to the words, not under them.
    expect(
      tester.getCenter(find.text('Zet terug')).dy,
      closeTo(tester.getCenter(find.text('Set verwijderd')).dy, 1),
    );
    await tester.pump(const Duration(seconds: 4));
    await tester.tap(find.text('Zet terug'));
    await tester.pumpAndSettle();
    expect(back, 1);
    expect(find.text('Set verwijderd'), findsNothing);

    showUndo(
      ScaffoldMessenger.of(page),
      'Set verwijderd',
      onUndo: () => back++,
    );
    await shown(tester);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Set verwijderd'), findsNothing);
  });

  testWidgets('met een schermlezer blijft terugzetten staan', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pump(tester);
    showUndo(ScaffoldMessenger.of(page), 'Set verwijderd', onUndo: () {});
    await shown(tester);
    await tester.pump(const Duration(seconds: 30));
    expect(find.text('Zet terug'), findsOneWidget);
  });

  testWidgets('mislukt met Opnieuw blijft staan tot je het gebruikt', (
    tester,
  ) async {
    await pump(tester);
    var again = 0;
    showMessage(
      page,
      MessageKind.failed,
      'Bewaren lukte niet',
      retry: () => again++,
    );
    await shown(tester);
    await tester.pump(const Duration(seconds: 30));
    await tester.tap(find.text('Opnieuw'));
    await tester.pumpAndSettle();
    expect(again, 1);
    expect(find.text('Bewaren lukte niet'), findsNothing);
  });

  testWidgets('Opnieuw gaat weg met de pagina waar het over ging', (
    tester,
  ) async {
    await pump(tester);
    late BuildContext second;
    unawaited(
      Navigator.of(page).push(
        MaterialPageRoute<void>(
          builder: (context) => Scaffold(
            body: Builder(
              builder: (context) {
                second = context;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    showMessage(second, MessageKind.failed, 'Bewaren lukte niet', retry: () {});
    await shown(tester);
    Navigator.of(second).pop();
    await tester.pumpAndSettle();
    expect(find.text('Bewaren lukte niet'), findsNothing);
  });

  testWidgets('een melding staat boven de balk onderaan', (tester) async {
    await pump(tester, bottom: const SizedBox(height: 80));
    showMessage(page, MessageKind.done, 'Kopie gemaakt');
    await shown(tester);
    expect(tester.getRect(find.byType(MessageBar)).bottom, lessThan(660));
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('lang en met grote letters past alles, in donker en licht', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final theme in [AppTheme.dark, AppTheme.light]) {
      await pump(tester, theme: theme);
      for (final kind in MessageKind.values) {
        showMessage(
          page,
          kind,
          'De training is bewaard, maar Health Connect niet bijgewerkt',
          detail: 'Barbell Bench Press met een lange naam, 90 kg × 5',
          retry: () {},
        );
        await shown(tester);
        expect(tester.takeException(), isNull, reason: '$kind');
        final action = tester.getRect(find.text('Opnieuw').last);
        expect(action.right, lessThan(360));
      }
      final ground = tester
          .widget<SnackBar>(find.byType(SnackBar).last)
          .backgroundColor!;
      for (final ink in const [
        Color(0xFFF1F3F7),
        Color(0xFFC3CAD6),
        Color(0xFFA9C4FF),
      ]) {
        expect(AppColors.contrast(ink, ground), greaterThanOrEqualTo(4.5));
      }
      ScaffoldMessenger.of(page).clearSnackBars();
      await tester.pumpAndSettle();
    }
    for (final kind in MessageKind.values) {
      if (kind == MessageKind.removed) continue;
      expect(
        AppColors.contrast(kind.ink, kind.ground),
        greaterThanOrEqualTo(3),
      );
    }
  });

  testWidgets('een vraag komt van onderaan, en wegvegen is geen ja', (
    tester,
  ) async {
    await pump(tester);
    bool? answer;
    Future<void> asked() async => answer = await confirm(
      page,
      title: 'Alles wissen?',
      message: 'Dit komt niet terug.',
      confirmLabel: 'Wissen',
      destructive: true,
    );
    unawaited(asked());
    await tester.pumpAndSettle();
    expect(find.byType(AskSheet), findsOneWidget);
    await tester.tapAt(const Offset(180, 40));
    await tester.pumpAndSettle();
    expect(answer, isFalse);

    unawaited(asked());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wissen'));
    await tester.pumpAndSettle();
    expect(answer, isTrue);
  });

  testWidgets('een fout staat onder het veld, en de vraag blijft open', (
    tester,
  ) async {
    await pump(tester);
    String? answer;
    unawaited(() async {
      answer = await promptForText(
        page,
        title: 'Water per dag',
        problem: (value) =>
            int.tryParse(value) == null ? 'Vul een getal in' : null,
      );
    }());
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'veel');
    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();
    expect(find.text('Vul een getal in'), findsOneWidget);
    expect(answer, isNull);

    await tester.enterText(find.byType(TextField), '2000');
    await tester.pumpAndSettle();
    expect(find.text('Vul een getal in'), findsNothing);
    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();
    expect(answer, '2000');
  });

  /// How visible the bar is: every fade around it together.
  double seen(WidgetTester tester, String text) => tester
      .widgetList<FadeTransition>(
        find.ancestor(
          of: find.text(text),
          matching: find.byType(FadeTransition),
        ),
      )
      .fold(1, (all, fade) => all * fade.opacity.value);

  testWidgets('een melding gaat even rustig weg als ze komt', (tester) async {
    await pump(tester);
    showMessage(page, MessageKind.done, 'Bewaard');
    await tester.pump();
    await tester.pumpAndSettle();
    expect(seen(tester, 'Bewaard'), 1);
    final top = tester.getTopLeft(find.text('Bewaard')).dy;

    await tester.pump(const Duration(seconds: 3));
    final fades = <double>[];
    final tops = <double>[];
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 10));
      if (find.text('Bewaard').evaluate().isEmpty) break;
      fades.add(seen(tester, 'Bewaard'));
      tops.add(tester.getTopLeft(find.text('Bewaard')).dy);
    }
    expect(find.text('Bewaard'), findsNothing);

    // Seen on its way out for most of the time, sinking as it goes.
    expect(fades.where((f) => f > 0.05 && f < 0.95).length, greaterThan(12));
    for (var i = 1; i < fades.length; i++) {
      expect(fades[i], lessThanOrEqualTo(fades[i - 1] + 1e-9));
      expect(fades[i - 1] - fades[i], lessThan(0.2), reason: 'step $i');
      expect(tops[i], greaterThanOrEqualTo(tops[i - 1] - 1e-9));
    }
    expect(tops.last, greaterThan(top + 15));
  });

  testWidgets('ook als je ze zelf wegdoet terwijl ze nog komt', (tester) async {
    await pump(tester);
    showMessage(page, MessageKind.done, 'Bewaard');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    final before = seen(tester, 'Bewaard');
    ScaffoldMessenger.of(page).hideCurrentSnackBar();
    await tester.pump();
    expect(seen(tester, 'Bewaard'), closeTo(before, 0.1));
    await tester.pumpAndSettle();
    expect(find.text('Bewaard'), findsNothing);
  });
}
