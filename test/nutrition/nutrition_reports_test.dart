import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/calc/nutrition.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/features/dashboard/domain/home_layout.dart';
import 'package:fitlog/features/morning/data/morning_reporter.dart';
import 'package:fitlog/features/morning/domain/morning_facts.dart';
import 'package:fitlog/features/review/data/week_facts_builder.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// What you ate, in the morning report, the week review and on Start: for
/// yourself with nutrition on, to the coach only with your health data
/// shared as well (DECISIONS 325).
void main() {
  late AppDatabase db;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
  });
  tearDown(() async => db.close());

  Future<void> track({double? kcal, double? protein}) =>
      db.settingsDao.updateSettings(
        AppSettingsTableCompanion(
          trackNutrition: const Value(true),
          targetKcal: Value(kcal),
          targetProtein: Value(protein),
        ),
      );

  Future<void> ate(int day, List<EntryDraft> drafts) =>
      db.nutritionDao.logEntries(
        drafts,
        day: day,
        meal: Meal.lunch,
        source: EntrySource.quick,
      );

  group('the morning', () {
    final morning = DateTime(2026, 12, 2, 7);

    test('says nothing of it with nutrition off', () async {
      await ate(20261201, const [
        EntryDraft(name: 'Pasta', macros: Macros(kcal: 800, protein: 30)),
      ]);
      expect(await yesterdaysNutrition(db, morning), isNull);
    });

    test(
      'says yesterday against the target, a lower bound when it must',
      () async {
        await track(kcal: 2400, protein: 150);
        await ate(20261201, const [
          EntryDraft(name: 'Pasta', macros: Macros(kcal: 800, protein: 30)),
          EntryDraft(name: 'Taart', macros: Macros(kcal: 400)),
        ]);
        await ate(20261202, const [
          EntryDraft(name: 'Vandaag', macros: Macros(kcal: 999)),
        ]);
        final n = (await yesterdaysNutrition(db, morning))!;
        expect(n.kcal, 1200, reason: 'yesterday only');
        expect(
          n.sentence,
          'Gisteren: 1200 / 2400 kcal, ≥ 30 g eiwit (doel 150 g).',
        );

        final facts = MorningFacts(day: DateTime(2026, 12, 2)).withNutrition(n);
        expect(morningSummary(facts), contains('Gisteren: 1200'));
        expect(facts.forCoach(), isNot(contains('voeding_gisteren')));
        expect(
          (facts.forCoach(nutrition: true)['voeding_gisteren']! as Map)['kcal'],
          1200,
        );
        // Kept with the report, and read back.
        final back = MorningFacts.fromJson(
          jsonDecode(jsonEncode(facts.toJson())) as Map<String, Object?>,
        );
        expect(back.nutrition?.proteinMissing, 1);
      },
    );
  });

  group('the week', () {
    final monday = DateTime(2026, 11, 30);

    test('averages over the days you logged, and the coach gets it only '
        'when asked for', () async {
      await track();
      await ate(20261130, const [
        EntryDraft(name: 'A', macros: Macros(kcal: 2000, protein: 120)),
      ]);
      await ate(20261202, const [
        EntryDraft(name: 'B', macros: Macros(kcal: 2500, protein: 150)),
      ]);
      await ate(20261207, const [
        EntryDraft(name: 'Volgende week', macros: Macros(kcal: 9000)),
      ]);
      final week = await buildWeekFacts(
        db,
        monday,
        now: DateTime(2026, 12, 7, 9),
      );
      final n = week.nutrition!;
      expect(n.days, 2);
      expect(n.kcal, 2250);
      expect(n.protein, 135);

      // Commands and planned prompts use forCoach() as it is: without it.
      expect(week.forCoach(), isNot(contains('nutrition')));
      expect(
        (week.forCoach(nutrition: true)['nutrition']! as Map)['dagen_ingevuld'],
        2,
      );
    });

    test('has none of it with nutrition off', () async {
      await ate(20261130, const [
        EntryDraft(name: 'A', macros: Macros(kcal: 2000)),
      ]);
      final week = await buildWeekFacts(
        db,
        monday,
        now: DateTime(2026, 12, 7, 9),
      );
      expect(week.nutrition, isNull);
    });
  });

  test('Start has no Voeding block until you say yes to it', () {
    expect(HomeBlock.nutrition.onByDefault, isFalse);
    expect(defaultHomeLayout().shows(HomeBlock.nutrition), isFalse);
    expect(
      parseHomeLayout('["vandaag"]').shows(HomeBlock.nutrition),
      isFalse,
      reason: 'a stored layout that never heard of it',
    );
    final shown = defaultHomeLayout().withShown(HomeBlock.nutrition);
    expect(
      parseHomeLayout(encodeHomeLayout(shown)).shows(HomeBlock.nutrition),
      isTrue,
    );
  });
}
