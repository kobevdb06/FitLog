import 'dart:typed_data';

import 'package:fitlog/features/health/data/screen_times.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// What `ScreenTimes.kt` sends, as the app reads it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('be.fitlog.app/screen');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('a positive time is the screen going on, a negative one off', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.arguments, {'from': 1000, 'to': 9000});
      return Int64List.fromList([2000, -3000]);
    });
    final moments = await const AndroidScreenTimes().moments(
      from: DateTime.fromMillisecondsSinceEpoch(1000),
      to: DateTime.fromMillisecondsSinceEpoch(9000),
    );
    expect(
      [for (final m in moments) (m.at.millisecondsSinceEpoch, m.on)],
      [(2000, true), (3000, false)],
    );
  });

  test('access: not on this phone, not yet, and given', () async {
    expect(await const AndroidScreenTimes().access(), ScreenAccess.unsupported);

    var supported = false;
    var given = false;
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => call.method == 'supported' ? supported : given,
    );
    expect(await const AndroidScreenTimes().access(), ScreenAccess.unsupported);
    supported = true;
    expect(await const AndroidScreenTimes().access(), ScreenAccess.missing);
    given = true;
    expect(await const AndroidScreenTimes().access(), ScreenAccess.granted);
  });
}
