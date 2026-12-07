import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/calc/nutrition_targets.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/providers/core_providers.dart';
import 'package:fitlog/features/nutrition/data/intake.dart';
import 'package:fitlog/features/nutrition/presentation/nutrition_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// The intake of Voeding: what it fills in, when it says no target, and
/// what it writes - only on Overnemen, once (DECISIONS 327).
void main() {
  late AppDatabase db;
  final now = DateTime(2026, 12, 6, 12);

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
  });
  tearDown(() => db.close());

  Future<void> workout(DateTime start, {int minutes = 60}) =>
      db.customStatement(
        'INSERT INTO workouts (id, name, started_at, ended_at, '
        'duration_seconds) VALUES (?, ?, ?, ?, ?)',
        [
          'w-${start.millisecondsSinceEpoch}',
          'Push',
          start.millisecondsSinceEpoch,
          start.add(Duration(minutes: minutes)).millisecondsSinceEpoch,
          minutes * 60,
        ],
      );

  test('fills in what FitLog knows, and suggests the band from the four '
      'weeks before today', () async {
    await db.settingsDao.upsertProfile(
      birthDate: Value(DateTime(1996, 3, 1).millisecondsSinceEpoch),
      sex: const Value('male'),
      heightCm: const Value(180),
    );
    await db.recordsDao.addMeasurement(
      type: MeasurementType.weight,
      value: 80,
      measuredAt: DateTime(2026, 12, 1),
    );
    // 14 workouts in the 28 days before today, and one today, which does
    // not count.
    for (var i = 1; i <= 14; i++) {
      await workout(DateTime(2026, 12, 6 - i * 2, 18));
    }
    await workout(DateTime(2026, 12, 6, 9));

    final a = await loadIntake(db, now);
    expect(a.expecting, isNull, reason: 'asked, not assumed');
    expect(a.worry, isNull);
    expect(a.noTarget(now), isNotNull, reason: 'until both are answered');
    a
      ..expecting = false
      ..worry = false;
    expect(a.sex, Sex.male);
    expect(a.heightCm, 180);
    expect(a.weightKg, 80);
    expect(a.ageAt(now), 30);
    expect(a.perWeek, 3.5);
    expect(a.training, TrainingBand.mid);
    expect(a.targets(now)!.kcal, closeTo(2580, 10));
  });

  test('says no target when it should, and works one out otherwise', () {
    IntakeAnswers answers({int age = 30, bool worry = false}) => IntakeAnswers(
      expecting: false,
      birthDate: DateTime(now.year - age, 1, 1),
      sex: Sex.female,
      heightCm: 165,
      weightKg: 60,
      training: TrainingBand.low,
      activity: DailyActivity.light,
      goal: NutritionGoal.keep,
      worry: worry,
      perWeek: 1,
    );
    expect(answers().noTarget(now), isNull);
    expect(answers(age: 16).noTarget(now), contains('18'));
    expect(answers(worry: true).noTarget(now), isNotNull);
    expect(answers(worry: true).targets(now), isNull);
    final expecting = answers()..expecting = true;
    expect(expecting.targets(now), isNull);
    // Losing under a BMI of 18.5 is keeping.
    final thin = answers()
      ..weightKg = 48
      ..goal = NutritionGoal.lose;
    expect(thin.targets(now)!.goal, NutritionGoal.keep);
  });

  test('Overnemen writes the profile, one weighing, the choices and the '
      'targets, at once; the same weight again adds none', () async {
    await db.recordsDao.addMeasurement(
      type: MeasurementType.weight,
      value: 80,
      measuredAt: DateTime(2026, 12, 1),
    );
    final a = await loadIntake(db, now);
    a
      ..expecting = false
      ..worry = false
      ..sex = Sex.male
      ..birthDate = DateTime(1996, 3, 1)
      ..heightCm = 180
      ..goal = NutritionGoal.gain;
    await saveIntake(db, a, targets: a.targets(now), now: now);

    final s = await db.settingsDao.getSettings();
    expect(s.nutritionIntakeDone, isTrue);
    expect(s.nutritionGoal, 'gain');
    // No workouts: 1-3, factor 1.35; gaining + 10 %.
    expect(s.targetKcal, closeTo(2640, 10));
    final p = (await db.settingsDao.getProfile())!;
    expect(p.sex, 'male');
    expect(p.heightCm, 180);
    final weights = await db
        .customSelect("SELECT * FROM body_measurements WHERE type = 'weight'")
        .get();
    expect(weights, hasLength(1), reason: 'the same weight is no weighing');

    a.weightKg = 81.5;
    await saveIntake(db, a, targets: a.targets(now), now: now);
    final after = await db
        .customSelect("SELECT * FROM body_measurements WHERE type = 'weight'")
        .get();
    expect(after, hasLength(2));
  });

  test('without targets, the ones you have stay; skipping writes only that '
      'it was skipped', () async {
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(targetKcal: Value(2000)),
    );
    final a = await loadIntake(db, now);
    a
      ..expecting = false
      ..worry = false
      ..sex = Sex.female
      ..birthDate = DateTime(1990, 1, 1)
      ..heightCm = 170
      ..weightKg = 65;
    await saveIntake(db, a, now: now);
    expect((await db.settingsDao.getSettings()).targetKcal, 2000);
    // Asking the coach writes no targets, so a target set by hand is not
    // one FitLog may adjust (DECISIONS 330).
    expect((await db.settingsDao.getSettings()).nutritionIntakeSafe, isFalse);
    await saveIntake(db, a, targets: a.targets(now), now: now);
    expect((await db.settingsDao.getSettings()).nutritionIntakeSafe, isTrue);

    final fresh = createTestDatabase();
    await fresh.settingsDao.ensureInitialized();
    await skipIntake(fresh);
    final s = await fresh.settingsDao.getSettings();
    expect(s.nutritionIntakeDone, isTrue);
    expect(s.nutritionGoal, isNull);
    expect(await fresh.settingsDao.getProfile(), isNull);
    await fresh.close();
  });

  test(
    'values that give no target are not written, only the choices',
    () async {
      final a = await loadIntake(db, now);
      a
        ..expecting = false
        ..worry = false
        ..sex = Sex.male
        ..birthDate = DateTime(1996, 3, 1)
        ..heightCm = 119
        ..weightKg = 301;
      await saveIntake(db, a, now: now);
      expect(await db.settingsDao.getProfile(), isNull);
      final weights = await db
          .customSelect("SELECT * FROM body_measurements WHERE type = 'weight'")
          .get();
      expect(weights, isEmpty);
      expect((await db.settingsDao.getSettings()).nutritionIntakeDone, isTrue);
    },
  );

  test('the coach is no way round a safety rule', () {
    IntakeAnswers who({required double kg, required double cm, int age = 40}) =>
        IntakeAnswers(
          birthDate: DateTime(now.year - age, 1, 1),
          sex: Sex.female,
          heightCm: cm,
          weightKg: kg,
          training: TrainingBand.low,
          activity: DailyActivity.sitting,
          goal: NutritionGoal.lose,
          expecting: false,
          worry: false,
          perWeek: 1,
        );
    expect(who(kg: 70, cm: 170).coachMay(now), isTrue);
    expect(who(kg: 52, cm: 170).coachMay(now), isFalse, reason: 'BMI 18');
    expect(
      who(kg: 42, cm: 150, age: 65).coachMay(now),
      isFalse,
      reason: 'losing turned to keeping',
    );
    expect(
      who(kg: 53.5, cm: 150).coachMay(now),
      isFalse,
      reason: 'on the floor after rounding',
    );
  });

  group('whether it opens by itself', () {
    late ProviderContainer container;
    setUp(() {
      container = ProviderContainer(
        overrides: [databaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);
    });

    Future<bool> due() async {
      await container.read(settingsProvider.future);
      await Future<void>.delayed(Duration.zero);
      return container.read(intakeDueProvider);
    }

    test('only with nutrition on, not done, and no target yet', () async {
      container.listen(intakeDueProvider, (_, _) {});
      expect(await due(), isFalse, reason: 'nutrition off');
      await db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(trackNutrition: Value(true)),
      );
      expect(await due(), isTrue);
      await db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(targetProtein: Value(150)),
      );
      expect(await due(), isFalse, reason: 'whoever has targets');
    });
  });

  test('the burn of a day: its workouts from 04:00, its steps of the '
      'calendar day, and nothing without a weight', () async {
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    final day = nutritionDayKey(now);
    expect(
      (await container.read(dayBurnProvider(day).future)).state,
      BurnState.needsWeight,
    );
    // Tomorrow as the clock has it: the provider asks the real today.
    final tomorrow = nutritionDayKey(
      DateTime.now().add(const Duration(days: 1)),
    );
    expect(
      (await container.read(dayBurnProvider(tomorrow).future)).state,
      BurnState.future,
    );

    await db.recordsDao.addMeasurement(
      type: MeasurementType.weight,
      value: 80,
      measuredAt: DateTime(2026, 12, 1),
    );
    await workout(DateTime(2026, 12, 6, 10));
    // Before 04:00 belongs to the day before.
    await workout(DateTime(2026, 12, 6, 2));
    container.invalidate(dayBurnProvider(day));
    final burn = await container.read(dayBurnProvider(day).future);
    expect(burn.workouts, 1);
    expect(burn.workoutKcal, 320);
    expect(burn.steps, isNull, reason: 'no count is not zero steps');

    await db.healthDao.setSteps(DateTime(2026, 12, 6), 10000);
    container.invalidate(dayBurnProvider(day));
    final withSteps = await container.read(dayBurnProvider(day).future);
    expect(withSteps.stepsKcal, 400);
    expect(withSteps.kcal, 720);
  });
}

int nutritionDayKey(DateTime at) => at.year * 10000 + at.month * 100 + at.day;
