import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/calc/recovery.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/widgets/charts.dart';
import 'package:fitlog/features/health/data/health_importer.dart';
import 'package:fitlog/features/health/data/health_source.dart';
import 'package:fitlog/features/health/domain/health_overview.dart';
import 'package:fitlog/features/health/presentation/health_overview_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// Gezondheid: every night, reading and heart rate in one place.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  final now = DateTime(2026, 10, 1, 9);

  SleepEntryRow night(int daysAgo, {int hours = 8, String? source}) {
    final woke = DateTime(now.year, now.month, now.day - daysAgo, 7);
    return SleepEntryRow(
      id: '$daysAgo',
      fellAsleepAt: woke
          .subtract(Duration(hours: hours))
          .millisecondsSinceEpoch,
      wokeAt: woke.millisecondsSinceEpoch,
      source: source,
    );
  }

  group('de nachten', () {
    test('de laatste, het gemiddelde, en alles van de maand', () {
      final overview = sleepOverview(
        [night(1, hours: 6), night(0, hours: 8), night(40)],
        const [],
        now: now,
      );

      expect(overview.nights, hasLength(2));
      expect(overview.last!.length, const Duration(hours: 8));
      expect(overview.last!.score, 100);
      expect(overview.average, const Duration(hours: 7));
    });

    test('zonder nachten: niets', () {
      final overview = sleepOverview(const [], const [], now: now);

      expect(overview.last, isNull);
      expect(overview.average, isNull);
    });
  });

  group('HRV en rusthartslag', () {
    test('de laatste, het gewone en de lijn, oudste eerst', () {
      final days = [
        for (var d = 5; d >= 0; d--)
          VitalsDay(
            day: DateTime(now.year, now.month, now.day - d),
            hrvMs: 40.0 + d,
            restingHr: d.isEven ? 55 : null,
          ),
      ];

      final hrv = readingOverview(days, (d) => d.hrvMs, now: now);
      final resting = readingOverview(days, (d) => d.restingHr, now: now);

      expect(hrv.latest, 40);
      expect(hrv.usual, 42.5);
      expect(hrv.series.first.value, 45);
      expect(resting.series, hasLength(3));
    });

    test('wat ouder is dan een maand, valt weg', () {
      final overview = readingOverview(
        [VitalsDay(day: DateTime(2026, 8, 1), hrvMs: 50)],
        (d) => d.hrvMs,
        now: now,
      );

      expect(overview.latest, isNull);
    });
  });

  group('het scherm', () {
    late AppDatabase db;
    late ProviderContainer container;

    setUp(() async {
      db = createTestDatabase();
      await db.settingsDao.ensureInitialized();
      container = ProviderContainer(
        overrides: [databaseProvider.overrideWithValue(db)],
      );
    });

    tearDown(() async {
      container.dispose();
      await db.close();
    });

    Future<void> pumpScreen(WidgetTester tester, {double width = 1100}) async {
      tester.view.physicalSize = Size(width, 3600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      // Noon: at one in the night, a night that ends at seven - and a
      // session at four - are still to come, and the screen rightly shows
      // neither.
      final clock = DateTime.now();
      await tester.pumpWidget(
        wrapWithContainer(
          container,
          HealthOverviewScreen(
            now: DateTime(clock.year, clock.month, clock.day, 12),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('met een horloge staat alles erop', (tester) async {
      final today = DateTime.now();
      DateTime day(int ago, int hour) =>
          DateTime(today.year, today.month, today.day - ago, hour);
      await tester.runAsync(() async {
        await db.settingsDao.updateSettings(
          const AppSettingsTableCompanion(healthConnectEnabled: Value(true)),
        );
        await HealthImporter(db).apply(
          HealthSnapshot(
            nights: [
              ImportedNight(
                fellAsleepAt: day(1, 23),
                wokeAt: day(0, 6),
                source: 'com.example.watch',
              ),
            ],
            hrv: [
              for (var d = 0; d < 3; d++)
                ImportedReading(at: day(d, 3), value: 48),
            ],
            restingHr: [ImportedReading(at: day(0, 8), value: 54)],
            cardio: [
              ImportedCardio(
                id: 'r1',
                start: day(2, 18),
                end: day(2, 18).add(const Duration(minutes: 42)),
                kind: CardioKind.running,
                source: 'com.strava',
              ),
            ],
          ),
        );
        await db
            .into(db.workoutsTable)
            .insert(
              WorkoutsTableCompanion.insert(
                id: 'w1',
                name: 'Push',
                // Vandaag vroeg: altijd in deze week, ook op een maandag.
                startedAt: day(0, 4).millisecondsSinceEpoch,
                endedAt: Value(day(0, 5).millisecondsSinceEpoch),
                avgHeartRate: const Value(115),
                maxHeartRate: const Value(150),
              ),
            );
      });
      await pumpScreen(tester);

      expect(find.text('7 u'), findsWidgets);
      expect(find.text('48 ms'), findsWidgets);
      expect(find.text('54 bpm'), findsWidgets);
      expect(find.text('42 min'), findsOneWidget);
      expect(find.textContaining('Verbind Health Connect'), findsNothing);
      expect(find.text('Hartslag tijdens trainingen'), findsOneWidget);

      // Een tik op een getal: de 30 dagen, en wat het zegt.
      await tester.tap(find.text('HRV'));
      await tester.pumpAndSettle();
      expect(find.byType(TrendLineChart), findsOneWidget);
      expect(find.textContaining('Hoger dan gewoonlijk'), findsOneWidget);
      Navigator.of(tester.element(find.byType(TrendLineChart))).pop();
      await tester.pumpAndSettle();

      // En op een smalle gsm past het ook.
      await pumpScreen(tester, width: 360);
      expect(tester.takeException(), isNull);
    });

    testWidgets('slaap over 30 dagen: gemiddeld, een balkje per nacht, en de '
        'fasen bij de nacht zelf, niet hier', (tester) async {
      final today = DateTime.now();
      await tester.runAsync(
        () => db.recoveryDao.setSleep(
          fellAsleepAt: DateTime(today.year, today.month, today.day - 1, 23),
          wokeAt: DateTime(today.year, today.month, today.day, 7),
          lightMinutes: 240,
          remMinutes: 100,
          deepMinutes: 80,
        ),
      );
      await pumpScreen(tester);

      expect(find.textContaining('Gemiddeld, slaapscore'), findsOneWidget);
      expect(find.byType(DayBars), findsOneWidget);
      // Wat de score is, met alle 30 nachten, achter een tik op de kaart.
      await tester.tap(find.text('Slaap'));
      await tester.pumpAndSettle();
      expect(find.textContaining('eigen getal van 0 tot 100'), findsOneWidget);
      Navigator.of(tester.element(find.text('Slaapscore'))).pop();
      await tester.pumpAndSettle();
      // Last night's stages are on Herstel and in Alle nachten.
      expect(find.text('Fasen van die nacht'), findsNothing);
      // And your weight is in Lichaamsmetingen: here only the way there.
      expect(find.text('Gewicht'), findsOneWidget);
      expect(find.text('Bij je lichaamsmetingen'), findsOneWidget);
    });

    testWidgets('zonder horloge: wat je zelf invult, en hoe je meer krijgt', (
      tester,
    ) async {
      // Before the screen's noon, whatever the hour the test runs at.
      final today = DateTime.now();
      await tester.runAsync(
        () => db.recoveryDao.setSleep(
          fellAsleepAt: DateTime(today.year, today.month, today.day - 1, 23),
          wokeAt: DateTime(today.year, today.month, today.day, 7),
        ),
      );
      await pumpScreen(tester);

      expect(find.textContaining('Verbind Health Connect'), findsOneWidget);
      expect(find.textContaining('slaapscore\u00a0100'), findsOneWidget);
      // Wat alleen een horloge meet, staat er dan niet leeg bij.
      expect(find.text('HRV'), findsNothing);
      expect(find.text('Hartslag tijdens trainingen'), findsNothing);
    });
  });
}
