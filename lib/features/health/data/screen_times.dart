import 'package:flutter/services.dart';

import '../../../core/calc/phone_night.dart';

/// Whether FitLog may read when the screen went on and off.
enum ScreenAccess {
  /// This phone does not keep it: older than Android 9, or no Android.
  unsupported,

  /// It does, and the user has not let FitLog in.
  missing,
  granted,
}

/// When the screen of this phone went on and off, as Android remembers it.
/// Behind an interface so a test can hand over a night without a phone.
abstract interface class ScreenTimes {
  Future<ScreenAccess> access();

  /// Opens Android's list where the user lets FitLog in. False when this
  /// phone has no such page.
  Future<bool> askAccess();

  /// Opens Android's page about FitLog itself, for a phone that refuses the
  /// access first (DECISIONS 405).
  Future<bool> openAppInfo();

  /// Every change between [from] and [to], oldest first.
  Future<List<ScreenMoment>> moments({
    required DateTime from,
    required DateTime to,
  });
}

/// Android's own list, through `ScreenTimes.kt`.
class AndroidScreenTimes implements ScreenTimes {
  const AndroidScreenTimes();

  static const _channel = MethodChannel('be.fitlog.app/screen');

  @override
  Future<ScreenAccess> access() async {
    try {
      if (await _channel.invokeMethod<bool>('supported') != true) {
        return ScreenAccess.unsupported;
      }
      return await _channel.invokeMethod<bool>('access') == true
          ? ScreenAccess.granted
          : ScreenAccess.missing;
    } on MissingPluginException {
      return ScreenAccess.unsupported;
    }
  }

  @override
  Future<bool> askAccess() async =>
      await _channel.invokeMethod<bool>('askAccess') ?? false;

  @override
  Future<bool> openAppInfo() async =>
      await _channel.invokeMethod<bool>('appInfo') ?? false;

  @override
  Future<List<ScreenMoment>> moments({
    required DateTime from,
    required DateTime to,
  }) async {
    final times = await _channel.invokeListMethod<int>('times', {
      'from': from.millisecondsSinceEpoch,
      'to': to.millisecondsSinceEpoch,
    });
    return [
      for (final time in times ?? const <int>[])
        ScreenMoment(
          DateTime.fromMillisecondsSinceEpoch(time.abs()),
          on: time > 0,
        ),
    ];
  }
}
