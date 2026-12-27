import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/calc/plan_weeks.dart';
import 'package:fitlog/core/calc/schedule.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/util/home_widgets.dart';
import 'package:fitlog/features/dashboard/data/today_widget_sync.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// What the training widget on the home screen gets (DECISIONS 377): for
/// today and the week ahead, and never a name with a PIN on FitLog.
void main() {
  setUpAll(initialiseTestLocale);

  // A Thursday, half past five in the afternoon.
  final now = DateTime(2026, 12, 24, 17, 30);
  late AppDatabase db;
  late _Recorder sink;
  var pin = false;

  setUp(() async {
    pin = false;
    db = createTestDatabase();
    sink = _Recorder();
    await db.settingsDao.ensureInitialized();
    for (final name in const [
      'Bench Press',
      'Shoulder Press',
      'Lateral Raise',
      'Pushdown',
    ]) {
      await db
          .into(db.exercisesTable)
          .insert(
            ExercisesTableCompanion.insert(
              id: name,
              name: name,
              primaryMuscle: 'borst',
              category: 'barbell',
              createdAt: 0,
            ),
          );
    }
  });

  tearDown(() => db.close());

  TodayWidgetSync widget({DateTime? at}) => TodayWidgetSync(
    db: db,
    sink: sink,
    hasPin: () async => pin,
    clock: () => at ?? now,
  );

  Future<Map<String, Object?>> plan({DateTime? at}) async {
    await widget(at: at).sync();
    return jsonDecode(sink.plans.last!) as Map<String, Object?>;
  }

  Future<Map<String, Object?>> day(int key, {DateTime? at}) async =>
      ((await plan(at: at))['days']! as Map)['$key'] as Map<String, Object?>;

  Future<String> routine(
    String name,
    List<int> weekdays, {
    List<String> exercises = const ['Bench Press', 'Shoulder Press'],
  }) async {
    final id = await db.routinesDao.createRoutine(
      RoutineDraft(
        name: name,
        exercises: [
          for (final e in exercises)
            RoutineExerciseDraft(
              exerciseId: e,
              sets: const [RoutineSetDraft(targetReps: 8), RoutineSetDraft()],
            ),
        ],
      ),
    );
    await db.routinesDao.setScheduledDays(id, WeekdaySet.of(weekdays));
    return id;
  }

  Future<void> done(String name, DateTime at, {String? routineId}) async {
    await db
        .into(db.workoutsTable)
        .insert(
          WorkoutsTableCompanion.insert(
            id: 'w-${at.millisecondsSinceEpoch}',
            routineId: Value(routineId),
            planSessionId: Value(routineId),
            name: name,
            startedAt: at.millisecondsSinceEpoch,
            endedAt: Value(at.millisecondsSinceEpoch + 52 * 60000),
            durationSeconds: const Value(52 * 60),
            totalSets: const Value(16),
          ),
        );
    if (routineId != null) {
      await db.routinesDao.markPerformed(routineId, at.millisecondsSinceEpoch);
    }
  }

  test('een trainingsdag: wat, hoeveel, en een knop die begint', () async {
    final push = await routine(
      'Push',
      [DateTime.thursday],
      exercises: const [
        'Bench Press',
        'Shoulder Press',
        'Lateral Raise',
        'Pushdown',
      ],
    );
    final today = await day(20261224);
    expect(today['title'], 'Push');
    expect(today['sub'], matches(RegExp(r'^4 oefeningen, \d+ min$')));
    expect(today['small'], '4 oefeningen');
    expect(today['names'], ['Bench Press', 'Shoulder Press', 'Lateral Raise']);
    expect(today['amount'], 4);
    expect(today['button'], {'label': 'Start', 'open': 'start:$push'});
  });

  test('acht dagen, elk met zijn eigen training of rustdag', () async {
    await routine('Push', [DateTime.thursday]);
    await routine('Pull', [DateTime.saturday]);
    final days = (await plan())['days']! as Map;
    expect(days, hasLength(8));
    expect((days['20261225'] as Map)['title'], 'Rustdag');
    expect((days['20261225'] as Map)['line'], 'Morgen Pull, 2 oefeningen');
    expect((days['20261226'] as Map)['title'], 'Pull');
    expect((days['20261227'] as Map)['small'], 'Donderdag Push');
    expect((days['20261231'] as Map)['title'], 'Push');
  });

  test('de week op een rustdag telt alleen die week', () async {
    await routine('Pull', [DateTime.saturday]);
    await done('Benen', DateTime(2026, 12, 21, 18));
    await done('Push', DateTime(2026, 12, 22, 18));
    final days = (await plan())['days']! as Map;
    expect((days['20261224'] as Map)['sub'], 'Je trainde al 2 keer deze week');
    expect((days['20261228'] as Map)['sub'], 'Vandaag staat er niets');
  });

  test('gedaan: hoe lang, hoeveel sets, en wat erna komt', () async {
    final push = await routine('Push', [DateTime.thursday]);
    await routine('Pull', [DateTime.saturday]);
    await done('Push', DateTime(2026, 12, 24, 16), routineId: push);
    final today = await day(20261224);
    expect(today['title'], 'Push is gedaan');
    expect(today['sub'], '52 min, 16 sets');
    expect(today['shortTitle'], 'Push');
    expect(today['line'], 'Zaterdag Pull');
    expect(today['done'], isTrue);
    expect(today['button'], isNull);
  });

  test('twee op een dag: na de eerste staat de tweede klaar', () async {
    final push = await routine('Push', [DateTime.thursday]);
    final core = await routine('Core', [DateTime.thursday]);
    expect((await day(20261224))['line'], 'Daarna Core');

    await done('Push', DateTime(2026, 12, 24, 16), routineId: push);
    final today = await day(20261224);
    expect(today['title'], 'Core');
    expect((today['button']! as Map)['open'], 'start:$core');
  });

  test('om één uur s nachts is het nog de dag ervoor', () async {
    await routine('Push', [DateTime.thursday]);
    final days = (await plan(at: DateTime(2026, 12, 25, 1)))['days']! as Map;
    expect(days.keys.first, '20261224');
    expect((days['20261224'] as Map)['title'], 'Push');
  });

  test('niets gepland: geen voorstel, wel de weg naar je routines', () async {
    final pull = await routine('Pull', const []);
    await done('Pull', DateTime(2026, 12, 22, 18), routineId: pull);
    final today = await day(20261224);
    expect(today['title'], 'Niets gepland');
    expect(today['line'], 'Laatst Pull, dinsdag');
    expect(today['button'], {'label': 'Kies', 'open': 'train', 'quiet': true});
  });

  test('zonder routines vraagt hij er een te maken', () async {
    expect((await day(20261224))['title'], 'Nog geen routine');
  });

  group('een schema', () {
    Future<List<String>> schema({int weeks = 2}) async {
      await db.plansDao.createDraft(
        id: 'p',
        goal: 'Sterker',
        split: PlanSplit.pushPullLegs,
        days: 0x15,
        progression: PlanProgression.app,
        at: now,
      );
      final ids = <String>[];
      for (final (i, name) in const ['Push', 'Pull'].indexed) {
        final id = await routine(name, const []);
        await db.plansDao.placeSession(
          id,
          planId: 'p',
          position: i,
          weekday: i + 1,
        );
        ids.add(id);
      }
      await db.plansDao.layOut(
        'p',
        name: 'Kracht',
        weeks: List.filled(weeks, const PlanWeek()),
        at: now,
      );
      await db.plansDao.start(
        'p',
        startDay: DateTime(2026, 12, 21),
        at: DateTime(2026, 12, 21),
      );
      return ids;
    }

    test('de volgende sessie, en maandag weer de eerste', () async {
      final ids = await schema();
      await done('Push', DateTime(2026, 12, 22, 18), routineId: ids[0]);
      final days = (await plan())['days']! as Map;
      expect((days['20261224'] as Map)['title'], 'Pull');
      expect((days['20261228'] as Map)['title'], 'Push');
    });

    test('na de sessie van vandaag is vandaag klaar', () async {
      final ids = await schema();
      await done('Push', DateTime(2026, 12, 24, 16), routineId: ids[0]);
      final today = await day(20261224);
      expect(today['title'], 'Push is gedaan');
      expect(today['line'], 'Hierna Pull');
    });

    test('alles van de week gedaan', () async {
      final ids = await schema();
      await done('Push', DateTime(2026, 12, 21, 18), routineId: ids[0]);
      await done('Pull', DateTime(2026, 12, 22, 18), routineId: ids[1]);
      final today = await day(20261224);
      expect(today['title'], 'Deze week is klaar');
      expect(today['line'], 'Maandag begint week 2');
    });
  });

  test('een lopende training: waar je bent, en terug ernaartoe', () async {
    final push = await routine('Push', [DateTime.thursday]);
    final id = await db.workoutsDao.startWorkout(
      routineId: push,
      defaultRestSeconds: 90,
    );
    final sets = (await db.workoutsDao.getWorkoutDetail(id))!.exercises
        .expand((e) => e.sets)
        .toList();
    for (final set in sets.take(2)) {
      await (db.update(db.workoutSetsTable)..where((t) => t.id.equals(set.id)))
          .write(const WorkoutSetsTableCompanion(isCompleted: Value(true)));
    }
    final running = (await plan())['running']! as Map;
    expect(running['title'], 'Push');
    expect(running['sub'], '2 van 4 sets gedaan');
    expect(running['progress'], [2, 4]);
    expect(running['line'], 'Nu Shoulder Press');
    expect(running['button'], {'label': 'Verder', 'open': 'resume'});
  });

  test('met een pincode staat er nergens een naam op', () async {
    pin = true;
    final names = [
      'Push',
      'Pull',
      'Core',
      'Bench Press',
      'Shoulder Press',
      'Lateral Raise',
    ];
    void nameless() {
      for (final name in names) {
        expect(sink.plans.last, isNot(contains(name)));
      }
    }

    final push = await routine('Push', [DateTime.thursday]);
    await routine('Pull', [DateTime.saturday]);
    expect((await day(20261224))['title'], 'Trainingsdag');
    expect((await day(20261224))['line'], 'De oefeningen zie je in FitLog');
    expect((await day(20261225))['line'], 'Morgen training, 2 oefeningen');
    nameless();

    final id = await db.workoutsDao.startWorkout(
      routineId: push,
      defaultRestSeconds: 90,
    );
    expect(((await plan())['running']! as Map)['title'], 'Je bent bezig');
    nameless();
    await db.workoutsDao.deleteWorkout(id);

    await routine('Core', [DateTime.thursday]);
    expect((await day(20261224))['line'], 'Daarna nog een');
    nameless();

    await done('Pull', DateTime(2026, 12, 25, 18));
    await done('Push', DateTime(2026, 12, 24, 16), routineId: push);
    nameless();
    expect(
      (await day(20261225, at: DateTime(2026, 12, 25, 20)))['title'],
      'Training gedaan',
    );
    nameless();
  });

  test('met een pincode en niets gepland ook niet', () async {
    pin = true;
    final pull = await routine('Pull', const []);
    await done('Pull', DateTime(2026, 12, 22, 18), routineId: pull);
    await plan();
    expect(sink.plans.last, isNot(contains('Pull')));
  });

  test(
    'volgt wat er in het logboek verandert, en stuurt niets dubbel',
    () async {
      final follow = widget()..start();
      addTearDown(follow.stop);
      await follow.sync();
      final before = sink.plans.length;
      await follow.sync();
      expect(sink.plans, hasLength(before));

      await routine('Push', [DateTime.thursday]);
      await Future<void>.delayed(kTodayWidgetDelay * 3);
      expect(sink.plans.last, contains('Push'));

      follow.stop();
      final after = sink.plans.length;
      await routine('Core', [DateTime.thursday]);
      await Future<void>.delayed(kTodayWidgetDelay * 2);
      expect(sink.plans, hasLength(after));
    },
  );

  test('wat een tik op een widget vraagt', () {
    expect(WidgetTarget.parse('supplements'), isA<OpenSupplements>());
    expect(WidgetTarget.parse('resume'), isA<ResumeWorkout>());
    expect(WidgetTarget.parse('train'), isA<OpenTrain>());
    expect(WidgetTarget.parse('cardio'), isA<OpenCardio>());
    expect(WidgetTarget.parse('cardio-stop'), isA<StopCardio>());
    expect(
      WidgetTarget.parse('start:abc'),
      isA<StartRoutine>().having((t) => t.routineId, 'routineId', 'abc'),
    );
    for (final other in [null, '', 'start:', 'anders']) {
      expect(WidgetTarget.parse(other), isNull);
    }
  });
}

class _Recorder implements TodayWidgetSink {
  final List<String?> plans = [];

  @override
  Future<void> push(String? plan) async => plans.add(plan);
}
