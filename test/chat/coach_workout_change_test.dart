import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/db/models.dart';
import 'package:fitlog/core/util/paths.dart';
import 'package:fitlog/features/chat/data/ai_client.dart';
import 'package:fitlog/features/chat/data/coach_tools.dart';
import 'package:fitlog/features/chat/domain/coach_proposal.dart';
import 'package:fitlog/features/chat/presentation/chat_providers.dart';
import 'package:fitlog/features/workout/presentation/workout_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// The coach changing the running workout: a card, and nothing in the
/// workout until Toepassen (DECISIONS 399).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late ProviderContainer container;
  late String workoutId;

  Future<void> exercise(String id, String name, String category) => db
      .into(db.exercisesTable)
      .insert(
        ExercisesTableCompanion.insert(
          id: id,
          name: name,
          primaryMuscle: 'borst',
          category: category,
          createdAt: 0,
        ),
      );

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        appPathsProvider.overrideWith((ref) => AppPaths(Directory.systemTemp)),
      ],
    );
    await exercise('ex-bench', 'Bench Press', 'barbell');
    await exercise('ex-fly', 'Cable Fly', 'cable');
    await exercise('ex-plank', 'Plank', 'duration');
    final controller = container.read(workoutControllerProvider);
    workoutId = await db.workoutsDao.startWorkout(
      name: 'Push',
      defaultRestSeconds: 90,
    );
    await controller.addExercises(workoutId, ['ex-bench']);
    final bench = (await db.workoutsDao.getWorkoutDetail(workoutId))!
        .exercises
        .single;
    await controller.updateSetValues(
      bench.sets.single.id,
      weightKg: const Value(80),
      reps: const Value(8),
    );
    await controller.completeSet(setId: bench.sets.single.id);
    await controller.addSet(bench.workoutExercise.id);
    await controller.addSet(bench.workoutExercise.id);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<WorkoutDetail> now() async =>
      (await db.workoutsDao.getWorkoutDetail(workoutId))!;

  Future<CoachLookup> propose(List<Map<String, Object?>> exercises) =>
      CoachTools(
        db,
        workout: true,
      ).run('propose_workout_change', {'exercises': exercises});

  Map<String, Object?> decode(CoachLookup lookup) =>
      jsonDecode(lookup.json) as Map<String, Object?>;

  Future<ChatMessageRow> card(CoachLookup lookup) async {
    expect(decode(lookup)['ok'], isTrue, reason: lookup.json);
    await db.chatDao.createThread('t-1', 'Vraag');
    await db.chatDao.addMessage(
      id: 'm-1',
      threadId: 't-1',
      role: 'assistant',
      content: 'Zo?',
      proposals: encodeProposals([lookup.proposal!]),
    );
    return (await db.chatDao.messages('t-1')).single;
  }

  Future<String?> accept(ChatMessageRow message) => container
      .read(coachControllerProvider.notifier)
      .accept(message: message, index: 0);

  test('alleen aangeboden terwijl er een training loopt', () {
    bool offers(CoachTools tools) =>
        tools.offered.any((t) => t['name'] == 'propose_workout_change');

    expect(offers(CoachTools(db)), isFalse);
    expect(offers(CoachTools(db, workout: true)), isTrue);
  });

  test('een voorstel schrijft niets', () async {
    final lookup = await propose([
      {
        'nr': 1,
        'sets': [
          {'nr': 2, 'weight_kg': 82.5, 'reps': 6},
        ],
      },
      {
        'exercise': 'cable fly',
        'sets': [
          {'reps': 12, 'weight_kg': 15},
        ],
      },
    ]);

    expect(decode(lookup)['ok'], isTrue);
    final after = await now();
    expect(after.exercises, hasLength(1));
    expect(after.exercises.single.sets[1].weightKg, isNull);
  });

  test('Toepassen vult in en voegt toe, en vinkt niets af', () async {
    final message = await card(
      await propose([
        {
          'nr': 1,
          'sets': [
            {'nr': 2, 'weight_kg': 82.5, 'reps': 6},
            {'weight_kg': 60, 'reps': 12},
            {'type': 'drop', 'weight_kg': 40, 'reps': 10},
          ],
        },
        {
          'exercise': 'cable fly',
          'sets': [
            {'type': 'warmup', 'reps': 15},
            {'reps': 12, 'weight_kg': 15},
          ],
        },
      ]),
    );

    expect(await accept(message), workoutId);

    final after = await now();
    final bench = after.exercises.first.sets;
    expect(bench, hasLength(5));
    expect((bench[1].weightKg, bench[1].reps), (82.5, 6));
    expect((bench[3].weightKg, bench[3].reps), (60, 12));
    expect((bench[4].setType, bench[4].weightKg), ('drop', 40));
    final fly = after.exercises.last;
    expect(fly.exercise.id, 'ex-fly');
    expect([for (final s in fly.sets) s.setType], ['warmup', 'normal']);
    expect((fly.sets.last.weightKg, fly.sets.last.reps), (15, 12));
    final ticked = [
      for (final e in after.exercises)
        for (final s in e.sets)
          if (s.isCompleted) s.id,
    ];
    expect(ticked, [bench.first.id]);
  });

  test('twee keer tikken voegt niets dubbel toe', () async {
    final message = await card(
      await propose([
        {
          'nr': 1,
          'sets': [
            {'weight_kg': 60, 'reps': 12},
          ],
        },
      ]),
    );

    await Future.wait([accept(message), accept(message)]);

    expect((await now()).exercises.single.sets, hasLength(4));
  });

  test('een set die intussen afgevinkt is, blijft zoals hij is', () async {
    final message = await card(
      await propose([
        {
          'nr': 1,
          'sets': [
            {'nr': 2, 'weight_kg': 100, 'reps': 1},
            {'nr': 3, 'weight_kg': 70},
          ],
        },
      ]),
    );
    final second = (await now()).exercises.single.sets[1];
    await container
        .read(workoutControllerProvider)
        .completeSet(setId: second.id, weightKg: 80, reps: 7);

    await accept(message);

    final sets = (await now()).exercises.single.sets;
    expect((sets[1].weightKg, sets[1].reps), (80, 7));
    // Only what was said: the reps stay open.
    expect((sets[2].weightKg, sets[2].reps), (70, null));
    final stored = parseProposals(
      (await db.chatDao.messageById('m-1'))!.proposals,
    ).single;
    expect(stored.isApplied, isTrue);
    expect(stored.workout!.left, 1);
  });

  test('na de training kan het niet meer', () async {
    final message = await card(
      await propose([
        {
          'nr': 1,
          'sets': [
            {'nr': 2, 'reps': 5},
          ],
        },
      ]),
    );
    await db.workoutsDao.finishWorkout(workoutId, discardPending: false);

    await expectLater(accept(message), throwsA(isA<CoachException>()));

    expect((await now()).exercises.single.sets[1].reps, isNull);
  });

  test('per kant komt een nieuwe set er links en rechts bij', () async {
    final bench = (await now()).exercises.single.workoutExercise.id;
    await container
        .read(workoutControllerProvider)
        .setUnilateral(bench, unilateral: true);
    final before = (await now()).exercises.single.sets.length;

    await accept(
      await card(
        await propose([
          {
            'nr': 1,
            'sets': [
              {'weight_kg': 20, 'reps': 10},
            ],
          },
        ]),
      ),
    );

    final sets = (await now()).exercises.single.sets;
    expect([for (final s in sets.skip(before)) s.side], ['left', 'right']);
  });

  test(
    'current_workout geeft de nummers waar het voorstel naar wijst',
    () async {
      final facts = decode(await CoachTools(db).run('current_workout', {}));
      final first = (facts['exercises']! as List).single as Map;

      expect(first['nr'], 1);
      expect(
        [for (final s in first['sets'] as List) (s as Map)['nr']],
        [1, 2, 3],
      );
    },
  );

  group('geweigerd, met de reden voor de coach', () {
    for (final (why, exercises) in <(String, List<Map<String, Object?>>)>[
      (
        'al klaar',
        [
          {
            'nr': 1,
            'sets': [
              {'nr': 1, 'reps': 5},
            ],
          },
        ],
      ),
      (
        'er niet',
        [
          {
            'nr': 1,
            'sets': [
              {'nr': 9, 'reps': 5},
            ],
          },
        ],
      ),
      (
        'onmogelijke waarden',
        [
          {
            'nr': 1,
            'sets': [
              {'nr': 2, 'weight_kg': 5000},
            ],
          },
        ],
      ),
      (
        'bestaat niet',
        [
          {
            'exercise': 'Zwevende Press',
            'sets': [
              {'reps': 5},
            ],
          },
        ],
      ),
      (
        'meet je in seconds',
        [
          {
            'exercise': 'Plank',
            'sets': [
              {'reps': 5},
            ],
          },
        ],
      ),
      (
        'drop komt onder',
        [
          {
            'nr': 1,
            'sets': [
              {'type': 'drop', 'reps': 5},
            ],
          },
        ],
      ),
    ]) {
      test(why, () async {
        final lookup = await propose(exercises);

        expect(lookup.proposal, isNull);
        expect(decode(lookup)['error'], contains(why));
      });
    }

    test('zonder training', () async {
      await db.workoutsDao.finishWorkout(workoutId, discardPending: false);

      final lookup = await propose([
        {
          'nr': 1,
          'sets': [
            {'nr': 2, 'reps': 5},
          ],
        },
      ]);

      expect(lookup.proposal, isNull);
    });
  });
}
