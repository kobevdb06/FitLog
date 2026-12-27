import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/util/notification_service.dart';
import 'package:fitlog/core/util/supplement_ticks.dart';
import 'package:fitlog/features/supplements/data/supplement_reminders.dart';
import 'package:fitlog/features/supplements/data/supplement_widget.dart';
import 'package:fitlog/features/supplements/domain/reminder_plan.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// Saving, ticking off and the stock, and the reminders kept in step with
/// them (DECISIONS 314, 315).
void main() {
  late AppDatabase db;
  late Directory dir;
  late _Notices notices;
  late PendingSupplementTicks ticks;
  var now = DateTime(2026, 11, 30, 7);

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    dir = await Directory.systemTemp.createTemp('supplements');
    ticks = PendingSupplementTicks(File('${dir.path}/ticks.json'));
    notices = _Notices();
    now = DateTime(2026, 11, 30, 7);
  });

  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  SupplementReminders reminders({
    bool pin = false,
    SupplementWidgetSink? widget,
  }) => SupplementReminders(
    db: db,
    notices: notices,
    ticks: () async => ticks,
    hasPin: () async => pin,
    widget: widget,
    clock: () => now,
  );

  Future<String> creatine({double? stock = 115}) => db.supplementsDao.save(
    name: 'Creatine',
    unit: 'g',
    withFood: 'food',
    stock: stock,
    moments: const [
      SupplementMomentDraft(kind: 'time', minuteOfDay: 480, amount: 5),
    ],
    now: DateTime(2026, 11, 1),
  );

  Future<String> momentOf(String id) async =>
      (await db.supplementsDao.moments())
          .firstWhere((m) => m.supplementId == id)
          .id;

  group('Over 30 min', () {
    test('outlasts opening FitLog, until the dose is taken', () async {
      final id = await creatine();
      final notice = NotificationService.supplementNotificationId(
        DateTime(2026, 11, 30),
        480,
      );
      // Past its hour: it was put off to half past.
      now = DateTime(2026, 11, 30, 8, 10);
      await reminders().sync();
      expect(notices.lastKeep!(notice), isTrue);

      await db.supplementsDao.take(
        supplementId: id,
        momentId: await momentOf(id),
        day: 20261130,
        amount: 5,
        at: now,
      );
      await reminders().sync();
      expect(notices.lastKeep!(notice), isFalse);
    });

    test('goes when the reminders are switched off', () async {
      await creatine();
      await db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(supplementReminders: Value(false)),
      );
      now = DateTime(2026, 11, 30, 8, 10);
      await reminders().sync();
      expect(
        notices.lastKeep!(
          NotificationService.supplementNotificationId(
            DateTime(2026, 11, 30),
            480,
          ),
        ),
        isFalse,
      );
    });

    test('the mark is on the first line, once, and leaves the words', () {
      const payload = 'supplements:20261130:480:1\nTitel\nTekst';
      expect(NotificationService.isSnoozed(payload), isFalse);
      final later = NotificationService.snoozed(payload);
      expect(NotificationService.isSnoozed(later), isTrue);
      expect(NotificationService.snoozed(later), later);
      expect(later.split('\n').skip(1), ['Titel', 'Tekst']);
      expect(later.split('\n').first.split(':')[3], '1');
    });
  });

  group('the logbook', () {
    test('a dose taken comes off the stock, and back when undone', () async {
      final id = await creatine();
      final moment = await momentOf(id);
      final dao = db.supplementsDao;

      await dao.take(
        supplementId: id,
        momentId: moment,
        day: 20261130,
        amount: 5,
        at: now,
      );
      expect((await dao.byId(id))!.stock, 110);

      // Taken again with more: only the difference.
      await dao.take(
        supplementId: id,
        momentId: moment,
        day: 20261130,
        amount: 7,
        at: now,
      );
      expect((await dao.byId(id))!.stock, 108);
      expect(await dao.intakes(from: 20261130, to: 20261130), hasLength(1));

      await dao.skip(
        supplementId: id,
        momentId: moment,
        day: 20261130,
        amount: 5,
      );
      expect((await dao.byId(id))!.stock, 115, reason: 'skipped uses none');

      await dao.take(
        supplementId: id,
        momentId: moment,
        day: 20261130,
        amount: 5,
        at: now,
      );
      await dao.clear(supplementId: id, momentId: moment, day: 20261130);
      expect((await dao.byId(id))!.stock, 115);
      expect(await dao.intakes(from: 20261130, to: 20261130), isEmpty);
    });

    test(
      'a changed supplement keeps the history of the moments it keeps',
      () async {
        final id = await creatine();
        final moment = await momentOf(id);
        await db.supplementsDao.take(
          supplementId: id,
          momentId: moment,
          day: 20261129,
          amount: 5,
          at: now,
        );

        await db.supplementsDao.save(
          id: id,
          name: 'Creatine monohydraat',
          unit: 'g',
          withFood: 'any',
          stock: 110,
          moments: [
            SupplementMomentDraft(
              id: moment,
              kind: 'time',
              minuteOfDay: 450,
              amount: 5,
            ),
            const SupplementMomentDraft(kind: 'after_workout', amount: 3),
          ],
        );
        final moments = await db.supplementsDao.moments();
        expect(moments, hasLength(2));
        expect(moments.first.id, moment);
        expect(moments.first.minuteOfDay, 450);
        final history = await db.supplementsDao.intakes(
          from: 20261129,
          to: 20261129,
        );
        expect(history.single.momentId, moment);
      },
    );

    test('a moment taken away leaves what was taken for it', () async {
      final id = await creatine();
      final moment = await momentOf(id);
      await db.supplementsDao.take(
        supplementId: id,
        momentId: moment,
        day: 20261129,
        amount: 5,
        at: now,
      );
      await db.supplementsDao.save(
        id: id,
        name: 'Creatine',
        unit: 'g',
        withFood: 'any',
        moments: const [
          SupplementMomentDraft(kind: 'time', minuteOfDay: 1200, amount: 5),
        ],
      );
      final history = await db.supplementsDao.intakes(
        from: 20261129,
        to: 20261129,
      );
      expect(history.single.momentId, isNull);
      expect(history.single.takenAt, isNotNull);
    });

    test('deleting it takes its history along', () async {
      final id = await creatine();
      await db.supplementsDao.take(
        supplementId: id,
        momentId: await momentOf(id),
        day: 20261130,
        amount: 5,
        at: now,
      );
      await db.supplementsDao.deleteSupplement(id);
      expect(await db.supplementsDao.moments(), isEmpty);
      expect(
        await db.supplementsDao.intakes(from: 20261130, to: 20261130),
        isEmpty,
      );
    });
  });

  group('the reminders', () {
    test(
      'are planned for the coming days, and planned anew each time',
      () async {
        await creatine();
        await reminders().sync();
        expect(notices.planned, hasLength(kReminderDays));
        expect(notices.planned.first.at, DateTime(2026, 11, 30, 8));
        expect(notices.cancels, 1);

        await reminders().sync();
        expect(notices.cancels, 2);
      },
    );

    test(
      'a dose taken before its hour takes today\'s reminder with it',
      () async {
        final id = await creatine();
        await db.supplementsDao.take(
          supplementId: id,
          momentId: await momentOf(id),
          day: 20261130,
          amount: 5,
          at: now,
        );
        await reminders().sync();
        expect(notices.planned.first.at, DateTime(2026, 12, 1, 8));
        expect(
          notices.lastSettled!(notices.planned.first.id),
          isFalse,
          reason: 'tomorrow\'s is still waiting',
        );
      },
    );

    test('none when switched off, and those in the shade go', () async {
      await creatine();
      await db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(supplementReminders: Value(false)),
      );
      await reminders().sync();
      expect(notices.planned, isEmpty);
      expect(notices.lastSettled!(123), isTrue);
    });

    test('the widget on the home screen gets the plan each time', () async {
      await creatine();
      final widget = _Widget();
      await reminders(widget: widget, pin: true).sync();
      expect(widget.plans, hasLength(1));
      expect(widget.plans.single, contains('"pin":true'));
      expect(widget.plans.single, contains('"20261130"'));
      expect(widget.plans.single, isNot(contains('Creatine')));
    });

    test('"Genomen" with a PIN opens the app', () async {
      await creatine();
      await reminders(pin: true).sync();
      expect(notices.pins.every((pin) => pin), isTrue);
    });

    test('a stock under a week says so, once', () async {
      await creatine(stock: 30); // six days at 5 g
      await reminders().sync();
      await reminders().sync();
      expect(notices.warned, ['Creatine is bijna op']);

      // Bought more: it may say so again when it runs low again.
      final id = (await db.supplementsDao.supplements()).single.id;
      await db.supplementsDao.restock(id, 20);
      await reminders().sync();
      expect(notices.warned, hasLength(2));
    });
  });

  group('a tick in a notification', () {
    test(
      'is written into the logbook once it is open, and forgotten',
      () async {
        final id = await creatine();
        await ticks.add(
          SupplementTick(
            day: 20261130,
            minute: 480,
            at: DateTime(2026, 11, 30, 8, 2),
          ),
        );
        expect(await reminders().applyPending(), isTrue);

        final taken = await db.supplementsDao.intakes(
          from: 20261130,
          to: 20261130,
        );
        expect(taken.single.supplementId, id);
        expect(
          taken.single.takenAt,
          DateTime(2026, 11, 30, 8, 2).millisecondsSinceEpoch,
        );
        expect((await db.supplementsDao.byId(id))!.stock, 110);
        expect(await ticks.read(), isEmpty);
        expect(await reminders().applyPending(), isFalse);
      },
    );

    test('a file that cannot be read is cleared, not kept for ever', () async {
      await creatine();
      await ticks.file.writeAsString('[{"day":');
      expect(await reminders().applyPending(), isFalse);
      expect(await ticks.file.exists(), isFalse);
    });

    test('leaves a dose already settled as it was', () async {
      final id = await creatine();
      await db.supplementsDao.skip(
        supplementId: id,
        momentId: await momentOf(id),
        day: 20261130,
        amount: 5,
      );
      await ticks.add(SupplementTick(day: 20261130, minute: 480, at: now));
      await reminders().applyPending();
      final row = (await db.supplementsDao.intakes(
        from: 20261130,
        to: 20261130,
      )).single;
      expect(row.skipped, isTrue);
    });
  });
}

class _Notices implements SupplementNotices {
  final planned = <PlannedReminder>[];
  final pins = <bool>[];
  final warned = <String>[];
  var cancels = 0;
  bool Function(int id)? lastSettled;
  bool Function(int id)? lastKeep;

  @override
  Future<void> cancelPlanned({
    bool Function(int id)? settled,
    bool Function(int id)? keepSnoozed,
  }) async {
    cancels++;
    lastSettled = settled;
    lastKeep = keepSnoozed;
    planned.clear();
    pins.clear();
  }

  @override
  Future<void> plan(PlannedReminder reminder, {required bool pin}) async {
    planned.add(reminder);
    pins.add(pin);
  }

  @override
  Future<void> lowStock({
    required int id,
    required String title,
    required String body,
  }) async => warned.add(title);
}

class _Widget implements SupplementWidgetSink {
  final plans = <String>[];

  @override
  Future<void> push(String plan) async => plans.add(plan);
}
