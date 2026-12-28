/// The muscles taken together the way you look for an exercise: "something for
/// my back" before "something for my lats" (DECISIONS 392).
enum MuscleGroup {
  chest('Borst', ['borst']),
  back('Rug', ['lats', 'bovenrug', 'trapezius', 'onderrug', 'nek']),
  shoulders('Schouders', ['schouders']),
  arms('Armen', ['biceps', 'triceps', 'onderarmen']),
  legs('Benen', [
    'quadriceps',
    'hamstrings',
    'bilspieren',
    'kuiten',
    'adductoren',
    'abductoren',
  ]),
  belly('Buik', ['buik']),

  /// The muscles you added yourself. Which ones those are depends on what you
  /// added, so [muscles] is empty: see [of].
  other('Andere', []);

  const MuscleGroup(this.label, this.muscles);

  final String label;

  /// As they stand in the database, the largest first.
  final List<String> muscles;

  static final Set<String> _known = {for (final g in values) ...g.muscles};

  /// The muscles of this group among [present], every muscle there is.
  List<String> of(List<String> present) => this == other
      ? [
          for (final muscle in present)
            if (!_known.contains(muscle)) muscle,
        ]
      : muscles;

  /// The group [muscle] belongs to.
  static MuscleGroup forMuscle(String muscle) => values.firstWhere(
    (group) => group.muscles.contains(muscle),
    orElse: () => other,
  );
}
