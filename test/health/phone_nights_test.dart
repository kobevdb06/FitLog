import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/features/health/data/phone_nights.dart';
import 'package:fitlog/features/health/data/screen_times.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';
import 'fake_screen_times.dart';

/// The nights a phone knows, as they end up in the log (DECISIONS 405).
void main() {
  late AppDatabase db;
  late FakeScreenTimes screen;
  late PhoneNights nights;

  /// December 2026.
  DateTime at(int day, int hour, [int minute = 0]) =>
      DateTime(2026, 12, day, hour, minute);

  /// On the phone in the evening of [day], and the next morning.
  void slept(int day, {int bed = 23, int up = 7}) {
    screen.spells
      ..add((at(day, bed - 1), at(day, bed)))
      ..add((at(day + 1, up), at(day + 1, up, 20)));
  }

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(phoneSleepEnabled: Value(true)),
    );
    screen = FakeScreenTimes();
    nights = PhoneNights(db, screen);
  });
  tearDown(() => db.close());

  Future<List<SleepEntryRow>> all() => db.select(db.sleepEntriesTable).get();

  test('the first time it fills in every night the phone remembers', () async {
    slept(27);
    slept(28, up: 6);

    expect(await nights.fill(now: at(29, 8)), 2);

    final rows = await all();
    expect(rows.map((r) => r.source), [kPhoneNight, kPhoneNight]);
    expect(rows.last.fellAsleepAt, at(28, 23).millisecondsSinceEpoch);
    expect(rows.last.wokeAt, at(29, 6).millisecondsSinceEpoch);
    expect((await db.settingsDao.getSettings()).phoneSleepUntil, 20261229);
  });

  test('to the minute, so every screen says the same length', () async {
    screen.spells
      ..add((at(28, 22), DateTime(2026, 12, 28, 23, 0, 50)))
      ..add((DateTime(2026, 12, 29, 7, 0, 10), at(29, 7, 20)));
    await nights.fill(now: at(29, 8));
    final row = (await all()).single;
    expect(row.fellAsleepAt, at(28, 23).millisecondsSinceEpoch);
    expect(row.wokeAt, at(29, 7).millisecondsSinceEpoch);
  });

  test('switched off, or not let in, it looks at nothing', () async {
    slept(28);
    screen.answer = ScreenAccess.missing;
    expect(await nights.fill(now: at(29, 8)), isNull);

    screen.answer = ScreenAccess.granted;
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(phoneSleepEnabled: Value(false)),
    );
    expect(await nights.fill(now: at(29, 8)), isNull);
    expect(await all(), isEmpty);
  });

  test('what you filled in yourself stays', () async {
    await db.recoveryDao.setSleep(
      fellAsleepAt: at(28, 23, 45),
      wokeAt: at(29, 6, 50),
    );
    slept(28);

    expect(await nights.fill(now: at(29, 8)), 0);

    final row = (await all()).single;
    expect(row.source, isNull);
    expect(row.fellAsleepAt, at(28, 23, 45).millisecondsSinceEpoch);
  });

  test('and so does a night from a watch', () async {
    await db.recoveryDao.setSleep(
      fellAsleepAt: at(28, 23, 20),
      wokeAt: at(29, 6, 40),
    );
    await db
        .update(db.sleepEntriesTable)
        .write(const SleepEntriesTableCompanion(source: Value('watch')));
    slept(28);

    expect(await nights.fill(now: at(29, 8)), 0);
    expect((await all()).single.source, 'watch');
  });

  test('a night you took out does not come back', () async {
    slept(28);
    await nights.fill(now: at(29, 8));
    await db.recoveryDao.clearSleep(at(29, 7));

    expect(await nights.fill(now: at(29, 9)), 0);
    slept(29);
    expect(await nights.fill(now: at(30, 8)), 1);
    expect((await all()).single.wokeAt, at(30, 7).millisecondsSinceEpoch);
  });

  test('today is looked at again: the longest rest counts', () async {
    // To bed late, up for a moment at five, and asleep again until ten.
    screen.spells
      ..add((at(28, 21), at(29, 1, 30)))
      ..add((at(29, 5, 5), at(29, 5, 30)));
    await nights.fill(now: at(29, 5, 30));
    expect((await all()).single.wokeAt, at(29, 5, 5).millisecondsSinceEpoch);
    // Unchanged: nothing new to tell.
    expect(await nights.fill(now: at(29, 5, 40)), 0);

    screen.spells.add((at(29, 10), at(29, 10, 5)));
    expect(await nights.fill(now: at(29, 10, 5)), 1);
    expect((await all()).single.wokeAt, at(29, 10).millisecondsSinceEpoch);
  });

  test('a night you corrected is yours from then on', () async {
    slept(28);
    await nights.fill(now: at(29, 8));
    await db.recoveryDao.setSleep(
      fellAsleepAt: at(28, 23, 30),
      wokeAt: at(29, 7),
    );

    await nights.fill(now: at(29, 9));
    final row = (await all()).single;
    expect(row.source, isNull);
    expect(row.fellAsleepAt, at(28, 23, 30).millisecondsSinceEpoch);
  });

  test('no night this morning: it is looked for again', () async {
    expect(await nights.fill(now: at(29, 8)), 0);
    expect((await db.settingsDao.getSettings()).phoneSleepUntil, isNull);
    slept(28);
    expect(await nights.fill(now: at(29, 9)), 1);
  });

  test('disconnecting Health Connect leaves these nights alone', () async {
    slept(28);
    await nights.fill(now: at(29, 8));
    await db.healthDao.forgetImported();
    expect(await all(), hasLength(1));
  });

  test('the glances of a night are read again, not kept', () async {
    slept(28);
    screen.spells.add((at(29, 3, 12), at(29, 3, 14)));
    expect(await nights.glances(at(29, 7), now: at(29, 8)), [at(29, 3, 12)]);

    screen.answer = ScreenAccess.missing;
    expect(await nights.glances(at(29, 7), now: at(29, 8)), isEmpty);
  });
}
