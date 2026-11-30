import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../core/db/database.dart';
import '../domain/supplement.dart';

/// How many days ahead the widget gets: a week without opening FitLog still
/// shows each day's count.
const int kWidgetDays = 8;

/// What the widget on the home screen draws from (DECISIONS 319): for today
/// and the week ahead, how many doses, how many taken, and the hours with
/// what is still open. Counts and hours only, never a name: the home screen
/// is outside the PIN.
///
/// A dose after a workout counts today when you trained; on the days ahead
/// nobody knows yet, so it is left out there.
String widgetPlan({
  required int today,
  required List<Supplement> supplements,
  required List<SupplementIntakeRow> todayIntakes,
  required bool trainedToday,
  required bool pin,
}) {
  final days = <String, Object?>{};
  for (var offset = 0; offset < kWidgetDays; offset++) {
    final day = addDays(today, offset);
    final groups = dosesOn(
      day,
      supplements,
      offset == 0 ? todayIntakes : const [],
      trained: offset == 0 && trainedToday,
    );
    final doses = [for (final g in groups) ...g.doses];
    days['$day'] = {
      'total': doses.length,
      'taken': doses.where((d) => d.taken).length,
      'slots': [
        for (final group in groups)
          if (!group.afterWorkout)
            {
              'minute': group.minute,
              'open': group.doses.where((d) => !d.settled).length,
            },
      ],
    };
  }
  return jsonEncode({
    'pin': pin,
    if (supplements.isEmpty) 'empty': true,
    'days': days,
  });
}

/// Where the plan goes: the widget, through the app's own channel, or a
/// recorder in the tests.
abstract interface class SupplementWidgetSink {
  Future<void> push(String plan);
}

class ChannelSupplementWidget implements SupplementWidgetSink {
  const ChannelSupplementWidget();

  static const MethodChannel _channel = MethodChannel(
    'be.fitlog.app/supplements',
  );

  @override
  Future<void> push(String plan) async {
    try {
      await _channel.invokeMethod<void>('widget', plan);
    } on Object catch (error) {
      // No widget on this platform, or no app around it: nothing to draw.
      debugPrint('FitLog: supplementwidget niet bijgewerkt ($error)');
    }
  }

  /// Whether FitLog was opened from the widget, and to where.
  static Future<String?> launchTarget() async {
    try {
      return await _channel.invokeMethod<String>('launchTarget');
    } on Object {
      return null;
    }
  }

  /// Opened from the widget while FitLog was already running.
  static void listen(void Function(String target) onOpen) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'open' && call.arguments is String) {
        onOpen(call.arguments as String);
      }
    });
  }
}
