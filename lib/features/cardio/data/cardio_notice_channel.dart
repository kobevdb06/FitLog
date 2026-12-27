import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/cardio_notice_text.dart';

/// The way to `CardioNotice.kt`, both ways.
///
/// What it shows goes over as one JSON text: Android keeps it in its alarms,
/// so the bar and the signal go on when FitLog itself was closed.
class CardioNoticeChannel {
  const CardioNoticeChannel();

  static const _channel = MethodChannel('be.fitlog.app/cardio');

  Future<void> show(CardioNoticeWords notice, {required String sessionId}) =>
      _channel.invokeMethod<void>(
        'show',
        jsonEncode({
          'id': sessionId,
          'title': notice.title,
          'body': notice.body,
          'reached': notice.reached,
          'goal': notice.goal,
          'at': notice.at.millisecondsSinceEpoch,
          'since': notice.since?.millisecondsSinceEpoch,
          'goalAt': notice.goalAt?.millisecondsSinceEpoch,
          'part': notice.part,
          'behindPin': notice.behindPin,
          'sound': notice.sound,
        }),
      );

  Future<void> cancel() => _channel.invokeMethod<void>('cancel');

  /// [onToggle] is Pauze or Verder; [onGoal] that the goal is reached while
  /// you are looking at FitLog.
  void listen({
    required Future<void> Function(String sessionId) onToggle,
    required void Function() onGoal,
  }) => _channel.setMethodCallHandler((call) async {
    switch (call.method) {
      case 'toggle':
        await onToggle((call.arguments as Map)['id'] as String);
      case 'goal':
        onGoal();
      default:
        throw MissingPluginException(call.method);
    }
    return null;
  });

  void stop() => _channel.setMethodCallHandler(null);
}
