import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/calc/nutrition.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/util/paths.dart';
import 'package:fitlog/features/chat/data/ai_client.dart';
import 'package:fitlog/features/chat/data/coach_tools.dart';
import 'package:fitlog/features/chat/domain/coach_prompt.dart';
import 'package:fitlog/features/chat/domain/coach_proposal.dart';
import 'package:fitlog/features/chat/presentation/chat_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../widget/helpers.dart';

/// The coach and what you eat: offered and run only with nutrition on and
/// your health data shared, cards that do nothing until tapped, and a
/// conversation that stops carrying your food once either goes off
/// (DECISIONS 325).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  Map<String, Object?> decode(CoachLookup lookup) =>
      jsonDecode(lookup.json) as Map<String, Object?>;
  final today = nutritionDay(DateTime.now());

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
  });
  tearDown(() async => db.close());

  Future<void> allow({required bool track, required bool health}) =>
      db.settingsDao.updateSettings(
        AppSettingsTableCompanion(
          trackNutrition: Value(track),
          coachSeesHealth: Value(health),
        ),
      );

  group('the tools', () {
    test('are not offered, and refuse, without the flag', () async {
      final tools = CoachTools(db, health: true);
      final offered = {for (final t in tools.offered) t['name']};
      for (final name in CoachTools.nutritionNames) {
        expect(offered, isNot(contains(name)));
        final answer = decode(await tools.run(name, const {'name': 'x'}));
        expect(answer.keys, ['error']);
      }
    });

    test('read the days, with unknown left unknown, bounded', () async {
      await allow(track: true, health: true);
      await db.nutritionDao.logEntries(
        const [
          EntryDraft(
            name: 'Kwark',
            grams: 250,
            macros: Macros(kcal: 150, protein: 25),
          ),
          EntryDraft(name: 'Taart', macros: Macros(kcal: 350)),
        ],
        day: today,
        meal: Meal.breakfast,
        source: EntrySource.quick,
      );
      final tools = CoachTools(db, health: true, nutrition: true);
      expect({
        for (final t in tools.offered) t['name'],
      }, containsAll(CoachTools.nutritionNames));

      final lookup = await tools.run('nutrition', const {
        'days': 400,
        'lines': true,
      });
      expect(lookup.summary, startsWith(kNutritionLookupPrefix));
      expect(lookup.summary, contains('14 dagen'), reason: 'capped');
      final read = decode(lookup);
      final day = (read['dagen']! as List).single as Map;
      expect(day['kcal'], 500);
      expect((day['eiwit']! as Map)['g'], 25);
      expect((day['eiwit']! as Map)['regels_zonder'], 1);
      expect((day['regels']! as List), hasLength(2));
      expect(read['dagen_zonder_regels'], 13);
    });

    test('propose; they store nothing themselves', () async {
      await allow(track: true, health: true);
      final tools = CoachTools(db, health: true, nutrition: true);
      final log = await tools.run('propose_food_log', const {
        'name': 'Magere kwark',
        'grams': 250,
        'kcal': 150,
        'protein': 25,
        'meal': 'breakfast',
      });
      final card = log.proposal!.nutrition! as FoodLogProposal;
      expect(card.day, today);
      expect(card.summary, '250 g · 150 kcal · Ontbijt');

      expect(
        decode(
          await tools.run('propose_food_log', const {
            'name': 'Raar',
            'kcal': -5,
            'meal': 'lunch',
          }),
        )['ok'],
        isFalse,
      );

      final targets = await tools.run('propose_nutrition_targets', const {
        'kcal': 2400,
        'protein': 150,
        'reason': 'Voor je bulk.',
      });
      expect(
        (targets.proposal!.nutrition! as TargetsProposal).summary,
        '2.400 kcal · 150 g eiwit',
      );
      expect(
        decode(await tools.run('propose_nutrition_targets', const {}))['ok'],
        isFalse,
      );
      expect(await db.nutritionDao.entries(from: 0, to: 99999999), isEmpty);
      expect((await db.settingsDao.getSettings()).targetKcal, isNull);
    });

    test('check the switches again as they run, not only as offered', () async {
      await allow(track: false, health: true);
      final tools = CoachTools(db, health: true, nutrition: true);
      expect(decode(await tools.run('nutrition', const {})).keys, [
        'error',
      ], reason: 'switched off while the question was on its way');
    });

    test('put nothing in the notebook once your food is in the '
        'conversation', () async {
      await allow(track: true, health: true);
      final fresh = CoachTools(db, health: true, memory: true, nutrition: true);
      await fresh.run('nutrition', const {});
      expect(
        decode(await fresh.run('remember', const {'note': 'eet 150 g eiwit'}))
            .keys,
        ['error'],
      );
      final carried = CoachTools(
        db,
        health: true,
        memory: true,
        nutrition: true,
        foodInHistory: true,
      );
      expect(decode(await carried.run('remember', const {'note': 'x'})).keys, [
        'error',
      ]);
      expect(await db.coachNotesDao.notes(), isEmpty);
    });

    test('refuse an amount that cannot be food', () async {
      await allow(track: true, health: true);
      final tools = CoachTools(db, health: true, nutrition: true);
      for (final input in [
        {'name': 'Stof', 'grams': 1e-310, 'kcal': 100, 'meal': 'lunch'},
        {'name': 'Vet', 'grams': 10, 'kcal': 200, 'meal': 'lunch'},
        {
          'name': 'Eiwit',
          'grams': 50,
          'kcal': 100,
          'protein': 80,
          'meal': 'lunch',
        },
        {'name': 'Zwaar', 'grams': 9000, 'kcal': 100, 'meal': 'lunch'},
      ]) {
        expect(
          decode(await tools.run('propose_food_log', input))['ok'],
          isFalse,
          reason: '${input['name']}',
        );
      }
    });

    test('the cards come back as they were stored', () {
      final proposals = [
        CoachProposal.ofNutrition(
          const FoodLogProposal(
            foodName: 'Rijst',
            day: 20261205,
            meal: Meal.dinner,
            grams: 200,
            macros: Macros(kcal: 260, protein: 5),
          ),
        ),
        CoachProposal.ofNutrition(
          const TargetsProposal(kcal: 2400),
          appliedId: 'targets',
        ),
      ];
      final back = parseProposals(encodeProposals(proposals));
      expect(back[0].kind, ProposalKind.foodLog);
      expect((back[0].nutrition! as FoodLogProposal).macros.fat, isNull);
      expect(back[1].kind, ProposalKind.nutritionTargets);
      expect(back[1].isApplied, isTrue);
    });
  });

  test('the prompt keeps medication out and the eating-disorder line in', () {
    expect(kCoachLimits, contains('Geen medicatie'));
    expect(kCoachLimits, contains('eetstoornis'));
    expect(kCoachLimits, isNot(contains('geen supplementen')));
  });

  group('the buttons', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer(
        overrides: [databaseProvider.overrideWithValue(db)],
      );
    });
    tearDown(() => container.dispose());

    Future<ChatMessageRow> answerWith(CoachProposal proposal) async {
      await db.chatDao.createThread('t-1', 'Voeding');
      await db.chatDao.addMessage(
        id: 'm-1',
        threadId: 't-1',
        role: 'assistant',
        content: 'Zo.',
        proposals: encodeProposals([proposal]),
      );
      return (await db.chatDao.messages('t-1')).single;
    }

    final kwark = CoachProposal.ofNutrition(
      FoodLogProposal(
        foodName: 'Magere kwark',
        day: today,
        meal: Meal.breakfast,
        grams: 250,
        macros: const Macros(kcal: 150, protein: 25),
      ),
    );

    test('Toevoegen adds the line, twice tapped is once, and it can be '
        'undone', () async {
      await allow(track: true, health: true);
      final coach = container.read(coachControllerProvider.notifier);
      final message = await answerWith(kwark);
      final id = await coach.accept(message: message, index: 0);
      final again = await coach.accept(
        message: (await db.chatDao.messages('t-1')).single,
        index: 0,
      );
      expect(again, id);
      final row = (await db.nutritionDao.entries(
        from: today,
        to: today,
      )).single;
      expect(row.source, EntrySource.coach);
      expect(row.kcal, 150);
      expect(row.kcal100g, 60, reason: 'its amount can still change');

      await coach.undoFoodLog(
        message: (await db.chatDao.messages('t-1')).single,
        index: 0,
      );
      expect(await db.nutritionDao.entries(from: today, to: today), isEmpty);
    });

    test('two cards tapped at once each add their line once, and both stay '
        'marked', () async {
      await allow(track: true, health: true);
      final coach = container.read(coachControllerProvider.notifier);
      await db.chatDao.createThread('t-1', 'Voeding');
      await db.chatDao.addMessage(
        id: 'm-1',
        threadId: 't-1',
        role: 'assistant',
        content: 'Zo.',
        proposals: encodeProposals([
          kwark,
          CoachProposal.ofNutrition(
            FoodLogProposal(
              foodName: 'Banaan',
              day: today,
              meal: Meal.snack,
              macros: const Macros(kcal: 105),
            ),
          ),
        ]),
      );
      final stale = (await db.chatDao.messages('t-1')).single;
      await Future.wait([
        coach.accept(message: stale, index: 0),
        coach.accept(message: stale, index: 1),
      ]);
      // The same old row once more: nothing new.
      await coach.accept(message: stale, index: 0);
      expect(
        await db.nutritionDao.entries(from: today, to: today),
        hasLength(2),
      );
      final marked = parseProposals(
        (await db.chatDao.messages('t-1')).single.proposals,
      );
      expect(marked.every((p) => p.isApplied), isTrue);
    });

    test('Ongedaan maken does nothing once a switch went off', () async {
      await allow(track: true, health: true);
      final coach = container.read(coachControllerProvider.notifier);
      final message = await answerWith(kwark);
      await coach.accept(message: message, index: 0);
      await allow(track: false, health: true);
      await expectLater(
        coach.undoFoodLog(
          message: (await db.chatDao.messages('t-1')).single,
          index: 0,
        ),
        throwsA(isA<CoachException>()),
      );
      expect(
        await db.nutritionDao.entries(from: today, to: today),
        hasLength(1),
      );
    });

    test('an old card does nothing once either switch went off', () async {
      final coach = container.read(coachControllerProvider.notifier);
      for (final (track, health) in [(false, true), (true, false)]) {
        await allow(track: track, health: health);
        final message = await answerWith(kwark);
        await expectLater(
          coach.accept(message: message, index: 0),
          throwsA(isA<CoachException>()),
        );
        await db.chatDao.deleteThread('t-1');
      }
      expect(await db.nutritionDao.entries(from: 0, to: 99999999), isEmpty);
    });

    test('Overnemen sets the targets it names, and leaves the rest', () async {
      await allow(track: true, health: true);
      await db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(targetFat: Value(70)),
      );
      final coach = container.read(coachControllerProvider.notifier);
      final message = await answerWith(
        CoachProposal.ofNutrition(
          const TargetsProposal(kcal: 2400, protein: 150),
        ),
      );
      await coach.accept(message: message, index: 0);
      final settings = await db.settingsDao.getSettings();
      expect(settings.targetKcal, 2400);
      expect(settings.targetProtein, 150);
      expect(settings.targetFat, 70);
    });
  });

  group('the conversation', () {
    test('is cut from the question before the first answer about your food, '
        'and stays cut after', () {
      final rows = [
        (role: 'user', lookups: null, proposals: null),
        (role: 'assistant', lookups: 'je laatste 5 sessies', proposals: null),
        (role: 'user', lookups: null, proposals: null),
        (
          role: 'assistant',
          lookups: 'je records\n$kNutritionLookupPrefix van de laatste 7 dagen',
          proposals: null,
        ),
        (role: 'user', lookups: null, proposals: null),
        (role: 'assistant', lookups: null, proposals: null),
      ];
      expect(nutritionHistoryCut(rows), 2);
      expect(nutritionHistoryCut(rows.sublist(0, 2)), 2, reason: 'none');
      expect(
        nutritionHistoryCut([
          (role: 'user', lookups: null, proposals: null),
          (
            role: 'assistant',
            lookups: null,
            proposals: encodeProposals([
              CoachProposal.ofNutrition(const TargetsProposal(kcal: 2000)),
            ]),
          ),
        ]),
        0,
        reason: 'a card is about your food too',
      );
    });

    late ProviderContainer container;
    late List<String> bodies;

    setUp(() async {
      await db.settingsDao.setApiKey('AQ.Ab8RNiZhX2Mkg');
      bodies = [];
      container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          appPathsProvider.overrideWith(
            (ref) => AppPaths(Directory.systemTemp),
          ),
          coachClientFactoryProvider.overrideWithValue(
            (apiKey, provider) => AiClient(
              apiKey: apiKey,
              provider: provider,
              client: MockClient((request) async {
                bodies.add(request.body);
                return http.Response(
                  jsonEncode({
                    'candidates': [
                      {
                        'content': {
                          'parts': [
                            {'text': 'Oké.'},
                          ],
                        },
                      },
                    ],
                    'usageMetadata': {
                      'promptTokenCount': 100,
                      'candidatesTokenCount': 10,
                    },
                  }),
                  200,
                  headers: {'content-type': 'application/json'},
                );
              }),
            ),
          ),
        ],
      );
    });
    tearDown(() => container.dispose());

    Future<void> conversation() async {
      await db.chatDao.createThread('t-1', 'Vraag');
      Future<void> say(
        String id,
        String role,
        String text, {
        String? lookups,
      }) => db.chatDao.addMessage(
        id: id,
        threadId: 't-1',
        role: role,
        content: text,
        lookups: lookups,
      );
      await say('1', 'user', 'Hoeveel sets voor borst?');
      await say('2', 'assistant', 'Tien tot twintig per week.');
      await say('3', 'user', 'Hoeveel eiwit at ik gisteren?');
      await say(
        '4',
        'assistant',
        'Gisteren 142 g EIWITGETAL.',
        lookups: '$kNutritionLookupPrefix van de laatste 2 dagen',
      );
      await say('5', 'user', 'En is dat genoeg?');
      await say('6', 'assistant', 'Ja, 142 g HERHAALD is genoeg.');
    }

    for (final (track, health) in [(false, true), (true, false)]) {
      test('with ${track ? 'health sharing' : 'nutrition'} off, the next '
          'question carries none of it, nor what followed', () async {
        await allow(track: track, health: health);
        await conversation();
        await container
            .read(coachControllerProvider.notifier)
            .ask(threadId: 't-1', question: 'Hoeveel rust tussen sets?');
        final sent = bodies.first;
        expect(sent, contains('Tien tot twintig'), reason: 'before it');
        expect(sent, isNot(contains('EIWITGETAL')));
        expect(sent, isNot(contains('HERHAALD')));
        expect(sent, isNot(contains('Hoeveel eiwit at ik')));
        expect(sent, contains('Hoeveel rust tussen sets'));
      });
    }

    test('/samenvat leaves it out with a switch off, and marks the summary '
        'when it may hold it', () async {
      await allow(track: false, health: true);
      await conversation();
      await container.read(coachControllerProvider.notifier).summarize('t-1');
      expect(bodies.single, contains('Tien tot twintig'));
      expect(bodies.single, isNot(contains('EIWITGETAL')));
      expect(bodies.single, isNot(contains('HERHAALD')));

      await allow(track: true, health: true);
      bodies.clear();
      final id = await container
          .read(coachControllerProvider.notifier)
          .summarize('t-1');
      expect(bodies.single, contains('EIWITGETAL'));
      final summary = (await db.chatDao.messages(id!)).last;
      expect(summary.lookups, contains(kNutritionLookupPrefix));
    });

    test('with both on, it all goes along', () async {
      await allow(track: true, health: true);
      await conversation();
      await container
          .read(coachControllerProvider.notifier)
          .ask(threadId: 't-1', question: 'Hoeveel rust tussen sets?');
      expect(bodies.first, contains('EIWITGETAL'));
      expect(bodies.first, contains('HERHAALD'));
    });
  });
}
