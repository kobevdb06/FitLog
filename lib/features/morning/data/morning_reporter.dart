import 'dart:convert';

import 'package:drift/drift.dart' show Variable;

import '../../../core/calc/nutrition.dart';
import '../../../core/calc/recovery.dart';
import '../../../core/db/database.dart';
import '../../chat/data/ai_client.dart';
import '../../chat/data/counted_client.dart';
import '../../progress/data/recovery_loader.dart';
import '../../prompts/data/moment_asker.dart';
import '../../prompts/domain/coach_moments.dart';
import '../../readiness/data/check_loader.dart';
import '../../readiness/domain/training_check.dart';
import '../domain/morning_facts.dart';
import '../../supplements/data/supplement_reminders.dart'
    show assembleSupplements;
import '../../supplements/domain/supplement.dart';
import '../../../core/calc/schedule.dart';

/// Today's report, made again when it was made before the watch handed the
/// night over - it said there was none - and the night is here now: it
/// used to stay that way until the button was tapped (DECISIONS 256).
/// Returns whether it was made again.
Future<bool> renewMorningForNight(
  AppDatabase db, {
  required DateTime now,
  ReportClientFactory? clientFactory,
}) async {
  final row = await db.reportsDao.reportFor(
    DateTime(now.year, now.month, now.day),
  );
  if (row == null) return false;
  final stored = MorningFacts.fromJson(
    jsonDecode(row.facts) as Map<String, Object?>,
  );
  if (stored.night != null) return false;
  final fresh = await loadMorningFacts(db, now, healthConnect: true);
  if (fresh.night == null) return false;
  await MorningReporter(db, clientFactory: clientFactory).write(now: now);
  return true;
}

/// The morning at [at] as the report sees it: the night, what still
/// recovers, and the check before today's session. Also what the coach is
/// told about today before a workout, or when it had better wait.
Future<MorningFacts> loadMorningFacts(
  AppDatabase db,
  DateTime at, {
  required bool healthConnect,
}) async {
  final nights = [
    for (final row
        in await db.recoveryDao
            .watchSleepSince(at.subtract(const Duration(days: 2)))
            .first)
      if (healthConnect || row.source == null) row,
  ];
  final vitals = [
    if (healthConnect)
      for (final row
          in await db.healthDao
              .watchVitalsSince(at.subtract(kVitalsBaselineWindow))
              .first)
        vitalsDayOf(row),
  ];
  final estimates = await loadRecoveryEstimates(
    db,
    now: at,
    healthConnect: healthConnect,
  );
  final facts = buildMorningFacts(
    now: at,
    nights: nights,
    vitals: vitals,
    estimates: estimates,
    // The check before today's session, from the same morning.
    check: await loadTodayCheck(
      db,
      now: at,
      estimates: estimates,
      body: checkBody(now: at, nights: nights, vitals: vitals),
    ),
  );
  return facts
      .withSupplements(await supplementsStillToTake(db, at))
      .withNutrition(await yesterdaysNutrition(db, at));
}

/// What you ate the training day before [at], against your targets; null
/// with nutrition off or nothing logged (DECISIONS 325).
Future<MorningNutrition?> yesterdaysNutrition(
  AppDatabase db,
  DateTime at,
) async {
  final settings = await db.settingsDao.getSettings();
  if (!settings.trackNutrition) return null;
  final today = trainingDay(at);
  final yesterday = nutritionDay(
    DateTime(today.year, today.month, today.day - 1, 12),
  );
  final rows = await db.nutritionDao.entries(from: yesterday, to: yesterday);
  if (rows.isEmpty) return null;
  final totals = NutritionTotals.of(rows.map((e) => e.macros));
  final from = DateTime(today.year, today.month, today.day - 1, kDayStartHour);
  final to = DateTime(today.year, today.month, today.day, kDayStartHour);
  final trained = await db
      .customSelect(
        'SELECT 1 FROM workouts WHERE ended_at IS NOT NULL '
        'AND started_at >= ? AND started_at < ? LIMIT 1',
        variables: [
          Variable.withInt(from.millisecondsSinceEpoch),
          Variable.withInt(to.millisecondsSinceEpoch),
        ],
        readsFrom: {db.workoutsTable},
      )
      .get();
  return MorningNutrition(
    trained: trained.isNotEmpty,
    kcal: totals.kcal,
    protein: totals.protein.known,
    proteinMissing: totals.protein.missing,
    targetKcal: settings.targetKcal,
    targetProtein: settings.targetProtein,
  );
}

