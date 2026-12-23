import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/providers/core_providers.dart';
import 'package:fitlog/core/widgets/exercise_image.dart';
import 'package:fitlog/features/exercises/presentation/exercise_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// The weight you work towards on an exercise (DECISIONS 370).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late ProviderContainer container;

  Future<void> exercise(String id, String category) async {
    await db
        .into(db.exercisesTable)
        .insert(
          ExercisesTableCompanion.insert(
            id: id,
            name: id,
            primaryMuscle: 'borst',
            category: category,
            createdAt: 0,
          ),
        );
    for (final (type, value) in [
      (PrType.maxWeight, 90.0),
      (PrType.est1rm, 101.0),
    ]) {
      await db
          .into(db.personalRecordsTable)
          .insert(
            PersonalRecordsTableCompanion.insert(
              id: '$id-${type.wire}',
              exerciseId: id,
              recordType: type.wire,
              value: value,
              achievedAt: 0,
            ),
          );
    }
  }

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        exerciseImagesProvider.overrideWith(
          (ref) => const ExerciseImageManifest(
            format: 'webp',
            animated: {},
            staticOnly: {},
            withoutImages: {'bench', 'dips'},
          ),
        ),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> pump(WidgetTester tester, String id) async {
    await tester.pumpWidget(
      wrapWithContainer(
        container,
        ExerciseDetailScreen(exerciseId: id, initialTab: 3),
      ),
    );
    await settleAll(tester);
  }

  Future<void> answer(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.tap(find.text('Opslaan'));
    await settleAll(tester);
  }

  testWidgets('you set it, see how far you are, and take it away', (
    tester,
  ) async {
    await exercise('bench', 'barbell');
    await pump(tester, 'bench');

    await tester.tap(find.text('Doel instellen'));
    await settleAll(tester);
    await answer(tester, 'veel');
    expect(find.text('Vul een gewicht in, zoals 100 of 82,5'), findsOneWidget);
    await answer(tester, '102,5');
    expect(find.text('102,5 kg'), findsOneWidget);
    expect(find.text('Nog 12,5 kg'), findsOneWidget);

    // Within reach by the estimate, and then lifted.
    await tester.tap(find.text('Doel'));
    await settleAll(tester);
    expect(find.text('102,5'), findsOneWidget);
    await answer(tester, '100');
    expect(
      find.text('Nog 10 kg, en je geschatte 1RM haalt het al'),
      findsOneWidget,
    );
    await tester.tap(find.text('Doel'));
    await settleAll(tester);
    await answer(tester, '90');
    expect(find.text('Gehaald, je zwaarste is 90 kg'), findsOneWidget);

    await tester.tap(find.text('Doel'));
    await settleAll(tester);
    await answer(tester, '');
    expect(find.text('Doel instellen'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await settleAll(tester);
  });

  testWidgets('not where the weight is help', (tester) async {
    await exercise('dips', 'assisted_bodyweight');
    await pump(tester, 'dips');
    expect(find.text('Zwaarste gewicht'), findsOneWidget);
    expect(find.text('Doel instellen'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await settleAll(tester);
  });
}
