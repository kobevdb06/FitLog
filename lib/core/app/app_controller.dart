import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show Uint8List, debugPrint;
import 'package:flutter/painting.dart' show PaintingBinding;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../db/connection.dart';
import '../db/database.dart';
import '../db/food_seeder.dart';
import '../db/restore_files.dart';
import '../db/seeder.dart';
import '../security/biometric_service.dart';
import '../security/key_file.dart';
import '../security/key_manager.dart';
import '../security/key_material.dart';
import '../security/photo_crypto.dart';
import '../security/screen_guard.dart';
import '../security/secret_store.dart';
import '../photos/photo_library.dart';
import '../photos/photo_store.dart';
import '../photos/pick_recovery.dart';
import '../util/paths.dart';
import 'app_state.dart';

part 'app_controller.g.dart';

@Riverpod(keepAlive: true)
SecretStore secretStore(Ref ref) => SecureStorageSecretStore();

/// The copy on disk of the key under the twelve words (DECISIONS 241).
@Riverpod(keepAlive: true)
KeyFile recoveryKeyFile(Ref ref) => DiskKeyFile(
  () async => (await ref.read(appPathsProvider.future)).recoveryKeyFile,
);

@Riverpod(keepAlive: true)
KeyManager keyManager(Ref ref) => KeyManager(
  ref.watch(secretStoreProvider),
  recoveryFile: ref.watch(recoveryKeyFileProvider),
);

@Riverpod(keepAlive: true)
BiometricService biometricService(Ref ref) => BiometricService();

/// Whether coming back after [away] locks the app: after the auto-lock time,
/// and - unless [lockDuringWorkout] - not while a workout runs. A negative
/// [autoLockSeconds] is "Nooit" (DECISIONS 279).
bool locksOnReturn({
  required Duration away,
  required int autoLockSeconds,
  required bool workoutRunning,
  required bool lockDuringWorkout,
}) {
  if (autoLockSeconds < 0) return false;
  if (workoutRunning && !lockDuringWorkout) return false;
  return away.inSeconds >= autoLockSeconds;
}

/// Whether a notification may carry the coach's words. With a PIN on
/// FitLog it says only that something waits behind it: a notification is
/// read on the phone's lock screen and in the shade, past FitLog's PIN, and
/// the words name weights, nights and how the week went (DECISIONS 262).
/// A key store that does not answer counts as a PIN.
Future<bool> wordsInNotifications(Ref ref) async {
  try {
    return !await ref.read(keyManagerProvider).hasPin();
  } on Object {
    return false;
  }
}

@Riverpod(keepAlive: true)
Future<AppPaths> appPaths(Ref ref) => AppPaths.resolve();

/// How long [AppController.closeForRestore] waits for the connection to shut
/// down before carrying on without it.
const Duration kCloseForRestoreTimeout = Duration(seconds: 15);

/// Owns the database handle and decides what the app is allowed to show.
@Riverpod(keepAlive: true)
class AppController extends _$AppController {
  AppDatabase? _db;
  Uint8List? _dek;

  /// The key and the protection of a database that was not there, kept
  /// while the app asks whether to go on with an empty one.
  Uint8List? _waitingDek;
  SecurityStatus? _waitingSecurity;

  /// Cached so the lifecycle handler does not need a database read while the
  /// app is going to the background.
  int _autoLockSeconds = 60;
  bool _lockDuringWorkout = false;
  DateTime? _pausedAt;

  @override
  AppState build() {
    ref.onDispose(() {
      _db?.close();
      _db = null;
    });
    // Kick off without blocking the first frame.
    Future.microtask(initialise);
    return const AppLoading();
  }

