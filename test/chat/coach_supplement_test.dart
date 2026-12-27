import 'dart:convert';
import 'dart:io';

import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/calc/schedule.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/util/supplement_ticks.dart';
import 'package:fitlog/features/chat/data/coach_tools.dart';
import 'package:fitlog/features/chat/domain/coach_proposal.dart';
import 'package:fitlog/features/chat/presentation/chat_providers.dart';
import 'package:fitlog/features/supplements/data/supplement_reminders.dart';
import 'package:fitlog/features/supplements/domain/reminder_plan.dart';
import 'package:fitlog/features/supplements/domain/supplement.dart';
import 'package:fitlog/features/supplements/presentation/supplement_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// The coach and your supplements: what it sees, only with your health data
/// shared; what it offers, as a card; and what it ticks off because you
/// said so, with the way back (DECISIONS 317).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  Map<String, Object?> decode(CoachLookup lookup) =>
      jsonDecode(lookup.json) as Map<String, Object?>;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
  });

  tearDown(() async => db.close());

  Future<String> creatine() => db.supplementsDao.save(
    name: 'Creatine',
    unit: 'g',
    withFood: 'food',
    stock: 115,
    moments: const [
      SupplementMomentDraft(kind: 'time', minuteOfDay: 480, amount: 5),
      SupplementMomentDraft(kind: 'time', minuteOfDay: 1260, amount: 5),
    ],
    now: DateTime.now().subtract(const Duration(days: 40)),
  );

  int today() => dayKey(trainingDay(DateTime.now()));

  group('without your health data shared', () {
    test(
      'it cannot see them, nor change or tick them, but may propose one',
      () async {
        await creatine();
        final tools = CoachTools(db);
        final offered = {for (final t in tools.offered) t['name']};

        expect(offered, contains('propose_supplement'));
        expect(offered, isNot(contains('supplements')));
        expect(offered, isNot(contains('log_supplement')));
        for (final name in CoachTools.supplementShared) {
          expect(decode(await tools.run(name, const {})).keys, ['error']);
        }
        expect(await db.supplementsDao.intakes(from: 0, to: 99999999), isEmpty);
      },
    );
  });

  group('with your health data shared', () {
    late CoachTools tools;
    setUp(() => tools = CoachTools(db, health: true));

    test('it reads them: dose, moments, stock, and today', () async {
      final id = await creatine();
      final read = decode(await tools.run('supplements', const {}));
      final list = read['supplementen']! as List;
      final first = list.single as Map;
      expect(first['id'], id);
      expect(first['naam'], 'Creatine');
      expect(first['voorraad'], 115);
      expect(first['dagen_voorraad'], 11);
      expect((first['momenten'] as List).first['wanneer'], 'elke dag om 08:00');
      expect(
        (first['vandaag'] as List).map((d) => (d as Map)['status']),
        everyElement('open'),
      );
    });

    test('says so when there are none', () async {
      final read = decode(await tools.run('supplements', const {}));
      expect(read['supplementen'], isEmpty);
    });

    test('a proposal is a card, and changes nothing yet', () async {
      final lookup = await tools.run('propose_supplement', {
        'name': 'Magnesium',
        'unit': 'capsule',
        'dose': 2,
        'with_food': 'any',
        'moments': [
          {
            'at': '21:00',
            'days': ['ma', 'wo', 'vr'],
          },
        ],
        'reason': 'Voor je slaap.',
      });
      expect(decode(lookup)['ok'], isTrue);
      final card = lookup.proposal!.supplement! as SupplementProposal;
      expect(card.summary, '2 capsules, ma, wo, vr om 21:00');
      expect(card.reason, 'Voor je slaap.');
      expect(await db.supplementsDao.supplements(), isEmpty);
    });

    test('a proposal that does not hold together is refused', () async {
      final at = await tools.run('propose_supplement', {
        'name': 'Zink',
        'unit': 'mg',
        'dose': 15,
        'moments': [
          {'at': 'avond'},
        ],
      });
      expect(decode(at)['ok'], isFalse);
      final unit = await tools.run('propose_supplement', {
        'name': 'Zink',
        'unit': 'pil',
        'dose': 15,
        'moments': [
          {'at': '20:00'},
        ],
      });
      expect(decode(unit)['ok'], isFalse);
    });

    test('a change keeps the history of a moment it moves', () async {
      final id = await creatine();
      final before = await db.supplementsDao.moments();
      final lookup = await tools.run('propose_supplement_change', {
        'supplement_id': id,
        'moments': [
          {'at': '07:30'},
          {'at': '21:00'},
        ],
      });
      final card = lookup.proposal!.supplement! as SupplementChangeProposal;
      expect(card.before, startsWith('5 g, elke dag om 08:00'));
      expect(card.after.summary, startsWith('5 g, elke dag om 07:30'));
      expect(
        {for (final m in card.after.moments) m.id},
        {for (final m in before) m.id},
        reason: 'the same two moments, one at another hour',
      );

      final nothing = await tools.run('propose_supplement_change', {
        'supplement_id': id,
      });
      expect(decode(nothing)['ok'], isFalse);
    });

    test('a dose it ticks off is the first one open of the day', () async {
      final id = await creatine();
      final morning = (await db.supplementsDao.moments())
          .firstWhere((m) => m.minuteOfDay == 480)
          .id;
      final lookup = await tools.run('log_supplement', {'supplement_id': id});
      expect(decode(lookup)['ok'], isTrue);
      final card = lookup.proposal!.supplement! as SupplementLog;
      expect(card.day, today());
      expect(card.momentId, morning);
      expect(lookup.proposal!.isApplied, isTrue);
      final taken = await db.supplementsDao.intakes(from: today(), to: today());
      expect(taken.single.momentId, morning);
      expect((await db.supplementsDao.byId(id))!.stock, 110);
    });

    test('a time in the future is refused', () async {
      final id = await creatine();
      final later = DateTime.now().add(const Duration(hours: 2));
      if (later.hour < kDayStartHour + 2) return; // across the day turn
      final lookup = await tools.run('log_supplement', {
        'supplement_id': id,
        'at': clockLabel(later.hour * 60 + later.minute),
      });
      expect(decode(lookup)['error'], contains('toekomst'));
    });

    test('ticking all of today, then once more, says it is done', () async {
      final id = await creatine();
      expect(
        decode(await tools.run('log_supplement', {'supplement_id': id}))['ok'],
        isTrue,
      );
      expect(
        decode(
          await tools.run('log_supplement', {
            'supplement_id': id,
            'skipped': true,
          }),
        )['ok'],
        isTrue,
      );
      final again = await tools.run('log_supplement', {'supplement_id': id});
      expect(decode(again)['error'], contains('al afgevinkt'));
      final rows = await db.supplementsDao.intakes(from: today(), to: today());
      expect(rows.where((r) => r.skipped), hasLength(1));
    });
  });

  group('the cards', () {
    test('survive being stored with the message', () {
      final cards = [
        CoachProposal.ofSupplement(
          const SupplementProposal(
            name: 'Omega-3',
            unit: SupplementUnit.capsule,
            withFood: WithFood.food,
            moments: [
              ProposedMoment(afterWorkout: false, minute: 480, amount: 1),
              ProposedMoment(afterWorkout: true, amount: 1),
            ],
            stock: 90,
            lastDay: 20270301,
          ),
        ),
        CoachProposal.ofSupplement(
          const SupplementChangeProposal(
            supplementId: 's-1',
            before: '5 g, elke dag om 08:00',
            after: SupplementProposal(
              name: 'Creatine',
              unit: SupplementUnit.g,
              withFood: WithFood.any,
              moments: [
                ProposedMoment(
                  id: 'm-1',
                  afterWorkout: false,
                  minute: 450,
                  amount: 5,
                ),
              ],
            ),
            paused: true,
          ),
        ),
        CoachProposal.ofSupplement(
          const SupplementLog(
            supplementId: 's-1',
            momentId: 'm-1',
            day: 20261130,
            name: 'Creatine',
            text: '5 g om 08:10',
          ),
          appliedId: 's-1',
        ),
      ];
      final back = parseProposals(encodeProposals(cards));
      expect(
        [for (final p in back) p.kind],
        [
          ProposalKind.supplement,
          ProposalKind.supplementChange,
          ProposalKind.supplementLog,
        ],
      );
      expect(
        (back[0].supplement! as SupplementProposal).summary,
        '1 capsule, elke dag om 08:00, na je workout, bij het eten',
      );
      expect((back[1].supplement! as SupplementChangeProposal).paused, isTrue);
      expect(back[2].isApplied, isTrue);
    });
  });

  group('the buttons', () {
    late Directory dir;
    ProviderContainer? container;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('fitlog_coach_supp');
      container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          supplementRemindersProvider.overrideWith(
            (ref) => SupplementReminders(
              db: db,
              notices: _Quiet(),
              ticks: () async =>
                  PendingSupplementTicks(File('${dir.path}/t.json')),
              hasPin: () async => false,
            ),
          ),
        ],
      );
    });

    tearDown(() async {
      container?.dispose();
      await dir.delete(recursive: true);
    });

    Future<ChatMessageRow> answerWith(CoachProposal proposal) async {
      await db.chatDao.createThread('t-1', 'Supplementen');
      await db.chatDao.addMessage(
        id: 'm-1',
        threadId: 't-1',
        role: 'assistant',
        content: 'Zo.',
        proposals: encodeProposals([proposal]),
      );
      return (await db.chatDao.messages('t-1')).single;
    }

    test('Toevoegen adds it, and twice tapped is once', () async {
      final coach = container!.read(coachControllerProvider.notifier);
      final message = await answerWith(
        CoachProposal.ofSupplement(
          const SupplementProposal(
            name: 'Vitamine D3',
            unit: SupplementUnit.ie,
            withFood: WithFood.food,
            moments: [
              ProposedMoment(afterWorkout: false, minute: 480, amount: 1000),
            ],
          ),
        ),
      );
      final id = await coach.accept(message: message, index: 0);
      final again = await coach.accept(
        message: (await db.chatDao.messages('t-1')).single,
        index: 0,
      );
      expect(again, id);
      final saved = await db.supplementsDao.supplements();
      expect(saved.single.name, 'Vitamine D3');
      expect(saved.single.unit, 'ie');
      expect((await db.supplementsDao.moments()).single.amount, 1000);
    });

    test('Toepassen changes it, and pauses it when asked', () async {
      final id = await creatine();
      final moment = (await db.supplementsDao.moments()).first;
      final coach = container!.read(coachControllerProvider.notifier);
      final message = await answerWith(
        CoachProposal.ofSupplement(
          SupplementChangeProposal(
            supplementId: id,
            before: '5 g, elke dag om 08:00',
            after: SupplementProposal(
              name: 'Creatine',
              unit: SupplementUnit.g,
              withFood: WithFood.food,
              moments: [
                ProposedMoment(
                  id: moment.id,
                  afterWorkout: false,
                  minute: 450,
                  amount: 3,
                ),
              ],
              stock: 115,
            ),
            paused: true,
          ),
        ),
      );
      await coach.accept(message: message, index: 0);
      final moments = await db.supplementsDao.moments();
      expect(moments.single.id, moment.id);
      expect(moments.single.minuteOfDay, 450);
      expect(moments.single.amount, 3);
      expect((await db.supplementsDao.byId(id))!.paused, isTrue);
    });

    test(
      'Ongedaan maken opens the dose again, and the stock comes back',
      () async {
        final id = await creatine();
        final lookup = await CoachTools(
          db,
          health: true,
        ).run('log_supplement', {'supplement_id': id});
        final message = await answerWith(lookup.proposal!);
        expect((await db.supplementsDao.byId(id))!.stock, 110);

        await container!
            .read(coachControllerProvider.notifier)
            .undoSupplementLog(message: message, index: 0);
        expect(
          await db.supplementsDao.intakes(from: today(), to: today()),
          isEmpty,
        );
        expect((await db.supplementsDao.byId(id))!.stock, 115);
        final card =
            parseProposals((await db.chatDao.messages('t-1')).single.proposals)
                    .single
                    .supplement!
                as SupplementLog;
        expect(card.undone, isTrue);
      },
    );
  });
}

class _Quiet implements SupplementNotices {
  @override
  Future<void> cancelPlanned({
    bool Function(int id)? settled,
    bool Function(int id)? keepSnoozed,
  }) async {}

  @override
  Future<void> plan(PlannedReminder reminder, {required bool pin}) async {}

  @override
  Future<void> lowStock({
    required int id,
    required String title,
    required String body,
  }) async {}
}
