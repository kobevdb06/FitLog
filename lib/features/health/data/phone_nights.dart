import 'package:drift/drift.dart' show Value;

import '../../../core/calc/phone_night.dart';
import '../../../core/db/database.dart';
import 'screen_times.dart';

/// How many mornings back FitLog looks. Android remembers a few days; asking
/// for more costs nothing and gives nothing.
const int kPhoneNightsBack = 7;

/// The screens show minutes; with the seconds in it, one of them could say
/// 7 u 20 and the next 7 u 21.
DateTime _toMinute(DateTime at) =>
    DateTime(at.year, at.month, at.day, at.hour, at.minute);

/// Fills in the nights the screen of this phone shows (DECISIONS 405).
class PhoneNights {
  const PhoneNights(this._db, this._screen);

  final AppDatabase _db;
  final ScreenTimes _screen;

  /// Fills in what is missing up to [now], and says how many nights are new
  /// or changed. Null when it is switched off, or may not look.
  ///
  /// A morning is filled in once: a night the user took out stays out. Only
  /// today's is looked at again, for whoever fell asleep once more.
  Future<int?> fill({required DateTime now}) async {
    final settings = await _db.settingsDao.getSettings();
    if (!settings.phoneSleepEnabled) return null;
    if (await _screen.access() != ScreenAccess.granted) return null;

    final moments = await _screen.moments(
      from: DateTime(now.year, now.month, now.day - kPhoneNightsBack, 12),
      to: now,
    );
    final until = settings.phoneSleepUntil ?? 0;
    var last = until;
    var written = 0;
    for (var back = kPhoneNightsBack - 1; back >= 0; back--) {
      final wakeDay = DateTime(now.year, now.month, now.day - back);
      final key = wakeDay.year * 10000 + wakeDay.month * 100 + wakeDay.day;
      final seen = key <= until;
      if (seen && back > 0) continue;
      final night = nightFromScreen(moments, wakeDay: wakeDay, now: now);
      if (night == null) continue;
      final stored = await _db.recoveryDao.setPhoneNight(
        fellAsleepAt: _toMinute(night.fellAsleepAt),
        wokeAt: _toMinute(night.wokeAt),
        onlyRefresh: seen,
      );
      if (stored) written++;
      last = key;
    }
    if (last != until) {
      await _db.settingsDao.updateSettings(
        AppSettingsTableCompanion(phoneSleepUntil: Value(last)),
      );
    }
    return written;
  }

  /// When the user looked at the phone during the night that ended on
  /// [wakeDay]. Read again each time: FitLog keeps only the two times.
  Future<List<DateTime>> glances(DateTime wakeDay, {DateTime? now}) async {
    if (await _screen.access() != ScreenAccess.granted) return const [];
    final moments = await _screen.moments(
      from: DateTime(wakeDay.year, wakeDay.month, wakeDay.day - 1, 12),
      to: DateTime(wakeDay.year, wakeDay.month, wakeDay.day, 15),
    );
    return nightFromScreen(
          moments,
          wakeDay: wakeDay,
          now: now ?? DateTime.now(),
        )?.glances ??
        const [];
  }
}
