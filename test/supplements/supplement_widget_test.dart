import 'dart:convert';

import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/features/supplements/data/supplement_widget.dart';
import 'package:fitlog/features/supplements/domain/supplement.dart';
import 'package:flutter_test/flutter_test.dart';

/// What the widget on the home screen gets: counts and hours for today and
/// the week ahead, and never a name (DECISIONS 319).
void main() {
  const monday = 20261130;

  Supplement supplement(String name, List<SupplementMomentRow> moments) =>
      Supplement(
        SupplementRow(
          id: name,
          name: name,
          unit: 'g',
          withFood: 'any',
          paused: false,
          sortOrder: 0,
          createdAt: DateTime(2026, 10, 1).millisecondsSinceEpoch,
          updatedAt: 0,
        ),
        moments,
      );

  SupplementMomentRow at(String id, int minute, {int weekdays = 0x7F}) =>
      SupplementMomentRow(
        id: id,
        supplementId: 'x',
        kind: 'time',
        minuteOfDay: minute,
        amount: 5,
        weekdays: weekdays,
        sortOrder: 0,
      );

  final supplements = [
    supplement('Creatine', [at('c', 480)]),
    supplement('Magnesium', [at('m', 1260, weekdays: 0x01)]), // Mondays
    supplement('Eiwitshake', [
      const SupplementMomentRow(
        id: 's',
        supplementId: 'x',
        kind: 'after_workout',
        amount: 1,
        weekdays: 0x7F,
        sortOrder: 0,
      ),
    ]),
  ];

  Map<String, Object?> plan({
    List<SupplementIntakeRow> intakes = const [],
    bool trained = false,
    bool pin = false,
    List<Supplement>? list,
  }) => jsonDecode(
    widgetPlan(
      today: monday,
      supplements: list ?? supplements,
      todayIntakes: intakes,
      trainedToday: trained,
      pin: pin,
    ),
  ) as Map<String, Object?>;

  test('today: how many, how many taken, and the hours still open', () {
    final today =
        (plan(
                  intakes: [
                    SupplementIntakeRow(
                      id: 'i',
                      supplementId: 'Creatine',
                      momentId: 'c',
                      day: monday,
                      takenAt: DateTime(2026, 11, 30, 8).millisecondsSinceEpoch,
                      skipped: false,
                      amount: 5,
                      createdAt: 0,
                    ),
                  ],
                )['days']!
                as Map)['$monday']
            as Map;
    expect(today['total'], 2);
    expect(today['taken'], 1);
    expect(today['slots'], [
      {'minute': 480, 'open': 0},
      {'minute': 1260, 'open': 1},
    ]);
  });

  test('a dose after a workout counts today once you trained, and not on '
      'the days ahead', () {
    final days = plan(trained: true)['days']! as Map;
    expect((days['$monday'] as Map)['total'], 3);
    expect((days['${addDays(monday, 1)}'] as Map)['total'], 1);
    expect(days, hasLength(kWidgetDays));
  });

  test('it never carries a name', () {
    final raw = widgetPlan(
      today: monday,
      supplements: supplements,
      todayIntakes: const [],
      trainedToday: true,
      pin: false,
    );
    for (final name in ['Creatine', 'Magnesium', 'Eiwitshake']) {
      expect(raw, isNot(contains(name)));
    }
  });

  test('says whether there is a PIN, and when there is nothing at all', () {
    expect(plan(pin: true)['pin'], isTrue);
    expect(plan(list: const [])['empty'], isTrue);
    expect(plan(), isNot(contains('empty')));
  });
}