  /// Decides between onboarding, the lock screen and opening the database.
  ///
  /// Started from [build] and therefore able to outlive the provider when the
  /// container goes away mid-flight, so every write to [state] after an await
  /// checks that this notifier is still mounted.
  Future<void> initialise() async {
    if (!ref.mounted) return;
    state = const AppLoading();
    try {
      final cipher = detectCipherVersion();
      if (cipher.isEmpty) {
        state = const AppFailed(
          'Deze build gebruikt gewone SQLite in plaats van SQLCipher, dus je '
          'gegevens zouden onversleuteld worden opgeslagen. FitLog start '
          'daarom niet.',
          canRetry: false,
        );
        return;
      }

      final manager = ref.read(keyManagerProvider);
      final paths = await ref.read(appPathsProvider.future);
      final databaseExists = await paths.databaseFile.exists();

      final SecurityStatus security;
      Uint8List? dek;
      try {
        security = await manager.status();
        if (security.initialised && security.mode == LockMode.none) {
          dek = await manager.readDirectKey();
        }
      } on Object {
        // The key store gave an error. It used to wipe itself on one, and
        // every key with it; now it is said, and the twelve words offered.
        final canUsePhrase = await manager.hasRecoveryFile();
        if (!ref.mounted) return;
        state = AppNeedsRecovery(unreadable: true, canUsePhrase: canUsePhrase);
        return;
      }
      await manager.keepRecoveryFile();
      if (!ref.mounted) return;

      switch (startStepFor(
        security: security,
        hasDirectKey: dek != null,
        databaseExists: databaseExists,
      )) {
        case StartStep.onboarding:
          state = const AppNeedsOnboarding();
        case StartStep.recovery:
          final canUsePhrase = await manager.hasRecoveryFile();
          if (!ref.mounted) return;
          state = AppNeedsRecovery(
            unreadable: false,
            canUsePhrase: canUsePhrase,
          );
        case StartStep.locked:
          state = AppLocked(security);
        case StartStep.open:
          await _openWith(dek!, security);
      }
    } on Object catch (error) {
      if (ref.mounted) state = AppFailed('$error');
    }
  }

  // --- Unlocking ------------------------------------------------------------

  /// Returns null on success, or a message to show under the keypad.
  Future<String?> unlockWithPin(String pin) async {
    final manager = ref.read(keyManagerProvider);
    try {
      final dek = await manager.unlockWithPin(pin);
      await _openWith(dek, await manager.status());
      return null;
    } on InvalidSecretException {
      final status = await manager.status();
      state = AppLocked(status);
      return 'Verkeerde pincode.';
    } on PinLockedOutException catch (e) {
      state = AppLocked(await manager.status());
      return e.message;
    } on Object catch (error) {
      return '$error';
    }
  }

  Future<String?> unlockWithBiometrics() async {
    final manager = ref.read(keyManagerProvider);
    final biometrics = ref.read(biometricServiceProvider);
    final ok = await biometrics.authenticate();
    if (!ok) return 'Biometrie is afgebroken.';

    final dek = await manager.readDirectKey();
    if (dek == null) return 'Er is geen sleutel voor biometrie opgeslagen.';
    await _openWith(dek, await manager.status());
    return null;
  }

  Future<String?> unlockWithRecoveryPhrase(String phrase) async {
    final manager = ref.read(keyManagerProvider);
    try {
      final dek = await manager.unlockWithRecoveryPhrase(phrase);
      await _openWith(dek, await manager.status());
      return null;
    } on InvalidSecretException {
      return 'Deze herstelzin hoort niet bij dit toestel.';
    } on Object catch (error) {
      return '$error';
    }
  }

  /// The twelve words, when the keys are gone or cannot be read. They open
  /// the copy of the key kept next to the database; the database is checked
  /// to open with it; and only then are the keys written anew, without the
  /// PIN that went with the rest (DECISIONS 241).
  Future<String?> recoverWithPhrase(String phrase) async {
    final manager = ref.read(keyManagerProvider);
    try {
      final dek = await manager.unlockWithRecoveryPhrase(phrase);
      final paths = await ref.read(appPathsProvider.future);
      if (await paths.databaseFile.exists() &&
          !keyOpensDatabase(paths.databaseFile, toHex(dek))) {
        return 'Deze herstelzin opent de gegevens op dit toestel niet.';
      }
      await manager.restoreKeys(dek: dek, phrase: phrase);
      await _openWith(dek, await manager.status());
      return null;
    } on InvalidSecretException {
      return 'Deze herstelzin hoort niet bij de gegevens op dit toestel.';
    } on StateError catch (error) {
      return '${error.message}.';
    } on Object catch (error) {
      return '$error';
    }
  }

  /// Called at the end of onboarding, once the keys have been written.
  ///
  /// [first] runs on the open database before anything else reads it.
  Future<void> completeSetupWith(
    Uint8List dek, {
    Future<void> Function(AppDatabase db)? first,
  }) async {
    final manager = ref.read(keyManagerProvider);
    await _openWith(dek, await manager.status(), create: true, first: first);
  }

  /// Goes on with an empty database after the app said it was missing.
  Future<void> startEmpty() async {
    final dek = _waitingDek;
    final security = _waitingSecurity;
    _waitingDek = null;
    _waitingSecurity = null;
    if (dek == null || security == null) return initialise();
    await _openWith(dek, security, create: true);
  }

