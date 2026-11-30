import 'package:fitlog/core/calc/schedule.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/features/morning/data/morning_reporter.dart';
import 'package:fitlog/features/morning/domain/morning_facts.dart';
import 'package:fitlog/features/prompts/data/moment_facts.dart';
import 'package:fitlog/features/review/data/week_facts_builder.dart';
import 'package:fitlog/features/supplements/domain/supplement.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// Your supplements in the morning report, the weekly review and the
/// question after a workout - to the coach only with your health data
/// shared (DECISIONS 317).
void main() {
  late AppDatabase db;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
  });

  tearDown(() async => db.close());

  Future<String> creatine() => db.supplementsDao.save(
    name: 'Creatine',
    unit: 'g',
    withFood: 'food',
    moments: const [
      SupplementMomentDraft(kind: 'time', minuteOfDay: 480, amount: 5),
    ],
    now: DateTime(2026, 11, 1),
  );

  Future<String> shake() => db.supplementsDao.save(
    name: 'Eiwitshake',
    unit: 'scoop',
    withFood: 'any',
    moments: const [SupplementMomentDraft(kind: 'after_workout', amount: 1)],
    now: DateTime(2026, 11, 1),
  );

  group('the morning', () {
    test('lists what is still to take today, the hours first', () async {
      await creatine();
      await shake();
      final lines = await supplementsStillToTake(db, DateTime(2026, 11, 30, 7));
      expect(lines, [
        'Creatine 5 g om 08:00',
        'Eiwitshake 1 schep na je workout',
      ]);
    });

    test('and leaves out what was taken already', () async {
      final id = await creatine();
      final moment = (await db.supplementsDao.moments()).single.id;
      await db.supplementsDao.take(
        supplementId: id,
        momentId: moment,
        day: 20261130,
        amount: 5,
        at: DateTime(2026, 11, 30, 6, 50),
      );
      expect(
        await supplementsStillToTake(db, DateTime(2026, 11, 30, 7)),
        isEmpty,
      );
    });

    test('the coach gets them only when told it may', () {
      final facts = MorningFacts(day: DateTime(2026, 11, 30))
          .withSupplements(['Creatine 5 g om 08:00']);
      expect(facts.forCoach(), isNot(contains('supplementen_vandaag')));
      expect(facts.forCoach(supplements: true)['supplementen_vandaag'], [
        'Creatine 5 g om 08:00',
      ]);
      expect(morningSummary(facts), contains('Vandaag nog: Creatine'));
      // Kept with the report as it was.
      expect(MorningFacts.fromJson(facts.toJson()).supplements, [
        'Creatine 5 g om 08:00',
      ]);
    });
  });

  group('the week', () {
    test('counts the days everything was taken, of the days due', () async {
      final id = await creatine();
      final moment = (await db.supplementsDao.moments()).single.id;
      // Monday 23 to Sunday 29 November: taken on five days, one skipped.
      for (final day in [20261123, 20261124, 20261125, 20261126, 20261128]) {
        await db.supplementsDao.take(
          supplementId: id,
          momentId: moment,
          day: day,
          amount: 5,
          at: dayOf(day).add(const Duration(hours: 8)),
        );
      }
      await db.supplementsDao.skip(
        supplementId: id,
        momentId: moment,
        day: 20261129,
        amount: 5,
      );

      final week = await buildWeekFacts(
        db,
        DateTime(2026, 11, 23),
        now: DateTime(2026, 11, 30, 20),
      );
      expect(week.supplements.single.name, 'Creatine');
      expect(week.supplements.single.taken, 5);
      expect(week.supplements.single.due, 7);

      final told = await buildWeekFacts(
        db,
        DateTime(2026, 11, 23),
        now: DateTime(2026, 11, 30, 20),
        healthConnect: false,
      );
      expect(told.supplements, isEmpty);
      expect(told.forCoach(), isNot(contains('supplements')));
    });
  });

  group('after a workout', () {
    test('the coach hears what is still open, only when it may', () async {
      await shake();
      final workout = await db.workoutsDao.startWorkout(
        name: 'Push',
        defaultRestSeconds: 90,
      );
      await db.workoutsDao.finishWorkout(workout, discardPending: true);
      final now = DateTime.now();

      final shared = await momentFacts(
        db,
        CoachMoment.workout,
        workout,
        health: true,
        now: now,
      );
      final unshared = await momentFacts(
        db,
        CoachMoment.workout,
        workout,
        health: false,
        now: now,
      );
      expect(shared, isNotNull);
      expect(shared!['supplementen_na_je_workout_nog_open'], [
        'Eiwitshake 1 schep',
      ]);
      expect(unshared, isNot(contains('supplementen_na_je_workout_nog_open')));
      expect(trainingDay(now), isNotNull);
    });
  });
}
