import 'dart:io';

// Only for NativeDatabase; the drift query builder exports an `isNull` that
// collides with the matcher of the same name.
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/features/chat/data/ai_client.dart';
import 'package:fitlog/core/calc/nutrition.dart';
import 'package:fitlog/core/db/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

/// Builds a real schema-version-1 database file, fills it with the kind of
/// data a user would already have, and checks that opening it with the current
/// code migrates it without losing anything.
File writeV1Database(Directory dir) {
  final sql = File('test/db/fixtures/schema_v1.sql').readAsStringSync();
  final path = '${dir.path}/fitlog_v1.db';
  final db = sqlite3.open(path);

  for (final statement in sql.split(';')) {
    final trimmed = statement
        .split('\n')
        .where((line) => !line.trimLeft().startsWith('--'))
        .join('\n')
        .trim();
    if (trimmed.isEmpty) continue;
    db.execute('$trimmed;');
  }

  db
    ..execute('PRAGMA user_version = 1;')
    ..execute(
      "INSERT INTO app_settings (id, updated_at) VALUES ('singleton', 1000);",
    )
    ..execute(
      "INSERT INTO exercises (id, name, primary_muscle, category, created_at) "
      "VALUES ('ex-1', 'Barbell Squat', 'quadriceps', 'barbell', 1000);",
    )
    ..execute(
      "INSERT INTO routines (id, name, sort_order, created_at, updated_at, "
      "last_performed_at) VALUES ('r-1', 'Been', 0, 1000, 1000, 5000);",
    )
    ..execute(
      "INSERT INTO workouts (id, routine_id, name, started_at, ended_at, "
      "total_volume_kg, total_sets, duration_seconds) "
      "VALUES ('w-1', 'r-1', 'Been A', 5000, 9000, 500.0, 1, 4);",
    )
    ..execute(
      "INSERT INTO workout_exercises (id, workout_id, exercise_id, sort_order, "
      "rest_seconds) VALUES ('we-1', 'w-1', 'ex-1', 0, 90);",
    )
    ..execute(
      "INSERT INTO workout_sets (id, workout_exercise_id, sort_order, set_type, "
      "weight_kg, reps, is_completed, completed_at) "
      "VALUES ('ws-1', 'we-1', 0, 'normal', 100.0, 5, 1, 9000);",
    )
    // One healthy record, and one that already dangles because v1 had no
    // constraint on workout_set_id.
    ..execute(
      "INSERT INTO personal_records (id, exercise_id, record_type, value, "
      "workout_set_id, achieved_at) "
      "VALUES ('pr-1', 'ex-1', 'max_weight', 100.0, 'ws-1', 9000);",
    )
    ..execute(
      "INSERT INTO personal_records (id, exercise_id, record_type, value, "
      "workout_set_id, achieved_at) "
      "VALUES ('pr-2', 'ex-1', 'max_reps', 5.0, 'ws-verdwenen', 9000);",
    )
    ..execute(
      "INSERT INTO body_measurements (id, measured_at, type, value) "
      "VALUES ('bm-1', 4000, 'weight', 82.5);",
    )
    ..execute(
      "INSERT INTO progress_photos (id, taken_at, file_name, pose) "
      "VALUES ('ph-1', 4000, 'foto.jpg', 'front');",
    );

  db.close();
  return File(path);
}

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('fitlog_migration');
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('a database from v37 gets the column for a worked-out resting '
      'heart rate', () async {
    // The v1 fixture creates daily_vitals from today's definition, so it
    // never takes the path a v37 phone takes: the table is there, the column
    // is not. Built here by taking the column off a current database.
    final path = '${dir.path}/v37.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    await fresh.healthDao.importVitals(
      day: DateTime(2026, 10, 3),
      restingHr: 55,
    );
    await fresh.close();

    final raw = sqlite3.open(path)
      ..execute('ALTER TABLE daily_vitals DROP COLUMN resting_hr_derived')
      ..execute('ALTER TABLE daily_vitals DROP COLUMN spo2_avg')
      ..execute('ALTER TABLE daily_vitals DROP COLUMN spo2_min')
      ..execute('ALTER TABLE daily_vitals DROP COLUMN steps')
      // And everything that came after v37.
      ..execute('ALTER TABLE app_settings DROP COLUMN coach_sees_profile')
      ..execute('ALTER TABLE app_settings DROP COLUMN coach_gym')
      ..execute('ALTER TABLE routine_folders DROP COLUMN is_coach')
      ..execute('DROP TABLE routine_versions')
      ..execute('ALTER TABLE app_settings DROP COLUMN progression_hints')
      ..execute('DROP TABLE week_reviews')
      ..execute('ALTER TABLE app_settings DROP COLUMN week_review_notify')
      ..execute('ALTER TABLE routine_folders DROP COLUMN is_collapsed')
      ..execute('ALTER TABLE app_settings DROP COLUMN auto_backup_folder')
      ..execute('ALTER TABLE chat_messages DROP COLUMN image_files')
      ..execute('ALTER TABLE app_settings DROP COLUMN coach_sees_health')
      ..execute('DROP TABLE deload_weeks')
      ..execute('ALTER TABLE workouts DROP COLUMN is_deload')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_sets_percent')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_weight_percent')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_reps_percent')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_drop_hard_sets')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_pr_attempts')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_days')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_start')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest_weeks')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest_stalled')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_later_days')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_snoozed_until')
      ..execute('ALTER TABLE chat_threads DROP COLUMN workout_id')
      ..execute('DROP TABLE coach_notes')
      ..execute('DROP TABLE training_plans')
      ..execute('ALTER TABLE routines DROP COLUMN plan_id')
      ..execute('ALTER TABLE routines DROP COLUMN plan_weekday')
      ..execute('ALTER TABLE routines DROP COLUMN plan_focus')
      ..execute('ALTER TABLE routines DROP COLUMN plan_state')
      ..execute('ALTER TABLE workouts DROP COLUMN is_light')
      ..execute('ALTER TABLE chat_threads DROP COLUMN plan_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN coach_memory')
      ..execute('ALTER TABLE chat_threads DROP COLUMN folder_id')
      ..execute('ALTER TABLE chat_threads DROP COLUMN pinned')
      ..execute('ALTER TABLE workouts DROP COLUMN plan_session_id')
      ..execute('DROP TABLE coach_requests')
      ..execute('ALTER TABLE app_settings DROP COLUMN lock_during_workout')
      ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
      ..execute('DROP TABLE food_meal_items')
      ..execute('DROP TABLE food_meals')
      ..execute('DROP TABLE water_days')
      ..execute('DROP TABLE nutrition_health_queue')
      ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
      ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
      ..execute(
        'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
      )
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity')
      ..execute('DROP TABLE food_entries')
      ..execute('DROP TABLE foods')
      ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
      ..execute('DROP TABLE supplement_intakes')
      ..execute('DROP TABLE supplement_moments')
      ..execute('DROP TABLE supplements')
      ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
      ..execute('PRAGMA user_version = 37');
    raw.close();

    final db = AppDatabase(NativeDatabase(File(path)));
    final row = await db.select(db.dailyVitalsTable).getSingle();
    expect(row.restingHr, 55);
    // A value from before could only have come from a watch.
    expect(row.restingHrDerived, isFalse);
    // v39: no oxygen and no steps yet.
    expect(row.spo2Avg, isNull);
    expect(row.steps, isNull);
    await db.close();
  });

  test('a database from v39 keeps the profile from the coach', () async {
    final path = '${dir.path}/v39.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    await fresh.settingsDao.setApiKey('AQ.Ab8RNiZhX2Mkg');
    await fresh.close();

    final raw = sqlite3.open(path)
      ..execute('ALTER TABLE app_settings DROP COLUMN coach_sees_profile')
      ..execute('ALTER TABLE app_settings DROP COLUMN coach_gym')
      ..execute('ALTER TABLE routine_folders DROP COLUMN is_coach')
      ..execute('DROP TABLE routine_versions')
      ..execute('ALTER TABLE app_settings DROP COLUMN progression_hints')
      ..execute('DROP TABLE week_reviews')
      ..execute('ALTER TABLE app_settings DROP COLUMN week_review_notify')
      ..execute('ALTER TABLE routine_folders DROP COLUMN is_collapsed')
      ..execute('ALTER TABLE app_settings DROP COLUMN auto_backup_folder')
      ..execute('ALTER TABLE chat_messages DROP COLUMN image_files')
      ..execute('ALTER TABLE app_settings DROP COLUMN coach_sees_health')
      ..execute('DROP TABLE deload_weeks')
      ..execute('ALTER TABLE workouts DROP COLUMN is_deload')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_sets_percent')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_weight_percent')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_reps_percent')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_drop_hard_sets')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_pr_attempts')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_days')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_start')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest_weeks')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest_stalled')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_later_days')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_snoozed_until')
      ..execute('ALTER TABLE chat_threads DROP COLUMN workout_id')
      ..execute('DROP TABLE coach_notes')
      ..execute('DROP TABLE training_plans')
      ..execute('ALTER TABLE routines DROP COLUMN plan_id')
      ..execute('ALTER TABLE routines DROP COLUMN plan_weekday')
      ..execute('ALTER TABLE routines DROP COLUMN plan_focus')
      ..execute('ALTER TABLE routines DROP COLUMN plan_state')
      ..execute('ALTER TABLE workouts DROP COLUMN is_light')
      ..execute('ALTER TABLE chat_threads DROP COLUMN plan_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN coach_memory')
      ..execute('ALTER TABLE chat_threads DROP COLUMN folder_id')
      ..execute('ALTER TABLE chat_threads DROP COLUMN pinned')
      ..execute('ALTER TABLE workouts DROP COLUMN plan_session_id')
      ..execute('DROP TABLE coach_requests')
      ..execute('ALTER TABLE app_settings DROP COLUMN lock_during_workout')
      ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
      ..execute('DROP TABLE food_meal_items')
      ..execute('DROP TABLE food_meals')
      ..execute('DROP TABLE water_days')
      ..execute('DROP TABLE nutrition_health_queue')
      ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
      ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
      ..execute(
        'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
      )
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity')
      ..execute('DROP TABLE food_entries')
      ..execute('DROP TABLE foods')
      ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
      ..execute('DROP TABLE supplement_intakes')
      ..execute('DROP TABLE supplement_moments')
      ..execute('DROP TABLE supplements')
      ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
      ..execute('PRAGMA user_version = 39');
    raw.close();

    final db = AppDatabase(NativeDatabase(File(path)));
    final settings = await db.settingsDao.getSettings();
    // Wat er was, bleef; wat nieuw is, staat uit.
    expect(settings.anthropicApiKey, 'AQ.Ab8RNiZhX2Mkg');
    expect(settings.coachSeesProfile, isFalse);
    // v41: nog geen zaal.
    expect(settings.coachGym, isNull);
    await db.close();
  });

  test('a database from v41 gets the coach folder flag and the versions, '
      'and keeps its folders', () async {
    final path = '${dir.path}/v41.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    await fresh.routinesDao.createFolder('Push Pull Legs');
    await fresh.close();

    final raw = sqlite3.open(path)
      ..execute('ALTER TABLE routine_folders DROP COLUMN is_coach')
      ..execute('DROP TABLE routine_versions')
      ..execute('ALTER TABLE app_settings DROP COLUMN progression_hints')
      ..execute('DROP TABLE week_reviews')
      ..execute('ALTER TABLE app_settings DROP COLUMN week_review_notify')
      ..execute('ALTER TABLE routine_folders DROP COLUMN is_collapsed')
      ..execute('ALTER TABLE app_settings DROP COLUMN auto_backup_folder')
      ..execute('ALTER TABLE chat_messages DROP COLUMN image_files')
      ..execute('ALTER TABLE app_settings DROP COLUMN coach_sees_health')
      ..execute('DROP TABLE deload_weeks')
      ..execute('ALTER TABLE workouts DROP COLUMN is_deload')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_sets_percent')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_weight_percent')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_reps_percent')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_drop_hard_sets')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_pr_attempts')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_days')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_start')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest_weeks')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest_stalled')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_later_days')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_snoozed_until')
      ..execute('ALTER TABLE chat_threads DROP COLUMN workout_id')
      ..execute('DROP TABLE coach_notes')
      ..execute('DROP TABLE training_plans')
      ..execute('ALTER TABLE routines DROP COLUMN plan_id')
      ..execute('ALTER TABLE routines DROP COLUMN plan_weekday')
      ..execute('ALTER TABLE routines DROP COLUMN plan_focus')
      ..execute('ALTER TABLE routines DROP COLUMN plan_state')
      ..execute('ALTER TABLE workouts DROP COLUMN is_light')
      ..execute('ALTER TABLE chat_threads DROP COLUMN plan_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN coach_memory')
      ..execute('ALTER TABLE chat_threads DROP COLUMN folder_id')
      ..execute('ALTER TABLE chat_threads DROP COLUMN pinned')
      ..execute('ALTER TABLE workouts DROP COLUMN plan_session_id')
      ..execute('DROP TABLE coach_requests')
      ..execute('ALTER TABLE app_settings DROP COLUMN lock_during_workout')
      ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
      ..execute('DROP TABLE food_meal_items')
      ..execute('DROP TABLE food_meals')
      ..execute('DROP TABLE water_days')
      ..execute('DROP TABLE nutrition_health_queue')
      ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
      ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
      ..execute(
        'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
      )
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity')
      ..execute('DROP TABLE food_entries')
      ..execute('DROP TABLE foods')
      ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
      ..execute('DROP TABLE supplement_intakes')
      ..execute('DROP TABLE supplement_moments')
      ..execute('DROP TABLE supplements')
      ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
      ..execute('PRAGMA user_version = 41');
    raw.close();

    final db = AppDatabase(NativeDatabase(File(path)));
    final folder = (await db.routinesDao.getFolders()).single;
    expect(folder.name, 'Push Pull Legs');
    // Geen enkele bestaande map is van de coach.
    expect(folder.isCoach, isFalse);
    expect(folder.isCollapsed, isFalse);
    expect(await db.select(db.routineVersionsTable).get(), isEmpty);
    // v43: de hint per oefening staat aan, ook voor wie al een database had.
    expect((await db.settingsDao.getSettings()).progressionHints, isTrue);
    await db.close();
  });

  test('a database from v46 keeps its folders, all of them open', () async {
    final path = '${dir.path}/v46.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    await fresh.routinesDao.createFolder('Met Jan');
    await fresh.routinesDao.ensureCoachFolder();
    await fresh.close();

    final raw = sqlite3.open(path)
      ..execute('ALTER TABLE routine_folders DROP COLUMN is_collapsed')
      ..execute('ALTER TABLE app_settings DROP COLUMN auto_backup_folder')
      ..execute('ALTER TABLE chat_messages DROP COLUMN image_files')
      ..execute('ALTER TABLE app_settings DROP COLUMN coach_sees_health')
      ..execute('DROP TABLE deload_weeks')
      ..execute('ALTER TABLE workouts DROP COLUMN is_deload')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_sets_percent')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_weight_percent')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_reps_percent')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_drop_hard_sets')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_pr_attempts')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_days')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_start')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest_weeks')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest_stalled')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_later_days')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_snoozed_until')
      ..execute('ALTER TABLE chat_threads DROP COLUMN workout_id')
      ..execute('DROP TABLE coach_notes')
      ..execute('DROP TABLE training_plans')
      ..execute('ALTER TABLE routines DROP COLUMN plan_id')
      ..execute('ALTER TABLE routines DROP COLUMN plan_weekday')
      ..execute('ALTER TABLE routines DROP COLUMN plan_focus')
      ..execute('ALTER TABLE routines DROP COLUMN plan_state')
      ..execute('ALTER TABLE workouts DROP COLUMN is_light')
      ..execute('ALTER TABLE chat_threads DROP COLUMN plan_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN coach_memory')
      ..execute('ALTER TABLE chat_threads DROP COLUMN folder_id')
      ..execute('ALTER TABLE chat_threads DROP COLUMN pinned')
      ..execute('ALTER TABLE workouts DROP COLUMN plan_session_id')
      ..execute('DROP TABLE coach_requests')
      ..execute('ALTER TABLE app_settings DROP COLUMN lock_during_workout')
      ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
      ..execute('DROP TABLE food_meal_items')
      ..execute('DROP TABLE food_meals')
      ..execute('DROP TABLE water_days')
      ..execute('DROP TABLE nutrition_health_queue')
      ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
      ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
      ..execute(
        'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
      )
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity')
      ..execute('DROP TABLE food_entries')
      ..execute('DROP TABLE foods')
      ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
      ..execute('DROP TABLE supplement_intakes')
      ..execute('DROP TABLE supplement_moments')
      ..execute('DROP TABLE supplements')
      ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
      ..execute('PRAGMA user_version = 46');
    raw.close();

    final db = AppDatabase(NativeDatabase(File(path)));
    final folders = await db.routinesDao.getFolders();
    expect(folders.map((f) => f.name), containsAll(['Met Jan', 'Coach']));
    expect(folders.where((f) => f.isCoach), hasLength(1));
    expect(folders.every((f) => !f.isCollapsed), isTrue);
    await db.close();
  });

  test(
    'a database from v47 keeps its last backup, and picks no folder',
    () async {
      final path = '${dir.path}/v47.db';
      final fresh = AppDatabase(NativeDatabase(File(path)));
      await fresh.settingsDao.ensureInitialized();
      await fresh.settingsDao.updateSettings(
        const AppSettingsTableCompanion(lastBackupAt: Value(1760000000000)),
      );
      await fresh.close();

      final raw = sqlite3.open(path)
        ..execute('ALTER TABLE app_settings DROP COLUMN auto_backup_folder')
        ..execute('ALTER TABLE chat_messages DROP COLUMN image_files')
        ..execute('ALTER TABLE app_settings DROP COLUMN coach_sees_health')
        ..execute('DROP TABLE deload_weeks')
        ..execute('ALTER TABLE workouts DROP COLUMN is_deload')
        ..execute('ALTER TABLE app_settings DROP COLUMN deload_sets_percent')
        ..execute('ALTER TABLE app_settings DROP COLUMN deload_weight_percent')
        ..execute('ALTER TABLE app_settings DROP COLUMN deload_reps_percent')
        ..execute('ALTER TABLE app_settings DROP COLUMN deload_drop_hard_sets')
        ..execute('ALTER TABLE app_settings DROP COLUMN deload_pr_attempts')
        ..execute('ALTER TABLE app_settings DROP COLUMN deload_days')
        ..execute('ALTER TABLE app_settings DROP COLUMN deload_start')
        ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest')
        ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest_weeks')
        ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest_stalled')
        ..execute('ALTER TABLE app_settings DROP COLUMN deload_later_days')
        ..execute('ALTER TABLE app_settings DROP COLUMN deload_snoozed_until')
        ..execute('ALTER TABLE chat_threads DROP COLUMN workout_id')
        ..execute('DROP TABLE coach_notes')
        ..execute('DROP TABLE training_plans')
        ..execute('ALTER TABLE routines DROP COLUMN plan_id')
        ..execute('ALTER TABLE routines DROP COLUMN plan_weekday')
        ..execute('ALTER TABLE routines DROP COLUMN plan_focus')
        ..execute('ALTER TABLE routines DROP COLUMN plan_state')
        ..execute('ALTER TABLE workouts DROP COLUMN is_light')
        ..execute('ALTER TABLE chat_threads DROP COLUMN plan_id')
        ..execute('ALTER TABLE app_settings DROP COLUMN coach_memory')
        ..execute('ALTER TABLE chat_threads DROP COLUMN folder_id')
        ..execute('ALTER TABLE chat_threads DROP COLUMN pinned')
        ..execute('ALTER TABLE workouts DROP COLUMN plan_session_id')
        ..execute('DROP TABLE coach_requests')
        ..execute('ALTER TABLE app_settings DROP COLUMN lock_during_workout')
        ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
        ..execute('DROP TABLE food_meal_items')
        ..execute('DROP TABLE food_meals')
        ..execute('DROP TABLE water_days')
        ..execute('DROP TABLE nutrition_health_queue')
        ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
        ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
        ..execute(
          'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
        )
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
        ..execute(
          'ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity',
        )
        ..execute('DROP TABLE food_entries')
        ..execute('DROP TABLE foods')
        ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
        ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
        ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
        ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
        ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
        ..execute('DROP TABLE supplement_intakes')
        ..execute('DROP TABLE supplement_moments')
        ..execute('DROP TABLE supplements')
        ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
        ..dropPulleys()
        ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
        ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
        ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
        ..execute('PRAGMA user_version = 47');
      raw.close();

      final db = AppDatabase(NativeDatabase(File(path)));
      final settings = await db.settingsDao.getSettings();
      expect(settings.lastBackupAt, 1760000000000);
      expect(settings.autoBackupFolder, isNull);
      await db.close();
    },
  );

  test(
    'a database from v48 keeps the photo of a question, now in a list',
    () async {
      final path = '${dir.path}/v48.db';
      final fresh = AppDatabase(NativeDatabase(File(path)));
      await fresh.settingsDao.ensureInitialized();
      await fresh.chatDao.createThread('t-1', 'Wat is dit?');
      await fresh.chatDao.addMessage(
        id: 'met',
        threadId: 't-1',
        role: 'user',
        content: 'Wat is dit?',
      );
      await fresh.chatDao.addMessage(
        id: 'zonder',
        threadId: 't-1',
        role: 'user',
        content: 'En dit?',
      );
      await fresh.close();

      final raw = sqlite3.open(path)
        ..execute('ALTER TABLE chat_messages DROP COLUMN image_files')
        ..execute('ALTER TABLE app_settings DROP COLUMN coach_sees_health')
        ..execute('DROP TABLE deload_weeks')
        ..execute('ALTER TABLE workouts DROP COLUMN is_deload')
        ..execute('ALTER TABLE app_settings DROP COLUMN deload_sets_percent')
        ..execute('ALTER TABLE app_settings DROP COLUMN deload_weight_percent')
        ..execute('ALTER TABLE app_settings DROP COLUMN deload_reps_percent')
        ..execute('ALTER TABLE app_settings DROP COLUMN deload_drop_hard_sets')
        ..execute('ALTER TABLE app_settings DROP COLUMN deload_pr_attempts')
        ..execute('ALTER TABLE app_settings DROP COLUMN deload_days')
        ..execute('ALTER TABLE app_settings DROP COLUMN deload_start')
        ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest')
        ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest_weeks')
        ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest_stalled')
        ..execute('ALTER TABLE app_settings DROP COLUMN deload_later_days')
        ..execute('ALTER TABLE app_settings DROP COLUMN deload_snoozed_until')
        ..execute('ALTER TABLE chat_threads DROP COLUMN workout_id')
        ..execute('DROP TABLE coach_notes')
        ..execute('DROP TABLE training_plans')
        ..execute('ALTER TABLE routines DROP COLUMN plan_id')
        ..execute('ALTER TABLE routines DROP COLUMN plan_weekday')
        ..execute('ALTER TABLE routines DROP COLUMN plan_focus')
        ..execute('ALTER TABLE routines DROP COLUMN plan_state')
        ..execute('ALTER TABLE workouts DROP COLUMN is_light')
        ..execute('ALTER TABLE chat_threads DROP COLUMN plan_id')
        ..execute('ALTER TABLE app_settings DROP COLUMN coach_memory')
        ..execute(
          "UPDATE chat_messages SET image_file = 'toestel.jpg' "
          "WHERE id = 'met'",
        )
        ..execute('ALTER TABLE chat_threads DROP COLUMN folder_id')
        ..execute('ALTER TABLE chat_threads DROP COLUMN pinned')
        ..execute('ALTER TABLE workouts DROP COLUMN plan_session_id')
        ..execute('DROP TABLE coach_requests')
        ..execute('ALTER TABLE app_settings DROP COLUMN lock_during_workout')
        ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
        ..execute('DROP TABLE food_meal_items')
        ..execute('DROP TABLE food_meals')
        ..execute('DROP TABLE water_days')
        ..execute('DROP TABLE nutrition_health_queue')
        ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
        ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
        ..execute(
          'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
        )
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
        ..execute(
          'ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity',
        )
        ..execute('DROP TABLE food_entries')
        ..execute('DROP TABLE foods')
        ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
        ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
        ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
        ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
        ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
        ..execute('DROP TABLE supplement_intakes')
        ..execute('DROP TABLE supplement_moments')
        ..execute('DROP TABLE supplements')
        ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
        ..dropPulleys()
        ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
        ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
        ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
        ..execute('PRAGMA user_version = 48');
      raw.close();

      final db = AppDatabase(NativeDatabase(File(path)));
      final messages = {
        for (final m in await db.chatDao.messages('t-1')) m.id: m,
      };
      expect(messages['met']!.photos, ['toestel.jpg']);
      expect(messages['zonder']!.photos, isEmpty);
      // Waar ze stond: een migratie herschrijft geen kolom van de gebruiker.
      expect(messages['met']!.imageFile, 'toestel.jpg');
      expect(messages['met']!.imageFiles, '[]');
      expect(messages['met']!.content, 'Wat is dit?');
      expect(await db.chatDao.imageFileNames(), {'toestel.jpg'});
      await db.close();

      final check = sqlite3.open(path);
      final columns = check.select('PRAGMA table_info(chat_messages)');
      check.close();
      expect(
        columns.map((c) => c['name']),
        containsAll(['image_file', 'image_files']),
      );
    },
  );

  test('a database from v49 keeps Health Connect from the coach, also when '
      'the coach was on', () async {
    final path = '${dir.path}/v49.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    await fresh.settingsDao.setApiKey('AQ.Ab8RNiZhX2Mkg');
    await fresh.settingsDao.updateSettings(
      const AppSettingsTableCompanion(coachSeesProfile: Value(true)),
    );
    await fresh.close();

    final raw = sqlite3.open(path)
      ..execute('ALTER TABLE app_settings DROP COLUMN coach_sees_health')
      ..execute('DROP TABLE deload_weeks')
      ..execute('ALTER TABLE workouts DROP COLUMN is_deload')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_sets_percent')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_weight_percent')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_reps_percent')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_drop_hard_sets')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_pr_attempts')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_days')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_start')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest_weeks')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest_stalled')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_later_days')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_snoozed_until')
      ..execute('ALTER TABLE chat_threads DROP COLUMN workout_id')
      ..execute('DROP TABLE coach_notes')
      ..execute('DROP TABLE training_plans')
      ..execute('ALTER TABLE routines DROP COLUMN plan_id')
      ..execute('ALTER TABLE routines DROP COLUMN plan_weekday')
      ..execute('ALTER TABLE routines DROP COLUMN plan_focus')
      ..execute('ALTER TABLE routines DROP COLUMN plan_state')
      ..execute('ALTER TABLE workouts DROP COLUMN is_light')
      ..execute('ALTER TABLE chat_threads DROP COLUMN plan_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN coach_memory')
      ..execute('ALTER TABLE chat_threads DROP COLUMN folder_id')
      ..execute('ALTER TABLE chat_threads DROP COLUMN pinned')
      ..execute('ALTER TABLE workouts DROP COLUMN plan_session_id')
      ..execute('DROP TABLE coach_requests')
      ..execute('ALTER TABLE app_settings DROP COLUMN lock_during_workout')
      ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
      ..execute('DROP TABLE food_meal_items')
      ..execute('DROP TABLE food_meals')
      ..execute('DROP TABLE water_days')
      ..execute('DROP TABLE nutrition_health_queue')
      ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
      ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
      ..execute(
        'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
      )
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity')
      ..execute('DROP TABLE food_entries')
      ..execute('DROP TABLE foods')
      ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
      ..execute('DROP TABLE supplement_intakes')
      ..execute('DROP TABLE supplement_moments')
      ..execute('DROP TABLE supplements')
      ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
      ..execute('PRAGMA user_version = 49');
    raw.close();

    final db = AppDatabase(NativeDatabase(File(path)));
    final settings = await db.settingsDao.getSettings();
    expect(settings.coachSeesHealth, isFalse);
    // What was chosen before stays chosen.
    expect(settings.anthropicApiKey, 'AQ.Ab8RNiZhX2Mkg');
    expect(settings.coachSeesProfile, isTrue);
    await db.close();
  });

  test('a database from v50 gets deloads, and no session was one', () async {
    final path = '${dir.path}/v50.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    final id = await fresh.workoutsDao.startWorkout(defaultRestSeconds: 90);
    await fresh.close();

    final raw = sqlite3.open(path)
      ..execute('DROP TABLE deload_weeks')
      ..execute('ALTER TABLE workouts DROP COLUMN is_deload')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_sets_percent')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_weight_percent')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_reps_percent')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_drop_hard_sets')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_pr_attempts')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_days')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_start')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest_weeks')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest_stalled')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_later_days')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_snoozed_until')
      ..execute('ALTER TABLE chat_threads DROP COLUMN workout_id')
      ..execute('DROP TABLE coach_notes')
      ..execute('DROP TABLE training_plans')
      ..execute('ALTER TABLE routines DROP COLUMN plan_id')
      ..execute('ALTER TABLE routines DROP COLUMN plan_weekday')
      ..execute('ALTER TABLE routines DROP COLUMN plan_focus')
      ..execute('ALTER TABLE routines DROP COLUMN plan_state')
      ..execute('ALTER TABLE workouts DROP COLUMN is_light')
      ..execute('ALTER TABLE chat_threads DROP COLUMN plan_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN coach_memory')
      ..execute('ALTER TABLE chat_threads DROP COLUMN folder_id')
      ..execute('ALTER TABLE chat_threads DROP COLUMN pinned')
      ..execute('ALTER TABLE workouts DROP COLUMN plan_session_id')
      ..execute('DROP TABLE coach_requests')
      ..execute('ALTER TABLE app_settings DROP COLUMN lock_during_workout')
      ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
      ..execute('DROP TABLE food_meal_items')
      ..execute('DROP TABLE food_meals')
      ..execute('DROP TABLE water_days')
      ..execute('DROP TABLE nutrition_health_queue')
      ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
      ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
      ..execute(
        'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
      )
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity')
      ..execute('DROP TABLE food_entries')
      ..execute('DROP TABLE foods')
      ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
      ..execute('DROP TABLE supplement_intakes')
      ..execute('DROP TABLE supplement_moments')
      ..execute('DROP TABLE supplements')
      ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
      ..execute('PRAGMA user_version = 50');
    raw.close();

    final db = AppDatabase(NativeDatabase(File(path)));
    final workout = (await db.workoutsDao.getWorkoutDetail(id))!.workout;
    expect(workout.isDeload, isFalse);
    final settings = await db.settingsDao.getSettings();
    expect(settings.deloadSuggest, isTrue);
    expect(settings.deloadLaterDays, 3);
    expect(settings.deloadSnoozedUntil, isNull);
    expect(await db.deloadDao.currentAt(DateTime.now()), isNull);
    await db.close();
  });

  test('a database from v52 gets an empty memory, switched on', () async {
    final path = '${dir.path}/v52.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    await fresh.close();

    final raw = sqlite3.open(path)
      ..execute('DROP TABLE coach_notes')
      ..execute('DROP TABLE training_plans')
      ..execute('ALTER TABLE routines DROP COLUMN plan_id')
      ..execute('ALTER TABLE routines DROP COLUMN plan_weekday')
      ..execute('ALTER TABLE routines DROP COLUMN plan_focus')
      ..execute('ALTER TABLE routines DROP COLUMN plan_state')
      ..execute('ALTER TABLE workouts DROP COLUMN is_light')
      ..execute('ALTER TABLE chat_threads DROP COLUMN plan_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN coach_memory')
      ..execute('ALTER TABLE chat_threads DROP COLUMN folder_id')
      ..execute('ALTER TABLE chat_threads DROP COLUMN pinned')
      ..execute('ALTER TABLE workouts DROP COLUMN plan_session_id')
      ..execute('DROP TABLE coach_requests')
      ..execute('ALTER TABLE app_settings DROP COLUMN lock_during_workout')
      ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
      ..execute('DROP TABLE food_meal_items')
      ..execute('DROP TABLE food_meals')
      ..execute('DROP TABLE water_days')
      ..execute('DROP TABLE nutrition_health_queue')
      ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
      ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
      ..execute(
        'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
      )
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity')
      ..execute('DROP TABLE food_entries')
      ..execute('DROP TABLE foods')
      ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
      ..execute('DROP TABLE supplement_intakes')
      ..execute('DROP TABLE supplement_moments')
      ..execute('DROP TABLE supplements')
      ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
      ..execute('PRAGMA user_version = 52');
    raw.close();

    final db = AppDatabase(NativeDatabase(File(path)));
    expect((await db.settingsDao.getSettings()).coachMemory, isTrue);
    expect(await db.coachNotesDao.notes(), isEmpty);
    expect(await db.coachNotesDao.add('Doel: 100 kg bankdrukken'), 1);
    await db.close();
  });

  test('a database from v54 keeps its schemas whole: outline and sessions '
      'approved', () async {
    final path = '${dir.path}/v54.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    await fresh.close();

    final raw = sqlite3.open(path)
      ..execute('ALTER TABLE training_plans DROP COLUMN volume')
      ..execute('ALTER TABLE training_plans DROP COLUMN outline_approved')
      ..execute('ALTER TABLE training_plans DROP COLUMN outline_at')
      ..execute('ALTER TABLE routines DROP COLUMN plan_focus')
      ..execute('ALTER TABLE routines DROP COLUMN plan_state')
      ..execute('ALTER TABLE workouts DROP COLUMN is_light')
      ..execute(
        "INSERT INTO training_plans (id, name, goal, split, days, progression, "
        "weeks, status, created_at, updated_at) "
        "VALUES ('p-1', 'Kracht', 'Sterker', 'ppl', 0, 'app', 4, 'draft', 1, 1)",
      )
      ..execute(
        "INSERT INTO routines (id, name, sort_order, created_at, updated_at, "
        "plan_id) VALUES ('r-1', 'Push', 0, 1000, 1000, 'p-1')",
      )
      ..execute('ALTER TABLE chat_threads DROP COLUMN folder_id')
      ..execute('ALTER TABLE chat_threads DROP COLUMN pinned')
      ..execute('ALTER TABLE workouts DROP COLUMN plan_session_id')
      ..execute('DROP TABLE coach_requests')
      ..execute('ALTER TABLE app_settings DROP COLUMN lock_during_workout')
      ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
      ..execute('DROP TABLE food_meal_items')
      ..execute('DROP TABLE food_meals')
      ..execute('DROP TABLE water_days')
      ..execute('DROP TABLE nutrition_health_queue')
      ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
      ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
      ..execute(
        'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
      )
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity')
      ..execute('DROP TABLE food_entries')
      ..execute('DROP TABLE foods')
      ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
      ..execute('DROP TABLE supplement_intakes')
      ..execute('DROP TABLE supplement_moments')
      ..execute('DROP TABLE supplements')
      ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
      ..execute('PRAGMA user_version = 54');
    raw.close();

    final db = AppDatabase(NativeDatabase(File(path)));
    final plan = (await db.plansDao.plan('p-1'))!;
    expect(plan.outlineApproved, isTrue);
    expect(plan.volume, isNull);
    final sessions = await db.plansDao.sessions('p-1');
    expect(sessions.single.sessionState, PlanSessionState.approved);
    expect(planComplete(plan, sessions), isTrue);
    await db.close();
  });

  test('a database from v55 gets lighter sessions: none was one', () async {
    final path = '${dir.path}/v55.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    final id = await fresh.workoutsDao.startWorkout(defaultRestSeconds: 90);
    await fresh.close();

    final raw = sqlite3.open(path)
      ..execute('ALTER TABLE workouts DROP COLUMN is_light')
      ..execute('UPDATE workouts SET is_deload = 1')
      ..execute('ALTER TABLE chat_threads DROP COLUMN folder_id')
      ..execute('ALTER TABLE chat_threads DROP COLUMN pinned')
      ..execute('ALTER TABLE workouts DROP COLUMN plan_session_id')
      ..execute('DROP TABLE coach_requests')
      ..execute('ALTER TABLE app_settings DROP COLUMN lock_during_workout')
      ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
      ..execute('DROP TABLE food_meal_items')
      ..execute('DROP TABLE food_meals')
      ..execute('DROP TABLE water_days')
      ..execute('DROP TABLE nutrition_health_queue')
      ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
      ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
      ..execute(
        'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
      )
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity')
      ..execute('DROP TABLE food_entries')
      ..execute('DROP TABLE foods')
      ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
      ..execute('DROP TABLE supplement_intakes')
      ..execute('DROP TABLE supplement_moments')
      ..execute('DROP TABLE supplements')
      ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
      ..execute('PRAGMA user_version = 55');
    raw.close();

    final db = AppDatabase(NativeDatabase(File(path)));
    final workout = (await db.workoutsDao.getWorkoutDetail(id))!.workout;
    // A deload stays a deload: its week a rest, as it was.
    expect(workout.isDeload, isTrue);
    expect(workout.isLight, isFalse);
    await db.close();
  });

  test('a database from v56 gets the geplande prompts: each as it comes, '
      'no answers', () async {
    final path = '${dir.path}/v56.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    final id = await fresh.workoutsDao.startWorkout(defaultRestSeconds: 90);
    await fresh.workoutsDao.finishWorkout(id, discardPending: false);
    await fresh.close();

    final raw = sqlite3.open(path)
      ..execute('DROP TABLE coach_prompts')
      ..execute('DROP TABLE workout_answers')
      ..execute('ALTER TABLE chat_threads DROP COLUMN folder_id')
      ..execute('ALTER TABLE chat_threads DROP COLUMN pinned')
      ..execute('ALTER TABLE workouts DROP COLUMN plan_session_id')
      ..execute('DROP TABLE coach_requests')
      ..execute('ALTER TABLE app_settings DROP COLUMN lock_during_workout')
      ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
      ..execute('DROP TABLE food_meal_items')
      ..execute('DROP TABLE food_meals')
      ..execute('DROP TABLE water_days')
      ..execute('DROP TABLE nutrition_health_queue')
      ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
      ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
      ..execute(
        'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
      )
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity')
      ..execute('DROP TABLE food_entries')
      ..execute('DROP TABLE foods')
      ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
      ..execute('DROP TABLE supplement_intakes')
      ..execute('DROP TABLE supplement_moments')
      ..execute('DROP TABLE supplements')
      ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
      ..execute('PRAGMA user_version = 56');
    raw.close();

    final db = AppDatabase(NativeDatabase(File(path)));
    expect(await db.coachPromptsDao.promptRow(CoachMoment.morning), isNull);
    expect(await db.coachPromptsDao.answerFor(id), isNull);
    await db.coachPromptsDao.saveAnswer(
      workoutId: id,
      createdAt: DateTime(2026, 11, 3),
      prompt: 'Kritisch',
      facts: '{}',
      coachText: 'Goed.',
    );
    expect((await db.coachPromptsDao.answerFor(id))!.coachText, 'Goed.');
    await db.close();
  });

  test('a database from v57 keeps its prompts, and gets the other moments '
      'and quick questions: none yet', () async {
    final path = '${dir.path}/v57.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    await fresh.close();

    final raw = sqlite3.open(path)
      ..execute('DROP TABLE moment_answers')
      ..execute('DROP TABLE quick_questions')
      ..execute('ALTER TABLE coach_prompts DROP COLUMN option')
      ..execute(
        "INSERT INTO coach_prompts (moment, enabled, prompt, updated_at) "
        "VALUES ('workout', 1, 'Wees kritisch.', 1)",
      )
      ..execute('ALTER TABLE chat_threads DROP COLUMN folder_id')
      ..execute('ALTER TABLE chat_threads DROP COLUMN pinned')
      ..execute('ALTER TABLE workouts DROP COLUMN plan_session_id')
      ..execute('DROP TABLE coach_requests')
      ..execute('ALTER TABLE app_settings DROP COLUMN lock_during_workout')
      ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
      ..execute('DROP TABLE food_meal_items')
      ..execute('DROP TABLE food_meals')
      ..execute('DROP TABLE water_days')
      ..execute('DROP TABLE nutrition_health_queue')
      ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
      ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
      ..execute(
        'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
      )
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity')
      ..execute('DROP TABLE food_entries')
      ..execute('DROP TABLE foods')
      ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
      ..execute('DROP TABLE supplement_intakes')
      ..execute('DROP TABLE supplement_moments')
      ..execute('DROP TABLE supplements')
      ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
      ..execute('PRAGMA user_version = 57');
    raw.close();

    final db = AppDatabase(NativeDatabase(File(path)));
    final kept = (await db.coachPromptsDao.promptRow(CoachMoment.workout))!;
    expect(kept.prompt, 'Wees kritisch.');
    expect(kept.option, isNull);
    expect(
      await db.coachPromptsDao.latestMomentAnswer(CoachMoment.month),
      isNull,
    );
    expect(await db.coachPromptsDao.addQuickQuestion('Hoeveel sets?'), 1);
    await db.close();
  });

  test('a database from v58 keeps its conversations, none pinned or in a '
      'folder', () async {
    final path = '${dir.path}/v58.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    await fresh.chatDao.createThread('t-1', 'Mijn knie');
    await fresh.close();

    final raw = sqlite3.open(path)
      ..execute('DROP TABLE chat_folders')
      ..execute('ALTER TABLE chat_threads DROP COLUMN folder_id')
      ..execute('ALTER TABLE chat_threads DROP COLUMN pinned')
      ..execute('ALTER TABLE quick_questions DROP COLUMN command')
      ..execute('ALTER TABLE workouts DROP COLUMN plan_session_id')
      ..execute('DROP TABLE coach_requests')
      ..execute('ALTER TABLE app_settings DROP COLUMN lock_during_workout')
      ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
      ..execute('DROP TABLE food_meal_items')
      ..execute('DROP TABLE food_meals')
      ..execute('DROP TABLE water_days')
      ..execute('DROP TABLE nutrition_health_queue')
      ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
      ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
      ..execute(
        'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
      )
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity')
      ..execute('DROP TABLE food_entries')
      ..execute('DROP TABLE foods')
      ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
      ..execute('DROP TABLE supplement_intakes')
      ..execute('DROP TABLE supplement_moments')
      ..execute('DROP TABLE supplements')
      ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
      ..execute('PRAGMA user_version = 58');
    raw.close();

    final db = AppDatabase(NativeDatabase(File(path)));
    final thread = (await db.chatDao.thread('t-1'))!;
    expect(thread.title, 'Mijn knie');
    expect(thread.pinned, isFalse);
    expect(thread.folderId, isNull);
    expect(await db.chatDao.folders(), isEmpty);
    final folder = (await db.chatDao.folderNamed('Techniek'))!;
    await db.chatDao.moveToFolder('t-1', folder);
    expect((await db.chatDao.thread('t-1'))!.folderId, folder);
    await db.close();
  });

  test(
    'a database from v59 keeps its quick questions, none a command',
    () async {
      final path = '${dir.path}/v59.db';
      final fresh = AppDatabase(NativeDatabase(File(path)));
      await fresh.settingsDao.ensureInitialized();
      final id = await fresh.coachPromptsDao.addQuickQuestion('Hoeveel sets?');
      await fresh.close();

      final raw = sqlite3.open(path)
        ..execute('ALTER TABLE quick_questions DROP COLUMN command')
        ..execute('ALTER TABLE workouts DROP COLUMN plan_session_id')
        ..execute('DROP TABLE coach_requests')
        ..execute('ALTER TABLE app_settings DROP COLUMN lock_during_workout')
        ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
        ..execute('DROP TABLE food_meal_items')
        ..execute('DROP TABLE food_meals')
        ..execute('DROP TABLE water_days')
        ..execute('DROP TABLE nutrition_health_queue')
        ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
        ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
        ..execute(
          'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
        )
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
        ..execute(
          'ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity',
        )
        ..execute('DROP TABLE food_entries')
        ..execute('DROP TABLE foods')
        ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
        ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
        ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
        ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
        ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
        ..execute('DROP TABLE supplement_intakes')
        ..execute('DROP TABLE supplement_moments')
        ..execute('DROP TABLE supplements')
        ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
        ..dropPulleys()
        ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
        ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
        ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
        ..execute('PRAGMA user_version = 59');
      raw.close();

      final db = AppDatabase(NativeDatabase(File(path)));
      var kept = (await db.coachPromptsDao.watchQuickQuestions().first).single;
      expect(kept.question, 'Hoeveel sets?');
      expect(kept.command, isNull);
      await db.coachPromptsDao.setQuickCommand(id, 'sets');
      kept = (await db.coachPromptsDao.watchQuickQuestions().first).single;
      expect(kept.command, 'sets');
      await db.close();
    },
  );

  test('a database from v60 gives every workout of a schema its session, '
      'also one whose session the coach threw away and made again', () async {
    final path = '${dir.path}/v60.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    await fresh.close();

    String routine(String id, String name, {String? plan}) =>
        'INSERT INTO routines (id, name, sort_order, created_at, updated_at, '
        "plan_id) VALUES ('$id', '$name', 0, 1000, 1000, "
        "${plan == null ? 'NULL' : "'$plan'"})";
    String workout(String id, String? routine, String name, int at) =>
        'INSERT INTO workouts (id, routine_id, name, started_at, ended_at) '
        "VALUES ('$id', ${routine == null ? 'NULL' : "'$routine'"}, "
        "'$name', $at, ${at + 1000})";

    final raw = sqlite3.open(path)
      ..execute('ALTER TABLE workouts DROP COLUMN plan_session_id')
      ..execute(
        "INSERT INTO training_plans (id, name, goal, split, days, progression, "
        "weeks, status, start_day, created_at, updated_at) VALUES ('p-1', "
        "'Kracht', 'Sterker', 'ppl', 0, 'app', 4, 'running', 1000, 1, 1)",
      )
      ..execute(routine('r-pull', 'Pull', plan: 'p-1'))
      // Made again, after the coach threw the first Push away: what was
      // done in that one points nowhere.
      ..execute(routine('r-push', 'Push', plan: 'p-1'))
      ..execute(routine('r-own', 'Thuis'))
      ..execute(workout('w-pull', 'r-pull', 'Pull', 5000))
      ..execute(workout('w-push', null, 'push', 4000))
      ..execute(workout('w-own', 'r-own', 'Thuis', 6000))
      // Before the schema began, and one of no routine at all.
      ..execute(workout('w-before', null, 'Push', 500))
      ..execute(workout('w-loose', null, 'Losse workout', 7000))
      ..execute('DROP TABLE coach_requests')
      ..execute('ALTER TABLE app_settings DROP COLUMN lock_during_workout')
      ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
      ..execute('DROP TABLE food_meal_items')
      ..execute('DROP TABLE food_meals')
      ..execute('DROP TABLE water_days')
      ..execute('DROP TABLE nutrition_health_queue')
      ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
      ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
      ..execute(
        'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
      )
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity')
      ..execute('DROP TABLE food_entries')
      ..execute('DROP TABLE foods')
      ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
      ..execute('DROP TABLE supplement_intakes')
      ..execute('DROP TABLE supplement_moments')
      ..execute('DROP TABLE supplements')
      ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
      ..execute('PRAGMA user_version = 60');
    raw.close();

    final db = AppDatabase(NativeDatabase(File(path)));
    final sessions = {
      for (final row in await db.select(db.workoutsTable).get())
        row.id: row.planSessionId,
    };
    expect(sessions, {
      'w-pull': 'r-pull',
      'w-push': 'r-push',
      'w-own': null,
      'w-before': null,
      'w-loose': null,
    });
    expect(
      await db.plansDao.doneBetween(
        ['r-push', 'r-pull'],
        DateTime.fromMillisecondsSinceEpoch(1000),
        DateTime.fromMillisecondsSinceEpoch(10000),
      ),
      {'r-push', 'r-pull'},
    );
    await db.close();
  });

  test('a database from v61 gets its estimated maxes without the ones from '
      'more than 12 reps, and every other record as it was', () async {
    final path = '${dir.path}/v61.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    await fresh.close();

    final raw = sqlite3.open(path)
      ..execute(
        "INSERT INTO exercises (id, name, primary_muscle, category, "
        "created_at) VALUES ('ex-1', 'Squat', 'quadriceps', 'barbell', 1)",
      )
      ..execute(
        "INSERT INTO workouts (id, name, started_at, ended_at) "
        "VALUES ('w-1', 'Benen', 1000, 2000)",
      )
      ..execute(
        "INSERT INTO workout_exercises (id, workout_id, exercise_id, "
        "sort_order) VALUES ('we-1', 'w-1', 'ex-1', 0)",
      );
    for (final (id, weight, reps) in [('s-1', 100.0, 3), ('s-2', 60.0, 30)]) {
      raw.execute(
        "INSERT INTO workout_sets (id, workout_exercise_id, sort_order, "
        "weight_kg, reps, is_completed, completed_at) "
        "VALUES ('$id', 'we-1', 0, $weight, $reps, 1, 1500)",
      );
    }
    // What 1.70 wrote: the thirty reps as the heaviest estimate, and a rep
    // record from them that stays one.
    raw
      ..execute(
        "INSERT INTO personal_records (id, exercise_id, record_type, value, "
        "workout_set_id, achieved_at) "
        "VALUES ('pr-1', 'ex-1', 'est_1rm', 120.0, 's-2', 1500)",
      )
      ..execute(
        "INSERT INTO personal_records (id, exercise_id, record_type, value, "
        "workout_set_id, achieved_at) "
        "VALUES ('pr-2', 'ex-1', 'max_reps', 30.0, 's-2', 1500)",
      )
      ..execute('DROP TABLE coach_requests')
      ..execute('ALTER TABLE app_settings DROP COLUMN lock_during_workout')
      ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
      ..execute('DROP TABLE food_meal_items')
      ..execute('DROP TABLE food_meals')
      ..execute('DROP TABLE water_days')
      ..execute('DROP TABLE nutrition_health_queue')
      ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
      ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
      ..execute(
        'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
      )
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity')
      ..execute('DROP TABLE food_entries')
      ..execute('DROP TABLE foods')
      ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
      ..execute('DROP TABLE supplement_intakes')
      ..execute('DROP TABLE supplement_moments')
      ..execute('DROP TABLE supplements')
      ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
      ..execute('PRAGMA user_version = 61')
      ..close();

    final db = AppDatabase(NativeDatabase(File(path)));
    final bests = await db.recordsDao.currentBests('ex-1');
    expect(bests[PrType.est1rm], closeTo(110, 0.01));
    final reps = await db
        .customSelect("SELECT id FROM personal_records WHERE id = 'pr-2'")
        .get();
    expect(reps, hasLength(1), reason: 'the other records stay as they were');
    await db.close();
  });

  test('a database from v62 gets an empty count of requests for the day '
      'limit, and counts', () async {
    final path = '${dir.path}/v62.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    await fresh.close();

    sqlite3.open(path)
      ..execute('DROP TABLE coach_requests')
      ..execute('ALTER TABLE app_settings DROP COLUMN lock_during_workout')
      ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
      ..execute('DROP TABLE food_meal_items')
      ..execute('DROP TABLE food_meals')
      ..execute('DROP TABLE water_days')
      ..execute('DROP TABLE nutrition_health_queue')
      ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
      ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
      ..execute(
        'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
      )
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity')
      ..execute('DROP TABLE food_entries')
      ..execute('DROP TABLE foods')
      ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
      ..execute('DROP TABLE supplement_intakes')
      ..execute('DROP TABLE supplement_moments')
      ..execute('DROP TABLE supplements')
      ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
      ..execute('PRAGMA user_version = 62')
      ..close();

    final db = AppDatabase(NativeDatabase(File(path)));
    final since = DateTime(2026, 11, 10);
    expect((await db.chatDao.usageSince(since)).requests, 0);
    await db.chatDao.noteRequest(since.add(const Duration(hours: 1)));
    expect((await db.chatDao.usageSince(since)).requests, 1);
    await db.close();
  });

  test(
    'a database from a later version is refused, and left as it is',
    () async {
      final path = '${dir.path}/later.db';
      final fresh = AppDatabase(NativeDatabase(File(path)));
      await fresh.settingsDao.ensureInitialized();
      await fresh.close();
      final later = AppDatabase.currentSchemaVersion + 1;
      sqlite3.open(path)
        ..execute('PRAGMA user_version = $later')
        ..close();

      final db = AppDatabase(NativeDatabase(File(path)));
      await expectLater(
        db.settingsDao.ensureInitialized(),
        throwsA(isA<NewerDatabaseException>()),
      );
      await db.close();

      // drift stamped it with this version afterwards, and the next update
      // ran the later steps again on top of themselves (DECISIONS 242).
      final raw = sqlite3.open(path);
      expect(raw.select('PRAGMA user_version').first.values.first, later);
      raw.close();
    },
  );

  test('a reference that was already broken does not stop a migration, and '
      'is left alone', () async {
    final path = '${dir.path}/orphan.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    await fresh.close();

    // A set whose exercise row is gone, from before: foreign keys are off
    // in a raw connection, as they were in the step that once let it slip.
    sqlite3.open(path)
      ..execute('ALTER TABLE workouts DROP COLUMN plan_session_id')
      ..execute(
        'INSERT INTO workout_sets (id, workout_exercise_id, sort_order) '
        "VALUES ('ws-wees', 'we-weg', 0)",
      )
      ..execute('DROP TABLE coach_requests')
      ..execute('ALTER TABLE app_settings DROP COLUMN lock_during_workout')
      ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
      ..execute('DROP TABLE food_meal_items')
      ..execute('DROP TABLE food_meals')
      ..execute('DROP TABLE water_days')
      ..execute('DROP TABLE nutrition_health_queue')
      ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
      ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
      ..execute(
        'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
      )
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity')
      ..execute('DROP TABLE food_entries')
      ..execute('DROP TABLE foods')
      ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
      ..execute('DROP TABLE supplement_intakes')
      ..execute('DROP TABLE supplement_moments')
      ..execute('DROP TABLE supplements')
      ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
      ..execute('PRAGMA user_version = 60')
      ..close();

    final db = AppDatabase(NativeDatabase(File(path)));
    await db.settingsDao.ensureInitialized();
    final kept = await db
        .customSelect("SELECT id FROM workout_sets WHERE id = 'ws-wees'")
        .get();
    expect(kept, hasLength(1));
    await db.close();
    final raw = sqlite3.open(path);
    expect(
      raw.select('PRAGMA user_version').first.values.first,
      AppDatabase.currentSchemaVersion,
    );
    raw.close();
  });

  test('only references a migration adds count against it', () {
    expect(
      addedBrokenReferences(
        before: {'workout_sets -> workout_exercises': 2},
        after: {'workout_sets -> workout_exercises': 2},
      ),
      isEmpty,
    );
    expect(
      addedBrokenReferences(
        before: {'workout_sets -> workout_exercises': 2},
        after: {
          'workout_sets -> workout_exercises': 3,
          'workouts -> routines': 1,
        },
      ),
      {'workout_sets -> workout_exercises': 1, 'workouts -> routines': 1},
    );
  });

  test('a database from v53 gets no schemas, and no routine is a '
      'session of one', () async {
    final path = '${dir.path}/v53.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    await fresh.chatDao.createThread('t-1', 'Een schema voor mij?');
    await fresh.close();

    final raw = sqlite3.open(path)
      ..execute(
        "INSERT INTO routines (id, name, sort_order, created_at, updated_at) "
        "VALUES ('r-1', 'Push', 0, 1000, 1000)",
      )
      ..execute('DROP TABLE training_plans')
      ..execute('ALTER TABLE routines DROP COLUMN plan_id')
      ..execute('ALTER TABLE routines DROP COLUMN plan_weekday')
      ..execute('ALTER TABLE routines DROP COLUMN plan_focus')
      ..execute('ALTER TABLE routines DROP COLUMN plan_state')
      ..execute('ALTER TABLE workouts DROP COLUMN is_light')
      ..execute('ALTER TABLE chat_threads DROP COLUMN plan_id')
      ..execute('ALTER TABLE chat_threads DROP COLUMN folder_id')
      ..execute('ALTER TABLE chat_threads DROP COLUMN pinned')
      ..execute('ALTER TABLE workouts DROP COLUMN plan_session_id')
      ..execute('DROP TABLE coach_requests')
      ..execute('ALTER TABLE app_settings DROP COLUMN lock_during_workout')
      ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
      ..execute('DROP TABLE food_meal_items')
      ..execute('DROP TABLE food_meals')
      ..execute('DROP TABLE water_days')
      ..execute('DROP TABLE nutrition_health_queue')
      ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
      ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
      ..execute(
        'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
      )
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity')
      ..execute('DROP TABLE food_entries')
      ..execute('DROP TABLE foods')
      ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
      ..execute('DROP TABLE supplement_intakes')
      ..execute('DROP TABLE supplement_moments')
      ..execute('DROP TABLE supplements')
      ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
      ..execute('PRAGMA user_version = 53');
    raw.close();

    final db = AppDatabase(NativeDatabase(File(path)));
    expect(await db.plansDao.running(), isNull);
    final routine = (await db.routinesDao.getRoutine('r-1'))!;
    expect(routine.planId, isNull);
    expect(routine.planWeekday, isNull);
    expect((await db.chatDao.newestThread())!.planId, isNull);
    await db.close();
  });

  test(
    'a database from v51 keeps its conversations, none of a workout',
    () async {
      final path = '${dir.path}/v51.db';
      final fresh = AppDatabase(NativeDatabase(File(path)));
      await fresh.settingsDao.ensureInitialized();
      await fresh.chatDao.createThread('t-1', 'Hoeveel sets voor borst?');
      await fresh.close();

      final raw = sqlite3.open(path)
        ..execute('ALTER TABLE chat_threads DROP COLUMN workout_id')
        ..execute('DROP TABLE coach_notes')
        ..execute('DROP TABLE training_plans')
        ..execute('ALTER TABLE routines DROP COLUMN plan_id')
        ..execute('ALTER TABLE routines DROP COLUMN plan_weekday')
        ..execute('ALTER TABLE routines DROP COLUMN plan_focus')
        ..execute('ALTER TABLE routines DROP COLUMN plan_state')
        ..execute('ALTER TABLE workouts DROP COLUMN is_light')
        ..execute('ALTER TABLE chat_threads DROP COLUMN plan_id')
        ..execute('ALTER TABLE app_settings DROP COLUMN coach_memory')
        ..execute('ALTER TABLE chat_threads DROP COLUMN folder_id')
        ..execute('ALTER TABLE chat_threads DROP COLUMN pinned')
        ..execute('ALTER TABLE workouts DROP COLUMN plan_session_id')
        ..execute('DROP TABLE coach_requests')
        ..execute('ALTER TABLE app_settings DROP COLUMN lock_during_workout')
        ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
        ..execute('DROP TABLE food_meal_items')
        ..execute('DROP TABLE food_meals')
        ..execute('DROP TABLE water_days')
        ..execute('DROP TABLE nutrition_health_queue')
        ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
        ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
        ..execute(
          'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
        )
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
        ..execute(
          'ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity',
        )
        ..execute('DROP TABLE food_entries')
        ..execute('DROP TABLE foods')
        ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
        ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
        ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
        ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
        ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
        ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
        ..execute('DROP TABLE supplement_intakes')
        ..execute('DROP TABLE supplement_moments')
        ..execute('DROP TABLE supplements')
        ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
        ..dropPulleys()
        ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
        ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
        ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
        ..execute('PRAGMA user_version = 51');
      raw.close();

      final db = AppDatabase(NativeDatabase(File(path)));
      final thread = (await db.chatDao.newestThread())!;
      expect(thread.title, 'Hoeveel sets voor borst?');
      expect(thread.workoutId, isNull);
      await db.close();
    },
  );

  test('a database that migrated past the tables of v29, v30 and v33 gets '
      'their indexes after all', () async {
    // createTable makes a table without its indexes, so a phone that had
    // FitLog before those versions never got them. Built here by taking them
    // off a current database.
    final path = '${dir.path}/v43.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    await fresh.close();

    final raw = sqlite3.open(path)
      ..execute('DROP INDEX idx_soreness_checked_at')
      ..execute('DROP INDEX idx_sleep_woke_at')
      ..execute('DROP INDEX idx_cardio_started_at')
      ..execute('DROP TABLE week_reviews')
      ..execute('ALTER TABLE app_settings DROP COLUMN week_review_notify')
      ..execute('ALTER TABLE routine_folders DROP COLUMN is_collapsed')
      ..execute('ALTER TABLE app_settings DROP COLUMN auto_backup_folder')
      ..execute('ALTER TABLE chat_messages DROP COLUMN image_files')
      ..execute('ALTER TABLE app_settings DROP COLUMN coach_sees_health')
      ..execute('DROP TABLE deload_weeks')
      ..execute('ALTER TABLE workouts DROP COLUMN is_deload')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_sets_percent')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_weight_percent')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_reps_percent')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_drop_hard_sets')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_pr_attempts')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_days')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_start')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest_weeks')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_suggest_stalled')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_later_days')
      ..execute('ALTER TABLE app_settings DROP COLUMN deload_snoozed_until')
      ..execute('ALTER TABLE chat_threads DROP COLUMN workout_id')
      ..execute('DROP TABLE coach_notes')
      ..execute('DROP TABLE training_plans')
      ..execute('ALTER TABLE routines DROP COLUMN plan_id')
      ..execute('ALTER TABLE routines DROP COLUMN plan_weekday')
      ..execute('ALTER TABLE routines DROP COLUMN plan_focus')
      ..execute('ALTER TABLE routines DROP COLUMN plan_state')
      ..execute('ALTER TABLE workouts DROP COLUMN is_light')
      ..execute('ALTER TABLE chat_threads DROP COLUMN plan_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN coach_memory')
      ..execute('ALTER TABLE chat_threads DROP COLUMN folder_id')
      ..execute('ALTER TABLE chat_threads DROP COLUMN pinned')
      ..execute('ALTER TABLE workouts DROP COLUMN plan_session_id')
      ..execute('DROP TABLE coach_requests')
      ..execute('ALTER TABLE app_settings DROP COLUMN lock_during_workout')
      ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
      ..execute('DROP TABLE food_meal_items')
      ..execute('DROP TABLE food_meals')
      ..execute('DROP TABLE water_days')
      ..execute('DROP TABLE nutrition_health_queue')
      ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
      ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
      ..execute(
        'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
      )
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity')
      ..execute('DROP TABLE food_entries')
      ..execute('DROP TABLE foods')
      ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
      ..execute('DROP TABLE supplement_intakes')
      ..execute('DROP TABLE supplement_moments')
      ..execute('DROP TABLE supplements')
      ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
      ..execute('PRAGMA user_version = 43');
    raw.close();

    final db = AppDatabase(NativeDatabase(File(path)));
    final indexes = {
      for (final row
          in await db
              .customSelect(
                "SELECT name FROM sqlite_master WHERE type = 'index'",
              )
              .get())
        row.read<String>('name'),
    };
    expect(
      indexes,
      containsAll(<String>[
        'idx_soreness_checked_at',
        'idx_sleep_woke_at',
        'idx_cardio_started_at',
      ]),
    );
    await db.close();
  });

  test(
    'and every index a fresh database has, a migrated one has too',
    () async {
      final file = writeV1Database(dir);
      final migrated = AppDatabase(NativeDatabase(file));
      final fresh = AppDatabase(NativeDatabase.memory());

      Future<Set<String>> indexesOf(AppDatabase db) async => {
        for (final row
            in await db
                .customSelect(
                  "SELECT name FROM sqlite_master WHERE type = 'index' "
                  "AND name NOT LIKE 'sqlite_%'",
                )
                .get())
          row.read<String>('name'),
      };

      expect(await indexesOf(migrated), await indexesOf(fresh));
      await migrated.close();
      await fresh.close();
    },
  );

  test('the fixture really is a version 1 database', () {
    final file = writeV1Database(dir);
    final raw = sqlite3.open(file.path);
    expect(raw.select('PRAGMA user_version').first.values.first, 1);

    // v1 has no foreign key on workout_set_id; that is the whole point of the
    // migration under test.
    final keys = raw.select('PRAGMA foreign_key_list(personal_records)');
    expect(keys.map((row) => row['from']), isNot(contains('workout_set_id')));
    raw.close();
  });

  test('opening a v1 database migrates it to the current version', () async {
    final file = writeV1Database(dir);
    final db = AppDatabase(NativeDatabase(file));

    // Touching the database triggers the migration.
    final settings = await db.settingsDao.getSettings();
    expect(settings.id, 'singleton');
    await db.close();

    final raw = sqlite3.open(file.path);
    expect(raw.select('PRAGMA user_version').first.values.first, 79);
    raw.close();
  });

  test('no user data is lost', () async {
    final file = writeV1Database(dir);
    final db = AppDatabase(NativeDatabase(file));

    expect(await db.exercisesDao.countExercises(), 1);
    // v5 added the two frames of a user-made exercise. An exercise that
    // predates them has none, which is what null says.
    final migratedExercise = await db.exercisesDao.getById('ex-1');
    expect(migratedExercise!.startImageFile, isNull);
    expect(migratedExercise.endImageFile, isNull);
    expect(await db.exercisesDao.imageFileNames(), isEmpty);
    final migratedRoutine = (await db.routinesDao.getRoutine('r-1'))!;
    expect(migratedRoutine.name, 'Been');
    // v9 added a colour for a routine and the copy a session keeps of it.
    // Nothing that predates it has one.
    expect(migratedRoutine.colorIndex, isNull);

    final workout = await db.workoutsDao.getWorkoutDetail('w-1');
    expect(workout!.workout.name, 'Been A');
    expect(workout.exercises, hasLength(1));
    expect(workout.exercises.single.sets.single.weightKg, 100.0);
    // v6 added the session rating. A session from before it is unrated, which
    // the recovery estimate reads as neutral.
    expect(workout.workout.perceivedEffort, isNull);
    // v10 added training one arm at a time. Everything that predates it was
    // done with both hands, which is what these defaults say.
    expect(workout.exercises.single.workoutExercise.isUnilateral, isFalse);
    expect(workout.exercises.single.sets.single.side, isNull);
    // v11 added skipping a set on purpose. Nothing that predates it was
    // skipped: it was either done or simply never got to.
    expect(workout.exercises.single.sets.single.isSkipped, isFalse);
    // v12 started tracking which build of the catalogue a database holds.
    // Zero means "seeded before corrections were tracked", which is true.
    expect((await db.settingsDao.getSettings()).seedVersion, 0);
    // v13 added the mark that says the user picked an exercise's type
    // themselves. Nobody had made that choice before it existed.
    expect(migratedExercise.categoryOverridden, isFalse);
    // v14 and v16 added the star and the weekly schedule. A routine from
    // before either is unstarred and unplanned, which is what the Start tab
    // reads as "fall back to what you have done least recently" - the exact
    // behaviour this database already had.
    expect(migratedRoutine.isFavourite, isFalse);
    expect(migratedRoutine.scheduledDays, 0);

    expect(await db.recordsDao.measurements(), hasLength(1));
    final photo = (await db.recordsDao.photos()).single;
    // v18 tied a photo to a session. Null on everything that existed, which is
    // exactly true: nobody could point at one before there was a way to.
    expect(photo.workoutId, isNull);

    // Both record rows survive; only the dangling reference is cleared.
    final records = await db.recordsDao.recordsForExercise('ex-1');
    expect(records, hasLength(2));
    expect(records.firstWhere((r) => r.id == 'pr-1').workoutSetId, 'ws-1');
    expect(
      records.firstWhere((r) => r.id == 'pr-2').workoutSetId,
      isNull,
      reason: 'de verwijzing naar een verdwenen set moet leeggemaakt zijn',
    );

    // v3 and v4 add preferences; existing databases get the defaults.
    final settings = await db.settingsDao.getSettings();
    expect(settings.defaultWarmupSets, 0);
    expect(settings.prDefaultWarmupSets, 4);
    expect(settings.prDefaultExtraAttempts, 1);
    // v7 added the backup stamp. A database from before it has never been
    // backed up as far as the app knows, which is the safe reading.
    expect(settings.lastBackupAt, isNull);
    // v8 added the interrupted-pick note. Nothing was being picked while the
    // app was closed, so null is the only right answer here.
    expect(settings.pendingPickKind, isNull);
    expect(settings.pendingPickRef, isNull);
    // v17 added the arrangement of the Start tab. Null means "never changed",
    // and the default layout it stands for is the screen this database was
    // already showing.
    expect(settings.homeLayout, isNull);

    // v20 added categories of your own. The exercise that was already there
    // has none, which is what null says: it simply is its category.
    expect(migratedExercise.customCategory, isNull);
    // v26: een tekening bij een oefening is iets nieuws, dus niets is er een.
    expect(migratedExercise.imagesGenerated, isFalse);
    // v32: sterren op oefeningen. Nog geen enkele: er was geen plek voor.
    expect(migratedExercise.isFavourite, isFalse);
    expect(settings.imageApiKey, isNull);
    // v27: er is nu keuze uit twee tekenaars. Niets gekozen betekent Hugging
    // Face, de enige die er was, en er is geen account bij.
    expect(settings.imageProvider, isNull);
    // v28: materiaal mee tekenen is aan zolang niemand iets koos, want dat is
    // wat elke tekening tot nu toe probeerde.
    expect(settings.imageEquipment, isNull);
    // v29: hoe een spier voelde. Niemand werd het eerder gevraagd, dus er is
    // nog niets gezegd - en de tabel bestaat, zodat er wel iets kan.
    expect(await db.select(db.sorenessChecksTable).get(), isEmpty);
    // v30: nachten, en de fasen staan uit tot iemand ze wil invullen.
    expect(await db.select(db.sleepEntriesTable).get(), isEmpty);
    expect(settings.trackSleepStages, isFalse);
    // v31: glazen per dag, en de vraag ernaar staat uit.
    expect(await db.select(db.drinkDaysTable).get(), isEmpty);
    expect(settings.trackAlcohol, isFalse);
    // v33: Health Connect. Niet verbonden, niets opgehaald, en wat er al
    // stond heb je zelf ingevuld.
    expect(settings.healthConnectEnabled, isFalse);
    expect(settings.healthConnectSyncedAt, isNull);
    expect(
      (await db.select(db.bodyMeasurementsTable).get()).single.source,
      isNull,
    );
    expect(await db.select(db.dailyVitalsTable).get(), isEmpty);
    expect(await db.select(db.cardioSessionsTable).get(), isEmpty);
    // v34: trainingen terugschrijven staat uit, en er is nog niets
    // geschreven.
    expect(settings.healthConnectWriteWorkouts, isFalse);
    expect(workout.workout.healthConnectId, isNull);
    // v35: ochtendrapporten. Nog geen enkel, en de tabel bestaat.
    expect(await db.select(db.morningReportsTable).get(), isEmpty);
    // v36: ze vanzelf maken staat uit, en het uur is zeven uur.
    expect(settings.morningReportEnabled, isFalse);
    expect(settings.morningReportMinutes, 420);
    // v37: hartslag bij een training. Die had nog geen enkele.
    expect(workout.workout.avgHeartRate, isNull);
    expect(workout.workout.maxHeartRate, isNull);
    expect(settings.imageAccountId, isNull);
    expect(
      DrawingService.fromWire(settings.imageProvider),
      DrawingService.huggingFace,
    );
    expect(migratedExercise.categoryLabel, ExerciseCategory.barbell.label);
    expect(await db.exercisesDao.customCategories(), isEmpty);

    // v21 added the coach. Switched off is the only state a database that
    // predates it can be in: no key, and nothing said.
    expect(settings.anthropicApiKey, isNull);
    expect(settings.chatModel, isNull);
    // v22: null means "work the service out from the key", which is what the
    // app did before the column existed.
    expect(settings.chatProvider, isNull);
    // v23: a photo with a question; v49: up to four, as a list next to it. A
    // conversation that predates it has none, and a database migrating from
    // before the chat existed gets the columns with the table rather than
    // after it.
    final chatColumns = await db
        .customSelect("SELECT name FROM pragma_table_info('chat_messages')")
        .get();
    expect(
      chatColumns.map((row) => row.read<String>('name')),
      allOf(contains('image_file'), contains('image_files')),
    );
    // v24: how many calls an answer took, and a daily budget of your own.
    expect(
      chatColumns.map((row) => row.read<String>('name')),
      contains('requests'),
    );
    expect(settings.coachDailyLimit, isNull);
    // v50: Health Connect data for the coach, off.
    expect(settings.coachSeesHealth, isFalse);
    // v51: deloads, with proposals on and the plan a new install has.
    expect(settings.deloadSuggest, isTrue);
    expect(settings.deloadSetsPercent, 50);
    expect(settings.deloadWeightPercent, 10);
    expect(settings.deloadDays, 7);
    expect(await db.deloadDao.all(), isEmpty);
    // v25: wat de coach aanbiedt toe te voegen, tot je erop tikt.
    expect(
      chatColumns.map((row) => row.read<String>('name')),
      contains('proposals'),
    );
    expect(await db.chatDao.countThreads(), 0);

    // v4 also adds the PR columns; the existing exercise is an ordinary one.
    final migrated = await db.workoutsDao.getWorkoutDetail('w-1');
    expect(migrated!.exercises.single.workoutExercise.isPrAttempt, isFalse);
    expect(migrated.exercises.single.workoutExercise.prTargetWeightKg, isNull);

    await db.close();
  });

  test('after migrating, deleting a set clears the record reference', () async {
    final file = writeV1Database(dir);
    final db = AppDatabase(NativeDatabase(file));
    await db.settingsDao.getSettings();

    await db.workoutsDao.deleteSet('ws-1');

    final records = await db.recordsDao.recordsForExercise('ex-1');
    final healthy = records.firstWhere((r) => r.id == 'pr-1');
    expect(
      healthy.workoutSetId,
      isNull,
      reason: 'ON DELETE SET NULL moet nu actief zijn',
    );

    await db.close();
  });

  test('the migration leaves the schema consistent', () async {
    final file = writeV1Database(dir);
    final db = AppDatabase(NativeDatabase(file));
    await db.settingsDao.getSettings();

    final broken = await db.customSelect('PRAGMA foreign_key_check').get();
    expect(broken, isEmpty);

    final enabled = await db.customSelect('PRAGMA foreign_keys').getSingle();
    expect(enabled.data.values.first, 1);

    await db.close();
  });

  test('a fresh database is created at the current version', () async {
    final db = AppDatabase(NativeDatabase.memory());
    await db.settingsDao.ensureInitialized();
    expect(db.schemaVersion, 79);

    final keys = await db
        .customSelect('PRAGMA foreign_key_list(personal_records)')
        .get();
    final onSet = keys.firstWhere(
      (row) => row.read<String>('from') == 'workout_set_id',
    );
    expect(onSet.read<String>('on_delete'), 'SET NULL');

    await db.close();
  });

  test('a database from v63 keeps its lock time, and does not lock during '
      'a workout (DECISIONS 279)', () async {
    final path = '${dir.path}/v63.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    await fresh.settingsDao.updateSettings(
      const AppSettingsTableCompanion(autoLockSeconds: Value(300)),
    );
    await fresh.close();
    sqlite3.open(path)
      ..execute('ALTER TABLE app_settings DROP COLUMN lock_during_workout')
      ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
      ..execute('DROP TABLE food_meal_items')
      ..execute('DROP TABLE food_meals')
      ..execute('DROP TABLE water_days')
      ..execute('DROP TABLE nutrition_health_queue')
      ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
      ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
      ..execute(
        'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
      )
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity')
      ..execute('DROP TABLE food_entries')
      ..execute('DROP TABLE foods')
      ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
      ..execute('DROP TABLE supplement_intakes')
      ..execute('DROP TABLE supplement_moments')
      ..execute('DROP TABLE supplements')
      ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
      ..execute('PRAGMA user_version = 63')
      ..close();

    final db = AppDatabase(NativeDatabase(File(path)));
    final settings = await db.settingsDao.ensureInitialized();
    expect(settings.autoLockSeconds, 300);
    expect(settings.lockDuringWorkout, isFalse);
    await db.close();
  });

  test('a database from v64 counts its sets without the warm-ups '
      '(DECISIONS 284)', () async {
    final path = '${dir.path}/v64.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    await fresh.close();
    sqlite3.open(path)
      ..execute(
        "INSERT INTO exercises (id, name, primary_muscle, category, "
        "created_at) VALUES ('ex-1', 'Squat', 'quadriceps', 'barbell', 0)",
      )
      ..execute(
        "INSERT INTO workouts (id, name, started_at, ended_at, "
        "total_volume_kg, total_sets) VALUES ('w-1', 'Been', 5000, 9000, "
        "1000.0, 3)",
      )
      ..execute(
        "INSERT INTO workout_exercises (id, workout_id, exercise_id, "
        "sort_order, rest_seconds) VALUES ('we-1', 'w-1', 'ex-1', 0, 90)",
      )
      ..execute(
        "INSERT INTO workout_sets (id, workout_exercise_id, sort_order, "
        "set_type, weight_kg, reps, is_completed) VALUES "
        "('ws-0', 'we-1', 0, 'warmup', 60.0, 5, 1), "
        "('ws-1', 'we-1', 1, 'normal', 100.0, 5, 1), "
        "('ws-2', 'we-1', 2, 'normal', 100.0, 5, 1), "
        "('ws-3', 'we-1', 3, 'normal', 100.0, 5, 0)",
      )
      ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
      ..execute('DROP TABLE food_meal_items')
      ..execute('DROP TABLE food_meals')
      ..execute('DROP TABLE water_days')
      ..execute('DROP TABLE nutrition_health_queue')
      ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
      ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
      ..execute(
        'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
      )
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity')
      ..execute('DROP TABLE food_entries')
      ..execute('DROP TABLE foods')
      ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
      ..execute('DROP TABLE supplement_intakes')
      ..execute('DROP TABLE supplement_moments')
      ..execute('DROP TABLE supplements')
      ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
      ..execute('PRAGMA user_version = 64')
      ..close();

    final db = AppDatabase(NativeDatabase(File(path)));
    await db.settingsDao.ensureInitialized();
    final workout = (await db.workoutsDao.getWorkoutDetail('w-1'))!.workout;
    expect(workout.totalSets, 2);
    expect(workout.totalVolumeKg, 1000, reason: 'the rest as it was');
    expect(
      (await db.workoutsDao.getWorkoutDetail('w-1'))!.exercises.single.sets,
      hasLength(4),
    );
    await db.close();
  });

  test('a database from v65 keeps text at 1.4 until you allow more '
      '(DECISIONS 307)', () async {
    final path = '${dir.path}/v65.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    await fresh.settingsDao.updateSettings(
      const AppSettingsTableCompanion(themeMode: Value('light')),
    );
    await fresh.close();
    sqlite3.open(path)
      ..execute('ALTER TABLE app_settings DROP COLUMN large_text')
      ..execute('DROP TABLE food_meal_items')
      ..execute('DROP TABLE food_meals')
      ..execute('DROP TABLE water_days')
      ..execute('DROP TABLE nutrition_health_queue')
      ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
      ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
      ..execute(
        'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
      )
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity')
      ..execute('DROP TABLE food_entries')
      ..execute('DROP TABLE foods')
      ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
      ..execute('DROP TABLE supplement_intakes')
      ..execute('DROP TABLE supplement_moments')
      ..execute('DROP TABLE supplements')
      ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
      ..execute('PRAGMA user_version = 65')
      ..close();

    final db = AppDatabase(NativeDatabase(File(path)));
    final settings = await db.settingsDao.ensureInitialized();
    expect(settings.largeText, isFalse);
    expect(settings.themeMode, 'light', reason: 'the rest as it was');
    await db.close();
  });

  test('a database from v66 gets supplements: none yet, their reminders on '
      '(DECISIONS 314)', () async {
    final path = '${dir.path}/v66.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    await fresh.close();
    sqlite3.open(path)
      ..execute('DROP TABLE food_meal_items')
      ..execute('DROP TABLE food_meals')
      ..execute('DROP TABLE water_days')
      ..execute('DROP TABLE nutrition_health_queue')
      ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
      ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
      ..execute(
        'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
      )
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity')
      ..execute('DROP TABLE food_entries')
      ..execute('DROP TABLE foods')
      ..execute('ALTER TABLE app_settings DROP COLUMN track_nutrition')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_online')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_photo_ok')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_home_offered')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_kcal')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_protein')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_carbs')
      ..execute('ALTER TABLE app_settings DROP COLUMN target_fat')
      ..execute('DROP TABLE supplement_intakes')
      ..execute('DROP TABLE supplement_moments')
      ..execute('DROP TABLE supplements')
      ..execute('ALTER TABLE app_settings DROP COLUMN supplement_reminders')
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
      ..execute('PRAGMA user_version = 66')
      ..close();

    final db = AppDatabase(NativeDatabase(File(path)));
    final settings = await db.settingsDao.ensureInitialized();
    expect(settings.supplementReminders, isTrue);
    expect(await db.supplementsDao.supplements(), isEmpty);
    final id = await db.supplementsDao.save(
      name: 'Creatine',
      unit: 'g',
      withFood: 'any',
      moments: const [
        SupplementMomentDraft(kind: 'time', minuteOfDay: 480, amount: 5),
      ],
    );
    expect((await db.supplementsDao.byId(id))!.name, 'Creatine');
    await db.close();
  });

  test('a database from v67 gets nutrition: all of it off, no targets, and '
      'what it had untouched (DECISIONS 320, 321)', () async {
    final path = '${dir.path}/v67.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    await fresh.supplementsDao.save(
      name: 'Creatine',
      unit: 'g',
      withFood: 'any',
      moments: const [
        SupplementMomentDraft(kind: 'time', minuteOfDay: 480, amount: 5),
      ],
    );
    await fresh.close();
    final raw = sqlite3.open(path)
      ..execute('DROP TABLE food_meal_items')
      ..execute('DROP TABLE food_meals')
      ..execute('DROP TABLE water_days')
      ..execute('DROP TABLE nutrition_health_queue')
      ..execute('ALTER TABLE food_entries DROP COLUMN health_id')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_adapt_week')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_train_extra')
      ..execute('ALTER TABLE app_settings DROP COLUMN water_target_ml')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_reminder')
      ..execute(
        'ALTER TABLE app_settings DROP COLUMN nutrition_reminder_minute',
      )
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_health_write')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_safe')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_intake_done')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_goal')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_training')
      ..execute('ALTER TABLE app_settings DROP COLUMN nutrition_daily_activity')
      ..execute('DROP TABLE food_entries')
      ..execute('DROP TABLE foods');
    for (final column in [
      'track_nutrition',
      'nutrition_online',
      'nutrition_photo_ok',
      'nutrition_home_offered',
      'target_kcal',
      'target_protein',
      'target_carbs',
      'target_fat',
    ]) {
      raw.execute('ALTER TABLE app_settings DROP COLUMN $column');
    }
    raw
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
      ..execute('PRAGMA user_version = 67')
      ..close();

    final db = AppDatabase(NativeDatabase(File(path)));
    final settings = await db.settingsDao.ensureInitialized();
    expect(settings.trackNutrition, isFalse);
    expect(settings.nutritionOnline, isFalse);
    expect(settings.nutritionPhotoOk, isFalse);
    expect(settings.nutritionHomeOffered, isFalse);
    expect(settings.targetKcal, isNull);
    expect(settings.targetProtein, isNull);
    expect(settings.targetCarbs, isNull);
    expect(settings.targetFat, isNull);
    expect(
      (await db.supplementsDao.supplements()).single.name,
      'Creatine',
      reason: 'what was there stays',
    );

    // The index a migration has to make itself.
    final indexes = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index' "
          "AND tbl_name = 'food_entries'",
        )
        .get();
    expect(
      indexes.map((r) => r.read<String>('name')),
      contains('idx_food_entries_day'),
    );

    // A food gone leaves what you ate from it.
    final foodId = await db.nutritionDao.saveFood(
      const FoodDraft(name: 'Kwark', kcal100g: 60, protein100g: 10),
    );
    final food = (await db.nutritionDao.foodById(foodId))!;
    final entry = await db.nutritionDao.logFood(
      food: food,
      grams: 250,
      day: 20261205,
      meal: Meal.breakfast,
    );
    await db.customStatement("DELETE FROM foods WHERE id = '$foodId'");
    final kept = (await db.nutritionDao.entryById(entry))!;
    expect(kept.foodId, isNull);
    expect(kept.kcal, 150);
    expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
    await db.close();
  });

  test('a database from v68 gets the intake of Voeding: not done, nothing '
      'told, and its targets kept (DECISIONS 327)', () async {
    final path = '${dir.path}/v68.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    await fresh.settingsDao.updateSettings(
      const AppSettingsTableCompanion(
        trackNutrition: Value(true),
        targetKcal: Value(2400),
      ),
    );
    await fresh.close();
    final raw = sqlite3.open(path);
    dropV70(raw);
    for (final column in [
      'nutrition_intake_done',
      'nutrition_goal',
      'nutrition_training',
      'nutrition_daily_activity',
    ]) {
      raw.execute('ALTER TABLE app_settings DROP COLUMN $column');
    }
    raw
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
      ..execute('PRAGMA user_version = 68')
      ..close();

    final db = AppDatabase(NativeDatabase(File(path)));
    final settings = await db.settingsDao.ensureInitialized();
    expect(settings.nutritionIntakeDone, isFalse);
    expect(settings.nutritionGoal, isNull);
    expect(settings.nutritionTraining, isNull);
    expect(settings.nutritionDailyActivity, isNull);
    expect(settings.targetKcal, 2400, reason: 'what was there stays');
    expect(settings.trackNutrition, isTrue);
    await db.close();
  });

  test(
    'a database from v69 gets meals, water and the settings of part '
    'three: none, all off, and what it had untouched (DECISIONS 330)',
    () async {
      final path = '${dir.path}/v69.db';
      final fresh = AppDatabase(NativeDatabase(File(path)));
      await fresh.settingsDao.ensureInitialized();
      await fresh.settingsDao.updateSettings(
        const AppSettingsTableCompanion(
          trackNutrition: Value(true),
          targetKcal: Value(2400),
        ),
      );
      await fresh.nutritionDao.logEntries(
        const [EntryDraft(name: 'Banaan', macros: Macros(kcal: 90))],
        day: 20261206,
        meal: Meal.snack,
        source: EntrySource.quick,
      );
      await fresh.close();
      final raw = sqlite3.open(path);
      dropV70(raw);
      raw
        ..dropPulleys()
        ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
        ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
        ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed')
        ..execute('PRAGMA user_version = 69')
        ..close();

      final db = AppDatabase(NativeDatabase(File(path)));
      final settings = await db.settingsDao.ensureInitialized();
      expect(settings.nutritionTrainExtra, 0);
      expect(settings.waterTargetMl, isNull);
      expect(settings.nutritionReminder, isFalse);
      expect(settings.nutritionReminderMinute, 1260);
      expect(settings.nutritionHealthWrite, isFalse);
      expect(settings.nutritionAdaptWeek, isNull);
      expect(settings.targetKcal, 2400);
      final entry = (await db.nutritionDao.entries(
        from: 20261206,
        to: 20261206,
      )).single;
      expect(entry.healthId, isNull);
      expect(entry.name, 'Banaan');
      expect(settings.nutritionIntakeSafe, isFalse);
      for (final table in [
        'food_meals',
        'food_meal_items',
        'water_days',
        'nutrition_health_queue',
      ]) {
        expect(
          await db.customSelect('SELECT * FROM $table').get(),
          isEmpty,
          reason: table,
        );
      }
      expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
      await db.close();
    },
  );

  test('a database from v70 gets its attempts pointed out, and one marked as '
      'failed stops being a record (DECISIONS 365)', () async {
    final path = '${dir.path}/v70.db';
    final fresh = AppDatabase(NativeDatabase(File(path)));
    await fresh.settingsDao.ensureInitialized();
    await fresh.close();
    final raw = sqlite3.open(path)
      ..dropPulleys()
      ..execute('ALTER TABLE exercises DROP COLUMN goal_kg')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_attempt')
      ..execute('ALTER TABLE workout_sets DROP COLUMN is_missed');
    for (final id in ['bench', 'squat', 'row']) {
      raw.execute(
        'INSERT INTO exercises (id, name, primary_muscle, category, '
        "created_at) VALUES ('$id', '$id', 'borst', 'barbell', 0)",
      );
    }
    void workout(String id, int at, double volume, int sets) => raw.execute(
      'INSERT INTO workouts (id, name, started_at, ended_at, '
      "duration_seconds, total_volume_kg, total_sets) VALUES ('$id', '$id', "
      '$at, ${at + 3600000}, 3600, $volume, $sets)',
    );
    void exercise(String id, String workout, String of, [String? result]) =>
        raw.execute(
          'INSERT INTO workout_exercises (id, workout_id, exercise_id, '
          'sort_order, rest_seconds, is_pr_attempt, pr_target_weight_kg, '
          "pr_result) VALUES ('$id', '$workout', '$of', 0, 90, "
          "${result == null ? "0, NULL, NULL" : "1, 102.5, '$result'"})",
        );
    void set(
      String id,
      String exercise,
      int order,
      double kg,
      int reps, {
      String type = 'normal',
    }) => raw.execute(
      'INSERT INTO workout_sets (id, workout_exercise_id, sort_order, '
      'set_type, weight_kg, reps, is_completed) VALUES '
      "('$id', '$exercise', $order, '$type', $kg, $reps, 1)",
    );

    workout('eerder', 1000000, 100, 1);
    exercise('we-eerder', 'eerder', 'bench');
    set('honderd', 'we-eerder', 0, 100, 1);

    // Ticked off because it was done, then marked as failed; and a set for
    // reps after it, in the only place there was.
    workout('gemist', 9000000, 742.5, 2);
    exercise('we-gemist', 'gemist', 'bench', 'failed');
    set('warm', 'we-gemist', 0, 90, 1, type: 'warmup');
    set('poging', 'we-gemist', 1, 102.5, 1);
    set('reps', 'we-gemist', 2, 80, 8);

    workout('gelukt', 9100000, 502.5, 2);
    exercise('we-gelukt', 'gelukt', 'squat', 'success');
    set('goed', 'we-gelukt', 0, 102.5, 1);
    set('goed-reps', 'we-gelukt', 1, 80, 5);

    // The miss itself was never kept: what is left is the lighter single
    // offered after it, and that one went up.
    workout('lichter', 9200000, 97.5, 1);
    exercise('we-lichter', 'lichter', 'row', 'failed');
    set('single', 'we-lichter', 0, 97.5, 1);

    raw
      ..execute(
        'INSERT INTO personal_records (id, exercise_id, record_type, value, '
        "achieved_at, workout_set_id) VALUES ('pr', 'bench', 'max_weight', "
        "102.5, 9000000, 'poging')",
      )
      ..execute('PRAGMA user_version = 70')
      ..close();

    final db = AppDatabase(NativeDatabase(File(path)));
    await db.settingsDao.ensureInitialized();
    Future<WorkoutSetRow> row(String id) async =>
        (await db.workoutsDao.getSet(id))!;

    final missed = await row('poging');
    expect(missed.isAttempt, isTrue);
    expect(missed.isMissed, isTrue);
    expect(missed.isCompleted, isFalse);
    expect((await row('warm')).isAttempt, isFalse);
    final reps = await row('reps');
    expect(reps.isAttempt, isFalse);
    expect(reps.isCompleted, isTrue);

    final after = (await db.workoutsDao.getWorkoutDetail('gemist'))!.workout;
    expect(after.totalVolumeKg, 640);
    expect(after.totalSets, 1);
    final bests = await db.recordsDao.currentBests('bench');
    expect(bests[PrType.maxWeight], 100, reason: 'the record of before');

    final made = await row('goed');
    expect(made.isAttempt, isTrue);
    expect(made.isCompleted, isTrue);
    expect((await row('goed-reps')).isAttempt, isFalse);
    expect(
      (await db.workoutsDao.getWorkoutDetail('gelukt'))!.workout.totalVolumeKg,
      502.5,
    );

    final lighter = await row('single');
    expect(lighter.isCompleted, isTrue);
    expect(lighter.isMissed, isFalse);

    expect((await row('honderd')).isAttempt, isFalse);

    // v73: no pulley anywhere, and every weight as it was (DECISIONS 372).
    final before = await db.workoutsDao.getWorkoutDetail('eerder');
    expect(before!.exercises.single.workoutExercise.pulley, 1);
    expect(before.exercises.single.exercise.pulley, isNull);
    expect((await row('honderd')).weightKg, 100);
    final settings = await db.settingsDao.getSettings();
    expect(
      (
        settings.defaultPulley,
        settings.pulleyOnCables,
        settings.pulleyOnMachines,
      ),
      (1, true, false),
    );

    // v79: where you came from is not known, and no tour is running
    // (DECISIONS 406).
    expect(settings.newsVersion, isNull);
    expect(settings.newsBefore, isNull);
    expect(settings.newsSeen, isEmpty);
    expect(settings.tourRunning, isFalse);

    // v78: no night from the phone until it is switched on (DECISIONS 405).
    expect(settings.phoneSleepEnabled, isFalse);
    expect(settings.phoneSleepUntil, isNull);

    // v77: no machines for cardio, and nothing done on one (DECISIONS 384).
    expect(await db.cardioDao.machines(removed: true), isEmpty);
    expect(await db.cardioDao.sessions(), isEmpty);
    expect(await db.cardioDao.runningRow(), isNull);

    // v76: nothing chosen, nothing on purpose (DECISIONS 375).
    expect(await db.stallDao.all(), isEmpty);
    expect(await db.stallDao.muted(), isEmpty);
    expect(before.exercises.single.workoutExercise.stallStep, isNull);

    // v75: no year overview opened yet (DECISIONS 374).
    expect(settings.yearSeen, isNull);

    // v74: no machines, and nothing that points at one (DECISIONS 373).
    expect(await db.select(db.exerciseMachinesTable).get(), isEmpty);
    expect(before.exercises.single.machine, isNull);
    expect(before.exercises.single.exercise.machineId, isNull);
    final own = await db.machinesDao.add('bench', name: 'Achteraan');
    expect(await db.machinesDao.machinesOf('bench'), [own]);
    expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
    await db.close();
  });
}

