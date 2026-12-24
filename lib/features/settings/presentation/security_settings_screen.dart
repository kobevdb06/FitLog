import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/db/database.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/security/key_manager.dart';
import '../../../core/security/key_material.dart';
import '../../../core/security/recovery_phrase.dart';
import '../../../core/security/screen_guard.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/messages.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/settings_list.dart';
import '../../dashboard/presentation/today_providers.dart';
import '../../lock/presentation/pin_pad.dart';
import '../../../core/widgets/appear.dart';
import '../../../core/theme/app_motion.dart';

/// PIN, biometrics, auto-lock and the recovery phrase.
class SecuritySettingsScreen extends ConsumerStatefulWidget {
  const SecuritySettingsScreen({super.key});

  @override
  ConsumerState<SecuritySettingsScreen> createState() =>
      _SecuritySettingsScreenState();
}

class _SecuritySettingsScreenState
    extends ConsumerState<SecuritySettingsScreen> {
  SecurityStatus? _status;
  bool _biometricAvailable = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final status = await ref.read(keyManagerProvider).status();
    // A PIN set or taken off here: the picture in the recent apps follows
    // at once (DECISIONS 265).
    unawaited(ScreenGuard.followPin(pin: status.mode == LockMode.pin));
    final available = await ref.read(biometricServiceProvider).isAvailable();
    if (!mounted) return;
    setState(() {
      _status = status;
      _biometricAvailable = available;
    });
  }

  Uint8List? get _dek => ref.read(appControllerProvider.notifier).currentDek;

  // --- Actions --------------------------------------------------------------

  Future<void> _enablePin() async {
    final dek = _dek;
    if (dek == null) return;

    final pin = await _askForNewPin();
    if (pin == null) return;

    setState(() => _busy = true);
    final manager = ref.read(keyManagerProvider);
    await manager.setPin(
      dek: dek,
      pin: pin,
      keepDirectKey: _status?.biometricEnabled ?? false,
    );
    // At once: the names go off the home screen (DECISIONS 377).
    await ref.read(todayWidgetSyncProvider).sync();
    await _refresh();
    if (mounted) {
      setState(() => _busy = false);
      showMessage(context, MessageKind.done, 'Pincode ingesteld');
    }
  }

  Future<void> _disablePin() async {
    final dek = _dek;
    if (dek == null) return;

    final ok = await confirm(
      context,
      title: 'Pincode uitzetten?',
      message:
          'FitLog opent dan meteen. Je gegevens blijven versleuteld, maar '
          'iedereen met je ontgrendelde toestel kan ze lezen.',
      confirmLabel: 'Uitzetten',
      destructive: true,
    );
    if (!ok) return;

    await ref.read(keyManagerProvider).removePin(dek);
    if (!mounted) return;
    await ref.read(todayWidgetSyncProvider).sync();
    await _refresh();
    if (mounted) showMessage(context, MessageKind.done, 'Pincode uitgezet');
  }

  Future<void> _changePin() async {
    final current = await _askForPin('Huidige pincode');
    if (current == null) return;

    setState(() => _busy = true);
    try {
      final next = await _askForNewPin();
      if (next == null) {
        setState(() => _busy = false);
        return;
      }
      await ref
          .read(keyManagerProvider)
          .changePin(currentPin: current, newPin: next);
      await _refresh();
      if (mounted) showMessage(context, MessageKind.done, 'Pincode gewijzigd');
    } on InvalidSecretException {
      if (mounted) {
        showMessage(context, MessageKind.failed, 'Die pincode klopt niet');
      }
    } on PinLockedOutException catch (e) {
      if (mounted) showMessage(context, MessageKind.failed, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleBiometrics(bool enabled) async {
    final dek = _dek;
    if (dek == null) return;
    final manager = ref.read(keyManagerProvider);

    if (enabled) {
      final ok = await ref
          .read(biometricServiceProvider)
          .authenticate(reason: 'Bevestig om biometrie aan te zetten');
      if (!ok) return;
      await manager.enableBiometrics(dek);
    } else {
      await manager.disableBiometrics();
    }
    await _refresh();
  }

  Future<void> _showRecoveryPhrase() async {
    final current = _status?.mode == LockMode.pin
        ? await _askForPin('Pincode ter controle')
        : '';
    if (current == null) return;

    final manager = ref.read(keyManagerProvider);
    Uint8List dek;
    if (_status?.mode == LockMode.pin) {
      try {
        dek = await manager.unlockWithPin(current);
      } on InvalidSecretException {
        if (mounted) {
          showMessage(context, MessageKind.failed, 'Die pincode klopt niet');
        }
        return;
      } on PinLockedOutException catch (e) {
        if (mounted) showMessage(context, MessageKind.failed, e.message);
        return;
      }
    } else {
      final stored = _dek ?? await manager.readDirectKey();
      if (stored == null) return;
      dek = stored;
    }

    final phrase = await manager.readRecoveryPhrase(dek);
    if (!mounted) return;
    if (phrase == null) {
      showMessage(
        context,
        MessageKind.info,
        'Er is geen herstelzin bewaard op dit toestel',
      );
      return;
    }

    await showDialog<void>(
      animationStyle: AppMotion.popup,
      context: context,
      builder: (context) => SecureScreen(
        child: AlertDialog(
          title: const Text('Je herstelzin'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Deze twaalf woorden zijn de enige manier om je gegevens terug '
                'te krijgen als je je pincode vergeet of Android de sleutels '
                'van FitLog kwijtraakt, en ze openen je back-ups. Wij kunnen ze '
                'niet voor je opzoeken.',
              ),
              const SizedBox(height: AppSpacing.lg),
              // Not selectable: a selection copied with the system menu went
              // on the clipboard as it was (DECISIONS 265).
              Text(
                recoveryWords(phrase)
                    .asMap()
                    .entries
                    .map((e) => '${e.key + 1}. ${e.value}')
                    .join('\n'),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () async {
                // Marked as sensitive, and gone again after a minute
                // (DECISIONS 265).
                await ScreenGuard.copySecret(phrase);
                if (!context.mounted) return;
                Navigator.of(context).pop();
                if (!mounted) return;
                showMessage(
                  this.context,
                  MessageKind.done,
                  'Herstelzin gekopieerd. Over een minuut is ze weer van het '
                  'klembord.',
                );
              },
              child: const Text('Kopiëren'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Sluiten'),
            ),
          ],
        ),
      ),
    );
  }

  // --- PIN entry helpers ----------------------------------------------------

  Future<String?> _askForPin(String title, {String? same}) {
    return Navigator.of(context).push<String>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (context) => _PinEntryPage(title: title, same: same),
      ),
    );
  }

  Future<String?> _askForNewPin() async {
    final first = await _askForPin('Kies een nieuwe pincode');
    if (first == null) return null;
    if (!mounted) return null;
    // Compared on the page itself: a slip there is said there, and typed
    // again without starting over.
    return _askForPin('Herhaal de pincode', same: first);
  }

  // --- Build ----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final settings = ref.watch(settingsProvider).value;

    if (status == null || settings == null) {
      return const Scaffold(body: PageLoading());
    }

    final hasPin = status.mode == LockMode.pin;

    return Scaffold(
      appBar: AppBar(title: const Text('Beveiliging')),
      body: AbsorbPointer(
        absorbing: _busy,
        child: SettingsList(
          children: [
            const SectionHeader('Toegang'),
            SwitchListTile(
              title: const Text('Pincode'),
              subtitle: Text(
                hasPin
                    ? 'Vereist bij elke start en na auto-vergrendelen'
                    : 'FitLog opent nu meteen',
              ),
              value: hasPin,
              onChanged: (value) => value ? _enablePin() : _disablePin(),
            ),
            Reveal(
              child: hasPin
                  ? ListTile(
                      title: const Text('Pincode wijzigen'),
                      trailing: const RowArrow(),
                      onTap: _changePin,
                    )
                  : null,
            ),
            SwitchListTile(
              title: const Text('Biometrie'),
              subtitle: Text(
                _biometricAvailable
                    ? 'Ontgrendel met je vingerafdruk of gezicht'
                    : 'Dit toestel heeft geen ingestelde biometrie',
              ),
              value: status.biometricEnabled,
              onChanged: _biometricAvailable ? _toggleBiometrics : null,
            ),
            const SectionHeader('Auto-vergrendelen'),
            PickRow<int>(
              title: 'Vergrendelen',
              subtitle: hasPin
                  ? 'Als je FitLog verlaat'
                  : 'Werkt alleen met een pincode',
              values: const [0, 60, 300, 900, -1],
              label: (v) => switch (v) {
                0 => 'Meteen',
                60 => 'Na 1 minuut',
                -1 => 'Nooit',
                _ => 'Na ${v ~/ 60} minuten',
              },
              selected: settings.autoLockSeconds,
              // Without a PIN there is nothing to lock.
              onChanged: !hasPin
                  ? null
                  : (value) async {
                      await ref
                          .read(databaseProvider)
                          .settingsDao
                          .updateSettings(
                            AppSettingsTableCompanion(
                              autoLockSeconds: Value(value),
                            ),
                          );
                      ref
                          .read(appControllerProvider.notifier)
                          .setAutoLockSeconds(value);
                    },
            ),
            SwitchListTile(
              title: const Text('Ook tijdens een workout'),
              subtitle: const Text(
                'Uit: zolang er een workout loopt, vergrendelt FitLog niet, '
                'ook niet als je even naar je muziek gaat.',
              ),
              value: settings.lockDuringWorkout,
              onChanged: hasPin
                  ? (on) async {
                      await ref
                          .read(databaseProvider)
                          .settingsDao
                          .updateSettings(
                            AppSettingsTableCompanion(
                              lockDuringWorkout: Value(on),
                            ),
                          );
                      ref
                          .read(appControllerProvider.notifier)
                          .setLockDuringWorkout(on);
                    }
                  : null,
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: InfoBanner(
                icon: Icons.timer_outlined,
                message: !hasPin
                    ? 'Auto-vergrendelen werkt alleen met een pincode.'
                    : settings.lockDuringWorkout
                    ? 'FitLog vergrendelt ook tijdens een workout.'
                    : 'Tijdens een lopende workout vergrendelt FitLog nooit.',
              ),
            ),
            const SectionHeader('Herstel'),
            ListTile(
              title: const Text('Herstelzin tonen'),
              subtitle: const Text('Achter een pincodecontrole'),
              trailing: const RowArrow(),
              onTap: _showRecoveryPhrase,
            ),
            const Padding(
              padding: EdgeInsets.all(AppSpacing.md),
              child: InfoBanner(
                icon: Icons.shield_outlined,
                message:
                    'Je database is versleuteld met SQLCipher. De sleutel '
                    'staat in de Keystore van je toestel, verpakt met '
                    'Argon2id. Er is geen server en geen kopie elders.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A full-screen PIN prompt that returns the six digits.
class _PinEntryPage extends StatefulWidget {
  const _PinEntryPage({required this.title, this.same});

  final String title;

  /// The pin it has to be, when you type a new one for the second time.
  final String? same;

  @override
  State<_PinEntryPage> createState() => _PinEntryPageState();
}

class _PinEntryPageState extends State<_PinEntryPage> {
  String _entered = '';
  bool _differs = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: PinPad(
              entered: _entered,
              errorText: _differs ? 'De pincodes zijn niet gelijk' : null,
              onDigit: (digit) {
                if (_entered.length >= kPinLength) return;
                setState(() {
                  _entered += digit;
                  _differs = false;
                });
                if (_entered.length < kPinLength) return;
                if (widget.same case final same? when same != _entered) {
                  setState(() {
                    _entered = '';
                    _differs = true;
                  });
                } else {
                  Navigator.of(context).pop(_entered);
                }
              },
              onBackspace: () => setState(
                () => _entered = _entered.isEmpty
                    ? _entered
                    : _entered.substring(0, _entered.length - 1),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
