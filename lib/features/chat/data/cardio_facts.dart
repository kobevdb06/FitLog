import '../../../core/calc/cardio.dart';
import '../../../core/db/database.dart';

double _round(double value, [int digits = 2]) =>
    double.parse(value.toStringAsFixed(digits));

/// "5:30", minutes and seconds you had been going.
String _at(Duration at) =>
    '${at.inMinutes}:${(at.inSeconds % 60).toString().padLeft(2, '0')}';

String _named(CardioValueRow value) =>
    value.unit.isEmpty ? value.name : '${value.name} (${value.unit})';

/// A cardio session as the coach reads it. With [course] also when each
/// setting changed; without, only its average. What a watch measured only
/// with [health].
Map<String, Object?> cardioForCoach(
  CardioDetail session, {
  required bool health,
  bool course = false,
}) {
  final time = session.time;
  final started = session.startedAt;
  return {
    'date':
        '${started.year}-${started.month.toString().padLeft(2, '0')}-'
        '${started.day.toString().padLeft(2, '0')}',
    'machine': session.machine.name,
    'time': _at(time),
    if (session.goal case final goal?)
      'goal': goal == CardioGoal.time
          ? '${session.row.goalAmount?.round()} min'
          : '${session.row.goalAmount} km',
    if (session.courses.isNotEmpty)
      'settings': {
        for (final value in session.courses)
          _named(value): {
            'average': _round(
              cardioAverage(session.changes[value.id]!, time)!,
              1,
            ),
            if (course)
              'from': {
                for (final s in cardioStretches(
                  session.changes[value.id]!,
                  time,
                ))
                  _at(s.from): _round(s.amount),
              },
          },
      },
    if (session.results.isNotEmpty)
      'at_the_end': {
        for (final value in session.machine.values)
          if (session.results[value.id] case final amount?)
            _named(value): _round(amount),
      },
    if (PerceivedEffort.fromWire(session.row.perceivedEffort) case final felt?)
      'felt': felt.label,
    if (session.row.notes case final notes? when notes.isNotEmpty)
      'notes': notes,
    if (session.row.avgHeartRate case final average? when health)
      'heart_rate': {'average': average, 'highest': ?session.row.maxHeartRate},
  };
}
