import 'package:drift/drift.dart';

import '../../../core/calc/nutrition_targets.dart';
import '../../../core/calc/schedule.dart';
import '../../../core/db/database.dart';

/// What the intake of Voeding asks, filled in with what FitLog already
/// knows (DECISIONS 327).
class IntakeAnswers {
  IntakeAnswers({
    this.birthDate,
    this.sex,
    this.heightCm,
    this.weightKg,
    required this.training,
    required this.activity,
    required this.goal,
    this.expecting,
    this.worry,
    required this.perWeek,
  });

  DateTime? birthDate;
  Sex? sex;
  double? heightCm;
  double? weightKg;
  TrainingBand training;
  DailyActivity activity;
  NutritionGoal goal;

  /// Pregnant or breastfeeding; null until answered - the intake goes on
  /// only once both are (DECISIONS 327).
  bool? expecting;

  /// An eating disorder now or before, or worries about eating; null until
  /// answered.
  bool? worry;

  /// Workouts per week over the 28 days before today, for the suggestion.
  final double perWeek;

  /// Age in whole years at [now]; null without a birth date.
  int? ageAt(DateTime now) {
    final birth = birthDate;
    if (birth == null) return null;
    var age = now.year - birth.year;
    if (now.month < birth.month ||
        now.month == birth.month && now.day < birth.day) {
      age--;
    }
    return age;
  }

  /// Why no target is worked out, or null when one is.
  String? noTarget(DateTime now) {
    if (worry ?? true) {
      return 'Dan rekent FitLog geen doel uit: een getal om naar te '
          'streven helpt dan niet. Je kan alles bijhouden zonder doel. '
          'Praat erover met je arts, een diëtist of iemand die je '
          'vertrouwt.';
    }
    return noTargetReason(
      weightKg: weightKg,
      heightCm: heightCm,
      age: ageAt(now),
      expecting: expecting ?? true,
    );
  }

  /// Whether the coach may look along: a target, and none of the safety
  /// rules changed what you asked for - losing turned to keeping, losing
  /// not offered, or the floor (DECISIONS 327).
  bool coachMay(DateTime now) {
    final t = targets(now);
    if (t == null) return false;
    if (t.floored || t.goal != goal) return false;
    return true;
  }

  /// The targets, or null when [noTarget] says why not.
  TargetResult? targets(DateTime now) {
    if (noTarget(now) != null) return null;
    var aimed = goal;
    if (aimed == NutritionGoal.lose && !canAimToLose(weightKg!, heightCm!)) {
      aimed = NutritionGoal.keep;
    }
    return workOutTargets(
      TargetInput(
        weightKg: weightKg!,
        heightCm: heightCm!,
        age: ageAt(now)!,
        male: switch (sex) {
          Sex.male => true,
          Sex.female => false,
          _ => null,
        },
        training: training,
        activity: activity,
        goal: aimed,
      ),
    );
  }
}

/// The intake as far as FitLog knows it at [now].
Future<IntakeAnswers> loadIntake(AppDatabase db, DateTime now) async {
  final profile = await db.settingsDao.getProfile();
  final settings = await db.settingsDao.getSettings();
  final weight = await latestWeight(db);
  final perWeek = await workoutsPerWeek(db, now);
  return IntakeAnswers(
    birthDate: switch (profile?.birthDate) {
      final at? => DateTime.fromMillisecondsSinceEpoch(at),
      null => null,
    },
    sex: Sex.fromWire(profile?.sex),
    heightCm: profile?.heightCm,
    weightKg: weight,
    training:
        TrainingBand.fromWire(settings.nutritionTraining) ??
        TrainingBand.of(perWeek),
    activity:
        DailyActivity.fromWire(settings.nutritionDailyActivity) ??
        DailyActivity.sitting,
    goal: NutritionGoal.fromWire(settings.nutritionGoal) ?? NutritionGoal.keep,
    perWeek: perWeek,
  );
}

