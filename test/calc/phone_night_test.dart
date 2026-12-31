import 'package:flutter_test/flutter_test.dart';
import 'package:fitlog/core/calc/phone_night.dart';

/// 30 December, waking up on it.
final DateTime wakeDay = DateTime(2026, 12, 30);

DateTime at(int hour, [int minute = 0, int day = 30]) =>
    DateTime(2026, 12, day, hour, minute);
DateTime eve(int hour, [int minute = 0]) => at(hour, minute, 29);

/// The screen was on from the first to the second of each pair.
List<ScreenMoment> used(List<(DateTime, DateTime)> spells) => [
  for (final (on, off) in spells) ...[
    ScreenMoment(on, on: true),
    ScreenMoment(off, on: false),
  ],
];

PhoneNight? night(List<(DateTime, DateTime)> spells, {DateTime? now}) =>
    nightFromScreen(used(spells), wakeDay: wakeDay, now: now ?? at(15));

void main() {
  test('the longest dark spell is the night', () {
    final found = night([
      (eve(18), eve(18, 20)),
      (eve(21), eve(23, 10)),
      (at(6, 30), at(6, 45)),
      (at(8), at(12)),
    ])!;
    expect(found.fellAsleepAt, eve(23, 10));
    expect(found.wokeAt, at(6, 30));
    expect(found.glances, isEmpty);
  });

  test('a glance in the night does not cut it in two', () {
    final found = night([
      (eve(22), eve(23, 10)),
      (at(3, 12), at(3, 14)),
      (at(6, 30), at(6, 45)),
    ])!;
    expect(found.fellAsleepAt, eve(23, 10));
    expect(found.wokeAt, at(6, 30));
    expect(found.glances, [at(3, 12)]);
  });

  test('nor do several, whichever stretch is the longest', () {
    final found = night([
      (eve(22), eve(23)),
      (at(1), at(1, 5)),
      (at(2, 30), at(2, 31)),
      (at(4), at(4, 10)),
      (at(7), at(7, 45)),
    ])!;
    expect(found.fellAsleepAt, eve(23));
    expect(found.wokeAt, at(7));
    expect(found.glances, [at(1), at(2, 30), at(4)]);
  });

  test('an hour on the phone in the night does', () {
    final found = night([
      (eve(22), eve(22, 30)),
      (at(2), at(3)),
      (at(8), at(9)),
    ])!;
    expect(found.fellAsleepAt, at(3));
    expect(found.wokeAt, at(8));
  });

  test('an evening in front of the television is not sleep', () {
    // Two hours of film, a look at the phone, then bed.
    final found = night([
      (eve(20), eve(20, 30)),
      (eve(22, 40), eve(22, 42)),
      (at(6, 30), at(7)),
    ])!;
    expect(found.fellAsleepAt, eve(22, 42));
  });

  test('switching the alarm off is waking up, not a glance', () {
    // The alarm at half past six, the phone in a pocket until nine.
    final found = night([
      (eve(22), eve(23)),
      (at(6, 30), at(6, 31)),
      (at(9), at(10)),
    ])!;
    expect(found.wokeAt, at(6, 30));
  });

  test('a night after midnight, and a long lie-in', () {
    final found = night([(eve(20), at(1, 40)), (at(11, 5), at(11, 30))])!;
    expect(found.fellAsleepAt, at(1, 40));
    expect(found.wokeAt, at(11, 5));
  });

  test('a phone in a locker all day is not a night', () {
    // Up all night on the phone, then eight hours of work.
    expect(
      night([(eve(20), at(6)), (at(13, 30), at(14))]),
      isNull,
    );
  });

  test('a phone put away before the evening says nothing', () {
    expect(night([(eve(16), eve(17)), (at(7), at(8))]), isNull);
  });

  test('nor does one left at home until the afternoon', () {
    expect(night([(eve(21), eve(23)), (at(14, 30), at(15))]), isNull);
  });

  test('two hours of darkness are no night', () {
    expect(
      night([
        (eve(18), at(1)),
        (at(3), at(5, 30)),
        (at(7, 30), at(12)),
      ]),
      isNull,
    );
  });

  test('nothing known is no night, not a whole one', () {
    expect(night([]), isNull);
    // The list starts in the morning: Android had forgotten the evening.
    expect(night([(at(7), at(8))]), isNull);
    // Still dark: nobody has woken up yet.
    expect(night([(eve(21), eve(23))]), isNull);
  });

  test('a look before five is not yet a morning', () {
    final spells = [(eve(22), eve(23)), (at(4, 10), at(4, 12))];
    expect(night(spells, now: at(4, 11)), isNull);
    // And later that morning it is a glance.
    final later = night([...spells, (at(7), at(7, 20))], now: at(7, 5))!;
    expect(later.wokeAt, at(7));
    expect(later.glances, [at(4, 10)]);
  });

  test('the screen being on at this very moment ends the night', () {
    final found = nightFromScreen(
      [
        ScreenMoment(eve(22), on: true),
        ScreenMoment(eve(23), on: false),
        ScreenMoment(at(7), on: true),
      ],
      wakeDay: wakeDay,
      now: at(7, 1),
    )!;
    expect(found.wokeAt, at(7));
  });

  test('switched off for the night: two dark moments are one', () {
    final found = nightFromScreen(
      [
        ScreenMoment(eve(22), on: true),
        ScreenMoment(eve(23), on: false),
        ScreenMoment(eve(23, 1), on: false),
        ScreenMoment(at(7), on: true),
      ],
      wakeDay: wakeDay,
      now: at(8),
    )!;
    expect(found.fellAsleepAt, eve(23));
  });
}
