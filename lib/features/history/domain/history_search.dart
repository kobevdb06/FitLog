/// Finding a session back by its name, an exercise or a note.
///
/// Compared here and not in the database: SQLite only knows capitals of plain
/// letters, so "één" would not find "Eén". It also makes `%` and `_` the
/// ordinary characters they look like (DECISIONS 345).
library;

import '../../../core/db/models.dart';

/// A session that was found, and what in it matched.
class HistoryHit {
  const HistoryHit(this.summary, [this.reasons = const []]);

  final WorkoutSummary summary;

  /// The exercises and notes that matched, for under the session. Empty when
  /// only its name did: that is there to read already.
  final List<String> reasons;
}

/// The sessions of [workouts] that hold [query], in the order they were in.
List<HistoryHit> searchHistory(
  String query, {
  required List<WorkoutSummary> workouts,
  required Map<String, List<LoggedExerciseText>> exercises,
}) {
  final term = query.trim().toLowerCase();
  if (term.isEmpty) return const [];
  bool holds(String? text) => text != null && text.toLowerCase().contains(term);

  final hits = <HistoryHit>[];
  for (final summary in workouts) {
    final workout = summary.workout;
    final reasons = <String>{
      for (final e in exercises[workout.id] ?? const <LoggedExerciseText>[])
        if (holds(e.notes))
          '${e.name}: ${excerpt(e.notes!, term)}'
        else if (holds(e.name))
          e.name,
      if (holds(workout.notes)) 'Notitie: ${excerpt(workout.notes!, term)}',
    };
    if (reasons.isNotEmpty || holds(workout.name)) {
      hits.add(HistoryHit(summary, reasons.toList()));
    }
  }
  return hits;
}

/// The part of [text] around [term], on one line: a long note would
/// otherwise be cut off before the word you looked for.
String excerpt(String text, String term, {int before = 20, int after = 40}) {
  final line = text.trim().replaceAll(RegExp(r'\s+'), ' ');
  final lower = line.toLowerCase();
  final at = lower.indexOf(term.toLowerCase());
  // A few letters get longer in lower case; positions then do not line up.
  if (at < 0 || lower.length != line.length) return line;
  var from = at - before;
  if (from <= 0) {
    from = 0;
  } else {
    // From the start of a word, when there is one before the match.
    final space = line.indexOf(' ', from);
    if (space >= 0 && space < at) from = space + 1;
  }
  final to = at + term.length + after;
  return '${from > 0 ? '…' : ''}'
      '${line.substring(from, to < line.length ? to : line.length)}'
      '${to < line.length ? '…' : ''}';
}
