import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/app/app_state.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/security/key_manager.dart';
import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/features/health/data/screen_times.dart';
import 'package:fitlog/features/health/presentation/phone_sleep_providers.dart';
import 'package:fitlog/features/health/presentation/phone_sleep_screen.dart';
import 'package:fitlog/features/progress/presentation/recovery_screen.dart';
import 'package:fitlog/features/progress/presentation/sleep_section.dart';
import 'package:fitlog/features/progress/presentation/sleep_week_screen.dart';
import 'package:fitlog/routing/router.dart';
import 'package:fitlog/routing/routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../health/fake_screen_times.dart';
import 'helpers.dart';

/// The night from the phone, on screen (DECISIONS 405).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late FakeScreenTimes screen;
  ProviderContainer? container;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    screen = FakeScreenTimes(answer: ScreenAccess.missing);
  });
  tearDown(() async {
    container?.dispose();
    container = null;
    await db.close();
  });

  final today = DateTime.now();
  DateTime at(int day, int hour, [int minute = 0]) =>
      DateTime(today.year, today.month, today.day + day, hour, minute);

  Future<void> open(
    WidgetTester tester,
    String route, {
    Size size = const Size(360, 780),
    double letters = 1,
    ThemeData? theme,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = letters;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        appControllerProvider.overrideWith(() => _Ready(db)),
        screenTimesProvider.overrideWithValue(screen),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container!,
        child: MaterialApp.router(
          routerConfig: container!.read(routerProvider),
          theme: theme ?? AppTheme.dark,
          locale: const Locale('nl'),
          supportedLocales: const [Locale('nl')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
        ),
      ),
    );
    await tester.pump();
    container!.read(routerProvider).push(route);
    await tester.pumpAndSettle();
  }

  Finder inScreen(Type type) =>
      find.descendant(of: find.byType(type), matching: find.byType(Scrollable));

  Future<void> show(WidgetTester tester, Finder what, Type on) async {
    await tester.scrollUntilVisible(what, 150, scrollable: inScreen(on).first);
    await tester.ensureVisible(what);
    await tester.pumpAndSettle();
  }

  Future<void> switchOn() => db.settingsDao.updateSettings(
    const AppSettingsTableCompanion(phoneSleepEnabled: Value(true)),
  );

  /// A night the phone worked out: 23:10 to 06:30.
  Future<void> estimated() => db.recoveryDao.setPhoneNight(
    fellAsleepAt: at(-1, 23, 10),
    wokeAt: at(0, 6, 30),
  );

  testWidgets('from Herstel: what it reads, and the way to Android', (
    tester,
  ) async {
    await open(tester, Routes.muscleRecovery);
    final row = find.text('Vanzelf, met je gsm');
    await show(tester, row, RecoveryScreen);
    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(find.text('Je nacht staat er al als je opstaat'), findsOneWidget);
    expect(find.text('Niet welke apps je gebruikt'), findsOneWidget);
    await show(tester, find.text('Toegang geven'), PhoneSleepScreen);
    await tester.tap(find.text('Toegang geven'));
    await tester.pumpAndSettle();
    expect(screen.asked, 1);
    expect((await db.settingsDao.getSettings()).phoneSleepEnabled, isTrue);
  });

  testWidgets('it does not say "op je gsm" to who shares it with the coach', (
    tester,
  ) async {
    await open(tester, Routes.phoneSleep);
    expect(find.text('Het blijft op je gsm'), findsOneWidget);

    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(coachSeesHealth: Value(true)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Het blijft op je gsm'), findsNothing);
    expect(find.textContaining('De coach mag ze lezen'), findsOneWidget);
  });

  testWidgets('Android refuses it: three steps, and its page', (tester) async {
    await open(tester, Routes.phoneSleep);
    await show(tester, find.text('Het lukt niet'), PhoneSleepScreen);
    await tester.tap(find.text('Het lukt niet'));
    await tester.pumpAndSettle();
    expect(find.text('Houdt Android het tegen?'), findsOneWidget);
    expect(find.text('Open de app-info van FitLog'), findsOneWidget);
    await tester.tap(find.text('App-info openen'));
    await tester.pumpAndSettle();
    expect(screen.infoOpened, 1);
    expect(find.text('Houdt Android het tegen?'), findsNothing);
  });

  testWidgets('back with access: the nights it knows are there', (
    tester,
  ) async {
    screen.spells
      ..add((at(-2, 21), at(-2, 23)))
      ..add((at(-1, 6), at(-1, 6, 20)));
    await switchOn();
    await open(tester, Routes.phoneSleep);
    await show(tester, find.text('Toegang geven'), PhoneSleepScreen);

    screen.answer = ScreenAccess.granted;
    container!.invalidate(screenAccessProvider);
    await container!.read(phoneSleepProvider.notifier).fill();
    await tester.pumpAndSettle();

    expect(find.text('Je nacht vanzelf invullen'), findsOneWidget);
    expect(find.text('23:00 tot 06:00'), findsOneWidget);
    expect(find.text('Alle nachten'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect((await db.settingsDao.getSettings()).phoneSleepEnabled, isFalse);
    expect(find.text('23:00 tot 06:00'), findsNothing);
    // Switching off takes no night away.
    expect(await db.select(db.sleepEntriesTable).get(), hasLength(1));
  });

  testWidgets('Herstel says the night is an estimate', (tester) async {
    screen.answer = ScreenAccess.granted;
    await switchOn();
    await estimated();
    await open(tester, Routes.muscleRecovery);
    await show(
      tester,
      find.textContaining('Geschat met je gsm'),
      RecoveryScreen,
    );
    expect(find.textContaining('23:10'), findsOneWidget);
    // It comes by itself already.
    expect(find.text('Vanzelf, met je gsm'), findsNothing);
    expect(find.text('Van je horloge'), findsNothing);
  });

  testWidgets('no night recognised: why, once it has looked', (tester) async {
    screen.answer = ScreenAccess.granted;
    await switchOn();
    await open(tester, Routes.muscleRecovery);
    final why = find.text(
      'Je scherm bleef niet lang genoeg uit om een nacht te herkennen.',
    );
    expect(why, findsNothing);
    await container!.read(phoneSleepProvider.notifier).fill();
    await tester.pumpAndSettle();
    await show(tester, why, RecoveryScreen);
  });

  testWidgets('a phone that keeps nothing never offers it', (tester) async {
    screen.answer = ScreenAccess.unsupported;
    await open(tester, Routes.muscleRecovery);
    await show(tester, find.text('Afgelopen nacht invullen'), RecoveryScreen);
    expect(find.text('Vanzelf, met je gsm'), findsNothing);
  });

  testWidgets('correcting it: later asleep in one tap, then it is yours', (
    tester,
  ) async {
    screen
      ..answer = ScreenAccess.granted
      ..spells.addAll([
        (at(-1, 22), at(-1, 23, 10)),
        (at(0, 3, 12), at(0, 3, 14)),
        (at(0, 6, 30), at(0, 6, 40)),
      ]);
    await switchOn();
    await estimated();
    await open(tester, Routes.muscleRecovery);
    final night = find.textContaining('Geschat met je gsm');
    await show(tester, night, RecoveryScreen);
    await tester.tap(night);
    await tester.pumpAndSettle();

    // The heading on Herstel, and the sheet over it.
    expect(find.text('Afgelopen nacht'), findsNWidgets(2));
    if (today.hour >= 7) {
      expect(
        find.text(
          'Geschat met je gsm. Om 03:12 keek je even; dat telt niet als '
          'wakker.',
        ),
        findsOneWidget,
      );
    }
    await tester.tap(find.text('+1 uur'));
    await tester.pumpAndSettle();
    expect(find.text('Samen 6 u 20 slaap.'), findsOneWidget);
    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();

    final row = (await db.select(db.sleepEntriesTable).get()).single;
    expect(row.source, isNull);
    expect(row.fellAsleepAt, at(0, 0, 10).millisecondsSinceEpoch);
    expect(find.textContaining('Geschat met je gsm'), findsNothing);
  });

  testWidgets('the week says which nights are estimates', (tester) async {
    await db.recoveryDao.setPhoneNight(
      fellAsleepAt: at(-1, 23),
      wokeAt: at(0, 7),
    );
    await open(tester, Routes.sleepWeeks);
    await show(
      tester,
      find.textContaining('Geschat met je gsm.'),
      SleepWeekScreen,
    );
    expect(find.textContaining('Van je horloge'), findsNothing);
  });

  test('looks at the phone, in words', () {
    expect(glancesInWords(const []), 'Geschat met je gsm.');
    expect(
      glancesInWords([at(0, 1, 5), at(0, 3), at(0, 4, 20)]),
      'Geschat met je gsm. Om 01:05, 03:00 en 04:20 keek je even; dat telt '
      'niet als wakker.',
    );
  });

  for (final (name, theme) in [
    ('donker', AppTheme.dark),
    ('licht', AppTheme.light),
  ]) {
    testWidgets('it fits a small screen with very large letters, $name', (
      tester,
    ) async {
      await open(tester, Routes.phoneSleep, letters: 2, theme: theme);
      expect(tester.takeException(), isNull);
      await show(tester, find.text('Het lukt niet'), PhoneSleepScreen);
      await tester.tap(find.text('Het lukt niet'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      Navigator.of(tester.element(find.text('App-info openen'))).pop();
      await tester.pumpAndSettle();

      screen.answer = ScreenAccess.granted;
      await switchOn();
      await estimated();
      container!.invalidate(screenAccessProvider);
      await tester.pumpAndSettle();
      await show(tester, find.text('23:10 tot 06:30'), PhoneSleepScreen);
      await tester.tap(find.text('23:10 tot 06:30'));
      await tester.pumpAndSettle();
      expect(find.text('+15 min'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

class _Ready extends AppController {
  _Ready(this._db);

  final AppDatabase _db;

  @override
  AppState build() => AppReady(
    db: _db,
    security: const SecurityStatus(
      initialised: true,
      mode: LockMode.none,
      biometricEnabled: false,
      hasRecoveryPhrase: false,
      consecutiveFailures: 0,
      lastFailureAt: null,
    ),
  );
}
