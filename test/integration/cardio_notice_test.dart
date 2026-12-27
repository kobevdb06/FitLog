import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/calc/cardio.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/security/secret_store.dart';
import 'package:fitlog/features/cardio/domain/cardio_notice_text.dart';
import 'package:fitlog/features/cardio/presentation/cardio_notice.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// The notification of a running cardio session: what it says, when it is
/// posted again, and Pauze in it (DECISIONS 388).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  final t0 = DateTime(2026, 12, 27, 18);
  DateTime after(num minutes) =>
      t0.add(Duration(milliseconds: (minutes * 60000).round()));

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
  });
  tearDown(() => db.close());

  Future<(String, String)> start({
    CardioGoal? goal,
    double? amount,
    double? speed,
    DateTime? now,
  }) async {
    const kind = CardioMachineKind.treadmill;
    final machine = (await db.cardioDao.machine(
      await db.cardioDao.saveMachine(
        kind: kind,
        name: kind.label,
        values: [for (final p in kind.presets) CardioValueDraft.preset(p)],
      ),
    ))!;
    final speedId = machine.values.firstWhere((v) => v.name == 'Snelheid').id;
    final id = await db.cardioDao.start(
      machineId: machine.id,
      goal: goal,
      goalAmount: amount,
      starts: {speedId: ?speed},
      now: now ?? t0,
    );
    return (id, speedId);
  }

  Future<CardioNoticeWords> words(String id, DateTime now) async =>
      CardioNoticeWords.of((await db.cardioDao.session(id))!, now: now);

  group('wat er staat', () {
    test('een tijd als doel: wanneer je er bent, ook na een pauze', () async {
      final (id, _) = await start(goal: CardioGoal.time, amount: 30);
      final n = await words(id, after(15));
      expect(n.title, 'Loopband');
      expect(n.body, 'Doel 30 min, klaar om 18:30');
      expect(n.part, closeTo(0.5, 1e-9));
      expect(n.goalAt, after(30));
      expect(n.reached, 'Doel van 30 min gehaald');
      expect(n.goal, '30 min op de loopband');

      await db.cardioDao.pause(id, now: after(15));
      final paused = await words(id, after(20));
      expect(paused.body, 'Gepauzeerd op 15:00');
      expect(paused.since, isNull);
      expect(paused.goalAt, isNull);
      expect(paused.part, closeTo(0.5, 1e-9));

      await db.cardioDao.resume(id, now: after(25));
      final on = await words(id, after(25));
      expect(on.body, 'Doel 30 min, klaar om 18:40');
      expect(on.since, after(10));
    });

    test('een afstand gaat met de snelheid mee', () async {
      final (id, speed) = await start(
        goal: CardioGoal.distance,
        amount: 5,
        speed: 10,
      );
      final n = await words(id, after(15));
      expect(n.body, 'Doel 5 km, klaar rond 18:30');
      expect(n.part, closeTo(0.5, 1e-9));

      await db.cardioDao.changeValue(id, speed, (_) => 5, now: after(15));
      expect((await words(id, after(15))).goalAt, after(45));

      // Standing still you never get there; the bar stays where it is.
      await db.cardioDao.changeValue(id, speed, (_) => 0, now: after(20));
      final still = await words(id, after(25));
      expect(still.body, 'Doel 5 km');
      expect(still.goalAt, isNull);
      expect(still.part, isNotNull);
    });

    test('een afstand zonder snelheid heeft geen balk', () async {
      final (id, _) = await start(goal: CardioGoal.distance, amount: 5);
      final n = await words(id, after(15));
      expect(n.body, 'Doel 5 km');
      expect(n.part, isNull);
      expect(n.goalAt, isNull);
    });

    test('voorbij het doel is gehaald, zonder doel staat er geen', () async {
      final (id, _) = await start(goal: CardioGoal.time, amount: 30);
      final n = await words(id, after(40));
      expect(n.part, 1);
      expect(n.goalAt!.isAfter(after(40)), isFalse);
      await db.cardioDao.finish(id, const {}, now: after(40));

      final (free, _) = await start(now: after(50));
      final none = await words(free, after(55));
      expect(none.body, 'Je cardiosessie loopt');
      expect(none.part, isNull);
      expect(none.goal, isEmpty);
    });
  });

  test('Pauze staat er al voor Android zijn antwoord krijgt, en een andere '
      'snelheid plaatst hem opnieuw', () async {
    final poster = _Poster();
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        secretStoreProvider.overrideWithValue(InMemorySecretStore()),
        cardioNoticePosterProvider.overrideWithValue(poster),
      ],
    );
    addTearDown(container.dispose);
    final begin = DateTime.now().subtract(const Duration(minutes: 5));
    final (id, speed) = await start(
      goal: CardioGoal.distance,
      amount: 5,
      speed: 10,
      now: begin,
    );
    container.listen(cardioNoticeProvider, (_, _) {});
    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 100));
    await settle();
    expect(poster.shown, hasLength(1));

    await db.cardioDao.changeValue(id, speed, (_) => 12);
    await settle();
    expect(poster.shown, hasLength(2));

    final notice = container.read(cardioNoticeProvider.notifier);
    await notice.toggle(id);
    expect(poster.shown.last.since, isNull);
    await notice.toggle('een andere sessie');
    expect((await db.cardioDao.runningRow())!.pausedAt, isNotNull);
    await notice.toggle(id);
    expect(poster.shown.last.since, isNotNull);
    await settle();
    expect(poster.shown, hasLength(4), reason: 'each change once');

    await db.cardioDao.finish(id, const {});
    await settle();
    expect(poster.cancelled, 1);
  });
}

class _Poster implements CardioNoticePoster {
  final shown = <CardioNoticeWords>[];
  int cancelled = 0;

  @override
  Future<void> show(
    CardioNoticeWords notice, {
    required String sessionId,
  }) async => shown.add(notice);

  @override
  Future<void> cancel() async => cancelled++;
}
