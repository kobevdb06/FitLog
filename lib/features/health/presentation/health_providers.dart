import 'package:drift/drift.dart' show Value;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/app/app_state.dart';
import '../../../core/db/database.dart';
import '../../../core/providers/core_providers.dart';
import '../data/health_connect_source.dart';
import '../data/health_import.dart';
import '../data/health_importer.dart';
import '../data/health_source.dart';
import '../../chat/presentation/chat_providers.dart';
import '../../morning/data/morning_reporter.dart';

export '../data/health_import.dart'
    show
        kFirstImportReach,
        kImportInterval,
        kImportOverlap,
        kWriteReach,
        kWriteTimeout;

part 'health_providers.g.dart';

/// Where Health Connect is reached. Overridden in tests with one that
/// answers from memory.
@Riverpod(keepAlive: true)
HealthSource healthSource(Ref ref) => HealthConnectSource();

/// Whether Health Connect is on this phone and usable.
@riverpod
Future<HealthAvailability> healthAvailability(Ref ref) =>
    ref.watch(healthSourceProvider).availability();

/// What FitLog asks for but may not read, while connected. Asked again when
/// the screen comes back, so a change made in Health Connect itself shows.
@riverpod
Future<List<String>> healthMissingAccess(Ref ref) async {
  if (!ref.watch(healthConnectEnabledProvider)) return const [];
  return ref.watch(healthSourceProvider).missingAccess();
}

/// The sessions of the week from [start], newest first, with the heart rate
/// a watch measured during them where it did.
@riverpod
Stream<List<WorkoutRow>> workoutsInWeek(Ref ref, DateTime start) => ref
    .watch(databaseProvider)
    .healthDao
    .watchFinishedWorkoutsBetween(
      start,
      DateTime(start.year, start.month, start.day + 7),
    );

/// The watch's daily readings of the health screen's month, as stored - with
/// what [VitalsDay] leaves out, such as whether a resting heart rate was
/// worked out by FitLog.
@riverpod
Stream<List<DailyVitalsRow>> healthDays(Ref ref) => ref
    .watch(databaseProvider)
    .healthDao
    .watchVitalsSince(DateTime.now().subtract(const Duration(days: 30)));

/// The days of the week from [start], oldest first: steps and the rest.
@riverpod
Stream<List<DailyVitalsRow>> stepsInWeek(Ref ref, DateTime start) => ref
    .watch(databaseProvider)
    .healthDao
    .watchVitalsBetween(
      start,
      DateTime(start.year, start.month, start.day + 7),
    );

/// Whether the user connected it.
@riverpod
bool healthConnectEnabled(Ref ref) =>
    ref.watch(settingsProvider).value?.healthConnectEnabled ?? false;

/// Whether finished sessions are written to it as well.
@riverpod
bool healthConnectWritesWorkouts(Ref ref) {
  final settings = ref.watch(settingsProvider).value;
  return (settings?.healthConnectEnabled ?? false) &&
      (settings?.healthConnectWriteWorkouts ?? false);
}

class HealthSyncState {
  const HealthSyncState({this.busy = false, this.summary, this.error});

  final bool busy;

  /// What the last import in this session brought in.
  final ImportSummary? summary;
  final String? error;
}

/// Connecting, importing and disconnecting.
@Riverpod(keepAlive: true)
class HealthSync extends _$HealthSync {
  @override
  HealthSyncState build() => const HealthSyncState();

  bool get _appOpen => ref.read(appControllerProvider) is AppReady;

  /// Asks Health Connect for access and, when given, imports the last month.
  Future<bool> connect() async {
    final source = ref.read(healthSourceProvider);
    state = const HealthSyncState(busy: true);
    try {
      final granted = await source.requestAccess();
      if (!granted) {
        state = const HealthSyncState(
          error:
              'Health Connect gaf FitLog geen toegang. Je kan het opnieuw '
              'proberen, en per gegeven kiezen wat je deelt.',
        );
        return false;
      }
      await ref
          .read(databaseProvider)
          .settingsDao
          .updateSettings(
            const AppSettingsTableCompanion(healthConnectEnabled: Value(true)),
          );
      state = const HealthSyncState();
      await sync(force: true);
      return true;
    } on Object catch (error) {
      state = HealthSyncState(error: 'Verbinden lukte niet: $error');
      return false;
    }
  }

  /// Imports what is new since the last time.
  ///
  /// Does nothing when the app is locked, when Health Connect was never
  /// connected, or - unless [force] - when the last import was only minutes
  /// ago. Safe to call from anywhere, as often as you like.
  Future<void> sync({bool force = false, DateTime? now}) async {
    if (!_appOpen || state.busy) return;
    final moment = now ?? DateTime.now();
    // Straight from the database: the settings stream may have nobody
    // listening, and then it answers "still loading" (DECISIONS 130).
    final import = _import();
    final window = await import.due(now: moment, force: force);
    if (window == null) return;

    state = HealthSyncState(busy: true, summary: state.summary);
    try {
      final summary = await import.fetch(from: window.from, to: window.to);
      state = HealthSyncState(summary: summary);
      if (summary.nights > 0) {
        // A night that came after this morning's report: the report is
        // made again with it (DECISIONS 256). Never at the cost of the
        // import.
        try {
          await renewMorningForNight(
            ref.read(databaseProvider),
            now: moment,
            clientFactory: ref.read(coachClientFactoryProvider),
          );
        } on Object {
          // The button on the report still does it.
        }
      }
    } on Object catch (error) {
      state = HealthSyncState(
        summary: state.summary,
        error: 'Ophalen uit Health Connect lukte niet: $error',
      );
    }
    // And the other way: a session a failed write left behind gets another
    // chance here.
    await writeWorkouts(now: moment);
  }

