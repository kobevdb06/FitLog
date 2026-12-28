import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/providers/core_providers.dart';
import 'package:fitlog/core/security/secret_store.dart';
import 'package:fitlog/core/util/paths.dart';
import 'package:fitlog/core/widgets/exercise_image.dart';
import 'package:fitlog/features/exercises/presentation/exercise_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// The first tab of an exercise, as it was drawn in round 19 (DECISIONS 393).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  testWidgets('shows the picture large, once, and the muscles under it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final db = createTestDatabase();
    addTearDown(db.close);
    await db.settingsDao.ensureInitialized();
    await db
        .into(db.exercisesTable)
        .insert(
          ExercisesTableCompanion.insert(
            id: 'ex-row',
            name: 'Barbell Row',
            primaryMuscle: 'middenrug',
            secondaryMuscles: const Value('["biceps","schouders"]'),
            category: 'barbell',
            createdAt: 0,
          ),
        );
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        secretStoreProvider.overrideWithValue(InMemorySecretStore()),
        appPathsProvider.overrideWith((ref) => AppPaths(Directory.systemTemp)),
        exerciseImagesProvider.overrideWith(
          (ref) => const ExerciseImageManifest(
            format: 'webp',
            animated: {'ex-row'},
            staticOnly: {},
            withoutImages: {},
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      wrapWithContainer(
        container,
        const ExerciseDetailScreen(exerciseId: 'ex-row'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    // Four wide and three high, as far from the edge as a card.
    final picture = tester.getRect(find.byType(ExerciseAnimation));
    expect(picture.left, 12);
    expect(picture.width, 336);
    expect(picture.height, 252);
    expect(find.byType(ExerciseThumb), findsNothing);

    expect(find.text('Spieren'), findsOneWidget);
    final main = tester.widget<Text>(find.text('Middenrug'));
    final helping = tester.widget<Text>(find.text('Biceps'));
    expect(main.style!.fontWeight, FontWeight.w600);
    expect(helping.style?.fontWeight, isNot(FontWeight.w600));
    expect(find.bySemanticsLabel('Middenrug, hoofdspier'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
