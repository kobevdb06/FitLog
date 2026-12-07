import 'package:drift/drift.dart';

import '../../../core/calc/adaptive_energy.dart';
import '../../../core/calc/nutrition.dart';
import '../../../core/calc/nutrition_targets.dart';
import '../../../core/calc/schedule.dart';
import '../../../core/db/database.dart';
import 'intake.dart';

/// The key `yyyymmdd` of a date.
int dayKeyOf(DateTime date) => date.year * 10000 + date.month * 100 + date.day;

/// 04:00 on the training day [key].
DateTime _dayStart(int key) =>
    DateTime(key ~/ 10000, key ~/ 100 % 100, key % 100, kDayStartHour);

/// What an adjustment of the kcal target would work from at [now], or null
/// when FitLog may not adjust: no safe intake, no kcal target, values that
/// give no target (DECISIONS 330).
Future<AdaptInput?> loadAdaptInput(AppDatabase db, DateTime now) async {
  final settings = await db.settingsDao.getSettings();
  final current = settings.targetKcal;
  if (!settings.trackNutrition || !settings.nutritionIntakeSafe) return null;
  if (current == null || !current.isFinite || current <= 0) return null;
  final intake = await loadIntake(db, now);
  // The safe intake answered both questions no; what is left is whether the
  // values still give a target.
  final reason = noTargetReason(
    weightKg: intake.weightKg,
    heightCm: intake.heightCm,
    age: intake.ageAt(now),
    expecting: false,
  );
  if (reason != null) return null;

  final today = trainingDay(now);
  final first = dayKeyOf(DateTime(today.year, today.month, today.day - 21));
  final last = dayKeyOf(DateTime(today.year, today.month, today.day - 1));
  final days = await db
      .customSelect(
        'SELECT day, SUM(kcal) AS kcal FROM food_entries '
        'WHERE day BETWEEN ? AND ? GROUP BY day',
        variables: [Variable.withInt(first), Variable.withInt(last)],
        readsFrom: {db.foodEntriesTable},
      )
      .get();
  final weighings = await db
      .customSelect(
        'SELECT value, measured_at FROM body_measurements '
        "WHERE type = 'weight' AND measured_at >= ? AND measured_at < ? "
        'ORDER BY measured_at',
        variables: [
          Variable.withInt(_dayStart(first).millisecondsSinceEpoch),
          Variable.withInt(
            DateTime(
              today.year,
              today.month,
              today.day,
              kDayStartHour,
            ).millisecondsSinceEpoch,
          ),
        ],
        readsFrom: {db.bodyMeasurementsTable},
      )
      .get();
  // The last weighing of each day: later ones overwrite.
  final perDay = <int, double>{};
  for (final w in weighings) {
    final at = DateTime.fromMillisecondsSinceEpoch(w.read<int>('measured_at'));
    perDay[nutritionDay(at)] = w.read<double>('value');
  }
  return AdaptInput(
    days: [
      for (final d in days)
        (day: d.read<int>('day'), kcal: d.read<double>('kcal')),
    ],
    weighings: [for (final e in perDay.entries) (day: e.key, kg: e.value)],
    currentKcal: current,
    currentProtein: settings.targetProtein,
    goal: intake.goal,
    weightKg: intake.weightKg!,
    heightCm: intake.heightCm!,
    male: switch (intake.sex) {
      Sex.male => true,
      Sex.female => false,
      _ => null,
    },
  );
}

/// This week's proposal, or null: none to make, or already answered this
/// ISO week (DECISIONS 330).
Future<AdaptProposal?> weeklyProposal(AppDatabase db, DateTime now) async {
  final settings = await db.settingsDao.getSettings();
  if (settings.nutritionAdaptWeek == isoWeekKey(trainingDay(now))) {
    return null;
  }
  final input = await loadAdaptInput(db, now);
  return input == null ? null : proposeAdjustment(input);
}

/// *Overnemen*: works it all out again and writes what still holds; the
/// card stays away for the rest of the week either way. A second tap, or a
/// card from before *Niet nu*, writes nothing: the week is checked first,
/// in the same transaction (DECISIONS 330).
Future<void> acceptProposal(AppDatabase db, DateTime now) =>
    db.transaction(() async {
      final week = isoWeekKey(trainingDay(now));
      if ((await db.settingsDao.getSettings()).nutritionAdaptWeek == week) {
        return;
      }
      final input = await loadAdaptInput(db, now);
      final p = input == null ? null : proposeAdjustment(input);
      await db.settingsDao.updateSettings(
        AppSettingsTableCompanion(
          nutritionAdaptWeek: Value(isoWeekKey(trainingDay(now))),
          targetKcal: p == null ? const Value.absent() : Value(p.kcal),
          targetProtein: p == null ? const Value.absent() : Value(p.protein),
          targetCarbs: p == null ? const Value.absent() : Value(p.carbs),
          targetFat: p == null ? const Value.absent() : Value(p.fat),
        ),
      );
    });

