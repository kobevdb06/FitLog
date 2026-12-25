import 'package:fitlog/core/calc/deload.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

void main() {
  group('hoe licht', () {
    const plan = DeloadPlan(setsPercent: 50, weightPercent: 10);

    test('de helft van de sets, naar boven, en nooit geen', () {
      expect(plan.keptSets(4), 2);
      expect(plan.keptSets(3), 2);
      expect(plan.keptSets(1), 1);
      expect(const DeloadPlan(setsPercent: 80).keptSets(2), 1);
      expect(plan.keptSets(0), 0);
    });

    test('lichter, op de dichtste stap, en nooit zwaarder', () {
      expect(plan.weight(80, 2.5), 72.5);
      expect(plan.weight(100, 2.5), 90);
      expect(plan.weight(20, 2), 18);
      // A tenth is less than half a step: on the nearest step it stayed as
      // heavy as it was, and the deload changed nothing there. Now it goes
      // a step down (DECISIONS 273).
      expect(plan.weight(5, 2.5), 2.5);
      expect(plan.weight(16, 4), 12, reason: 'a kettlebell of 16');
      expect(plan.weight(2, 2), 2, reason: 'nothing lighter than one step');
      expect(plan.weight(null, 2.5), isNull);
      // A cable stack has weights of its own: whole steps below the one you
      // use, not a multiple of the step (DECISIONS 381).
      expect(plan.weight(10.3, 2.5), closeTo(7.8, 1e-9));
      expect(plan.weight(50.3, 5), closeTo(45.3, 1e-9));
      expect(const DeloadPlan(weightPercent: 0).weight(80, 2.5), 80);
    });

    test('herhalingen en seconden', () {
      const fewer = DeloadPlan(repsPercent: 25);
      expect(fewer.reps(8), 6);
      expect(fewer.reps(1), 1);
      expect(fewer.seconds(60), 45);
      expect(plan.reps(8), 8, reason: 'zero percent changes nothing');
    });

    test('ook een tiende minder is minder, en nooit langer', () {
      const tenth = DeloadPlan(repsPercent: 10);
      // 4,5 rounded back to 5, and a hold of 3 s became 5 s (DECISIONS 273).
      expect(tenth.reps(5), 4);
      expect(tenth.reps(10), 9);
      expect(tenth.reps(1), 1);
      expect(tenth.seconds(3), 3);
      expect(tenth.seconds(10), 5);
      expect(tenth.seconds(60), 55);
      expect(tenth.seconds(5), 5);
    });
  });

  group('een oefening', () {
    test('warming-up blijft, dropset weg, de eerste werksets lichter', () {
      final out = deloadExercise(
        const [
          DeloadInput(type: SetType.warmup, weightKg: 40, reps: 10),
          DeloadInput(type: SetType.normal, weightKg: 80, reps: 8),
          DeloadInput(type: SetType.normal, weightKg: 80, reps: 8),
          DeloadInput(type: SetType.normal, weightKg: 80, reps: 8),
          DeloadInput(type: SetType.normal, weightKg: 80, reps: 8),
          DeloadInput(type: SetType.drop, weightKg: 60, reps: 12),
        ],
        plan: const DeloadPlan(),
        stepKg: 2.5,
      );

      expect(out.map((o) => o.kept), [true, true, true, false, false, false]);
      expect(out[0].weightKg, 40);
      expect(out[1].weightKg, 72.5);
      expect(out[1].reps, 8);
    });

    test('per kant, bij één arm tegelijk', () {
      final out = deloadExercise(
        const [
          DeloadInput(type: SetType.normal, side: SetSide.left, weightKg: 20),
          DeloadInput(type: SetType.normal, side: SetSide.right, weightKg: 20),
          DeloadInput(type: SetType.normal, side: SetSide.left, weightKg: 20),
          DeloadInput(type: SetType.normal, side: SetSide.right, weightKg: 20),
        ],
        plan: const DeloadPlan(),
        stepKg: 2,
      );

      expect(out.map((o) => o.kept), [true, true, false, false]);
    });

    test('met dropsets erin, als je dat zo instelt', () {
      final out = deloadExercise(
        const [
          DeloadInput(type: SetType.normal, weightKg: 80, reps: 8),
          DeloadInput(type: SetType.drop, weightKg: 60, reps: 12),
        ],
        plan: const DeloadPlan(setsPercent: 0, dropHardSets: false),
        stepKg: 2.5,
      );

      expect(out.map((o) => o.kept), [true, true]);
    });
  });

  test('een drop gaat mee met zijn set, en telt zelf niet', () {
    final out = deloadExercise(
      const [
        DeloadInput(type: SetType.normal, weightKg: 80, reps: 8),
        DeloadInput(type: SetType.drop, weightKg: 60, reps: 12),
        DeloadInput(type: SetType.normal, weightKg: 80, reps: 8),
        DeloadInput(type: SetType.drop, weightKg: 60, reps: 12),
      ],
      plan: const DeloadPlan(dropHardSets: false),
      stepKg: 2.5,
    );

    expect(out.map((o) => o.kept), [true, true, false, false]);
  });

  group('wanneer het tijd is', () {
    DateTime day(int d) => DateTime(2026, 10, d);

    test('weken op rij met training tellen, een week vrij breekt het', () {
      final sessions = [
        // A week off: 21-27 sep.
        DateTime(2026, 9, 15),
        DateTime(2026, 9, 29),
        day(6),
        day(13),
        day(14),
      ];

      expect(
        weeksWithoutBreak(now: day(15), sessions: sessions, deloads: const []),
        3,
      );
    });

    test('deze week nog niets: dan telt ze nog niet mee', () {
      expect(
        weeksWithoutBreak(
          now: day(19),
          sessions: [day(6), day(13)],
          deloads: const [],
        ),
        2,
      );
    });

    test('een deload is een pauze', () {
      expect(
        weeksWithoutBreak(
          now: day(15),
          sessions: [DateTime(2026, 9, 29), day(6), day(13), day(14)],
          deloads: [(from: day(5), until: day(8))],
        ),
        1,
      );
    });

    test('een deload die je meteen stopte, is geen pauze', () {
      // Started and stopped five minutes later: the whole week was taken
      // for rest, and the count went back to nothing (DECISIONS 272).
      final sessions = [DateTime(2026, 9, 29), day(6), day(13)];
      final stopped = (
        from: DateTime(2026, 10, 12, 10),
        until: DateTime(2026, 10, 12, 10, 5),
      );

      expect(
        weeksWithoutBreak(now: day(15), sessions: sessions, deloads: [stopped]),
        3,
      );
      // With a deload session done in it, it was one.
      expect(
        weeksWithoutBreak(
          now: day(15),
          sessions: sessions,
          deloads: [stopped],
          deloadSessions: [DateTime(2026, 10, 12, 11)],
        ),
        0,
      );
    });

    test('na zoveel weken, of met zoveel oefeningen die stilstaan', () {
      expect(
        deloadDue(weeks: 6, stalled: const [], weeksLimit: 6, stalledLimit: 2),
        isNotNull,
      );
      expect(
        deloadDue(
          weeks: 2,
          stalled: const ['Bench Press', 'Back Squat'],
          weeksLimit: 6,
          stalledLimit: 2,
        )!.stalled,
        hasLength(2),
      );
      expect(
        deloadDue(
          weeks: 5,
          stalled: const ['Bench Press'],
          weeksLimit: 6,
          stalledLimit: 2,
        ),
        isNull,
      );
    });
  });

  group('in de database', () {
    late AppDatabase db;
    final now = DateTime(2026, 10, 18, 10);

    setUp(() async {
      db = createTestDatabase();
      await db.settingsDao.ensureInitialized();
    });

    tearDown(() => db.close());

    test('een deload loopt van de eerste dag tot en met de laatste', () async {
      await db.deloadDao.start(
        from: now,
        days: 5,
        plan: const DeloadPlan(),
        source: 'user',
        now: now,
      );

      final row = (await db.deloadDao.currentAt(now))!;
      expect(row.dayAt(now), 1);
      expect(row.lastDay, DateTime(2026, 10, 22));
      expect(await db.deloadDao.onAt(DateTime(2026, 10, 22, 23)), isNotNull);
      expect(await db.deloadDao.onAt(DateTime(2026, 10, 23, 0, 1)), isNull);
    });

    test(
      'de dagen tellen op de kalender, ook als de klok verspringt',
      () async {
        // In Belgium the clocks go forward on 28 March 2027: that Sunday has
        // 23 hours, and two days on is then 47 hours. Where the local zone
        // has no summer time this passes either way.
        final from = DateTime(2027, 3, 27);
        await db.deloadDao.start(
          from: from,
          days: 7,
          plan: const DeloadPlan(),
          source: 'user',
          now: from,
        );

        final row = (await db.deloadDao.currentAt(from))!;
        expect(row.dayAt(DateTime(2027, 3, 28, 10)), 2);
        expect(row.dayAt(DateTime(2027, 3, 29, 10)), 3);
        expect(row.dayAt(DateTime(2027, 4, 2, 23)), 7);
      },
    );

    test('een geplande telt nog niet, maar is wel de huidige', () async {
      await db.deloadDao.start(
        from: DateTime(2026, 10, 19),
        days: 7,
        plan: const DeloadPlan(),
        source: 'user',
        now: now,
      );

      expect(await db.deloadDao.onAt(now), isNull);
      expect(await db.deloadDao.currentAt(now), isNotNull);
    });

    test('stoppen: een lopende eindigt, een geplande verdwijnt', () async {
      final going = await db.deloadDao.start(
        from: now,
        days: 7,
        plan: const DeloadPlan(),
        source: 'user',
        now: now,
      );
      await db.deloadDao.stop(going, at: now.add(const Duration(days: 2)));
      expect(await db.deloadDao.onAt(now.add(const Duration(days: 3))), isNull);
      expect(await db.deloadDao.all(), hasLength(1));

      final planned = await db.deloadDao.start(
        from: DateTime(2026, 11, 2),
        days: 7,
        plan: const DeloadPlan(),
        source: 'user',
        now: now,
      );
      await db.deloadDao.stop(planned, at: now);
      expect(await db.deloadDao.all(), hasLength(1));
    });

    test('er is er maar één tegelijk', () async {
      await db.deloadDao.start(
        from: now,
        days: 7,
        plan: const DeloadPlan(),
        source: 'user',
        now: now,
      );
      await db.deloadDao.start(
        from: now,
        days: 4,
        plan: const DeloadPlan(setsPercent: 30),
        source: 'coach',
        now: now,
      );

      final current = (await db.deloadDao.currentAt(now))!;
      expect(current.days, 4);
      expect(current.source, 'coach');
      expect(current.plan.setsPercent, 30);
    });
  });
}