/// What schema 73 added, taken out again.
extension on Database {
  /// What schema 74 added: machines per exercise.
  void dropMachines() {
    // Schema 79: the tour after an update.
    for (final column in const [
      'news_version',
      'news_before',
      'news_seen',
      'tour_running',
    ]) {
      execute('ALTER TABLE app_settings DROP COLUMN $column');
    }
    // Schema 78: the night from the screen of this phone.
    execute('ALTER TABLE app_settings DROP COLUMN phone_sleep_enabled');
    execute('ALTER TABLE app_settings DROP COLUMN phone_sleep_until');
    // Schema 77: cardio on a machine.
    for (final table in const [
      'cardio_results',
      'cardio_changes',
      'cardio_workouts',
      'cardio_values',
      'cardio_machines',
    ]) {
      execute('DROP TABLE $table');
    }
    execute('ALTER TABLE workout_exercises DROP COLUMN machine_id');
    execute('ALTER TABLE exercises DROP COLUMN machine_id');
    execute('DROP TABLE exercise_machines');
    // Schema 75: the year overview that was opened last.
    execute('ALTER TABLE app_settings DROP COLUMN year_seen');
    // Schema 76: what to do about an exercise that stands still.
    execute('DROP TABLE stall_steps');
    execute('ALTER TABLE exercises DROP COLUMN stall_muted');
    execute('ALTER TABLE workout_exercises DROP COLUMN stall_step');
  }

  void dropPulleys() {
    dropMachines();
    for (final (table, column) in const [
      ('exercises', 'pulley'),
      ('workout_exercises', 'pulley'),
      ('app_settings', 'default_pulley'),
      ('app_settings', 'pulley_on_cables'),
      ('app_settings', 'pulley_on_machines'),
    ]) {
      execute('ALTER TABLE $table DROP COLUMN $column');
    }
  }
}

/// What schema 70 added, taken out again.
void dropV70(Database raw) {
  raw
    ..execute('DROP TABLE food_meal_items')
    ..execute('DROP TABLE food_meals')
    ..execute('DROP TABLE water_days')
    ..execute('DROP TABLE nutrition_health_queue')
    ..execute('ALTER TABLE food_entries DROP COLUMN health_id');
  for (final column in [
    'nutrition_adapt_week',
    'nutrition_train_extra',
    'water_target_ml',
    'nutrition_reminder',
    'nutrition_reminder_minute',
    'nutrition_health_write',
    'nutrition_intake_safe',
  ]) {
    raw.execute('ALTER TABLE app_settings DROP COLUMN $column');
  }
}