/// *Niet nu*: quiet until next week.
Future<void> dismissProposal(AppDatabase db, DateTime now) =>
    db.settingsDao.updateSettings(
      AppSettingsTableCompanion(
        nutritionAdaptWeek: Value(isoWeekKey(trainingDay(now))),
      ),
    );

/// The training days of the Monday-to-Sunday week of [day]: days with a
/// finished workout up to today, and days with a planned session from today
/// on - your own planned routines, and the sessions of a running schema.
/// Each day once (DECISIONS 331).
Future<({int count, bool today})> trainingDaysOfWeek(
  AppDatabase db,
  int day,
  int today,
) async {
  final date = DateTime(day ~/ 10000, day ~/ 100 % 100, day % 100);
  final monday = DateTime(date.year, date.month, date.day - date.weekday + 1);
  final keys = [
    for (var i = 0; i < 7; i++)
      dayKeyOf(DateTime(monday.year, monday.month, monday.day + i)),
  ];
  final workouts = await db
      .customSelect(
        'SELECT started_at FROM workouts WHERE ended_at IS NOT NULL '
        'AND started_at >= ? AND started_at < ?',
        variables: [
          Variable.withInt(_dayStart(keys.first).millisecondsSinceEpoch),
          Variable.withInt(
            DateTime(
              monday.year,
              monday.month,
              monday.day + 7,
              kDayStartHour,
            ).millisecondsSinceEpoch,
          ),
        ],
        readsFrom: {db.workoutsTable},
      )
      .get();
  final done = {
    for (final w in workouts)
      nutritionDay(
        DateTime.fromMillisecondsSinceEpoch(w.read<int>('started_at')),
      ),
  };
  var planned = WeekdaySet.none;
  for (final r in await db.routinesDao.scheduledRoutines()) {
    if (r.planId == null) planned = WeekdaySet(planned.mask | r.scheduledDays);
  }
  // A schema counts on the days it runs: from its first week, not after
  // its last - as the plan for today has it.
  final plan = await db.plansDao.running();
  var schema = WeekdaySet.none;
  if (plan != null) {
    for (final s in await db.plansDao.sessions(plan.id)) {
      if (s.planWeekday case final w?) {
        schema = WeekdaySet(schema.mask | WeekdaySet.of([w]).mask);
      }
    }
  }
  final training = <int>{};
  for (var i = 0; i < 7; i++) {
    final key = keys[i];
    if (key <= today && done.contains(key)) training.add(key);
    if (key < today) continue;
    final noon = DateTime(monday.year, monday.month, monday.day + i, 12);
    final onSchema =
        plan != null &&
        plan.weekAt(noon) >= 1 &&
        !plan.isOverAt(noon) &&
        schema.has(i + 1);
    if (planned.has(i + 1) || onSchema) training.add(key);
  }
  return (count: training.length, today: training.contains(day));
}

/// The protein of the entries of [day] made after [after]: *Sinds je
/// workout* (DECISIONS 331). Unknown protein is left out, said by
/// [missing].
Future<({double protein, int missing, int entries})> proteinSince(
  AppDatabase db,
  int day,
  DateTime after,
) async {
  final rows = await db
      .customSelect(
        'SELECT protein FROM food_entries WHERE day = ? AND created_at > ?',
        variables: [
          Variable.withInt(day),
          Variable.withInt(after.millisecondsSinceEpoch),
        ],
        readsFrom: {db.foodEntriesTable},
      )
      .get();
  var protein = 0.0;
  var missing = 0;
  for (final r in rows) {
    final p = r.read<double?>('protein');
    if (p == null) {
      missing++;
    } else {
      protein += p;
    }
  }
  return (protein: protein, missing: missing, entries: rows.length);
}

/// The water of [day] in ml, 0 for none.
Stream<int> watchWater(AppDatabase db, int day) => db
    .customSelect(
      'SELECT ml FROM water_days WHERE day = ?',
      variables: [Variable.withInt(day)],
      readsFrom: {db.waterDaysTable},
    )
    .watch()
    .map((rows) => rows.isEmpty ? 0 : rows.single.read<int>('ml'));

/// Adds [ml] to the water of [day] - less with a negative one - never
/// below 0 nor above 20 litres (DECISIONS 332).
Future<void> addWater(AppDatabase db, int day, int ml) => db.customUpdate(
  'INSERT INTO water_days (day, ml, updated_at) '
  'VALUES (?1, MIN(MAX(?2, 0), 20000), ?3) '
  'ON CONFLICT(day) DO UPDATE SET '
  'ml = MIN(MAX(water_days.ml + ?2, 0), 20000), '
  'updated_at = excluded.updated_at',
  variables: [
    Variable.withInt(day),
    Variable.withInt(ml),
    Variable.withInt(DateTime.now().millisecondsSinceEpoch),
  ],
  updates: {db.waterDaysTable},
);