  /// [create]: a database that is not there may be made - at the end of
  /// onboarding and of a restore. Anywhere else a missing one is said
  /// first, rather than an empty one made without a word.
  Future<void> _openWith(
    Uint8List dek,
    SecurityStatus security, {
    bool create = false,
    Future<void> Function(AppDatabase db)? first,
  }) async {
    AppDatabase? opened;
    try {
      final paths = await ref.read(appPathsProvider.future);
      if (_db == null) {
        // A restore that stopped halfway is finished or undone first, by the
        // key in hand (DECISIONS 242).
        await RestoreFiles(paths).settle(toHex(dek));
        if (!create && !await paths.databaseFile.exists()) {
          _waitingDek = dek;
          _waitingSecurity = security;
          if (ref.mounted) state = const AppDatabaseMissing();
          return;
        }
      }
      await paths.ensurePhotosDirectory();

      final db =
          _db ??
          (opened = AppDatabase(
            openEncryptedExecutor(file: paths.databaseFile, keyHex: toHex(dek)),
          ));

      final settings = await db.settingsDao.ensureInitialized();
      _autoLockSeconds = settings.autoLockSeconds;
      _lockDuringWorkout = settings.lockDuringWorkout;
      // With a PIN, no picture of FitLog in the recent apps (DECISIONS 265).
      unawaited(ScreenGuard.followPin(pin: security.mode == LockMode.pin));
      // The photos' key from here on: a photo the start below puts back is
      // sealed like any other (DECISIONS 257).
      PhotoKey.current = dek;
      final seeder = ExerciseSeeder(db);
      await seeder.seedIfNeeded();
      // A database seeded before a catalogue correction has to be brought up
      // to it; the import itself only ever runs once.
      await seeder.refreshIfNeeded();
      await FoodSeeder(db).seedIfNeeded();

      // Files and rows can drift apart across a restore or a crash mid-import.
      // Reconciling here keeps the photo grid honest and stops dead files from
      // being carried along in every backup.
      final cleanup = await PhotoLibrary(
        db: db,
        store: PhotoStore(paths),
      ).cleanup();
      if (!cleanup.isClean) {
        debugPrint(
          'FitLog: foto-opruiming verwijderde ${cleanup.deletedFiles.length} '
          'bestand(en) en ${cleanup.missingFiles.length} rij(en)',
        );
      }

      // A photo taken while Android was killing the app comes back on this
      // launch and nowhere else. It has to happen after the database is open,
      // because the note saying where it belongs lives in it.
      final recovered = await PickRecovery(db: db, paths: paths).recover();
      if (recovered != PickRecoveryOutcome.nothing) {
        debugPrint('FitLog: onderbroken foto: ${recovered.name}');
      }

      await first?.call(db);

      _db = db;
      _dek = dek;
      opened = null;
      if (!ref.mounted) return;
      state = AppReady(db: db, security: security);
      // Photos from before they were sealed, or that a backup of that time
      // brought back, are sealed now, one by one, while the app is in use.
      unawaited(
        PhotoStore(paths).sealAll().then<void>(
          (sealed) {
            if (sealed > 0) debugPrint('FitLog: $sealed foto(s) versleuteld');
          },
          onError: (Object error) =>
              debugPrint('FitLog: foto\'s versleutelen: $error'),
        ),
      );
    } on EncryptionUnavailableException catch (e) {
      if (ref.mounted) state = AppFailed(e.message, canRetry: false);
    } on WrongDatabaseKeyException {
      if (!ref.mounted) return;
      state = const AppFailed(
        'De sleutel past niet op de database op dit toestel. Herstel een '
        'back-up of wis de gegevens om opnieuw te beginnen.',
      );
    } on NewerDatabaseException catch (e) {
      if (ref.mounted) state = AppFailed('$e', canRetry: false);
    } on Object catch (error) {
      if (ref.mounted) state = AppFailed('$error');
    } finally {
      // A connection made here that did not make it to the app is closed:
      // "Opnieuw proberen" used to open a second one next to it.
      await opened?.close();
      // And the photos' key is the one of the database that is open, if any.
      PhotoKey.current = _dek;
    }
  }

  /// A restore that went wrong after the database was let go: said, and
  /// "Opnieuw proberen" opens whichever data the keys now open - the files
  /// are put right on the way (DECISIONS 242).
  void restoreFailed(Object error) {
    if (!ref.mounted) return;
    state = AppFailed(
      'Het terugzetten van de back-up is niet gelukt ($error). Tik op '
      'Opnieuw proberen om FitLog te openen.',
    );
  }

  // --- Locking --------------------------------------------------------------

  /// The key currently in memory. Only available while unlocked; the settings
  /// screens need it to rewrap under a new PIN.
  Uint8List? get currentDek => _dek;

  Future<void> lock() async {
    final status = await ref.read(keyManagerProvider).status();
    if (status.mode != LockMode.pin) return;
    _dek = null;
    _forgetPhotos();
    state = AppLocked(status);
  }