/// Your last weighing, yours or from Health Connect; null for none.
Future<double?> latestWeight(AppDatabase db) async {
  final rows = await db
      .customSelect(
        "SELECT value FROM body_measurements WHERE type = 'weight' "
        'ORDER BY measured_at DESC LIMIT 1',
        readsFrom: {db.bodyMeasurementsTable},
      )
      .get();
  return rows.isEmpty ? null : rows.single.read<double>('value');
}

/// Finished workouts that started in the 28 whole training days before the
/// one [now] is in, per week (DECISIONS 326).
Future<double> workoutsPerWeek(AppDatabase db, DateTime now) async {
  final today = trainingDay(now);
  final start = DateTime(today.year, today.month, today.day - 28, 4);
  final end = DateTime(today.year, today.month, today.day, 4);
  final row = await db
      .customSelect(
        'SELECT COUNT(*) AS n FROM workouts WHERE ended_at IS NOT NULL '
        'AND started_at >= ? AND started_at < ?',
        variables: [
          Variable.withInt(start.millisecondsSinceEpoch),
          Variable.withInt(end.millisecondsSinceEpoch),
        ],
        readsFrom: {db.workoutsTable},
      )
      .getSingle();
  return row.read<int>('n') / 4;
}

/// Writes what the intake was told, all at once: what changed in your
/// profile, a weighing only when it differs from your last, the choices,
/// the targets when there are, and that the intake is done. Without
/// [targets] your targets stay as they are - for no target, and before
/// asking the coach (DECISIONS 327).
Future<void> saveIntake(
  AppDatabase db,
  IntakeAnswers answers, {
  TargetResult? targets,
  required DateTime now,
}) => db.transaction(() async {
  // Values that gave no target are not written: only the choices and that
  // it is done (DECISIONS 327).
  if (answers.noTarget(now) != null) {
    await db.settingsDao.updateSettings(
      AppSettingsTableCompanion(
        nutritionIntakeDone: const Value(true),
        nutritionIntakeSafe: const Value(false),
        nutritionGoal: Value(answers.goal.wire),
        nutritionTraining: Value(answers.training.wire),
        nutritionDailyActivity: Value(answers.activity.wire),
      ),
    );
    return;
  }
  final profile = await db.settingsDao.getProfile();
  final birth = answers.birthDate?.millisecondsSinceEpoch;
  await db.settingsDao.upsertProfile(
    birthDate: birth != null && birth != profile?.birthDate
        ? Value(birth)
        : const Value.absent(),
    sex: answers.sex != null && answers.sex!.wire != profile?.sex
        ? Value(answers.sex!.wire)
        : const Value.absent(),
    heightCm:
        answers.heightCm != null &&
            (profile?.heightCm == null ||
                (answers.heightCm! - profile!.heightCm!).abs() > 0.05)
        ? Value(answers.heightCm)
        : const Value.absent(),
  );
  final weight = answers.weightKg;
  final last = await latestWeight(db);
  if (weight != null && (last == null || (weight - last).abs() > 0.05)) {
    await db.recordsDao.addMeasurement(
      type: MeasurementType.weight,
      value: weight,
      measuredAt: now,
    );
  }
  await db.settingsDao.updateSettings(
    AppSettingsTableCompanion(
      nutritionIntakeDone: const Value(true),
      // Both questions answered no, every value valid, and the targets
      // worked out here written: what adjusting a target later needs. Asking
      // the coach writes none, so it is not (DECISIONS 330).
      nutritionIntakeSafe: Value(targets != null),
      nutritionGoal: Value(answers.goal.wire),
      nutritionTraining: Value(answers.training.wire),
      nutritionDailyActivity: Value(answers.activity.wire),
      targetKcal: targets == null ? const Value.absent() : Value(targets.kcal),
      targetProtein: targets == null
          ? const Value.absent()
          : Value(targets.protein),
      targetCarbs: targets == null
          ? const Value.absent()
          : Value(targets.carbs),
      targetFat: targets == null ? const Value.absent() : Value(targets.fat),
    ),
  );
});

/// Skipping the intake: done, and nothing else written.
Future<void> skipIntake(AppDatabase db) => db.settingsDao.updateSettings(
  const AppSettingsTableCompanion(nutritionIntakeDone: Value(true)),
);
