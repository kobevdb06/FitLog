import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Which part of FitLog a tap on a home screen widget, or on one of FitLog's
/// own notifications, asked for. The words are the ones they put on their taps
/// (`HomeWidgets.kt`).
sealed class WidgetTarget {
  const WidgetTarget();

  static WidgetTarget? parse(String? target) => switch (target) {
    'supplements' => const OpenSupplements(),
    'resume' => const ResumeWorkout(),
    'train' => const OpenTrain(),
    'cardio' => const OpenCardio(),
    'cardio-stop' => const StopCardio(),
    final String t when t.startsWith(startPrefix) && t.length > 6 =>
      StartRoutine(t.substring(startPrefix.length)),
    _ => null,
  };

  static const startPrefix = 'start:';
}

class OpenSupplements extends WidgetTarget {
  const OpenSupplements();
}

/// Back to the workout that is running.
class ResumeWorkout extends WidgetTarget {
  const ResumeWorkout();
}

class OpenTrain extends WidgetTarget {
  const OpenTrain();
}

/// To the cardio session that is running.
class OpenCardio extends WidgetTarget {
  const OpenCardio();
}

/// Stop, in its notification: what the machine said is asked in FitLog.
class StopCardio extends WidgetTarget {
  const StopCardio();
}

class StartRoutine extends WidgetTarget {
  const StartRoutine(this.routineId);

  final String routineId;
}

/// Where a widget's plan goes: Android, or a recorder in the tests.
abstract interface class TodayWidgetSink {
  /// Null takes everything off it.
  Future<void> push(String? plan);
}

/// How FitLog talks to its widgets on the home screen, and hears that it was
/// opened from one.
class HomeWidgets implements TodayWidgetSink {
  const HomeWidgets();

  static const MethodChannel _channel = MethodChannel('be.fitlog.app/widgets');

  @override
  Future<void> push(String? plan) async {
    try {
      await _channel.invokeMethod<void>('today', plan);
    } on Object catch (error) {
      // No widget on this platform, or no app around it: nothing to draw.
      debugPrint('FitLog: trainingswidget niet bijgewerkt ($error)');
    }
  }

  /// What the widget FitLog was opened from asked for, if it was. Asked once.
  static Future<WidgetTarget?> launchTarget() async {
    try {
      return WidgetTarget.parse(
        await _channel.invokeMethod<String>('launchTarget'),
      );
    } on Object {
      return null;
    }
  }

  /// Opened from a widget while FitLog was already running.
  static void listen(void Function(WidgetTarget target) onOpen) {
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'open') return;
      final target = WidgetTarget.parse(call.arguments as String?);
      if (target != null) onOpen(target);
    });
  }
}
