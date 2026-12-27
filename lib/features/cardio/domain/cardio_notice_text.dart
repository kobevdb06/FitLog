import '../../../core/calc/cardio.dart';
import '../../../core/db/dao/cardio_dao.dart';
import '../../../core/formatting/formatters.dart';
import 'cardio_text.dart';

/// What the notification of a running session says, worked out at [at]:
/// Android moves the time and the bar on from there by itself.
class CardioNoticeWords {
  const CardioNoticeWords({
    required this.at,
    required this.title,
    required this.body,
    this.reached = '',
    this.goal = '',
    this.since,
    this.goalAt,
    this.part,
    this.behindPin = false,
    this.sound = true,
  });

  factory CardioNoticeWords.of(
    CardioDetail session, {
    required DateTime now,
    bool behindPin = false,
    bool sound = true,
  }) {
    final amount = session.row.goalAmount;
    final goal = amount == null ? null : session.goal;
    final elapsed = session.elapsedAt(now);
    // How much is done, and how long the rest of it takes at this speed;
    // null where that cannot be known.
    final double? part;
    final Duration? left;
    switch (goal) {
      case null:
        part = null;
        left = null;
      case CardioGoal.time:
        final whole = Duration(milliseconds: (amount! * 60000).round());
        part = elapsed.inMilliseconds / whole.inMilliseconds;
        left = whole - elapsed;
      case CardioGoal.distance:
        final km = session.reckonedKm(now);
        part = km == null ? null : km / amount!;
        left = km == null
            ? null
            : km >= amount!
            ? Duration.zero
            : cardioTimeFor(amount - km, session.speedNow);
    }
    final goalAt = session.isPaused || left == null ? null : now.add(left);
    final aim = switch (goal) {
      null => null,
      CardioGoal.time => '${Formatters.number(amount!)} min',
      CardioGoal.distance => '${cardioGoalAmount(amount!)} km',
    };
    return CardioNoticeWords(
      at: now,
      title: session.machine.name,
      body: session.isPaused
          ? 'Gepauzeerd op ${cardioClock(elapsed)}'
          : aim == null
          ? 'Je cardiosessie loopt'
          : goalAt == null
          ? 'Doel $aim'
          // A distance goes by the speed you set: about then.
          : 'Doel $aim, klaar ${goal == CardioGoal.time ? 'om' : 'rond'} '
                '${Formatters.time(goalAt)}',
      reached: aim == null ? '' : 'Doel van $aim gehaald',
      goal: aim == null ? '' : '$aim op ${session.machine.inWords}',
      since: session.isPaused
          ? null
          : session.startedAt.add(Duration(milliseconds: session.row.pausedMs)),
      goalAt: goalAt,
      part: part?.clamp(0.0, 1.0),
      behindPin: behindPin,
      sound: sound,
    );
  }

  final DateTime at;
  final String title;
  final String body;

  /// The body once the goal is reached, and what the signal then says.
  final String reached;
  final String goal;

  /// Where the time counts from; null while it stands still.
  final DateTime? since;
  final DateTime? goalAt;

  /// How much of the goal is done, 0 to 1; null without one.
  final double? part;
  final bool behindPin;
  final bool sound;
}
