import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/app/app_state.dart';
import '../../../core/db/database.dart';
import '../../../core/providers/core_providers.dart';
import '../../chat/presentation/chat_providers.dart';
import '../../morning/data/morning_reporter.dart';
import '../data/phone_nights.dart';
import '../data/screen_times.dart';

/// Overridden in tests with a phone that remembers what the test says.
final screenTimesProvider = Provider<ScreenTimes>(
  (ref) => const AndroidScreenTimes(),
);

/// Whether FitLog may read the screen times; asked again whenever the app
/// comes back in sight, for that is when the answer changes.
final screenAccessProvider = FutureProvider<ScreenAccess>(
  (ref) => ref.watch(screenTimesProvider).access(),
);

/// Whether the night comes in by itself: switched on, and let in.
final phoneSleepOnProvider = Provider<bool>(
  (ref) =>
      (ref.watch(settingsProvider).value?.phoneSleepEnabled ?? false) &&
      ref.watch(screenAccessProvider).value == ScreenAccess.granted,
);

/// When FitLog last looked for a night, or null when it has not yet.
final phoneSleepProvider = NotifierProvider<PhoneSleep, DateTime?>(
  PhoneSleep.new,
);

/// Switching the night from the phone on and off, and filling it in.
class PhoneSleep extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;

  bool _busy = false;

  PhoneNights get _nights =>
      PhoneNights(ref.read(databaseProvider), ref.read(screenTimesProvider));

  Future<void> _set(bool on) => ref
      .read(databaseProvider)
      .settingsDao
      .updateSettings(AppSettingsTableCompanion(phoneSleepEnabled: Value(on)));

  /// Switches it on and, when Android does not let FitLog in yet, opens the
  /// page where the user does. False when this phone has no such page.
  Future<bool> enable() async {
    await _set(true);
    final screen = ref.read(screenTimesProvider);
    if (await screen.access() == ScreenAccess.granted) {
      ref.invalidate(screenAccessProvider);
      await fill();
      return true;
    }
    return screen.askAccess();
  }

  /// Stops looking. The nights already there stay.
  Future<void> disable() => _set(false);

  /// Fills in what the phone knows. Does nothing while locked or switched
  /// off, and never fails: a night can always be typed in.
  Future<void> fill({DateTime? now}) async {
    if (_busy || ref.read(appControllerProvider) is! AppReady) return;
    _busy = true;
    final moment = now ?? DateTime.now();
    try {
      final written = await _nights.fill(now: moment);
      if (!ref.mounted || written == null) return;
      state = moment;
      // This morning's report was made without the night: now it is there
      // (DECISIONS 256).
      if (written > 0) {
        await renewMorningForNight(
          ref.read(databaseProvider),
          now: moment,
          clientFactory: ref.read(coachClientFactoryProvider),
        );
      }
    } on Object {
      // The plus on Herstel is still there, and so is the next opening.
    } finally {
      _busy = false;
    }
  }

  /// When the user looked at the phone that night; empty when unknown.
  Future<List<DateTime>> glances(DateTime wakeDay) async {
    try {
      return await _nights.glances(wakeDay);
    } on Object {
      return const [];
    }
  }
}
