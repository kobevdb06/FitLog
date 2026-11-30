import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/features/chat/domain/coach_proposal.dart';
import 'package:fitlog/features/chat/presentation/supplement_cards.dart';
import 'package:fitlog/features/supplements/domain/supplement.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// The coach's supplement cards, as you see them: what it offers, what it
/// would change, and what it ticked off - also on a narrow phone with large
/// text (DECISIONS 317).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  ProviderContainer? container;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
  });

  tearDown(() async {
    container?.dispose();
    container = null;
    await db.close();
  });

  final cards = <CoachProposal>[
    CoachProposal.ofSupplement(
      const SupplementProposal(
        name: 'Magnesiumbisglycinaat',
        unit: SupplementUnit.capsule,
        withFood: WithFood.empty,
        moments: [
          ProposedMoment(
            afterWorkout: false,
            minute: 1260,
            amount: 2,
            weekdays: 0x15,
          ),
        ],
        stock: 60,
        reason: 'Voor je slaap, die deze week korter was.',
      ),
    ),
    CoachProposal.ofSupplement(
      const SupplementChangeProposal(
        supplementId: 's-1',
        before: '5 g · elke dag om 08:00 · bij het eten',
        after: SupplementProposal(
          name: 'Creatine',
          unit: SupplementUnit.g,
          withFood: WithFood.food,
          moments: [
            ProposedMoment(afterWorkout: false, minute: 450, amount: 5),
          ],
        ),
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

  Future<void> pump(
    WidgetTester tester, {
    double scale = 1.0,
    bool largeText = false,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    final message = ChatMessageRow(
      id: 'm-1',
      threadId: 't-1',
      role: 'assistant',
      content: 'Zo.',
      imageFiles: '[]',
      createdAt: 0,
      proposals: encodeProposals(cards),
    );
    await tester.pumpWidget(
      wrapWithContainer(
        container!,
        Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final (index, card) in cards.indexed)
                SupplementProposalCard(
                  message: message,
                  index: index,
                  proposal: card,
                ),
            ],
          ),
        ),
        largeText: largeText,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('each says what it is, with its buttons', (tester) async {
    await pump(tester);

    expect(find.text('VOORSTEL: SUPPLEMENT'), findsOneWidget);
    expect(
      find.text('2 capsules · ma, wo, vr om 21:00 · nuchter'),
      findsOneWidget,
    );
    expect(find.text('Voorraad: 60 capsules'), findsOneWidget);
    expect(find.text('Toevoegen'), findsOneWidget);
    expect(find.text('Aanpassen'), findsOneWidget);

    expect(
      find.text('Nu: 5 g · elke dag om 08:00 · bij het eten'),
      findsOneWidget,
    );
    expect(
      find.text('Wordt: 5 g · elke dag om 07:30 · bij het eten'),
      findsOneWidget,
    );
    expect(find.text('Toepassen'), findsOneWidget);

    expect(find.text('AFGEVINKT'), findsOneWidget);
    expect(find.text('5 g om 08:10'), findsOneWidget);
    expect(find.text('Ongedaan maken'), findsOneWidget);
  });

  for (final (scale, large) in [(1.4, false), (2.0, true)]) {
    testWidgets('they fit a phone of 360 dp at text $scale', (tester) async {
      await pump(tester, scale: scale, largeText: large);
      expect(tester.takeException(), isNull);
    });
  }
}
