/// Which set comes next, going by the one you just did.
///
/// One answer for the rest timer, the notification and the panel. Each had
/// its own: the first open set of the whole session, or the name of the
/// exercise you were on - which after its last set is the wrong one
/// (DECISIONS 385).
library;

import '../../../core/db/database.dart';
import '../../../core/db/models.dart';

/// A set of its own that is still to be done, and where it stands.
typedef NextSet = ({WorkoutExerciseDetail exercise, int index});

/// The set after [afterSetId], or after the one ticked off last; the first
/// open one when nothing was done yet. Null when there is none left.
///
/// [afterSetId] itself counts as done, also when [detail] was read before. A
/// warm-up you passed over, with a set below it done, is not coming any more.
NextSet? nextSetOf(WorkoutDetail detail, {String? afterSetId}) {
  NextSet? openIn(WorkoutExerciseDetail exercise) {
    bool done(WorkoutSetRow set) => set.isDone || set.id == afterSetId;
    for (final (i, set) in exercise.sets.indexed) {
      if (set.isSettled || set.isDrop || done(set)) continue;
      if (set.setType == SetType.warmup.wire &&
          exercise.sets.skip(i + 1).any(done)) {
        continue;
      }
      return (exercise: exercise, index: i);
    }
    return null;
  }

  final all = detail.exercises;
  final last = _lastDone(detail, afterSetId);
  if (last == null) {
    for (final exercise in all) {
      if (openIn(exercise) case final next?) return next;
    }
    return null;
  }
  final (at, set) = last;
  final exercise = all[at];

  // Between the members of a superset you go straight on - but a warm-up is
  // followed by the exercise it was for, and one arm by the other.
  final group = exercise.workoutExercise.supersetGroup;
  if (group != null &&
      set.setType != SetType.warmup.wire &&
      !otherArmOpen(exercise, set)) {
    final members = detail.supersetMembers(group);
    final own = members.indexWhere(
      (m) => m.workoutExercise.id == exercise.workoutExercise.id,
    );
    for (var step = 1; step <= members.length; step++) {
      if (openIn(members[(own + step) % members.length]) case final next?) {
        return next;
      }
    }
  }
  // The exercise you are on, then the ones after it, then what you left open
  // before it.
  for (var step = 0; step < all.length; step++) {
    if (openIn(all[(at + step) % all.length]) case final next?) return next;
  }
  return null;
}

(int, WorkoutSetRow)? _lastDone(WorkoutDetail detail, String? afterSetId) {
  (int, WorkoutSetRow)? last;
  for (final (at, exercise) in detail.exercises.indexed) {
    for (final set in exercise.sets) {
      if (set.id == afterSetId) return (at, set);
      if (!set.isDone || set.completedAt == null) continue;
      if (last == null || set.completedAt! >= last.$2.completedAt!) {
        last = (at, set);
      }
    }
  }
  return last;
}

/// Whether the other arm of the set [row] is still to be done.
bool otherArmOpen(WorkoutExerciseDetail exercise, WorkoutSetRow row) {
  if (row.side == null) return false;
  final labels = labelsOf(exercise.sets);
  final at = exercise.sets.indexWhere((s) => s.id == row.id);
  if (at < 0) return false;
  for (final (i, set) in exercise.sets.indexed) {
    if (set.side != null &&
        set.side != row.side &&
        !set.isSettled &&
        labels[i].workingIndex != null &&
        labels[i].workingIndex == labels[at].workingIndex) {
      return true;
    }
  }
  return false;
}
