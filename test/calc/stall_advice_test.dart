import 'package:fitlog/core/calc/plateau.dart';
import 'package:fitlog/core/calc/stall_advice.dart';
import 'package:fitlog/core/db/enums.dart';
import 'package:flutter_test/flutter_test.dart';

/// What counts as standing still since DECISIONS 375, and what FitLog
/// proposes about it.
void main() {
  final now = DateTime(2026, 12, 6, 21);
  DateTime week(int ago) => DateTime(2026, 12, 6 - 7 * ago, 18);

  /// One session: the repetitions of each set at [kg].
  List<ProgressSet> session(
    int weeksAgo,
    double kg,
    List<int> reps, {
    String? machine,
  }) => [
    for (final r in reps)
      ProgressSet(
        workoutId: 'w$weeksAgo',
        startedAt: week(weeksAgo),
        exerciseId: 'ex',
        primaryMuscle: 'borst',
        category: ExerciseCategory.barbell,
        weightKg: kg,
        reps: r,
        machineId: machine,
      ),
  ];

  Plateau? detect(
    List<ProgressSet> sets, {
    List<DateTime> restarts = const [],
  }) => detectPlateau(
    progressPoints(onOneMachine(sets), ProgressMeasure.oneRm),
    measure: ProgressMeasure.oneRm,
    now: now,
    restarts: restarts,
  );

  group('meer herhalingen op hetzelfde gewicht', () {
    test('van 8, 5, 4 naar 8, 8, 8 is vooruitgang', () {
      expect(
        detect([
          ...session(5, 80, [8, 5, 4]),
          ...session(4, 80, [8, 6, 5]),
          ...session(3, 80, [8, 7, 6]),
          ...session(2, 80, [8, 7, 7]),
          ...session(1, 80, [8, 8, 7]),
          ...session(0, 80, [8, 8, 8]),
        ]),
        isNull,
      );
    });

    test('een set erbij is meer werk, geen betere set', () {
      final plateau = detect([
        ...session(5, 80, [8, 8, 8]),
        ...session(4, 80, [8, 8, 8]),
        ...session(3, 80, [8, 8, 8]),
        ...session(2, 80, [8, 8, 8, 8]),
        ...session(1, 80, [8, 8, 8, 8]),
        ...session(0, 80, [8, 8, 8, 8]),
      ]);
      expect(plateau?.since, week(5));
    });

    test('meer herhalingen met een lichter gewicht telt niet', () {
      final plateau = detect([
        ...session(6, 60, [8, 8, 8]),
        ...session(5, 80, [8, 8, 8]),
        ...session(4, 80, [8, 8, 8]),
        ...session(3, 80, [8, 8, 7]),
        ...session(2, 60, [12, 12, 12]),
        ...session(1, 80, [8, 8, 8]),
        ...session(0, 80, [8, 8, 8]),
      ]);
      expect(plateau?.since, week(5));
    });

    test('heen en weer blijven gaan is geen vooruitgang', () {
      final plateau = detect([
        ...session(6, 80, [8, 8, 8]),
        ...session(5, 80, [8, 7, 6]),
        ...session(4, 80, [8, 8, 8]),
        ...session(3, 80, [8, 7, 6]),
        ...session(2, 80, [8, 8, 8]),
        ...session(1, 80, [8, 7, 6]),
        ...session(0, 80, [8, 8, 8]),
      ]);
      expect(plateau?.since, week(6));
    });
  });

  group('opnieuw beginnen te tellen', () {
    final stuck = [
      for (var w = 8; w >= 0; w--) ...session(w, 80, [8, 8, 8]),
    ];

    test('na een deload', () {
      expect(detect(stuck), isNotNull);
      final after = week(1).subtract(const Duration(days: 2));
      expect(detect(stuck, restarts: [after]), isNull);
    });

    test('ook als je ze sindsdien nog niet deed', () {
      final after = week(0).add(const Duration(hours: 1));
      expect(detect(stuck, restarts: [after]), isNull);
    });

    test('een deload die nog moet komen, verandert niets', () {
      expect(
        detect(stuck, restarts: [now.add(const Duration(days: 3))]),
        isNotNull,
      );
    });

    test('en na lang genoeg staat ze weer stil', () {
      final after = week(6).subtract(const Duration(days: 2));
      expect(detect(stuck, restarts: [after])?.since, week(6));
    });
  });

  group('elk toestel apart', () {
    test('minder op een ander toestel is geen stilstand', () {
      // Zes weken vooruit op A, daarna op B, waar alles zwaarder voelt.
      expect(
        detect([
          for (var w = 8; w >= 6; w--)
            ...session(w, 100 + (8 - w) * 5, [8, 8], machine: 'a'),
          for (var w = 5; w >= 0; w--)
            ...session(w, 60 + (5 - w) * 2.5, [8, 8], machine: 'b'),
        ]),
        isNull,
      );
    });

    test('een toestel een naam geven begint niets opnieuw', () {
      final plateau = detect([
        for (var w = 8; w >= 3; w--) ...session(w, 80, [8, 8]),
        for (var w = 2; w >= 0; w--) ...session(w, 80, [8, 8], machine: 'a'),
      ]);
      expect(plateau?.since, week(8));
    });
  });

  group('zakken', () {
    test('drie keer duidelijk onder je beste', () {
      final plateau = detect([
        ...session(8, 50, [6]),
        ...session(7, 50, [7]),
        ...session(6, 50, [8]),
        ...session(5, 50, [8]),
        ...session(4, 50, [8]),
        ...session(3, 50, [7]),
        ...session(2, 50, [6]),
        ...session(1, 50, [5]),
        ...session(0, 50, [5]),
      ])!;
      expect(plateau.isFalling, isTrue);
      expect(plateau.fallingSince, week(4));
      expect(plateau.weeksAt(now), 4);
      expect((plateau.peak!.reps, plateau.last!.reps), (8, 5));
    });

    test('één slechte keer is geen zakken', () {
      final plateau = detect([
        for (var w = 6; w >= 1; w--) ...session(w, 50, [8]),
        ...session(0, 50, [4]),
      ])!;
      expect(plateau.isFalling, isFalse);
    });

    test('en zwaarder voor minder herhalingen ook niet', () {
      final plateau = detect([
        for (var w = 7; w >= 3; w--) ...session(w, 50, [12]),
        for (var w = 2; w >= 0; w--) ...session(w, 57.5, [3]),
      ])!;
      expect(plateau.isFalling, isFalse);
    });
  });

  group('het voorstel', () {
    ProgressSet set(double kg, int reps) => session(0, kg, [reps]).single;

    Plateau plateau({bool falling = false, double kg = 85, int reps = 7}) =>
        Plateau(
          measure: ProgressMeasure.oneRm,
          since: week(5),
          runStart: week(9),
          best: 105,
          latest: falling ? 95 : 105,
          lastAt: week(0),
          sessionsSince: 10,
          isFalling: falling,
          fallingSince: falling ? week(4) : null,
          peak: set(kg, 8),
          last: set(kg, reps),
        );

    PlateauContext context({
      double sets = 3,
      double perWeek = 9,
      double? before = 9,
      int unrecovered = 1,
      int? reps = 5,
      Duration? sleep,
      Duration? sleptBefore,
    }) => PlateauContext(
      sessions: 10,
      sessionsPerWeek: 2,
      setsPerSession: sets,
      typicalReps: reps,
      muscleSetsPerWeek: perWeek,
      muscleSetsPerWeekBefore: before,
      averageSleep: sleep,
      averageSleepBefore: sleptBefore,
      unrecovered: unrecovered,
    );

    List<StallAdvice> of(Plateau p, PlateauContext c) =>
        stallAdvices(p, c, stepKg: 2.5);

    test('zakt: lichter, op een gewicht dat bestaat', () {
      final advice = of(
        plateau(falling: true, kg: 50, reps: 5),
        context(unrecovered: 9),
      ).first;
      expect(
        (advice.kind, advice.weightKg, advice.reps),
        (StallKind.lighter, 45, 8),
      );
    });

    test('begon je de helft van de keren niet hersteld: rust', () {
      expect(
        of(plateau(), context(unrecovered: 5, before: 13)).first.kind,
        StallKind.rest,
      );
    });

    test('duidelijk minder sets dan ervoor: een set meer', () {
      expect(of(plateau(), context(before: 13)).first.kind, StallKind.moreSets);
      expect(
        of(plateau(), context(before: 9.5)).first.kind,
        isNot(StallKind.moreSets),
      );
    });

    test('een halfuur minder slaap: slapen', () {
      expect(
        of(
          plateau(),
          context(
            sleep: const Duration(hours: 6, minutes: 5),
            sleptBefore: const Duration(hours: 7, minutes: 10),
          ),
        ).first.kind,
        StallKind.sleep,
      );
    });

    test('altijd sets van zeven: minder herhalingen, meer gewicht', () {
      final advice = of(plateau(), context(reps: 7)).first;
      expect(
        (advice.kind, advice.weightKg, advice.reps),
        (StallKind.fewerReps, 90, 5),
      );
    });

    test('past er niets: even lichter', () {
      final advice = of(plateau(reps: 5), context()).first;
      expect((advice.kind, advice.weightKg), (StallKind.lighter, 77.5));
    });

    test('zonder gewicht blijft er iets over', () {
      final bare = Plateau(
        measure: ProgressMeasure.reps,
        since: week(5),
        runStart: week(9),
        best: 12,
        latest: 12,
        lastAt: week(0),
        sessionsSince: 10,
      );
      expect(of(bare, context()).first.kind, StallKind.moreSets);
      expect(of(bare, context(sets: 8)).first.kind, StallKind.rest);
    });

    test('elk maar één keer, en wat je al deed komt niet eerst terug', () {
      final all = of(plateau(), context(before: 13, reps: 7));
      expect(all.map((a) => a.kind).toSet(), hasLength(all.length));
      expect(pickAdvice(all, const []).kind, StallKind.moreSets);
      expect(
        pickAdvice(all, const [StallKind.moreSets]).kind,
        StallKind.fewerReps,
      );
      // Alles gehad: opnieuw van voren, maar niet wat net niet hielp.
      expect(
        pickAdvice(all, [for (final a in all.reversed) a.kind]).kind,
        isNot(all.first.kind),
      );
    });
  });
}
