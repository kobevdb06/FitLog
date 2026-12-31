/// The night, from when the screen of a phone went on and off
/// (DECISIONS 405).
///
/// A phone does not measure sleep. It knows when you put it down and when
/// you picked it up again, and for most people the longest such stretch of
/// the night is, give or take half an hour, how long they slept.
library;

/// The screen going on, or off.
class ScreenMoment {
  const ScreenMoment(this.at, {required this.on});

  final DateTime at;
  final bool on;
}

/// A night worked out from the screen.
class PhoneNight {
  const PhoneNight({
    required this.fellAsleepAt,
    required this.wokeAt,
    this.glances = const [],
  });

  final DateTime fellAsleepAt;
  final DateTime wokeAt;

  /// When you looked at the phone for a moment in between.
  final List<DateTime> glances;

  Duration get length => wokeAt.difference(fellAsleepAt);
}

/// Shorter than this is a nap, longer is a phone left somewhere.
const Duration kShortestPhoneNight = Duration(hours: 3);
const Duration kLongestPhoneNight = Duration(hours: 14);

/// Before this hour in the evening nobody's night starts: a phone put away
/// earlier says nothing about when its owner went to bed.
const int kEarliestBedHour = 19;

/// From this hour on, a dark screen is the day - a phone in a locker.
const int kLatestBedHour = 6;

/// Until this hour in the afternoon a night may last.
const int kLatestWakeHour = 14;

/// Between midnight and this hour a look at the phone is a look; from then
/// on it is waking up. An alarm switched off at half past six and a phone in
/// a pocket until nine would otherwise be a night until nine.
const int kMorningHour = 5;

/// How long a look may last, and how long it must be dark on both sides.
const Duration kLongestGlance = Duration(minutes: 15);
const Duration kDarkAroundGlance = Duration(minutes: 30);

/// The night that ended on [wakeDay], or null when [moments] - oldest first -
/// do not show one.
PhoneNight? nightFromScreen(
  List<ScreenMoment> moments, {
  required DateTime wakeDay,
  required DateTime now,
}) {
  DateTime hour(int hour, {int day = 0}) =>
      DateTime(wakeDay.year, wakeDay.month, wakeDay.day + day, hour);
  final morning = hour(kMorningHour);
  // Awake at four and looking: this night is not over.
  if (now.isBefore(morning)) return null;

  // Every stretch the screen was dark, with a moment known on both sides.
  // The first moment being "on" says nothing about how long it was dark.
  final dark = <({DateTime from, DateTime to})>[];
  DateTime? since;
  for (final moment in moments) {
    if (!moment.on) {
      since ??= moment.at;
    } else if (since != null) {
      dark.add((from: since, to: moment.at));
      since = null;
    }
  }

  // A look in the small hours joins the two sides again.
  final midnight = hour(0);
  final nights = <({DateTime from, DateTime to, List<DateTime> glances})>[];
  for (var i = 0; i < dark.length; i++) {
    final stretch = dark[i];
    final before = nights.lastOrNull;
    if (before != null &&
        !before.to.isBefore(midnight) &&
        before.to.isBefore(morning) &&
        stretch.from.difference(before.to) <= kLongestGlance &&
        dark[i - 1].to.difference(dark[i - 1].from) >= kDarkAroundGlance &&
        stretch.to.difference(stretch.from) >= kDarkAroundGlance) {
      nights.last = (
        from: before.from,
        to: stretch.to,
        glances: [...before.glances, before.to],
      );
    } else {
      nights.add((from: stretch.from, to: stretch.to, glances: const []));
    }
  }

  PhoneNight? longest;
  for (final (:from, :to, :glances) in nights) {
    if (from.isBefore(hour(kEarliestBedHour, day: -1)) ||
        !from.isBefore(hour(kLatestBedHour)) ||
        to.isBefore(morning) ||
        to.isAfter(hour(kLatestWakeHour))) {
      continue;
    }
    final night = PhoneNight(fellAsleepAt: from, wokeAt: to, glances: glances);
    if (night.length < kShortestPhoneNight ||
        night.length > kLongestPhoneNight) {
      continue;
    }
    if (longest == null || night.length > longest.length) longest = night;
  }
  return longest;
}
