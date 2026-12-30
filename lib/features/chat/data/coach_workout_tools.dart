part of 'coach_tools.dart';

/// What the coach may offer for the workout that is running: exercises and
/// sets to add, and open sets to fill in (DECISIONS 399). Offered only while
/// one runs, so it costs nothing in any other question.
abstract final class _WorkoutTools {
  static const String propose = 'propose_workout_change';

  static const List<Map<String, Object?>> definitions = [
    {
      'name': propose,
      'description':
          'Stel een wijziging voor aan de training die nu bezig is: een '
          'oefening toevoegen, sets toevoegen, of open sets invullen. '
          'Verandert zelf niets: de gebruiker ziet een kaart en tikt op '
          'Toepassen. Lees eerst current_workout en gebruik de nr daaruit. '
          'Een set die done, skipped of missed is, of een pr_attempt, pas je '
          'niet aan. Afvinken doet de gebruiker zelf; dat kun je niet. Zet '
          'alles van één vraag in één voorstel. Gewichten op basis van '
          'exercise_history of wat de gebruiker zegt; laat weg wat je niet '
          'weet.',
      'input_schema': {
        'type': 'object',
        'properties': {
          'reason': {
            'type': 'string',
            'description': 'Wat en waarom, in één korte zin.',
          },
          'exercises': {
            'type': 'array',
            'items': {
              'type': 'object',
              'properties': {
                'nr': {
                  'type': 'integer',
                  'description':
                      'Een oefening die al in de training zit, uit '
                      'current_workout. Weglaten om er een toe te voegen.',
                },
                'exercise': {
                  'type': 'string',
                  'description':
                      'Voor een nieuwe oefening: exact de naam uit '
                      'search_exercises.',
                },
                'sets': {
                  'type': 'array',
                  'items': {
                    'type': 'object',
                    'properties': {
                      'nr': {
                        'type': 'integer',
                        'description':
                            'De open set die je invult. Weglaten voor een '
                            'nieuwe set.',
                      },
                      'type': {
                        'type': 'string',
                        'enum': ['normal', 'warmup', 'drop', 'failure'],
                        'description':
                            'Alleen voor een nieuwe set. Een drop hangt aan '
                            'de nieuwe set erboven.',
                      },
                      'weight_kg': {'type': 'number'},
                      'reps': {'type': 'integer'},
                      'seconds': {'type': 'integer'},
                      'meters': {'type': 'number'},
                      'rpe': {'type': 'number'},
                    },
                  },
                },
              },
              'required': ['sets'],
            },
          },
        },
        'required': ['exercises'],
      },
    },
  ];
}

extension _WorkoutProposals on CoachTools {
  Future<CoachLookup> _proposeWorkoutChange(Map<String, Object?> input) async {
    CoachLookup wrong(String error) => CoachLookup(
      json: jsonEncode({'ok': false, 'error': error}),
      summary: 'een voorstel voor je training',
    );

    final running = await db.workoutsDao.getActiveWorkoutRow();
    final workout = running == null
        ? null
        : await db.workoutsDao.getWorkoutDetail(running.id);
    if (workout == null) return wrong('er is geen training bezig');

    final wanted = input['exercises'];
    if (wanted is! List || wanted.isEmpty) return wrong('exercises ontbreekt');
    if (wanted.length > CoachTools._maxExercises) {
      return wrong('hoogstens ${CoachTools._maxExercises} oefeningen');
    }

    final proposed = <ProposedWorkoutExercise>[];
    for (final entry in wanted) {
      if (entry is! Map) return wrong('een oefening is geen object');
      final name = _text(entry['exercise']);
      final nr = _number(entry['nr'])?.round();
      final sets = _setsOf(entry);
      if (sets is! List || sets.isEmpty) {
        return wrong('elke oefening heeft minstens één set');
      }
      if (sets.length > CoachTools._maxSets) {
        return wrong('hoogstens ${CoachTools._maxSets} sets per oefening');
      }

      WorkoutExerciseDetail? there;
      if (nr != null) {
        if (nr < 1 || nr > workout.exercises.length) {
          return wrong('oefening nr $nr zit niet in de training');
        }
        there = workout.exercises[nr - 1];
        if (name != null &&
            there.exercise.name.toLowerCase() != name.toLowerCase()) {
          return wrong(
            'nr $nr is ${there.exercise.name}, niet $name; laat nr weg voor '
            'een nieuwe oefening',
          );
        }
      } else if (name != null) {
        final same = [
          for (final e in workout.exercises)
            if (e.exercise.name.toLowerCase() == name.toLowerCase()) e,
        ];
        if (same.length > 1) {
          return wrong('$name zit er meer dan eens in; geef nr mee');
        }
        there = same.firstOrNull;
      } else {
        return wrong('geef nr of exercise mee');
      }

      final exercise =
          there?.exercise ??
          await (db.select(db.exercisesTable)
                ..where(
                  (t) =>
                      t.isArchived.equals(false) &
                      t.name.lower().equals(name!.toLowerCase()),
                )
                ..limit(1))
              .getSingleOrNull();
      if (exercise == null) {
        return wrong(
          '$name bestaat niet met die naam; zoek ze op met search_exercises '
          'en gebruik de naam exact',
        );
      }

      final (lines, error) = _workoutSets(sets, exercise, there);
      if (error != null) return wrong('${exercise.name}: $error');
      proposed.add(
        ProposedWorkoutExercise(
          exerciseId: exercise.id,
          name: exercise.name,
          workoutExerciseId: there?.workoutExercise.id,
          pulley: there?.pulley ?? exercise.usualPulley,
          sets: lines,
        ),
      );
    }

    final proposal = WorkoutProposal(
      workoutId: workout.workout.id,
      name: workout.workout.name,
      reason: _text(input['reason']),
      exercises: proposed,
    );
    return CoachLookup(
      json: jsonEncode({
        'ok': true,
        'shown_to_user': true,
        'note':
            'De gebruiker ziet een kaart met Toepassen. Er is nog niets '
            'veranderd: zeg niet dat het erin staat.',
      }),
      summary: 'een voorstel voor je training',
      proposal: CoachProposal.ofWorkout(proposal),
    );
  }

