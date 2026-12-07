import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/calc/adaptive_energy.dart';
import 'package:fitlog/core/calc/nutrition.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/util/notification_service.dart';
import 'package:fitlog/features/morning/domain/morning_facts.dart';
import 'package:fitlog/features/nutrition/data/day_plan.dart';
import 'package:fitlog/features/nutrition/data/nutrition_reminder.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

class _Notices implements NutritionNotices {
  final planned = <PlannedNutritionReminder>[];
  final cancels = <bool>[];

  @override
  Future<void> cancelAll({required bool shown}) async {
    cancels.add(shown);
    planned.clear();
  }

  @override
  Future<void> plan(PlannedNutritionReminder reminder) async =>
      planned.add(reminder);
}

/// Targets that follow you, training days, water and the reminder to log
/// (DECISIONS 330-333).
void main() {
  late AppDatabase db;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
  });
  tearDown(() => db.close());

  Future<void> eat(int day, double kcal, {double? protein, DateTime? at}) =>
      db.nutritionDao.logEntries(
        [
          EntryDraft(
            name: 'Eten',
            macros: Macros(kcal: kcal, protein: protein),
          ),
        ],
        day: day,
        meal: Meal.lunch,
        source: EntrySource.quick,
        now: at,
      );

  Future<void> workout(DateTime start) => db.customStatement(
    'INSERT INTO workouts (id, name, started_at, ended_at, '
    'duration_seconds) VALUES (?, ?, ?, ?, ?)',
    [
      'w-${start.millisecondsSinceEpoch}',
      'Push',
      start.millisecondsSinceEpoch,
      start.add(const Duration(hours: 1)).millisecondsSinceEpoch,
      3600,
    ],
  );

  group('the weekly proposal', () {
    final now = DateTime(2026, 12, 22, 12);

    Future<void> threeWeeks() async {
      await db.settingsDao.upsertProfile(
        birthDate: Value(DateTime(1996, 3, 1).millisecondsSinceEpoch),
        sex: const Value('male'),
        heightCm: const Value(180),
      );
      await db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(
          trackNutrition: Value(true),
          nutritionIntakeDone: Value(true),
          nutritionIntakeSafe: Value(true),
          nutritionGoal: Value('keep'),
          targetKcal: Value(2200),
          targetProtein: Value(144),
        ),
      );
      for (var i = 0; i < 21; i++) {
        final date = DateTime(2026, 12, 1 + i);
        await eat(dayKeyOf(date), 2840);
        if (i % 3 == 0) {
          await db.recordsDao.addMeasurement(
            type: MeasurementType.weight,
            value: 80 + 0.3 / 7 * i,
            measuredAt: DateTime(2026, 12, 1 + i, 8),
          );
        }
      }
      // Today does not count.
      await eat(20261222, 9000);
    }

    test('works out the burn from three weeks, capped at 200', () async {
      await threeWeeks();
      final p = (await weeklyProposal(db, now))!;
      expect(p.days, 21);
      expect(p.averageKcal, 2840);
      expect(p.useKcal, closeTo(2510, 1));
      expect(p.kcal, 2400);
    });

    test('Overnemen writes the targets and stays quiet for the week', () async {
      await threeWeeks();
      await acceptProposal(db, now);
      final s = await db.settingsDao.getSettings();
      expect(s.targetKcal, 2400);
      expect(s.targetProtein! * 4, lessThanOrEqualTo(2400 * 0.35));
      expect(s.nutritionAdaptWeek, isoWeekKey(DateTime(2026, 12, 22)));
      expect(await weeklyProposal(db, now), isNull);
      // Next week is another week.
      expect(isoWeekKey(DateTime(2026, 12, 29)), isNot(s.nutritionAdaptWeek));
    });

    test('a second Overnemen in the same week writes nothing', () async {
      await threeWeeks();
      await Future.wait([acceptProposal(db, now), acceptProposal(db, now)]);
      expect((await db.settingsDao.getSettings()).targetKcal, 2400);
    });

    test('Overnemen after Niet nu writes nothing', () async {
      await threeWeeks();
      await dismissProposal(db, now);
      await acceptProposal(db, now);
      expect((await db.settingsDao.getSettings()).targetKcal, 2200);
    });

    test('Niet nu keeps the targets', () async {
      await threeWeeks();
      await dismissProposal(db, now);
      expect((await db.settingsDao.getSettings()).targetKcal, 2200);
      expect(await weeklyProposal(db, now), isNull);
    });

    test('nothing without a safe intake', () async {
      await threeWeeks();
      await db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(nutritionIntakeSafe: Value(false)),
      );
      expect(await weeklyProposal(db, now), isNull);
    });

    test('a weighing a day: the last one counts', () async {
      await threeWeeks();
      await db.recordsDao.addMeasurement(
        type: MeasurementType.weight,
        value: 70,
        measuredAt: DateTime(2026, 12, 21, 7),
      );
      await db.recordsDao.addMeasurement(
        type: MeasurementType.weight,
        value: 80.9,
        measuredAt: DateTime(2026, 12, 21, 20),
      );
      final input = (await loadAdaptInput(db, now))!;
      expect(input.weighings.where((w) => w.day == 20261221).single.kg, 80.9);
    });
  });

  group('training days', () {
    test('finished workouts up to today and planned days from today', () async {
      // Week of Monday 14 December 2026; today is Wednesday the 16th.
      await workout(DateTime(2026, 12, 14, 18));
      // Before 04:00 belongs to the Monday too.
      await workout(DateTime(2026, 12, 15, 2));
      await db.customStatement(
        'INSERT INTO routines (id, name, sort_order, scheduled_days, '
        "created_at, updated_at) VALUES ('r', 'Benen', 0, ?, 0, 0)",
        // Monday and Friday.
        [1 | 1 << 4],
      );
      final week = await trainingDaysOfWeek(db, 20261216, 20261216);
      expect(week.count, 2, reason: 'Monday once, and Friday planned');
      expect(week.today, isFalse);
      final friday = await trainingDaysOfWeek(db, 20261218, 20261216);
      expect(friday.today, isTrue);
    });
  });

  test('protein since a workout: only entries after it', () async {
    final end = DateTime(2026, 12, 16, 19);
    await eat(20261216, 500, protein: 20, at: DateTime(2026, 12, 16, 12));
    await eat(20261216, 400, protein: 30, at: DateTime(2026, 12, 16, 20));
    await eat(20261216, 100, at: DateTime(2026, 12, 16, 21));
    final since = await proteinSince(db, 20261216, end);
    expect(since.protein, 30);
    expect(since.missing, 1);
    expect(since.entries, 2);
  });

  test('water adds up, never below 0 nor above 20 litres', () async {
    await addWater(db, 20261216, 250);
    await addWater(db, 20261216, 250);
    expect(await watchWater(db, 20261216).first, 500);
    await addWater(db, 20261216, -1000);
    expect(await watchWater(db, 20261216).first, 0);
    await addWater(db, 20261216, 30000);
    expect(await watchWater(db, 20261216).first, 20000);
    expect(await watchWater(db, 20261217).first, 0);
  });

  group('the reminder to log', () {
    test('seven days, today only when nothing is logged', () {
      final now = DateTime(2026, 12, 16, 12);
      final open = planNutritionReminders(
        now: now,
        minute: 21 * 60,
        loggedDays: const {},
      );
      expect(open, hasLength(7));
      expect(open.first.at, DateTime(2026, 12, 16, 21));
      expect(open.last.at, DateTime(2026, 12, 22, 21));
      expect({for (final r in open) r.id}, hasLength(7));
      final logged = planNutritionReminders(
        now: now,
        minute: 21 * 60,
        loggedDays: const {20261216},
      );
      expect(logged, hasLength(6));
      expect(logged.first.at, DateTime(2026, 12, 17, 21));
    });

    test('an hour before four is the night after, the same training day', () {
      final r = planNutritionReminders(
        now: DateTime(2026, 12, 16, 12),
        minute: 3 * 60 + 30,
        loggedDays: const {},
      );
      expect(r.first.at, DateTime(2026, 12, 17, 3, 30));
      expect(
        r.first.id,
        NotificationService.nutritionNotificationId(DateTime(2026, 12, 16)),
      );
    });

    test('a day filled in ahead gets none', () {
      final r = planNutritionReminders(
        now: DateTime(2026, 12, 16, 12),
        minute: 21 * 60,
        loggedDays: const {20261217},
      );
      expect(r, hasLength(6));
      expect(r.map((x) => x.at.day), isNot(contains(17)));
    });

    test('none in the past', () {
      final r = planNutritionReminders(
        now: DateTime(2026, 12, 16, 22),
        minute: 21 * 60,
        loggedDays: const {},
      );
      expect(r.first.at, DateTime(2026, 12, 17, 21));
    });

    test(
      'sync plans with the switch on and takes them back when off',
      () async {
        final notices = _Notices();
        final reminders = NutritionReminders(
          db: db,
          notices: notices,
          clock: () => DateTime(2026, 12, 16, 12),
        );
        await reminders.sync();
        expect(notices.planned, isEmpty);
        await db.settingsDao.updateSettings(
          const AppSettingsTableCompanion(
            trackNutrition: Value(true),
            nutritionReminder: Value(true),
          ),
        );
        await reminders.sync();
        expect(notices.planned, hasLength(7));
        await eat(20261216, 300);
        await reminders.sync();
        expect(notices.planned, hasLength(6));
        expect(notices.cancels.last, isTrue, reason: 'answered: shade too');
        await db.settingsDao.updateSettings(
          const AppSettingsTableCompanion(trackNutrition: Value(false)),
        );
        await reminders.sync();
        expect(notices.planned, isEmpty);
      },
    );
  });

  group('the morning report', () {
    MorningNutrition n({
      bool trained = true,
      double protein = 98,
      int missing = 0,
    }) => MorningNutrition(
      kcal: 2000,
      protein: protein,
      proteinMissing: missing,
      targetProtein: 150,
      trained: trained,
    );

    test('says it after a training day under 80 % of the protein target', () {
      expect(
        n().proteinNudge,
        'Gisteren 98 g eiwit op een trainingsdag; je doel is 150 g.',
      );
    });

    test('not on a rest day, at 80 %, or when protein is unknown', () {
      expect(n(trained: false).proteinNudge, isNull);
      expect(n(protein: 120).proteinNudge, isNull);
      expect(n(missing: 1).proteinNudge, isNull);
    });

    test('keeps whether it was a training day', () {
      final back = MorningNutrition.fromJson(n().toJson())!;
      expect(back.trained, isTrue);
    });
  });
}
