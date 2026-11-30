import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/util/notification_service.dart';
import 'package:fitlog/features/supplements/domain/reminder_plan.dart';
import 'package:fitlog/features/supplements/domain/supplement.dart';
import 'package:flutter_test/flutter_test.dart';

/// The rules of supplements: what is due when, how faithfully it was taken,
/// how long the stock lasts, and which reminders to plan (DECISIONS 314-316).
void main() {
  // Monday 30 November 2026.
  const monday = 20261130;

  Supplement supplement(
    String name, {
    List<SupplementMomentRow> moments = const [],
    String unit = 'g',
    String withFood = 'any',
    double? stock,
    int? lastDay,
    bool paused = false,
    DateTime? created,
  }) => Supplement(
    SupplementRow(
      id: name,
      name: name,
      unit: unit,
      withFood: withFood,
      stock: stock,
      lastDay: lastDay,
      paused: paused,
      sortOrder: 0,
      createdAt: (created ?? DateTime(2026, 10, 1)).millisecondsSinceEpoch,
      updatedAt: 0,
    ),
    moments,
  );

  SupplementMomentRow at(
    String id,
    int minute, {
    double amount = 5,
    int weekdays = 0x7F,
    String of = 'x',
  }) => SupplementMomentRow(
    id: id,
    supplementId: of,
    kind: 'time',
    minuteOfDay: minute,
    amount: amount,
    weekdays: weekdays,
    sortOrder: 0,
  );

  SupplementMomentRow afterWorkout(String id, {double amount = 1}) =>
      SupplementMomentRow(
        id: id,
        supplementId: 'x',
        kind: 'after_workout',
        amount: amount,
        weekdays: 0x7F,
        sortOrder: 0,
      );

  SupplementIntakeRow intake(
    String supplementId,
    String momentId,
    int day, {
    DateTime? takenAt,
    bool skipped = false,
    double amount = 5,
  }) => SupplementIntakeRow(
    id: '$supplementId-$momentId-$day',
    supplementId: supplementId,
    momentId: momentId,
    day: day,
    takenAt: skipped
        ? null
        : (takenAt ?? DateTime(2026)).millisecondsSinceEpoch,
    skipped: skipped,
    amount: amount,
    createdAt: 0,
  );

  group('amounts', () {
    test('are written the Dutch way, without zeros they do not need', () {
      expect(SupplementUnit.g.amount(5), '5 g');
      expect(SupplementUnit.ml.amount(2.5), '2,5 ml');
      expect(SupplementUnit.capsule.amount(1), '1 capsule');
      expect(SupplementUnit.capsule.amount(2), '2 capsules');
      expect(SupplementUnit.ug.amount(0.25), '0,25 µg');
      expect(SupplementUnit.scoop.amount(1.5), '1,5 scheppen');
    });

    test('are read with a comma or a point, and only above zero', () {
      expect(parseSupplementNumber('2,5'), 2.5);
      expect(parseSupplementNumber(' 5 '), 5);
      expect(parseSupplementNumber('0'), isNull);
      expect(parseSupplementNumber('vijf'), isNull);
    });
  });

  group('what is due', () {
    test('a moment at an hour on its weekdays only', () {
      final creatine = supplement(
        'Creatine',
        moments: [at('m', 480, weekdays: 0x01)], // Mondays
      );
      expect(creatine.dueOn(monday, trained: false), hasLength(1));
      expect(creatine.dueOn(monday + 1, trained: false), isEmpty);
    });

    test('a dose after a workout only on a day you trained', () {
      final shake = supplement('Eiwitshake', moments: [afterWorkout('m')]);
      expect(shake.dueOn(monday, trained: false), isEmpty);
      expect(shake.dueOn(monday, trained: true), hasLength(1));
    });

    test(
      'nothing while paused, after its last day, or before it was added',
      () {
        final moments = [at('m', 480)];
        expect(
          supplement(
            'A',
            moments: moments,
            paused: true,
          ).dueOn(monday, trained: false),
          isEmpty,
        );
        expect(
          supplement(
            'B',
            moments: moments,
            lastDay: monday - 1,
          ).dueOn(monday, trained: false),
          isEmpty,
        );
        expect(
          supplement(
            'C',
            moments: moments,
            lastDay: monday,
          ).dueOn(monday, trained: false),
          hasLength(1),
          reason: 'the last day itself still counts',
        );
        expect(
          supplement(
            'D',
            moments: moments,
            created: DateTime(2026, 12, 1, 9),
          ).dueOn(monday, trained: false),
          isEmpty,
        );
      },
    );

    test('groups by hour in the order of the day, after a workout between '
        'the day and the evening, a night hour last', () {
      final groups = dosesOn(
        monday,
        [
          supplement('Magnesium', moments: [at('evening', 21 * 60)]),
          supplement('Creatine', moments: [at('morning', 8 * 60)]),
          supplement('Shake', moments: [afterWorkout('after')]),
          supplement('Melatonine', moments: [at('night', 60)]),
        ],
        const [],
        trained: true,
      );
      expect(
        [for (final g in groups) g.title],
        ['Ochtend · 08:00', 'Na je workout', 'Avond · 21:00', 'Nacht · 01:00'],
      );
    });

    test('a dose carries what became of it', () {
      final groups = dosesOn(
        monday,
        [
          supplement('Creatine', moments: [at('m', 480)]),
        ],
        [intake('Creatine', 'm', monday)],
        trained: false,
      );
      expect(groups.single.doses.single.taken, isTrue);
    });
  });

  group('faithfulness', () {
    final creatine = supplement(
      'Creatine',
      moments: [at('m', 480)],
      created: DateTime(2026, 11, 20, 10),
    );

    test(
      'counts the days with every dose taken, from the day it was added',
      () {
        final faith = Faithfulness.of(
          creatine,
          today: monday,
          intakes: [
            for (var day = 20261120; day <= 20261128; day++)
              intake('Creatine', 'm', day),
            intake('Creatine', 'm', 20261129, skipped: true),
          ],
          trainedDays: const {},
          days: 30,
        );
        // 20 to 29 November: nine taken, one skipped; today still open.
        expect(faith.taken, 9);
        expect(faith.counted, 10);
        expect(faith.percent, 90);
        expect(faith.states.last, DayState.open);
        expect(faith.states.first, DayState.none);
        expect(faith.streak, 0, reason: 'yesterday was skipped');
      },
    );

    test('a forgotten day ends a streak; a day with nothing due does not', () {
      final mondays = supplement(
        'Vitamine D3',
        moments: [at('m', 480, weekdays: 0x01)],
        created: DateTime(2026, 11, 1, 10),
      );
      final faith = Faithfulness.of(
        mondays,
        today: monday,
        intakes: [
          intake('Vitamine D3', 'm', 20261130),
          intake('Vitamine D3', 'm', 20261123),
          intake('Vitamine D3', 'm', 20261116),
        ],
        trainedDays: const {},
        days: 30,
      );
      // 9 November was a Monday without a tick.
      expect(faith.streak, 3);
      expect(faith.states[faith.states.length - 1 - 21], DayState.missed);
    });
  });

  group('stock', () {
    test('lasts as long as the daily use allows', () {
      final creatine = supplement(
        'Creatine',
        moments: [at('m', 480, amount: 5)],
        stock: 115,
      );
      expect(dailyUse(creatine, workoutsPerWeek: 0), 5);
      expect(daysLeft(creatine, workoutsPerWeek: 0), 23);
    });

    test('a dose after a workout counts as often as you train', () {
      final shake = supplement(
        'Shake',
        moments: [afterWorkout('m', amount: 1)],
        stock: 12,
      );
      expect(daysLeft(shake, workoutsPerWeek: 3.5), 24);
    });

    test('says nothing without a stock, or while paused', () {
      expect(
        daysLeft(supplement('A', moments: [at('m', 480)]), workoutsPerWeek: 0),
        isNull,
      );
      expect(
        daysLeft(
          supplement('B', moments: [at('m', 480)], stock: 10, paused: true),
          workoutsPerWeek: 0,
        ),
        isNull,
      );
    });
  });

  group('reminders', () {
    final supplements = [
      supplement('Creatine', moments: [at('c', 8 * 60)], withFood: 'food'),
      supplement(
        'Vitamine D3',
        moments: [at('d', 8 * 60, amount: 1)],
        unit: 'tablet',
        withFood: 'food',
      ),
      supplement(
        'Magnesium',
        moments: [at('g', 21 * 60, amount: 2)],
        unit: 'capsule',
      ),
      supplement('Shake', moments: [afterWorkout('s')]),
    ];

    test('one per hour, with every dose of it, from now on', () {
      final plan = planReminders(
        now: DateTime(2026, 11, 30, 7),
        supplements: supplements,
        intakes: const [],
        days: 2,
      );
      expect(
        [for (final r in plan) r.at],
        [
          DateTime(2026, 11, 30, 8),
          DateTime(2026, 11, 30, 21),
          DateTime(2026, 12, 1, 8),
          DateTime(2026, 12, 1, 21),
        ],
      );
      expect(plan.first.title, 'Je supplementen van 08:00');
      expect(
        plan.first.body,
        'Creatine 5 g, Vitamine D3 1 tablet · bij het eten',
      );
      expect(plan[1].body, 'Magnesium 2 capsules');
    });

    test('an hour already past, or done, has none; what is left of it is '
        'still asked', () {
      final plan = planReminders(
        now: DateTime(2026, 11, 30, 7),
        supplements: supplements,
        intakes: [intake('Creatine', 'c', monday)],
        days: 1,
      );
      expect(plan.first.body, 'Vitamine D3 1 tablet · bij het eten');

      final later = planReminders(
        now: DateTime(2026, 11, 30, 9),
        supplements: supplements,
        intakes: const [],
        days: 1,
      );
      expect([for (final r in later) r.minute], [21 * 60]);
    });

    test('an hour before the day turns goes off on the calendar day after', () {
      expect(reminderTime(monday, 60), DateTime(2026, 12, 1, 1));
      expect(reminderTime(monday, 23 * 60), DateTime(2026, 11, 30, 23));
    });

    test('a fortnight of them never shares an id', () {
      final plan = planReminders(
        now: DateTime(2026, 11, 30, 7),
        supplements: supplements,
        intakes: const [],
      );
      expect(plan, hasLength(kReminderDays * 2));
      expect({for (final r in plan) r.id}, hasLength(plan.length));
      expect(
        plan.every((r) => NotificationService.isSupplementReminder(r.id)),
        isTrue,
      );
    });

    test('the payload says where it is from, and carries its own words', () {
      final reminder = planReminders(
        now: DateTime(2026, 11, 30, 7),
        supplements: supplements,
        intakes: const [],
        days: 1,
      ).first;
      expect(
        reminder.payload(pin: true),
        'supplements:20261130:480:1\n'
        'Je supplementen van 08:00\n'
        'Creatine 5 g, Vitamine D3 1 tablet · bij het eten',
      );
    });
  });
}