  /// The photos' key gone, and the pictures already opened with it out of
  /// memory: behind the lock, a photo stays sealed (DECISIONS 257).
  void _forgetPhotos() {
    PhotoKey.current = null;
    try {
      PaintingBinding.instance.imageCache.clear();
    } on Object {
      // No binding, no cache: nothing to forget.
    }
  }

  void setAutoLockSeconds(int seconds) => _autoLockSeconds = seconds;

  void setLockDuringWorkout(bool on) => _lockDuringWorkout = on;

  /// Auto-lock bookkeeping, driven from the lifecycle observer in `app.dart`.
  void onPaused() => _pausedAt = DateTime.now();

  Future<void> onResumed() async {
    final pausedAt = _pausedAt;
    _pausedAt = null;
    if (pausedAt == null) return;
    if (state is! AppReady) return;

    // Whether a workout runs, from the logbook: it was a flag the workout
    // screen set while it was open, and a workout behind another tab locked
    // all the same (DECISIONS 279).
    // Cardio is one too: you look at it all the time (DECISIONS 384).
    final running =
        await _db?.workoutsDao.getActiveWorkoutRow().catchError((_) => null) !=
            null ||
        await _db?.cardioDao.runningRow().catchError((_) => null) != null;
    if (locksOnReturn(
      away: DateTime.now().difference(pausedAt),
      autoLockSeconds: _autoLockSeconds,
      workoutRunning: running,
      lockDuringWorkout: _lockDuringWorkout,
    )) {
      await lock();
    }
  }

  // --- Destructive ----------------------------------------------------------

  /// Deletes the database file, every photo and every key.
  Future<void> wipeEverything() async {
    final paths = await ref.read(appPathsProvider.future);
    await _db?.close();
    _db = null;
    _dek = null;
    _forgetPhotos();

    final restore = RestoreFiles(paths);
    for (final file in [
      paths.databaseFile,
      restore.stagedDatabase,
      restore.previousDatabase,
    ]) {
      // The journal too: SQLite keeps one next to the file by default, and
      // left behind it is played back into the next database of that name.
      for (final suffix in ['', ...RestoreFiles.sidecars]) {
        final f = File('${file.path}$suffix');
        if (await f.exists()) await f.delete();
      }
    }
    for (final dir in [
      paths.photosDirectory,
      restore.stagedPhotos,
      restore.previousPhotos,
      // A CSV of every workout, or a backup, shared a moment ago: "alles
      // wissen" said everything, and these stayed (DECISIONS 258).
      Directory('${paths.documents.path}/export'),
    ]) {
      if (await dir.exists()) await dir.delete(recursive: true);
    }
    await ref.read(keyManagerProvider).wipe();

    state = const AppNeedsOnboarding();
  }

  /// Lets go of the database so the restore can replace the file underneath.
  ///
  /// The state goes first, not last. Everything that watches the database -
  /// the settings stream, the routines, the recovery estimate - hangs off
  /// `databaseProvider`, which is only valid while the state is [AppReady].
  /// Dropping the state tears those subscriptions down, and only then is the
  /// connection asked to close. Closing first, with the app still watching,
  /// is what left a restore sitting on "Database sluiten" forever.
  ///
  /// And it does not wait indefinitely either way: it returns whether the
  /// connection really closed. A restore does not go on past one that did
  /// not, since it could still write a journal next to the file that is
  /// about to be put in its place (DECISIONS 242).
  Future<bool> closeForRestore() async {
    final db = _db;
    _db = null;
    _dek = null;
    _forgetPhotos();
    state = const AppLoading();
    if (db == null) return true;

    // One turn of the event loop, so the listeners are actually gone before
    // the connection is closed rather than during.
    await Future<void>.delayed(Duration.zero);

    var closed = true;
    await db.close().timeout(
      kCloseForRestoreTimeout,
      onTimeout: () {
        closed = false;
        debugPrint(
          'FitLog: de database sloot niet binnen '
          '${kCloseForRestoreTimeout.inSeconds}s; het herstel stopt.',
        );
      },
    );
    return closed;
  }

  /// The open database, or null while locked. Onboarding needs this to write
  /// the profile straight after the database is created.
  AppDatabase? get databaseOrNull => _db;
}

/// The open database. Only valid while [AppController] reports [AppReady],
/// which is exactly when the routed screens are on screen.
@Riverpod(keepAlive: true)
AppDatabase database(Ref ref) {
  final state = ref.watch(appControllerProvider);
  if (state is! AppReady) {
    throw StateError('De database is nog niet geopend');
  }
  return state.db;
}
