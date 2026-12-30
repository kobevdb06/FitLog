import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/features/chat/domain/coach_proposal.dart';
import 'package:fitlog/features/chat/presentation/workout_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// The card with what the coach would put in the running workout
/// (DECISIONS 399), on a narrow screen with large letters.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late String workoutId;
  late String openSet;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    await db
        .into(db.exercisesTable)
        .insert(
          ExercisesTableCompanion.insert(
            id: 'ex-bench',
            name: 'Bench Press',
            primaryMuscle: 'borst',
            category: 'barbell',
            createdAt: 0,
          ),
        );
    workoutId = await db.workoutsDao.startWorkout(
      name: 'Push',
      defaultRestSeconds: 90,
    );
    await db.workoutsDao.addExercises(workoutId, [
      'ex-bench',
    ], defaultRestSeconds: 90);
    openSet = (await db.workoutsDao.getWorkoutDetail(workoutId))!
        .exercises
        .single
        .sets
        .single
        .id;
  });

  Future<void> pump(WidgetTester tester, {double width = 360}) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final weId = (await db.workoutsDao.getWorkoutDetail(workoutId))!
        .exercises
        .single
        .workoutExercise
        .id;
    await db.chatDao.createThread('t-1', 'Vraag');
    await db.chatDao.addMessage(
      id: 'm-1',
      threadId: 't-1',
      role: 'assistant',
      content: 'Zo?',
      proposals: encodeProposals([
        CoachProposal.ofWorkout(
          WorkoutProposal(
            workoutId: workoutId,
            name: 'Push',
            reason: 'Iets zwaarder dan vorige keer.',
            exercises: [
              ProposedWorkoutExercise(
                exerciseId: 'ex-bench',
                name: 'Bench Press',
                workoutExerciseId: weId,
                sets: [
                  ProposedWorkoutSet(
                    setId: openSet,
                    label: 'Set 1',
                    numbers: const SetNumbers(weightKg: 82.5),
                    before: const SetNumbers(weightKg: 80, reps: 8),
                  ),
                  const ProposedWorkoutSet(
                    label: 'Set 2',
                    numbers: SetNumbers(weightKg: 60, reps: 12),
                  ),
                ],
              ),
            ],
          ),
        ),
      ]),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: AppTheme.dark,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.4)),
            child: child!,
          ),
          home: Scaffold(
            body: StreamBuilder<List<ChatMessageRow>>(
              stream: db.chatDao.watchMessages('t-1'),
              builder: (context, snapshot) => ListView(
                children: [
                  for (final message in snapshot.data ?? const [])
                    WorkoutProposalCard(
                      message: message,
                      index: 0,
                      proposal: parseProposals(message.proposals).single,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await settleAll(tester);
  }

  testWidgets(
    'toont wat het wordt en wat het was, en past pas toe op een tik',
    (tester) async {
      await pump(tester);

      expect(find.text('Voorstel: je training'), findsOneWidget);
      expect(find.text('82,5 kg × 8'), findsOneWidget);
      expect(find.text('was 80 kg × 8'), findsOneWidget);
      expect(find.text('Set 2, nieuw'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(
        (await db.workoutsDao.getWorkoutDetail(workoutId))!
            .exercises
            .single
            .sets,
        hasLength(1),
      );

      await tester.tap(find.text('Toepassen'));
      await settleAll(tester);

      final sets = (await db.workoutsDao.getWorkoutDetail(workoutId))!
          .exercises
          .single
          .sets;
      expect(sets, hasLength(2));
      expect(sets.first.weightKg, 82.5);
      expect(sets.any((s) => s.isCompleted), isFalse);
      expect(find.text('Toegepast'), findsOneWidget);
      expect(find.text('Bekijken'), findsOneWidget);
      expect(find.text('Toepassen'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
      await db.close();
    },
  );

  testWidgets('de getallen staan rechts onder elkaar', (tester) async {
    await pump(tester, width: 900);

    final edge = tester.getTopRight(find.byType(FilledButton)).dx;
    for (final value in ['82,5 kg × 8', 'was 80 kg × 8', '60 kg × 12']) {
      expect(tester.getTopRight(find.text(value)).dx, closeTo(edge, 1));
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    await db.close();
  });

  testWidgets('na de training valt er niets meer toe te passen', (
    tester,
  ) async {
    await db.workoutsDao.finishWorkout(workoutId, discardPending: false);

    await pump(tester);

    expect(find.text('Deze training is afgelopen.'), findsOneWidget);
    expect(find.text('Toepassen'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    await db.close();
  });
}