  /// The sets of one exercise, checked: as lines for the card, or why not.
  (List<ProposedWorkoutSet>, String?) _workoutSets(
    List<Object?> wanted,
    ExerciseRow exercise,
    WorkoutExerciseDetail? there,
  ) {
    (List<ProposedWorkoutSet>, String?) wrong(String error) =>
        (const [], error);
    final category = ExerciseCategory.fromWire(exercise.category);
    final rows = there?.sets ?? const <WorkoutSetRow>[];
    final labels = labelsOf(rows);
    final perSide = there?.workoutExercise.isUnilateral ?? false;
    var working = labels
        .where((l) => l.side != SetSide.right && !l.isDrop)
        .map((l) => l.workingIndex)
        .nonNulls
        .length;

    final lines = <ProposedWorkoutSet>[];
    final filled = <int>{};
    // Whether a drop has something of this proposal to hang from.
    var canDrop = false;
    for (final set in wanted) {
      if (set is! Map) return wrong('een set is geen object');
      final kg = _number(set['weight_kg']);
      final reps = _number(set['reps'])?.round();
      final seconds = _number(set['seconds'])?.round();
      final meters = _number(set['meters']);
      final rpe = _number(set['rpe']);
      if ((kg != null && (kg < 0 || kg > 500)) ||
          (reps != null && (reps < 1 || reps > 100)) ||
          (seconds != null && (seconds < 1 || seconds > 14400)) ||
          (meters != null && (meters < 1 || meters > 100000)) ||
          (rpe != null && (rpe < 1 || rpe > 10))) {
        return wrong(
          'onmogelijke waarden: gewicht 0-500 kg, herhalingen 1-100, tijd '
          '1-14400 seconden, afstand 1-100000 meter, rpe 1-10',
        );
      }
      // Only what this exercise is measured in: a value of another kind would
      // give it a column it has no business having.
      if ((reps != null &&
              !category.hasReps &&
              !rows.any((r) => r.reps != null)) ||
          (kg != null &&
              !category.hasReps &&
              !rows.any((r) => r.weightKg != null)) ||
          (seconds != null &&
              !category.hasDuration &&
              !rows.any((r) => r.durationSeconds != null)) ||
          (meters != null &&
              !category.hasDistance &&
              !rows.any((r) => r.distanceM != null))) {
        final kinds = [
          if (category.hasReps) 'weight_kg en reps',
          if (category.hasDuration) 'seconds',
          if (category.hasDistance) 'meters',
        ];
        return wrong('deze oefening meet je in ${kinds.join(' en ')}');
      }
      final numbers = SetNumbers(
        weightKg: kg,
        reps: reps,
        seconds: seconds,
        distanceM: meters,
        rpe: rpe,
      );

      final nr = _number(set['nr'])?.round();
      if (there != null && nr != null) {
        if (nr < 1 || nr > rows.length) return wrong('set nr $nr is er niet');
        final row = rows[nr - 1];
        if (row.isSettled) {
          return wrong('set nr $nr is al klaar; die pas je niet aan');
        }
        if (row.isAttempt) {
          return wrong('set nr $nr is een recordpoging; die pas je niet aan');
        }
        if (numbers.isEmpty) return wrong('set nr $nr: geen waarde gegeven');
        if (!filled.add(nr)) return wrong('set nr $nr staat er twee keer in');
        lines.add(
          ProposedWorkoutSet(
            setId: row.id,
            label: _setName(labels[nr - 1]),
            type: SetType.fromWire(row.setType),
            side: SetSide.fromWire(row.side),
            numbers: numbers,
            before: SetNumbers(
              weightKg: row.weightKg,
              reps: row.reps,
              seconds: row.durationSeconds,
              distanceM: row.distanceM,
              rpe: row.rpe,
            ),
          ),
        );
        canDrop = false;
        continue;
      }

      final type = SetType.fromWire('${set['type'] ?? 'normal'}');
      if (type == SetType.drop && (!canDrop || perSide)) {
        return wrong(
          perSide
              ? 'een drop bij een oefening per kant voegt de gebruiker zelf toe'
              : 'een drop komt onder een nieuwe gewone set',
        );
      }
      if (type == SetType.warmup &&
          there != null &&
          (kg == null || reps == null)) {
        return wrong('een warming-up heeft weight_kg en reps nodig');
      }
      canDrop = type != SetType.warmup;
      if (type.isOwnSet) working++;
      final label = switch (type) {
        SetType.warmup => 'Warming-up',
        SetType.drop => 'Drop',
        _ => 'Set $working',
      };
      for (final side
          in perSide && type != SetType.warmup
              ? const [SetSide.left, SetSide.right]
              : const <SetSide?>[null]) {
        lines.add(
          ProposedWorkoutSet(
            label: side == null ? label : '$label, ${_sideName(side)}',
            type: type,
            side: side,
            numbers: numbers,
          ),
        );
      }
    }
    return (lines, null);
  }

  static String _sideName(SetSide side) =>
      side == SetSide.left ? 'links' : 'rechts';

  static String _setName(SetLabel label) => [
    if (label.isWarmup)
      'Warming-up'
    else if (label.isDrop)
      'Drop'
    else
      'Set ${(label.workingIndex ?? 0) + 1}',
    if (label.side case final side?) _sideName(side),
  ].join(', ');
}
