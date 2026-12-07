import 'package:drift/drift.dart' show Variable;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/adaptive_energy.dart';
import '../../../core/calc/nutrition_targets.dart';
import '../../../core/calc/schedule.dart';
import '../../../core/db/database.dart';
import '../../../core/providers/core_providers.dart';
import '../data/day_plan.dart';
import '../data/nutrition_reminder.dart';
import 'nutrition_providers.dart';

part 'day_plan_providers.g.dart';

/// This week's proposal for the kcal target, or null (DECISIONS 330).
@riverpod
Future<AdaptProposal?> adaptProposal(Ref ref) async {
  // Again whenever the settings change - Overnemen or Niet nu - or the day
  // turns.
  ref.watch(settingsProvider);
  ref.watch(nutritionTodayProvider);
  if (!ref.watch(nutritionEnabledProvider)) return null;
  return weeklyProposal(ref.watch(databaseProvider), DateTime.now());
}

/// How much more or less [day] gets than the daily target: + on a training
/// day, − on a rest day, 0 for no shift (DECISIONS 331).
@riverpod
Future<double> dayShift(Ref ref, int day) async {
  final s = ref.watch(settingsProvider).value;
  final kcal = s?.targetKcal;
  if (s == null || s.nutritionTrainExtra <= 0 || kcal == null || kcal <= 0) {
    return 0;
  }
  ref.watch(burnInputsProvider);
  ref.watch(scheduleInputsProvider);
  final db = ref.watch(databaseProvider);
  final today = ref.watch(nutritionTodayProvider);
  final week = await trainingDaysOfWeek(db, day, today);
  final profile = await db.settingsDao.getProfile();
  final female = Sex.fromWire(profile?.sex) == Sex.female;
  return trainingShift(
    extra: s.nutritionTrainExtra,
    trainingDays: week.count,
    trainingToday: week.today,
    targetKcal: kcal,
    targetCarbs: s.targetCarbs ?? double.infinity,
    floor: female ? kMinKcalFemale : kMinKcalMale,
  );
}

/// Changes whenever a planned routine or a schema does, so a training day
/// follows the plan (DECISIONS 331).
@riverpod
Stream<String> scheduleInputs(Ref ref) {
  final db = ref.watch(databaseProvider);
  return db
      .customSelect(
        "SELECT (SELECT group_concat(id || ':' || scheduled_days || ':' || "
        "COALESCE(plan_weekday, '') || ':' || COALESCE(plan_id, '')) "
        'FROM routines) AS r, '
        "(SELECT group_concat(id || ':' || status || ':' || "
        "COALESCE(start_day, '') || ':' || COALESCE(weeks, '')) "
        'FROM training_plans) AS p',
        readsFrom: {db.routinesTable, db.trainingPlansTable},
      )
      .watch()
      .map((rows) => '${rows.single.data['r']}|${rows.single.data['p']}');
}

/// The targets of [day]: the daily ones with the shift of a training or
/// rest day in the kcal and the carbohydrates (4 kcal a gram, kept as a
/// fraction so kcal and grams stay the same; only the screen rounds).
@riverpod
NutritionTargets dayTargets(Ref ref, int day) {
  final base = ref.watch(nutritionTargetsProvider);
  final shift = ref.watch(dayShiftProvider(day)).value ?? 0;
  if (shift == 0 || base.kcal == null) return base;
  return NutritionTargets(
    kcal: base.kcal! + shift,
    protein: base.protein,
    carbs: base.carbs == null ? null : base.carbs! + shift / 4,
    fat: base.fat,
  );
}

/// The water of [day], in ml (DECISIONS 332).
@riverpod
Stream<int> dayWater(Ref ref, int day) =>
    watchWater(ref.watch(databaseProvider), day);

/// The reminder to log, planned against the open database (DECISIONS 333).
@Riverpod(keepAlive: true)
NutritionReminders nutritionReminders(Ref ref) => NutritionReminders(
  db: ref.watch(databaseProvider),
  notices: const NotificationNutritionNotices(),
);

/// The days of the reminder's window that have an entry, as one string
/// that changes when one of them gets its first or loses its last.
@riverpod
Stream<String> reminderDaysLogged(Ref ref) {
  ref.watch(nutritionTodayProvider);
  final db = ref.watch(databaseProvider);
  final (from, to) = reminderWindow(DateTime.now());
  return db
      .customSelect(
        'SELECT DISTINCT day FROM food_entries WHERE day BETWEEN ? AND ? '
        'ORDER BY day',
        variables: [Variable.withInt(from), Variable.withInt(to)],
        readsFrom: {db.foodEntriesTable},
      )
      .watch()
      .map((rows) => rows.map((r) => r.read<int>('day')).join(','))
      .distinct();
}

/// Everything the reminder depends on, as one value: the app plans it anew
/// whenever this changes - a setting, the day, or the first or last entry
/// of a day it is planned for, also by copying or Zet terug.
@riverpod
String nutritionReminderKey(Ref ref) {
  final s = ref.watch(settingsProvider).value;
  final today = ref.watch(nutritionTodayProvider);
  final logged = ref.watch(reminderDaysLoggedProvider).value;
  return '${s?.trackNutrition}|${s?.nutritionReminder}|'
      '${s?.nutritionReminderMinute}|$today|$logged';
}

/// The protein logged on the training day a workout began in - the day it
/// counts for everywhere - after it ended; times in ms; null with
/// nutrition off (DECISIONS 331).
@riverpod
Future<({double protein, int missing, int entries})?> proteinSinceWorkout(
  Ref ref,
  int startedAt,
  int endedAt,
) async {
  if (!ref.watch(nutritionEnabledProvider)) return null;
  final end = DateTime.fromMillisecondsSinceEpoch(endedAt);
  final day = dayKeyOf(
    trainingDay(DateTime.fromMillisecondsSinceEpoch(startedAt)),
  );
  // Again whenever that day's entries change.
  ref.watch(dayEntriesProvider(day));
  return proteinSince(ref.watch(databaseProvider), day, end);
}
