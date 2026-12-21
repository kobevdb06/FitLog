import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/app/app_state.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/db/past_workout.dart';
import 'package:fitlog/core/providers/core_providers.dart';
import 'package:fitlog/core/security/key_manager.dart';
import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/core/widgets/exercise_image.dart';
import 'package:fitlog/features/history/presentation/past_workout_screen.dart';
import 'package:fitlog/routing/router.dart';
import 'package:fitlog/routing/routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Adding a session you forgot, and correcting an old one, through the real
/// router (DECISIONS 343).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late ExerciseRow bench;
  ProviderContainer? container;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    await db
        .into(db.exercisesTable)
        .insert(
          ExercisesTableCompanion.insert(
            id: 'bench',
            name: 'Barbell Bench Press - Medium Grip',
            primaryMuscle: 'borst',
            category: 'barbell',
            createdAt: 0,
          ),
        );
    bench = (await db.exercisesDao.getById('bench'))!;
    await db.routinesDao.createRoutine(
      const RoutineDraft(
        name: 'Push A',
        exercises: [
          RoutineExerciseDraft(
            exerciseId: 'bench',
            sets: [
              RoutineSetDraft(targetWeightKg: 60, targetReps: 10),
              RoutineSetDraft(targetWeightKg: 62.5, targetReps: 8),
            ],
          ),
        ],
      ),
    );
  });

  tearDown(() async {
    container?.dispose();
    container = null;
    await db.close();
  });

  Future<void> settle(WidgetTester tester) async {
    // Not pumpAndSettle: the tabs keep a spinner or two going.
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  Future<void> pumpAt(WidgetTester tester, String route) async {
    // Kobe's phone: 360 wide, and the largest text the app allows.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        appControllerProvider.overrideWith(() => _Ready(db)),
        exerciseImagesProvider.overrideWith(
          (ref) => const ExerciseImageManifest(
            format: 'webp',
            animated: {},
            staticOnly: {},
            withoutImages: {'bench'},
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container!,
        child: MaterialApp.router(
          routerConfig: container!.read(routerProvider),
          theme: AppTheme.dark,
          locale: const Locale('nl'),
          supportedLocales: const [Locale('nl')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
        ),
      ),
    );
    await settle(tester);
    container!.read(routerProvider).go(route);
    await settle(tester);
  }

  /// The screen's timers and drift's streams run out before the test ends.
  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  }

  Future<String> old() async => (await db.workoutsDao.savePastWorkout(
    PastWorkout(
      name: 'Oude push',
      startedAt: DateTime.now().subtract(const Duration(days: 3)),
      exercises: [
        PastExercise(
          exercise: bench,
          sets: [PastSet(weightKg: 60, reps: 10, isDone: true)],
        ),
      ],
    ),
    defaultRestSeconds: 90,
  )).id;

  testWidgets('een routine toevoegen, met alleen wat je afvinkt', (
    tester,
  ) async {
    await pumpAt(tester, Routes.history);
    await tester.tap(find.byTooltip('Training toevoegen'));
    await settle(tester);
    await tester.tap(find.text('Push A').last);
    await settle(tester);

    expect(find.byType(PastWorkoutScreen), findsOneWidget);
    expect(find.text('62,5'), findsOneWidget);

    // Nothing ticked off: refused, and still here.
    await tester.tap(find.text('Bewaren'));
    await settle(tester);
    expect(find.text('Vink minstens één set af.'), findsOneWidget);

    await tester.ensureVisible(find.byTooltip('Set afvinken').first);
    await tester.tap(find.byTooltip('Set afvinken').first);
    await settle(tester);
    await tester.tap(find.text('Bewaren'));
    await settle(tester);

    expect(find.byType(PastWorkoutScreen), findsNothing);
    final saved = (await db.workoutsDao.getFinishedWorkouts()).single;
    expect(saved.name, 'Push A');
    expect(saved.totalVolumeKg, 600);
    expect(tester.takeException(), isNull);
    await leave(tester);
  });

  testWidgets('leeg beginnen kan ook', (tester) async {
    await pumpAt(tester, Routes.history);
    await tester.tap(find.byTooltip('Training toevoegen'));
    await settle(tester);
    await tester.tap(find.text('Leeg beginnen'));
    await settle(tester);
    expect(find.text('Losse workout'), findsOneWidget);
    expect(find.text('Oefening toevoegen'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('een oude bewerken: een set erbij, en bewaren', (tester) async {
    final id = await old();
    await pumpAt(tester, Routes.workoutEdit(id));

    await tester.ensureVisible(find.text('Set toevoegen'));
    await tester.tap(find.text('Set toevoegen'));
    await settle(tester);
    // The new one has the values of the last, not ticked off.
    expect(find.text('60'), findsNWidgets(2));
    await tester.ensureVisible(find.text('Alles afvinken'));
    await tester.tap(find.text('Alles afvinken'));
    await settle(tester);
    await tester.tap(find.text('Bewaren'));
    await settle(tester);

    expect(find.byType(PastWorkoutScreen), findsNothing);
    expect(
      (await db.workoutsDao.getFinishedWorkouts()).single.totalVolumeKg,
      1200,
    );
    expect(tester.takeException(), isNull);
    await leave(tester);
  });

  testWidgets('terug vraagt het eerst, en weggooien verandert niets', (
    tester,
  ) async {
    final id = await old();
    await pumpAt(tester, Routes.workoutEdit(id));

    await tester.ensureVisible(find.byTooltip('Set verwijderen'));
    await tester.tap(find.byTooltip('Set verwijderen'));
    await settle(tester);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text('Wijzigingen weggooien?'), findsOneWidget);
    await tester.tap(find.text('Annuleren'));
    await settle(tester);
    expect(find.byType(PastWorkoutScreen), findsOneWidget);

    await tester.binding.handlePopRoute();
    await settle(tester);
    await tester.tap(find.text('Weggooien'));
    await settle(tester);
    expect(find.byType(PastWorkoutScreen), findsNothing);
    expect(
      (await db.workoutsDao.getWorkoutDetail(id))!.exercises.single.sets,
      hasLength(1),
    );
    await leave(tester);
  });

  testWidgets('zonder wijziging ga je meteen terug', (tester) async {
    await pumpAt(tester, Routes.workoutEdit(await old()));
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text('Wijzigingen weggooien?'), findsNothing);
    expect(find.byType(PastWorkoutScreen), findsNothing);
    await leave(tester);
  });

  testWidgets('mislukt bewaren, dan blijft je invoer staan', (tester) async {
    final id = await old();
    await pumpAt(tester, Routes.workoutEdit(id));
    await tester.enterText(find.byType(TextField).first, 'Nieuwe naam');
    await settle(tester);
    await db.workoutsDao.deleteWorkoutCompletely(id);
    await tester.tap(find.text('Bewaren'));
    await settle(tester);
    expect(find.textContaining('Bewaren lukte niet'), findsOneWidget);
    expect(find.text('Nieuwe naam'), findsOneWidget);
    await leave(tester);
  });
}

class _Ready extends AppController {
  _Ready(this._db);

  final AppDatabase _db;

  @override
  AppState build() => AppReady(
    db: _db,
    security: const SecurityStatus(
      initialised: true,
      mode: LockMode.none,
      biometricEnabled: false,
      hasRecoveryPhrase: false,
      consecutiveFailures: 0,
      lastFailureAt: null,
    ),
  );
}
