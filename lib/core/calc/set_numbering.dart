/// How a set is labelled in the SET column.
///
/// Warm-ups are skipped in the numbering, so the first real set of an exercise
/// is always "1" no matter how many warm-ups sit above it. A failure set is a
/// working set: it takes up a position in the sequence but shows its own
/// letter instead of the number.
///
/// A drop is no set of its own but a branch of the working set above it
/// (DECISIONS 382). It takes up no number and shares the position of the set
/// it hangs from.
library;

import '../db/enums.dart';

/// The label plus how the row should be treated.
class SetLabel {
  const SetLabel({
    required this.text,
    required this.type,
    required this.workingIndex,
    this.side,
    this.isAttempt = false,
    this.dropIndex,
  });

  /// What the SET column shows: `W`, `Drop`, `F`, or the working set number.
  final String text;

  final SetType type;

  /// Zero-based position among the working sets, or null for a warm-up and
  /// for an attempt at a record.
  ///
  /// This is what the VORIGE column matches on: working set 1 of today lines
  /// up with working set 1 of last time, never with a warm-up. While the
  /// exercise is done one side at a time, left and right are numbered
  /// separately, so left set 1 lines up with left set 1.
  final int? workingIndex;

  /// The side this set was done with, or null for both hands at once.
  final SetSide? side;

  /// An attempt at a record. It takes up no number: the sets for reps after
  /// it start at 1, and line up with those of last time.
  final bool isAttempt;

  /// Which branch of its set this is, from 0, or null for a set of its own.
  final int? dropIndex;

  bool get isDrop => dropIndex != null;

  bool get isWarmup => type == SetType.warmup;

  @override
  bool operator ==(Object other) =>
      other is SetLabel &&
      other.text == text &&
      other.type == type &&
      other.workingIndex == workingIndex &&
      other.side == side &&
      other.isAttempt == isAttempt &&
      other.dropIndex == dropIndex;

  @override
  int get hashCode =>
      Object.hash(text, type, workingIndex, side, isAttempt, dropIndex);

  @override
  String toString() =>
      'SetLabel($text, ${type.wire}, $workingIndex, ${side?.wire}, '
      '$dropIndex)';
}

/// Labels a whole exercise at once.
///
/// Numbering is derived, never stored, so changing one set's type renumbers
/// everything below it on the next build without any bookkeeping.
List<SetLabel> labelSets(Iterable<SetType> types) =>
    labelSetsWithSides([for (final type in types) (type, null)]);

/// The same, for an exercise that may be done one side at a time.
///
/// Each side gets its own count, so a left set and the right set that follows
/// it are both number one. That is what makes the previous column line up:
/// left compares with left.
///
/// [attempts] are the positions of the attempts at a record among [sets].
List<SetLabel> labelSetsWithSides(
  Iterable<(SetType, SetSide?)> sets, {
  Set<int> attempts = const {},
}) {
  final labels = <SetLabel>[];
  final working = <SetSide?, int>{};
  final drops = <SetSide?, int>{};

  for (final (at, (type, side)) in sets.indexed) {
    if (attempts.contains(at)) {
      labels.add(
        SetLabel(
          text: 'PR',
          type: SetType.normal,
          workingIndex: null,
          side: side,
          isAttempt: true,
        ),
      );
      continue;
    }

    if (type == SetType.warmup) {
      labels.add(
        SetLabel(text: 'W', type: type, workingIndex: null, side: side),
      );
      continue;
    }

    final index = working[side] ?? 0;
    // Nothing to hang from: then it is a set like any other.
    if (type == SetType.drop && index > 0) {
      final drop = drops[side] ?? 0;
      drops[side] = drop + 1;
      labels.add(
        SetLabel(
          text: type.marker!,
          type: type,
          workingIndex: index - 1,
          side: side,
          dropIndex: drop,
        ),
      );
      continue;
    }
    working[side] = index + 1;
    drops[side] = 0;

    final number = type == SetType.failure ? type.marker! : '${index + 1}';
    labels.add(
      SetLabel(
        text: side == null ? number : '$number${side.marker}',
        type: type,
        workingIndex: index,
        side: side,
      ),
    );
  }

  return labels;
}

/// How long the branch line is that leaves [at] downwards: the positions of
/// the drops that hang from the set there, in order.
List<int> dropsUnder(List<SetLabel> labels, int at) {
  final label = labels[at];
  if (label.isDrop || label.workingIndex == null) return const [];
  return [
    for (var i = at + 1; i < labels.length; i++)
      if (labels[i].isDrop &&
          labels[i].side == label.side &&
          labels[i].workingIndex == label.workingIndex)
        i,
  ];
}

/// A set by its name, where there is room for more than a letter: `Set 2`,
/// `Opwarmen`, `Drop`.
String setName(SetLabel label) => switch (label.type) {
  _ when label.isAttempt => 'Poging',
  SetType.normal => 'Set ${label.text}',
  SetType.warmup => 'Opwarmen',
  // One with nothing to hang from is a set like any other.
  SetType.drop when !label.isDrop => 'Set ${label.text}',
  final type => type.label,
};
