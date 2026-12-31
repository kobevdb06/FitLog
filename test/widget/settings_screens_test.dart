import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/widgets/rows.dart';
import 'package:fitlog/core/widgets/settings_list.dart';
import 'package:fitlog/core/providers/core_providers.dart';
import 'package:fitlog/core/widgets/numeric_keypad.dart';
import 'package:fitlog/core/security/secret_store.dart';
import 'package:fitlog/features/settings/presentation/display_settings_screen.dart';
import 'package:fitlog/features/settings/presentation/exact_timer_tile.dart';
import 'package:fitlog/features/settings/presentation/live_update_tile.dart';
import 'package:fitlog/features/settings/presentation/notification_settings_screen.dart';
import 'package:fitlog/features/settings/presentation/recovery_settings_screen.dart';
import 'package:fitlog/features/settings/presentation/settings_screen.dart';
import 'package:fitlog/features/settings/presentation/settings_tiles.dart';
import 'package:fitlog/features/settings/presentation/training_settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Instellingen, in order: a hub grouped by what you are doing, and a screen
/// per subject behind it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        secretStoreProvider.overrideWithValue(InMemorySecretStore()),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  /// The widest single line the text actually occupies.
  double widthOf(WidgetTester tester, String text) =>
      tester.getSize(find.text(text)).width;

  Future<void> pump(
    WidgetTester tester, {
    Widget screen = const TrainingSettingsScreen(),
    Size size = const Size(360, 2400),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      wrapWithContainer(
        container,
        MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: screen,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<AppSettingsRow> settings(WidgetTester tester) async =>
      (await tester.runAsync(db.settingsDao.getSettings))!;

  const screens = <String, Widget>{
    'Instellingen': SettingsScreen(),
    'Training': TrainingSettingsScreen(),
    'Meldingen': NotificationSettingsScreen(),
    'Herstel': RecoverySettingsScreen(),
    'Weergave en eenheden': DisplaySettingsScreen(),
  };

  group('het overzicht', () {
    testWidgets('gegroepeerd: trainen, herstel, de app', (tester) async {
      await pump(tester, screen: const SettingsScreen());

      double top(String text) => tester.getTopLeft(find.text(text).first).dy;
      expect(top('Trainen'), lessThan(top('Training')));
      expect(top('Training'), lessThan(top('Herstel')));
      expect(top('Herstel'), lessThan(top('App')));
      expect(top('App'), lessThan(top('Meldingen')));
      expect(top('Meldingen'), lessThan(top('Weergave en eenheden')));
      // The grab bag is gone.
      expect(find.text('Workout-voorkeuren'), findsNothing);
    });

    testWidgets('elk onderdeel zegt wat erin zit', (tester) async {
      await pump(tester, screen: const SettingsScreen());

      expect(
        find.text('Rusttimer, records, ochtendrapport en weekoverzicht'),
        findsOneWidget,
      );
      expect(
        find.text('Thema, kg of lb, cm of inch, km of mi'),
        findsOneWidget,
      );
      expect(
        find.text('Je nacht vanzelf, slaapfasen en alcohol'),
        findsOneWidget,
      );
    });
  });

  group('training', () {
    const longest = 'Opwarmsets in de ladder';

    testWidgets('the longest title gets a usable width', (tester) async {
      await pump(tester);

      // A single character is around 10 logical pixels wide. Anything near
      // that is the bug: the text is being wrapped one letter per line.
      expect(
        widthOf(tester, longest),
        greaterThan(80),
        reason: 'the title was squeezed to a column of characters',
      );
    });

    testWidgets('and keeps one at a large system font', (tester) async {
      await pump(tester, textScale: 1.6);

      expect(widthOf(tester, longest), greaterThan(80));
    });

    testWidgets('and on a narrow phone', (tester) async {
      await pump(tester, size: const Size(320, 2400));

      expect(widthOf(tester, longest), greaterThan(80));
    });

    testWidgets('opwarmen en RPE staan niet meer onder de rusttimer', (
      tester,
    ) async {
      await pump(tester);

      double top(String text) => tester.getTopLeft(find.text(text).first).dy;
      expect(top('Tijdens een training'), lessThan(top('Warming-up sets')));
      expect(top('Tijdens een training'), lessThan(top('RPE bijhouden')));
      expect(top('Rusttimer'), lessThan(top('Standaard rusttijd')));
    });

    testWidgets('een eigen rusttijd staat er, en in de lijst', (tester) async {
      await tester.runAsync(
        () => db.settingsDao.updateSettings(
          const AppSettingsTableCompanion(defaultRestSeconds: Value(150)),
        ),
      );
      await pump(tester);

      expect(find.text('150 sec'), findsOneWidget);
      await tester.tap(find.byTooltip('Standaard rusttijd'));
      await tester.pumpAndSettle();
      expect(find.text('150 sec'), findsNWidgets(2));
      expect(find.text('Andere tijd'), findsOneWidget);

      await tester.tap(find.text('120 sec'));
      await tester.pumpAndSettle();
      expect((await settings(tester)).defaultRestSeconds, 120);
    });

    testWidgets('the choices are all still there and pick', (tester) async {
      await pump(tester);

      await tester.tap(find.byTooltip('Warming-up sets'));
      await tester.pumpAndSettle();
      for (final label in ['Geen', '1 set', '2 sets', '3 sets', '5 sets']) {
        expect(find.text(label), findsWidgets);
      }

      await tester.tap(find.text('3 sets').last);
      await tester.pumpAndSettle();

      expect((await settings(tester)).defaultWarmupSets, 3);
    });

    testWidgets('de hint per oefening staat aan, en gaat uit', (tester) async {
      await pump(tester);

      final hint = find.widgetWithText(SwitchListTile, 'Hint per oefening');
      expect(tester.widget<SwitchListTile>(hint).value, isTrue);

      await tester.tap(hint);
      await tester.pumpAndSettle();

      expect((await settings(tester)).progressionHints, isFalse);
    });
  });

  group('stang en schijven', () {
    Finder key(String label) => find.descendant(
      of: find.byType(NumericKeypad),
      matching: find.text(label),
    );

    Future<List<double>> plates(WidgetTester tester) async =>
        decodePlates((await settings(tester)).availablePlatesKg);

    testWidgets('een eigen schijf erbij, en weer weg', (tester) async {
      await pump(tester);

      await tester.ensureVisible(find.text('Schijf toevoegen'));
      await tester.tap(find.text('Schijf toevoegen'));
      await tester.pumpAndSettle();
      for (final label in ['0', ',', '5']) {
        await tester.tap(key(label));
        await tester.pump();
      }
      await tester.tap(find.bySemanticsLabel('Klaar'));
      await tester.pumpAndSettle();

      expect(await plates(tester), contains(0.5));
      expect(find.text('0,5 kg'), findsOneWidget);
      expect(find.text('Standaardset in kg terugzetten'), findsOneWidget);

      await tester.tap(find.byTooltip('Weghalen'));
      await tester.pumpAndSettle();

      expect(await plates(tester), isNot(contains(0.5)));
      expect(find.text('0,5 kg'), findsNothing);
    });

    testWidgets('in lb de echte lb-schijven, met de standaardset', (
      tester,
    ) async {
      await tester.runAsync(
        () => db.settingsDao.updateSettings(
          const AppSettingsTableCompanion(unitWeight: Value('lb')),
        ),
      );
      await pump(tester);

      // The kilo plates stored so far are kilo plates, shown as they are.
      expect(find.widgetWithText(InputChip, '44 lb'), findsOneWidget);
      for (final lb in ['45 lb', '35 lb', '25 lb', '10 lb', '5 lb', '2,5 lb']) {
        expect(find.text(lb), findsWidgets, reason: lb);
      }

      await tester.ensureVisible(find.text('Standaardset in lb terugzetten'));
      await tester.tap(find.text('Standaardset in lb terugzetten'));
      await tester.pumpAndSettle();

      final stored = await plates(tester);
      expect(stored, hasLength(6));
      expect(stored.first, closeTo(45 / 2.20462, 0.001));
      expect(find.widgetWithText(InputChip, '44 lb'), findsNothing);
      expect(find.text('Standaardset in lb terugzetten'), findsNothing);
    });
  });

  group('meldingen', () {
    testWidgets('alles wat piept of meldt, op een plek', (tester) async {
      await pump(tester, screen: const NotificationSettingsScreen());

      for (final title in [
        'Geluid bij einde rust en cardiodoel',
        'Klik bij het afvinken van een set',
        'Melding bij een nieuw record',
        'Ochtendrapport',
        'Weekoverzicht',
        'Supplementen',
        'Voeding',
        'Coach',
      ]) {
        expect(find.text(title), findsOneWidget, reason: title);
      }
    });

    group('workout in het eiland', () {
      /// The screen with Android answering [answers] in turn.
      Future<_LiveUpdates> pumpLive(
        WidgetTester tester,
        List<bool?> answers,
      ) async {
        final live = _LiveUpdates(answers);
        container.dispose();
        container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            secretStoreProvider.overrideWithValue(InMemorySecretStore()),
            exactRestTimerProvider.overrideWith((ref) async => true),
            liveUpdateSettingsProvider.overrideWithValue(live),
          ],
        );
        await pump(
          tester,
          screen: const NotificationSettingsScreen(),
          textScale: 1.4,
        );
        return live;
      }

      final tile = find.widgetWithText(ListTile, 'Training in het eiland');

      testWidgets('uit: zegt het, en een tik opent de pagina van Android', (
        tester,
      ) async {
        final live = await pumpLive(tester, [false]);

        expect(tile, findsOneWidget);
        expect(
          find.textContaining('Uit. Tik om het aan te zetten'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await tester.tap(tile);
        await tester.pump();

        expect(live.opened, 1);
      });

      testWidgets('terug van Android kijkt het opnieuw', (tester) async {
        await pumpLive(tester, [false, true]);

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('staat bovenaan'), findsOneWidget);
      });

      testWidgets('zonder die schakelaar bij Android: geen regel', (
        tester,
      ) async {
        await pumpLive(tester, [null]);

        expect(tile, findsNothing);
      });
    });

    group('rusttimer op de seconde', () {
      /// The screen with Android answering [answers] in turn, one per ask.
      Future<void> pumpAsking(WidgetTester tester, List<bool> answers) async {
        final queue = [...answers];
        container.dispose();
        container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            secretStoreProvider.overrideWithValue(InMemorySecretStore()),
            exactRestTimerProvider.overrideWith(
              (ref) async => queue.length > 1 ? queue.removeAt(0) : queue.first,
            ),
          ],
        );
        await pump(
          tester,
          screen: const NotificationSettingsScreen(),
          textScale: 1.4,
        );
      }

      testWidgets('zonder toestemming zegt hij wat je mist, en waar je het '
          'aanzet', (tester) async {
        await pumpAsking(tester, [false]);

        final tile = find.widgetWithText(ListTile, 'Meldingen op tijd');
        expect(tile, findsOneWidget);
        expect(find.textContaining('Uit. Android'), findsOneWidget);
        expect(tester.widget<ListTile>(tile).onTap, isNotNull);
        expect(tester.takeException(), isNull);
      });

      testWidgets('met toestemming is er niets meer te doen', (tester) async {
        await pumpAsking(tester, [true]);

        final tile = find.widgetWithText(ListTile, 'Meldingen op tijd');
        expect(find.textContaining('Aan.'), findsOneWidget);
        expect(tester.widget<ListTile>(tile).onTap, isNull);
      });

      testWidgets('terug van de systeempagina kijkt hij opnieuw', (
        tester,
      ) async {
        await pumpAsking(tester, [false, true]);
        expect(find.textContaining('Uit. Android'), findsOneWidget);

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Aan.'), findsOneWidget);
      });
    });

    testWidgets('houdt Android ze tegen, dan staat er een knop', (
      tester,
    ) async {
      var allowed = false;
      container.dispose();
      container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          secretStoreProvider.overrideWithValue(InMemorySecretStore()),
          notificationsAllowedProvider.overrideWith((ref) async => allowed),
        ],
      );
      await pump(
        tester,
        screen: const NotificationSettingsScreen(),
        textScale: 1.4,
      );
      expect(find.text('Meldingen staan uit'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Aanzetten'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Back from Android's page, switched on.
      allowed = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('Meldingen staan uit'), findsNothing);
    });

    testWidgets('de melding van het weekoverzicht staat aan, en gaat uit', (
      tester,
    ) async {
      await pump(tester, screen: const NotificationSettingsScreen());

      final week = find.widgetWithText(SwitchListTile, 'Weekoverzicht');
      await tester.ensureVisible(week);
      expect(tester.widget<SwitchListTile>(week).value, isTrue);

      await tester.tap(week);
      await tester.pumpAndSettle();

      expect((await settings(tester)).weekReviewNotify, isFalse);
    });
  });

  group('herstel', () {
    testWidgets('alcohol bijhouden gaat aan', (tester) async {
      await pump(tester, screen: const RecoverySettingsScreen());

      await tester.tap(find.text('Alcohol bijhouden'));
      await tester.pumpAndSettle();

      expect((await settings(tester)).trackAlcohol, isTrue);
    });
  });

  group('weergave en eenheden', () {
    testWidgets('grotere tekst staat uit, en gaat aan (DECISIONS 307)', (
      tester,
    ) async {
      await pump(tester, screen: const DisplaySettingsScreen());
      expect((await settings(tester)).largeText, isFalse);

      await tester.tap(find.text('Grotere tekst toestaan'));
      await tester.pumpAndSettle();

      expect((await settings(tester)).largeText, isTrue);
    });

    testWidgets('thema en eenheden kies je met een tik', (tester) async {
      await pump(tester, screen: const DisplaySettingsScreen());

      await tester.tap(find.text('Licht'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('lb'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('mi'));
      await tester.pumpAndSettle();

      final now = await settings(tester);
      expect(now.themeMode, 'light');
      expect(now.unitWeight, 'lb');
      expect(now.unitDistance, 'mi');
    });
  });

  for (final MapEntry(key: name, value: screen) in screens.entries) {
    testWidgets('$name: niets loopt over bij tekst 2,0 (DECISIONS 307)', (
      tester,
    ) async {
      await pump(
        tester,
        screen: screen,
        textScale: 2.0,
        size: const Size(360, 3600),
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: niets loopt over, op een smal toestel met grote '
        'letters', (tester) async {
      await pump(
        tester,
        screen: screen,
        textScale: 1.6,
        size: const Size(320, 2600),
      );

      expect(
        tester.takeException(),
        isNull,
        reason: 'a RenderFlex overflow is reported as an exception in tests',
      );
    });

    testWidgets('$name: elke keuzerij past op het scherm', (tester) async {
      // A phone with its display size turned up, and the largest text the
      // app allows: the warm-up row ran off the right edge there.
      await pump(
        tester,
        screen: screen,
        size: const Size(360, 2600),
        textScale: 1.4,
      );

      for (final row in tester.widgetList(
        find.byWidgetPredicate((w) => w is ChoiceBar || w is PickPill),
      )) {
        final rect = tester.getRect(find.byWidget(row));
        expect(rect.left, greaterThanOrEqualTo(12));
        expect(rect.right, lessThanOrEqualTo(360 - 12));
      }
    });
  }
}

/// Android's switch for live notifications, as far as these tests go.
class _LiveUpdates implements LiveUpdateSettings {
  _LiveUpdates(this.answers);

  final List<bool?> answers;
  var _asked = 0;
  var opened = 0;

  @override
  Future<bool?> allowed() async =>
      answers[_asked < answers.length ? _asked++ : answers.length - 1];

  @override
  Future<void> open() async => opened++;
}
