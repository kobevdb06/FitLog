import 'package:fitlog/features/news/domain/news.dart';
import 'package:fitlog/features/news/presentation/tour_example_screen.dart';
import 'package:fitlog/features/settings/presentation/about_screen.dart';
import 'package:flutter_test/flutter_test.dart';

NewsItem _big(String id, int rank) => NewsItem(
  id: id,
  title: id,
  rank: rank,
  stop: const NewsStop(route: '/start', spot: 'x', text: 'x'),
);

/// The list of what is new, and the order the tour takes (DECISIONS 406).
void main() {
  group('the list', () {
    final all = [for (final version in kNews) ...version.items];

    test('this version is in it', () {
      expect(
        kNews.first.version,
        AboutScreen.appVersion,
        reason:
            'A new version: add it at the top of kNews in '
            'lib/features/news/domain/news.dart, with what is new in it. '
            'Nothing to notice? Then with an empty list.',
      );
    });

    test('the newest version comes first, and none twice', () {
      for (var i = 1; i < kNews.length; i++) {
        expect(
          isLater(kNews[i - 1].version, kNews[i].version),
          isTrue,
          reason: '${kNews[i].version} stands in the wrong place',
        );
        expect(kNews[i].date.isAfter(kNews[i - 1].date), isFalse);
      }
    });

    test('no id is there twice, and each can be kept', () {
      final ids = [for (final item in all) item.id];
      expect(ids.toSet().length, ids.length);
      for (final id in ids) {
        expect(id, matches(RegExp(r'^[a-z0-9-]+$')));
      }
    });

    test('of no two stops it is unclear which comes first', () {
      final ranks = [
        for (final item in all)
          if (item.isBig) item.rank,
      ];
      expect(ranks.toSet().length, ranks.length);
    });

    test('every example there is a stop for exists, and the other way', () {
      const prefix = '/rondleiding/';
      expect(
        {
          for (final item in all)
            if (item.stop?.route case final route?
                when route.startsWith(prefix))
              route.substring(prefix.length),
        },
        {for (final example in TourExample.values) example.wire},
      );
    });
  });

  test('which version is later', () {
    expect(isLater('1.92.0', '1.91.3'), isTrue);
    expect(isLater('1.100.0', '1.99.2'), isTrue);
    expect(isLater('2.0.0', '1.99.2'), isTrue);
    expect(isLater('1.92.0', '1.92.0'), isFalse);
    expect(isLater('1.91.3', '1.92.0'), isFalse);
  });

  test('what came after the version you had', () {
    final news = [
      NewsVersion('1.3.0', DateTime(2026, 3), [_big('c', 1)]),
      NewsVersion('1.2.0', DateTime(2026, 2), [_big('b', 2)]),
      NewsVersion('1.1.0', DateTime(2026), [_big('a', 3)]),
    ];
    List<String> after(String? before) => [
      for (final item in newsAfter(before, news: news)) item.id,
    ];
    expect(after('1.1.0'), ['c', 'b']);
    expect(after('1.1.5'), ['c', 'b']);
    expect(after('1.3.0'), isEmpty);
    expect(after(null), ['c', 'b', 'a']);
  });

  group('the plan', () {
    final items = [
      for (var i = 12; i > 0; i--) _big('$i', i),
      const NewsItem(id: 'klein', title: 'klein'),
    ];
    List<String> ids(TourPlan? plan) => [
      for (final item in plan!.stops) item.id,
    ];

    test('five at a time, the largest first', () {
      final first = planTour(items)!;
      expect(ids(first), ['1', '2', '3', '4', '5']);
      expect((first.at, first.later, first.rest, first.total), (0, 7, 8, 13));

      final second = planTour(items, seen: {'1', '2', '3', '4', '5'})!;
      expect(ids(second), ['6', '7', '8', '9', '10']);
      expect((second.rest, second.total), (3, 13));

      final last = planTour(items, seen: {for (var i = 1; i < 11; i++) '$i'})!;
      expect(ids(last), ['11', '12']);
      expect(last.later, 0);
    });

    test('left halfway it goes on with the same five', () {
      final plan = planTour(items, seen: {'1', '2'})!;
      expect(ids(plan), ['1', '2', '3', '4', '5']);
      expect(plan.at, 2);
    });

    test('what is on already is left out, unless you saw it', () {
      bool skip(NewsItem item) => item.id == '2';
      expect(ids(planTour(items, skip: skip)), ['1', '3', '4', '5', '6']);
      // Switched on in the tour itself: the others stay where they were.
      expect(ids(planTour(items, skip: skip, seen: {'1', '2'})), [
        '1',
        '2',
        '3',
        '4',
        '5',
      ]);
    });

    test('nothing large left, no tour', () {
      expect(planTour(const []), isNull);
      expect(planTour(const [NewsItem(id: 'klein', title: 'klein')]), isNull);
      expect(
        planTour(items, seen: {for (final item in items) item.id}),
        isNull,
      );
    });
  });
}
