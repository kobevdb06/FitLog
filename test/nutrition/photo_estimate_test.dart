import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/features/chat/data/ai_client.dart';
import 'package:fitlog/features/chat/data/counted_client.dart';
import 'package:fitlog/features/nutrition/data/photo_estimator.dart';
import 'package:fitlog/features/nutrition/domain/photo_estimate.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../widget/helpers.dart';

/// A photo of a plate, estimated: read strictly, sent once with nothing
/// else, and only when everything allows it (DECISIONS 324).
void main() {
  group('the answer', () {
    test('is read as items, with a macro it could not guess left unknown',
        () {
      final estimate = parsePhotoEstimate(
        jsonEncode({
          'items': [
            {
              'name': 'Spaghetti bolognese',
              'grams': 350,
              'kcal': 520,
              'protein': 25,
              'carbs': 70,
              'fat': 15,
            },
            {'name': 'Parmezaan', 'grams': 10, 'kcal': 40},
          ],
          'confidence': 'medium',
          'note': 'De saus is een gok.',
        }),
      );
      expect(estimate.items, hasLength(2));
      expect(estimate.items.first.macros.protein, 25);
      expect(estimate.items.last.macros.protein, isNull);
      expect(estimate.confidence, 'medium');
      expect(estimate.confidenceLabel, 'Redelijk zeker');
      expect(estimate.note, 'De saus is een gok.');
    });

    test('forgives a code fence around it', () {
      final estimate = parsePhotoEstimate(
        '```json\n{"items":[{"name":"Appel","grams":150,"kcal":78}],'
        '"confidence":"high"}\n```',
      );
      expect(estimate.items.single.name, 'Appel');
    });

    test('leaves out a part it cannot store, and refuses an answer with '
        'nothing left', () {
      final estimate = parsePhotoEstimate(
        jsonEncode({
          'items': [
            {'name': 'Goed', 'grams': 100, 'kcal': 100},
            {'name': 'Geen gewicht', 'grams': 0, 'kcal': 100},
            {'name': 'Negatief', 'grams': 100, 'kcal': -5},
            {'name': 'Te veel', 'grams': 100, 'kcal': 9000},
            {'name': 'Rare macro', 'grams': 100, 'kcal': 100, 'fat': 'veel'},
            {'name': '', 'grams': 100, 'kcal': 100},
          ],
        }),
      );
      expect(estimate.items.map((i) => i.name), ['Goed']);
      expect(estimate.confidence, 'low', reason: 'not said is unsure');

      expect(
        () => parsePhotoEstimate(
          jsonEncode({
            'items': [
              {'name': 'Kapot', 'grams': -1, 'kcal': 10},
            ],
          }),
        ),
        throwsA(isA<PhotoEstimateException>()),
      );
    });

    test('is nothing when it is no such JSON, or far too long', () {
      for (final text in [
        'Ik zie een bord pasta.',
        '{"items": "pasta"}',
        '{"items": [',
        '{"items":[]}${' ' * 9000}',
      ]) {
        expect(
          () => parsePhotoEstimate(text),
          throwsA(isA<PhotoEstimateException>()),
          reason: text.substring(0, text.length.clamp(0, 20)),
        );
      }
    });

    test('an empty list is no food seen, not an error', () {
      expect(parsePhotoEstimate('{"items":[]}').items, isEmpty);
    });

    test('names at most twelve parts', () {
      final estimate = parsePhotoEstimate(
        jsonEncode({
          'items': [
            for (var i = 0; i < 20; i++)
              {'name': 'Hap $i', 'grams': 10, 'kcal': 20},
          ],
        }),
      );
      expect(estimate.items, hasLength(12));
    });

    test('another weight takes the values along in proportion', () {
      final item = parsePhotoEstimate(
        '{"items":[{"name":"Rijst","grams":200,"kcal":260,"protein":5}]}',
      ).items.single;
      final more = item.withGrams(300);
      expect(more.grams, 300);
      expect(more.macros.kcal, 390);
      expect(more.macros.protein, 7.5);
      expect(more.macros.fat, isNull);
    });
  });

  group('the request', () {
    late AppDatabase db;
    late List<http.Request> sent;
    late String reply;
    final photo = Uint8List.fromList([0xFF, 0xD8, 1, 2, 3, 0xFF, 0xD9]);

    setUp(() async {
      db = createTestDatabase();
      await db.settingsDao.ensureInitialized();
      sent = [];
      reply = '{"items":[{"name":"Banaan","grams":120,"kcal":105}],'
          '"confidence":"high"}';
    });
    tearDown(() => db.close());

    PhotoEstimator estimator() => PhotoEstimator(
      db: db,
      model: 'gemini-test',
      newClient: (key, provider) => AiClient(
        apiKey: key,
        provider: provider,
        onRequest: () => db.chatDao.noteRequest(DateTime.now()),
        client: MockClient((request) async {
          sent.add(request);
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {'text': reply},
                    ],
                  },
                  'finishReason': 'STOP',
                },
              ],
              'usageMetadata': {
                'promptTokenCount': 300,
                'candidatesTokenCount': 40,
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      ),
    );

    Future<void> allow({
      bool track = true,
      bool photoOk = true,
      String? key = 'AIzaTestKey',
      int? limit,
    }) async {
      await db.settingsDao.updateSettings(
        AppSettingsTableCompanion(
          trackNutrition: Value(track),
          nutritionPhotoOk: Value(photoOk),
          coachDailyLimit: Value(limit),
        ),
      );
      if (key != null) await db.settingsDao.setApiKey(key);
    }

    test('goes once, with the fixed question and the photo, and nothing '
        'else: no history, no tools, no profile', () async {
      await allow();
      final estimate = await estimator().estimate(photo);
      expect(estimate.items.single.name, 'Banaan');

      expect(sent, hasLength(1));
      final body = jsonDecode(sent.single.body) as Map<String, Object?>;
      expect(body.containsKey('tools'), isFalse);
      final system = jsonEncode(body['systemInstruction'] ?? body['system']);
      expect(system, contains('voedingslogboek'));
      final contents = body['contents']! as List;
      expect(contents, hasLength(1), reason: 'one turn, no conversation');
      final parts = (contents.single as Map)['parts'] as List;
      final images = [
        for (final p in parts)
          if ((p as Map).containsKey('inlineData')) p['inlineData'],
      ];
      expect(images, hasLength(1));
      expect((images.single as Map)['data'], base64Encode(photo));
    });

    test('counts in the coach day limit, and stops at it', () async {
      await allow(limit: 1);
      await estimator().estimate(photo);
      final spent = await db.chatDao.usageSince(DateTime(2000));
      expect(spent.requests, 1);

      await expectLater(
        estimator().estimate(photo),
        throwsA(isA<PhotoEstimateException>()),
      );
      expect(sent, hasLength(1), reason: 'nothing past the limit');
    });

    test('sends nothing with nutrition off, without the agreement, or '
        'without a key', () async {
      for (final setup in [
        () => allow(track: false),
        () => allow(photoOk: false),
      ]) {
        await setup();
        await expectLater(
          estimator().estimate(photo),
          throwsA(isA<PhotoEstimateException>()),
        );
      }
      final fresh = createTestDatabase();
      await fresh.settingsDao.ensureInitialized();
      await fresh.settingsDao.updateSettings(
        const AppSettingsTableCompanion(
          trackNutrition: Value(true),
          nutritionPhotoOk: Value(true),
        ),
      );
      final noKey = PhotoEstimator(
        db: fresh,
        model: 'gemini-test',
        newClient: (key, provider) => countedClient(fresh, key, provider),
      );
      await expectLater(
        noKey.estimate(photo),
        throwsA(isA<PhotoEstimateException>()),
      );
      await fresh.close();
      expect(sent, isEmpty);
    });

    test('an answer it cannot read is said, and stores nothing', () async {
      await allow();
      reply = 'Dat ziet er lekker uit!';
      await expectLater(
        estimator().estimate(photo),
        throwsA(isA<PhotoEstimateException>()),
      );
      expect(await db.nutritionDao.entries(from: 0, to: 99999999), isEmpty);
    });
  });
}
