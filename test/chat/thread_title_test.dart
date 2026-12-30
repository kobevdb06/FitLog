import 'dart:convert';
import 'dart:io';

import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/util/paths.dart';
import 'package:fitlog/features/chat/data/ai_client.dart';
import 'package:fitlog/features/chat/domain/thread_title.dart';
import 'package:fitlog/features/chat/presentation/chat_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../widget/helpers.dart';

/// The coach names a conversation, in the same answer (DECISIONS 400).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  group('de naam uit het antwoord', () {
    test('gaat eruit en blijft over', () {
      const raw = 'Je zit goed.\n\n<titel>Vraag over eten</titel>';
      expect(answerWithoutTitle(raw), 'Je zit goed.');
      expect(titleIn(raw), 'Vraag over eten');
    });

    test('staat nooit half op het scherm', () {
      const raw = 'Je zit goed.\n<titel>Vraag over eten</titel>';
      for (var i = 12; i <= raw.length; i++) {
        expect(answerWithoutTitle(raw.substring(0, i)).trim(), 'Je zit goed.');
      }
    });

    test('een gewoon kleiner-dan-teken blijft staan', () {
      expect(answerWithoutTitle('Hou het < 80 kg'), 'Hou het < 80 kg');
    });

    test('opgekuist, en geen hele zin', () {
      expect(titleIn('<titel>"vraag  over eten."</titel>'), 'Vraag over eten');
      expect(titleIn('<titel>  </titel>'), isNull);
      expect(titleIn('<titel>${'lang ' * 20}</titel>'), isNull);
      expect(titleIn('Geen naam.'), isNull);
    });
  });

  group('in een gesprek', () {
    late AppDatabase db;
    late ProviderContainer container;
    late List<String> sent;
    late String reply;

    setUp(() async {
      db = createTestDatabase();
      await db.settingsDao.ensureInitialized();
      await db.settingsDao.setApiKey('AQ.Ab8RNiZhX2Mkg');
      sent = [];
      reply = 'Eet nog wat kwark.\n<titel>Vraag over eten</titel>';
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
                sent.add(request.body);
                return http.Response(
                  jsonEncode({
                    'candidates': [
                      {
                        'content': {
                          'parts': [
                            {'text': reply},
                          ],
                        },
                      },
                    ],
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

    tearDown(() async {
      container.dispose();
      await db.close();
    });

    const question = 'Wat heb ik vandaag gegeten en moet ik nog iets bijnemen?';

    Future<void> ask(String id, String text) => container
        .read(coachControllerProvider.notifier)
        .ask(threadId: id, question: text);

    Future<String> start() =>
        container.read(coachControllerProvider.notifier).startThread(question);

    test('na het eerste antwoord heet het zoals de coach zei', () async {
      final id = await start();

      await ask(id, question);

      expect((await db.chatDao.thread(id))!.title, 'Vraag over eten');
      expect(
        (await db.chatDao.messages(id)).last.content,
        'Eet nog wat kwark.',
      );
      expect(sent, hasLength(1), reason: 'geen vraag extra voor de naam');
    });

    test('daarna vraagt de app er niet meer om', () async {
      final id = await start();
      await ask(id, question);

      reply = 'Goed.\n<titel>Iets anders</titel>';
      await ask(id, 'En morgen?');

      expect(sent.last, isNot(contains('nog geen naam')));
      expect((await db.chatDao.thread(id))!.title, 'Vraag over eten');
      expect((await db.chatDao.messages(id)).last.content, 'Goed.');
    });

    test('een naam van jou blijft', () async {
      final id = await start();
      await db.chatDao.renameThread(id, 'Mijn eten');

      await ask(id, question);

      expect((await db.chatDao.thread(id))!.title, 'Mijn eten');
    });

    test(
      'vergat de coach het, dan komt het bij het volgende antwoord',
      () async {
        final id = await start();
        reply = 'Eet nog wat kwark.';
        await ask(id, question);
        expect((await db.chatDao.thread(id))!.title, startsWith('Wat heb ik'));

        reply = 'Ja.\n<titel>Vraag over eten</titel>';
        await ask(id, 'Zeker?');

        expect((await db.chatDao.thread(id))!.title, 'Vraag over eten');
      },
    );
  });
}
