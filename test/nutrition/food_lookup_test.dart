import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/calc/nutrition.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/features/chat/data/ai_client.dart';
import 'package:fitlog/features/nutrition/presentation/nutrition_lookup.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../widget/helpers.dart';

/// Looking up a food at Open Food Facts: what goes out, what comes back,
/// and that nothing goes out unless both switches are on (DECISIONS 320).
void main() {
  late List<http.Request> sent;

  Map<String, Object?> cola({Map<String, Object?>? nutriments}) => {
    'code': '5449000000996',
    'product_name': 'Coca-Cola',
    'brands': 'Coca-Cola, The Coca-Cola Company',
    'nutriments':
        nutriments ??
        {
          'energy-kcal_100g': 42,
          'proteins_100g': 0,
          'carbohydrates_100g': 10.6,
          'fat_100g': '0',
        },
  };

  FoodLookup lookup(http.Response Function(http.Request request) answer) =>
      FoodLookup(
        appVersion: '9.9.9',
        client: MockClient((request) async {
          sent.add(request);
          return answer(request);
        }),
      );

  http.Response json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  setUp(() => sent = []);

  group('a barcode', () {
    test(
      'goes as the path to the one address, with only the fields read, '
      'a User-Agent without a person in it, and no redirect followed',
      () async {
        final product = await lookup(
          (_) => json({'status': 'success', 'product': cola()}),
        ).byBarcode('5449000000996');

        final request = sent.single;
        expect(request.method, 'GET');
        expect(request.url.scheme, 'https');
        expect(request.url.host, 'world.openfoodfacts.org');
        expect(request.url.path, '/api/v3/product/5449000000996');
        expect(
          request.url.queryParameters['fields'],
          'code,product_name,product_name_nl,brands,nutriments',
        );
        expect(
          request.headers['User-Agent'],
          'FitLog/9.9.9 (https://github.com/kobevdb06/FitLog)',
        );
        expect(request.followRedirects, isFalse);
        expect(request.body, isEmpty);

        expect(product!.name, 'Coca-Cola');
        expect(product.brand, 'Coca-Cola', reason: 'the first brand');
        expect(product.kcal100g, 42);
        expect(product.carbs100g, 10.6);
        expect(product.fat100g, 0, reason: 'a number as text is a number');
        expect(product.fiber100g, isNull, reason: 'not there is not 0');
      },
    );

    test('that is not digits does not go out at all', () async {
      final l = lookup((_) => json({}));
      expect(await l.byBarcode('../../x'), isNull);
      expect(await l.byBarcode('123'), isNull);
      expect(sent, isEmpty);
    });

    test('it does not know is nothing, not an error', () async {
      expect(
        await lookup((_) => json({'status': 'failure'}, 404))
            .byBarcode('5449000000996'),
        isNull,
      );
      expect(
        await lookup((_) => json({'status': 'failure', 'product': null}))
            .byBarcode('5449000000996'),
        isNull,
      );
    });

    test('takes the Dutch name, and kcal from kJ when that is all', () async {
      final product = await lookup(
        (_) => json({
          'product': {
            ...cola(nutriments: {'energy-kj_100g': 418.4, 'proteins_100g': -3}),
            'product_name_nl': 'Cola',
          },
        }),
      ).byBarcode('5449000000996');
      expect(product!.name, 'Cola');
      expect(product.kcal100g, closeTo(100, 1e-9));
      expect(product.protein100g, isNull, reason: 'below zero is no value');
    });

    test(
      'busy or away says try again later; that is not "not found"',
      () async {
        for (final status in [429, 503, 500]) {
          await expectLater(
            lookup((_) => json({}, status)).byBarcode('5449000000996'),
            throwsA(
              isA<FoodLookupException>().having((e) => e.later, 'later', true),
            ),
          );
        }
        await expectLater(
          lookup((_) => http.Response('<html>', 200))
              .byBarcode('5449000000996'),
          throwsA(isA<FoodLookupException>()),
        );
      },
    );

    test('an answer that is no product is not "not found"', () async {
      await expectLater(
        lookup((_) => json({'error': 'temporarily unavailable'}))
            .byBarcode('5449000000996'),
        throwsA(
          isA<FoodLookupException>().having((e) => e.later, 'later', true),
        ),
      );
      await expectLater(
        lookup((_) => json({'error': 'nope'})).search('cola'),
        throwsA(isA<FoodLookupException>()),
      );
    });

    test(
      'a product or a list it cannot read is not "not found" either',
      () async {
        await expectLater(
          lookup((_) => json({'status': 'success', 'product': {}}))
              .byBarcode('5449000000996'),
          throwsA(isA<FoodLookupException>()),
        );
        await expectLater(
          lookup(
            (_) => json({
              'products': [{}],
            }),
          ).search('cola'),
          throwsA(isA<FoodLookupException>()),
        );
        expect(
          await lookup((_) => json({'products': []})).search('cola'),
          isEmpty,
          reason: 'an empty list is nothing found',
        );
      },
    );

    test('the time limit holds for the whole answer, not each piece', () async {
      final slow = FoodLookup(
        appVersion: 'test',
        timeout: const Duration(milliseconds: 200),
        client: MockClient.streaming((request, body) async {
          // A piece every 100 ms, for ever: never quiet long enough to
          // trip a per-piece limit.
          final pieces = Stream<List<int>>.periodic(
            const Duration(milliseconds: 100),
            (_) => utf8.encode(' '),
          );
          return http.StreamedResponse(pieces, 200);
        }),
      );
      final clock = Stopwatch()..start();
      await expectLater(
        slow.byBarcode('5449000000996'),
        throwsA(
          isA<FoodLookupException>().having((e) => e.later, 'later', true),
        ),
      );
      expect(clock.elapsedMilliseconds, lessThan(2000));
    });

    test('an answer far bigger than asked for is refused', () async {
      await expectLater(
        lookup((_) => http.Response('x' * (600 * 1024), 200))
            .byBarcode('5449000000996'),
        throwsA(isA<FoodLookupException>()),
      );
    });
  });

  test(
    'a search goes as the term, for twenty, and reads what it can',
    () async {
      final found = await lookup(
        (_) => json({
          'products': [
            cola(),
            {'code': '', 'product_name': 'Zonder code'},
            {'code': '96385074'},
          ],
        }),
      ).search('  cola zero ');
      final request = sent.single;
      expect(request.url.host, 'world.openfoodfacts.org');
      expect(request.url.path, '/cgi/search.pl');
      expect(request.url.queryParameters['search_terms'], 'cola zero');
      expect(request.url.queryParameters['page_size'], '20');
      expect(request.followRedirects, isFalse);
      expect(found.map((p) => p.name), ['Coca-Cola']);

      expect(await lookup((_) => json({})).search('   '), isEmpty);
      expect(sent, hasLength(1), reason: 'an empty term goes nowhere');
    },
  );

  group('the switches', () {
    late AppDatabase db;

    setUp(() async {
      db = createTestDatabase();
      await db.settingsDao.ensureInitialized();
    });
    tearDown(() => db.close());

    NutritionLookup gate() => NutritionLookup(
      db: db,
      settings: () => db.settingsDao.ensureInitialized(),
      newLookup: () =>
          lookup((_) => json({'status': 'success', 'product': cola()})),
    );

    Future<void> set({required bool track, required bool online}) =>
        db.settingsDao.updateSettings(
          AppSettingsTableCompanion(
            trackNutrition: Value(track),
            nutritionOnline: Value(online),
          ),
        );

    test('nothing goes out with nutrition off, or online off', () async {
      for (final (track, online) in [
        (false, false),
        (false, true),
        (true, false),
      ]) {
        await set(track: track, online: online);
        final result = await gate().barcode('5449000000996');
        expect(result, isA<NotFound>());
        expect((result as NotFound).lookedUp, isFalse);
        expect(await gate().search('cola'), isEmpty);
      }
      expect(sent, isEmpty);
    });

    test('a barcode of your own never goes out, archived too', () async {
      await set(track: true, online: true);
      final id = await db.nutritionDao.saveFood(
        const FoodDraft(
          name: 'Cola',
          barcode: '5449000000996',
          kcal100g: 42,
          source: FoodSource.openFoodFacts,
        ),
      );
      await db.nutritionDao.setArchived(id, archived: true);
      final result = await gate().barcode('5449000000996');
      expect(result, isA<FoundLocally>());
      expect(sent, isEmpty);
    });

    test('with both on, a barcode you do not have is asked once, and not '
        'stored by asking', () async {
      await set(track: true, online: true);
      final result = await gate().barcode('5449000000996');
      expect((result as FoundOnline).product.name, 'Coca-Cola');
      expect(sent, hasLength(1));
      expect(await db.nutritionDao.foodByBarcode('5449000000996'), isNull);
    });

    test('a product picked is kept once, as from Open Food Facts', () async {
      final product = OffProduct.fromJson(cola())!;
      final draft = draftOf(product)!;
      expect(draft.source, FoodSource.openFoodFacts);
      final first = await keepFood(db.nutritionDao, draft);
      final again = await keepFood(db.nutritionDao, draft);
      expect(again.id, first.id, reason: 'one barcode, one product');
      expect(first.source, FoodSource.openFoodFacts);

      final noKcal = OffProduct.fromJson(cola(nutriments: {}))!;
      expect(draftOf(noKcal), isNull, reason: 'kcal first, by you');
      expect(partialDraftOf(noKcal).name, 'Coca-Cola');
    });
  });
}