  /// Asks for permission to write sessions and, when given, switches it on
  /// and writes the last month's.
  Future<bool> startWriting() async {
    final source = ref.read(healthSourceProvider);
    try {
      final granted = await source.requestWriteAccess();
      if (!granted) {
        state = HealthSyncState(
          summary: state.summary,
          error:
              'Health Connect gaf FitLog geen toestemming om trainingen te '
              'schrijven.',
        );
        return false;
      }
    } on Object catch (error) {
      state = HealthSyncState(
        summary: state.summary,
        error: 'Toestemming vragen lukte niet: $error',
      );
      return false;
    }
    await ref
        .read(databaseProvider)
        .settingsDao
        .updateSettings(
          const AppSettingsTableCompanion(
            healthConnectWriteWorkouts: Value(true),
          ),
        );
    await writeWorkouts();
    return true;
  }

  /// Stops writing new sessions. What was written stays in Health Connect:
  /// those are your sessions, wherever you look at them.
  Future<void> stopWriting() => ref
      .read(databaseProvider)
      .settingsDao
      .updateSettings(
        const AppSettingsTableCompanion(
          healthConnectWriteWorkouts: Value(false),
        ),
      );

  /// Writes every finished session of the last month that is not in Health
  /// Connect yet, and returns how many it wrote.
  ///
  /// Does nothing unless writing is switched on. Never throws: it runs right
  /// after a session is finished, and a failure here must not look like the
  /// session failed. What did not make it is tried again at the next import.
  Future<int> writeWorkouts({DateTime? now}) async {
    try {
      return await _import().writeWorkouts(now: now ?? DateTime.now());
    } on Object catch (error) {
      state = HealthSyncState(
        summary: state.summary,
        error: 'Een training naar Health Connect schrijven lukte niet: $error',
      );
      return 0;
    }
  }

  /// A session whose time changed, moved in Health Connect as well. False
  /// when that did not work; never throws, for the session itself is saved.
  Future<bool> moveWorkout(
    String workoutId, {
    required ({String healthConnectId, DateTime start, DateTime end}) old,
  }) async {
    try {
      return await _import().moveWorkout(workoutId, old: old);
    } on Object {
      return false;
    }
  }

  HealthImport _import() =>
      HealthImport(ref.read(databaseProvider), ref.read(healthSourceProvider));

  /// Takes a deleted session out of Health Connect as well. A courtesy: when
  /// it fails, the session stays there until you remove it in Health Connect
  /// itself.
  Future<void> forgetWorkout(String healthConnectId) async {
    try {
      await ref
          .read(healthSourceProvider)
          .deleteWorkout(healthConnectId)
          .timeout(kWriteTimeout);
    } on Object {
      return;
    }
  }

  /// Shows Health Connect's permission screen again, for what was refused
  /// or added since - the heart rate, for someone who connected before it
  /// was asked for - and imports straight after.
  ///
  /// A whole month, as on the first import, and not from just before the
  /// last one: what may be read now has no history in FitLog yet, and a
  /// resting heart rate needs a week of nights before it knows your usual.
  /// Importing again changes nothing that was already there.
  Future<void> askAgain() async {
    try {
      await ref.read(healthSourceProvider).requestAccess();
    } on Object catch (error) {
      state = HealthSyncState(
        summary: state.summary,
        error: 'Toestemming vragen lukte niet: $error',
      );
      return;
    }
    ref.invalidate(healthMissingAccessProvider);
    await ref
        .read(databaseProvider)
        .settingsDao
        .updateSettings(
          const AppSettingsTableCompanion(healthConnectSyncedAt: Value(null)),
        );
    await sync(force: true);
  }

  /// Stops importing and gives the permissions back. With [forget], also
  /// deletes everything that ever came in from Health Connect - and nothing
  /// you entered yourself.
  Future<void> disconnect({required bool forget}) async {
    final db = ref.read(databaseProvider);
    await db.transaction(() async {
      await db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(
          healthConnectEnabled: Value(false),
          healthConnectSyncedAt: Value(null),
          healthConnectWriteWorkouts: Value(false),
        ),
      );
      await db.nutritionDao.disableHealthWriting();
    });
    try {
      await ref.read(healthSourceProvider).revokeAccess();
    } on Object {
      // The local settings already stopped Health Connect sync.
    }
    if (forget) await db.healthDao.forgetImported();
    state = const HealthSyncState();
  }
}