/// Today's doses still open, as lines: those at an hour with it, and
/// those after a workout (DECISIONS 317).
Future<List<String>> supplementsStillToTake(AppDatabase db, DateTime at) async {
  final dao = db.supplementsDao;
  final supplements = assembleSupplements(
    await dao.supplements(),
    await dao.moments(),
  );
  if (supplements.isEmpty) return const [];
  final today = dayKey(trainingDay(at));
  final groups = dosesOn(
    today,
    supplements,
    await dao.intakes(from: today, to: today),
    trained: true,
  );
  return [
    for (final group in groups)
      for (final dose in group.doses)
        if (!dose.settled)
          '${dose.supplement.name} '
              '${dose.supplement.unit.amount(dose.moment.amount)} '
              '${group.afterWorkout ? 'na je workout' : 'om ${clockLabel(group.minute)}'}',
  ];
}

/// How a client is made, so a test can hand over one that answers from
/// memory. The same shape as the chat's own factory.
typedef ReportClientFactory = AiClient Function(
  String apiKey,
  CoachProvider provider,
);

/// One report, as the screen and the notification show it.
class MorningReport {
  const MorningReport({
    required this.facts,
    required this.createdAt,
    this.coachText,
    this.coachError,
    this.importError,
  });

  factory MorningReport.fromRow(MorningReportRow row) => MorningReport(
    facts: MorningFacts.fromJson(jsonDecode(row.facts) as Map<String, Object?>),
    createdAt: DateTime.fromMillisecondsSinceEpoch(row.createdAt),
    coachText: row.coachText,
    coachError: row.coachError,
    importError: row.importError,
  );

  final MorningFacts facts;
  final DateTime createdAt;
  final String? coachText;
  final String? coachError;
  final String? importError;

  /// The coach's words when there are any, the app's own otherwise.
  String get text => coachText ?? morningSummary(facts);
}

/// Works out this morning's report, has the coach put it in words when the
/// coach is on, and stores it.
class MorningReporter {
  MorningReporter(this.db, {ReportClientFactory? clientFactory})
    : _clientFactory =
          clientFactory ??
          ((key, provider) => countedClient(db, key, provider));

  final AppDatabase db;
  final ReportClientFactory _clientFactory;

  /// [importError] is why Health Connect could not be read just before,
  /// kept with the report so a morning without a night has a reason.
  Future<MorningReport> write({DateTime? now, String? importError}) async {
    final at = now ?? DateTime.now();

    Future<MorningFacts> build({required bool healthConnect}) =>
        loadMorningFacts(db, at, healthConnect: healthConnect);

    final facts = await build(healthConnect: true);

    String? text;
    String? error;
    CoachUsage? usage;
    final settings = await db.settingsDao.getSettings();
    // What the coach is asked, in the user's words; switched off, the report
    // is FitLog's own and nothing is asked.
    final prompt = await MomentPrompt.load(db, CoachMoment.morning);
    final key = prompt.enabled ? settings.anthropicApiKey : null;
    // A morning that holds something from Health Connect is not the coach's
    // to see unless that is shared. Leaving it out would not do either: the
    // coach's words replace the app's on the report, and words about a
    // morning without its night would contradict the numbers beside them.
    // So the coach writes only when what it may see is the whole morning -
    // as it is for someone who fills in their nights by hand.
    final withheld =
        key != null &&
        key.isNotEmpty &&
        !settings.coachSeesHealth &&
        jsonEncode((await build(healthConnect: false)).forCoach()) !=
            jsonEncode(facts.forCoach());
    if (withheld) {
      error =
          'Je deelt je gezondheidsgegevens niet met de coach, dus dit '
          'rapport staat er zonder zijn woorden.';
    } else if (key != null && key.isNotEmpty) {
      final answer = await askMoment(
        db,
        prompt: prompt,
        facts: facts.forCoach(
          supplements: settings.coachSeesHealth,
          nutrition: await _nutritionShared(db),
        ),
        atLimit:
            'De coach zit aan je daglimiet, dus dit rapport staat er zonder '
            'zijn woorden.',
        now: at,
        clientFactory: _clientFactory,
      );
      text = answer?.text;
      error = answer?.error;
      usage = answer?.usage;
    }

    await db.reportsDao.saveReport(
      day: facts.day,
      createdAt: at,
      facts: jsonEncode(facts.toJson()),
      coachText: text,
      coachError: error,
      importError: importError,
      requests: usage == null ? null : 1,
      inputTokens: usage?.inputTokens,
      outputTokens: usage?.outputTokens,
    );
    return MorningReport(
      facts: facts,
      createdAt: at,
      coachText: text,
      coachError: error,
      importError: importError,
    );
  }
}

/// Whether what you eat may go to the coach, read right before it would.
Future<bool> _nutritionShared(AppDatabase db) async {
  final settings = await db.settingsDao.getSettings();
  return settings.trackNutrition && settings.coachSeesHealth;
}
