import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/theme/app_colors.dart';
import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/core/widgets/colour_picker.dart';
import 'package:fitlog/core/widgets/colour_wheel.dart';
import 'package:fitlog/features/routines/presentation/routine_editor_screen.dart';
import 'package:fitlog/features/workout/presentation/workout_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// A colour of your own for a routine, off the wheel (DECISIONS 354).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late ProviderContainer container;
  late String routineId;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    await db
        .into(db.exercisesTable)
        .insert(
          ExercisesTableCompanion.insert(
            id: 'ex',
            name: 'Barbell Squat',
            primaryMuscle: 'quadriceps',
            category: 'barbell',
            createdAt: 0,
          ),
        );
    routineId = await db.routinesDao.createRoutine(
      const RoutineDraft(
        name: 'Benen',
        colorIndex: 2,
        exercises: [
          RoutineExerciseDraft(
            exerciseId: 'ex',
            sets: [RoutineSetDraft(targetReps: 8, targetWeightKg: 60)],
          ),
        ],
      ),
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<int?> stored(WidgetTester tester) async =>
      (await tester.runAsync(() => db.routinesDao.getRoutine(routineId)))!
          .colorIndex;

  Future<void> openWheel(WidgetTester tester, {double text = 1}) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      wrapWithContainer(container, RoutineEditorScreen(routineId: routineId)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kleur'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Eigen kleur'));
    await tester.pumpAndSettle();
    expect(find.byType(ColourWheel), findsOneWidget);
  }

  testWidgets('van het wiel gekozen, bewaard en mee met de workout', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await openWheel(tester);
    final wheel = tester.getRect(find.byType(ColourWheel));

    // Straight to the right is a quarter of the way round: yellow-green.
    await tester.tapAt(wheel.centerRight - const Offset(2, 0));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Gebruiken'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gebruiken'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Eigen kleur, groen'), findsOneWidget);

    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();
    final value = await stored(tester);
    expect(AppColors.isOwnRoutineColour(value), isTrue);
    final hsv = HSVColor.fromColor(AppColors.routineColor(value)!);
    expect(hsv.hue, closeTo(90, 3));
    expect(hsv.saturation, greaterThan(0.95));

    // The session started from it keeps it, as it does a colour of the app.
    await tester.runAsync(() async {
      final id = await container
          .read(workoutControllerProvider)
          .startFromRoutine(routineId);
      final workout = await db.workoutsDao.getWorkoutDetail(id);
      expect(workout!.workout.colorIndex, value);
    });
    semantics.dispose();
  });

  testWidgets('slepen over het wiel sluit het venster niet, annuleren wel', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await openWheel(tester);
    await tester.drag(find.byType(ColourWheel), const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(find.byType(ColourWheel), findsOneWidget);

    await tester.ensureVisible(find.text('Annuleren'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Annuleren'));
    await tester.pumpAndSettle();
    expect(find.byType(ColourWheel), findsNothing);
    await tester.tap(find.text('Opslaan'));
    await tester.pumpAndSettle();
    expect(await stored(tester), 2);
    semantics.dispose();
  });

  testWidgets('past op een smal scherm met grote letters', (tester) async {
    final semantics = tester.ensureSemantics();
    await openWheel(tester, text: 1.4);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('een kleur van de app kies je zoals voorheen', (tester) async {
    int? picked = 0;
    await tester.pumpWidget(
      wrapForTest(
        Scaffold(
          body: ColourPicker(
            selected: 0,
            name: 'Benen',
            onChanged: (value) => picked = value,
          ),
        ),
      ),
    );
    final semantics = tester.ensureSemantics();
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Rood'));
    expect(picked, 6);
    await tester.tap(find.bySemanticsLabel('Geen kleur'));
    expect(picked, isNull);
    semantics.dispose();
  });

  testWidgets('het dagcijfer leest op elke eigen kleur, licht en donker', (
    tester,
  ) async {
    for (final theme in [AppTheme.dark, AppTheme.light]) {
      late BuildContext at;
      await tester.pumpWidget(
        Theme(
          data: theme,
          child: Builder(
            builder: (context) {
              at = context;
              return const SizedBox();
            },
          ),
        ),
      );
      for (final colour in [
        ...kHues,
        ...AppColors.routinePalette,
        const Color(0xFFFFFFFF),
        const Color(0xFF000000),
      ]) {
        expect(
          AppColors.contrast(
            theme.colorScheme.onSurface,
            AppColors.dayTintOf(at, colour),
          ),
          greaterThanOrEqualTo(4.5),
          reason: '$colour',
        );
      }
    }
  });
}
