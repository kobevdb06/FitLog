import 'dart:convert';

import 'package:fitlog/core/calc/cardio.dart';
import 'package:fitlog/core/calc/recovery.dart' show CardioSession;
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/features/progress/data/recovery_loader.dart';
import 'package:fitlog/features/prompts/data/moment_facts.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// Cardio on the machines of the gym, as it is kept (DECISIONS 384).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  final t0 = DateTime(2026, 12, 22, 18);
  DateTime after(int minutes) => t0.add(Duration(minutes: minutes));

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
  });
  tearDown(() => db.close());

  Future<CardioMachine> add([
    CardioMachineKind kind = CardioMachineKind.treadmill,
  ]) async {
    final id = await db.cardioDao.saveMachine(
      kind: kind,
      name: kind.label,
      values: [for (final p in kind.presets) CardioValueDraft.preset(p)],
    );
    return (await db.cardioDao.machine(id))!;
  }

  CardioValueRow value(CardioMachine m, String name) =>
      m.values.firstWhere((v) => v.name == name);

  test('een sessie van begin tot einde, met een pauze', () async {
    final m = await add();
    final speed = value(m, 'Snelheid');
    final id = await db.cardioDao.start(
      machineId: m.id,
      goal: CardioGoal.time,
      goalAmount: 30,
      starts: {speed.id: 9},
      now: t0,
    );
    await db.cardioDao.changeValue(id, speed.id, (_) => 12, now: after(10));
    await db.cardioDao.pause(id, now: after(20));
    // Stopped twice: the first counts.
    await db.cardioDao.pause(id, now: after(22));
    await db.cardioDao.resume(id, now: after(25));
    await db.cardioDao.pause(id, now: after(35));
    await db.cardioDao.finish(id, {
      value(m, 'Afstand').id: 5.7,
    }, now: after(50));

    final s = (await db.cardioDao.session(id))!;
    expect(s.time, const Duration(minutes: 30));
    expect(s.km, 5.7);
    expect(s.isRunning, isFalse);
    expect(s.reckonedKm(after(99)), closeTo(1.5 + 4, 1e-9));
    expect(await db.cardioDao.runningRow(), isNull);
  });

  test('cardio en een workout lopen niet samen', () async {
    final m = await add();
    final id = await db.cardioDao.start(machineId: m.id);
    await expectLater(
      db.workoutsDao.startWorkout(name: 'Push', defaultRestSeconds: 90),
      throwsStateError,
    );
    await expectLater(db.cardioDao.start(machineId: m.id), throwsStateError);
    await db.cardioDao.deleteSession(id);
    await db.workoutsDao.startWorkout(name: 'Push', defaultRestSeconds: 90);
    await expectLater(db.cardioDao.start(machineId: m.id), throwsStateError);
  });

  test(
    'een toestel dat terugkomt, heeft zijn sessies en waarden nog',
    () async {
      final m = await add();
      final id = await db.cardioDao.start(machineId: m.id, now: t0);
      await db.cardioDao.finish(id, {
        value(m, 'Afstand').id: 3,
      }, now: after(20));
      await db.cardioDao.removeMachine(m.id);
      expect(await db.cardioDao.machines(), isEmpty);
      expect((await db.cardioDao.session(id))!.km, 3);
      final back = await add();
      expect(back.id, m.id);
      expect(back.values.map((v) => v.id), m.values.map((v) => v.id));
    },
  );

  test('een waarde die uitgaat, laat oude sessies hun cijfers', () async {
    final m = await add();
    final id = await db.cardioDao.start(machineId: m.id, now: t0);
    await db.cardioDao.finish(id, {value(m, 'Afstand').id: 3}, now: after(20));
    await db.cardioDao.saveMachine(
      id: m.id,
      kind: m.kind,
      name: m.name,
      values: [
        for (final v in m.values)
          CardioValueDraft.of(v)..isOn = v.name != 'Afstand',
      ],
    );
    final now = (await db.cardioDao.machine(m.id))!;
    expect(now.atEnd.map((v) => v.name), isNot(contains('Afstand')));
    expect((await db.cardioDao.session(id))!.km, 3);
  });

  test('het herstel telt een eigen sessie, en die van je horloge niet '
      'nog eens', () async {
    final m = await add();
    final own = await add(CardioMachineKind.own);
    for (final (machine, at) in [(m, 0), (own, 600)]) {
      final id = await db.cardioDao.start(
        machineId: machine.id,
        now: after(at),
      );
      await db.cardioDao.finish(id, const {}, now: after(at + 30));
    }
    CardioSessionRow watch(int at) => CardioSessionRow(
      id: 'w$at',
      kind: CardioKind.running.wire,
      startedAt: after(at).millisecondsSinceEpoch,
      endedAt: after(at + 28).millisecondsSinceEpoch,
      source: 'x',
    );
    final counts = cardioThatCounts(await db.cardioDao.sessions(), [
      watch(1),
      watch(-300),
    ]);
    expect(counts.map((CardioSession c) => c.end), [after(30), after(-272)]);
  });

  test('de coach krijgt de standen, de cijfers en de vorige keren', () async {
    final m = await add();
    final speed = value(m, 'Snelheid');
    for (final (day, km) in [(0, 4.8), (2, 5.2)]) {
      final at = after(day * 1440);
      final id = await db.cardioDao.start(
        machineId: m.id,
        starts: {speed.id: 9.5},
        now: at,
      );
      await db.cardioDao.changeValue(
        id,
        speed.id,
        (_) => 10,
        now: at.add(const Duration(minutes: 6)),
      );
      await db.cardioDao.finish(id, {
        value(m, 'Afstand').id: km,
      }, now: at.add(const Duration(minutes: 30)));
      await db.cardioDao.setHeartRate(id, average: 148, highest: 170);
    }
    final last = (await db.cardioDao.sessions(limit: 1)).single;
    Future<Map<String, Object?>> facts({required bool health}) async =>
        (await momentFacts(
          db,
          CoachMoment.cardio,
          last.id,
          health: health,
          now: after(4000),
        ))!;
    final f = await facts(health: false);
    expect(f['time'], '30:00');
    expect(f['settings'], {
      'Snelheid (km/u)': {
        'average': 9.9,
        'from': {'0:00': 9.5, '6:00': 10},
      },
    });
    expect(f['at_the_end'], {'Afstand (km)': 5.2});
    expect(f['records'], ['afstand']);
    expect(f['earlier'], hasLength(1));
    // What a watch measured only goes along when you share it.
    expect(jsonEncode(f), isNot(contains('heart_rate')));
    expect(jsonEncode(await facts(health: true)), contains('heart_rate'));
  });
}
