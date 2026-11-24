import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/providers/core_providers.dart';
import 'package:fitlog/core/theme/app_motion.dart';
import 'package:fitlog/core/widgets/app_hero.dart';
import 'package:fitlog/core/widgets/exercise_image.dart';
import 'package:fitlog/core/widgets/side_panel.dart';
import 'package:fitlog/features/exercises/presentation/exercise_library_screen.dart';
import 'package:fitlog/features/exercises/presentation/exercise_providers.dart';
import 'package:fitlog/routing/pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// How FitLog moves, and that it does not when Android asks for less motion
/// (DECISIONS 311).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  /// Android asking for less motion, for the rest of the test.
  void lessMotion(WidgetTester tester) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }

  test('weggaan duurt een vijfde korter dan binnenkomen', () {
    expect(AppMotion.exit.inMilliseconds, AppMotion.enter.inMilliseconds * 0.8);
  });

  test('geen curve buiten app_motion.dart: hetzelfde soort beweging, overal '
      'even snel', () {
    final offenders = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            !file.path.endsWith('.g.dart') &&
            !file.path.replaceAll(r'\', '/').endsWith('theme/app_motion.dart'))
          for (final (i, line) in file.readAsLinesSync().indexed)
            if (line.contains('Curves.')) '${file.path}:${i + 1}',
    ];
    expect(offenders, isEmpty);
  });

  group('een zijpaneel', () {
    Future<void> open(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showSidePanel<void>(
                  context,
                  fromLeft: true,
                  builder: (_) => const Align(
                    alignment: Alignment.centerLeft,
                    child: SizedBox(
                      width: 200,
                      child: Material(child: Text('paneel')),
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
    }

    testWidgets('schuift in vanaf de rand', (tester) async {
      await open(tester);
      expect(tester.getTopLeft(find.text('paneel')).dx, lessThan(0));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('paneel')).dx, 0);
    });

    testWidgets('gaat sneller weg dan het kwam', (tester) async {
      await open(tester);
      await tester.pumpAndSettle();

      // Beside the panel: the barrier closes it.
      await tester.tapAt(const Offset(600, 300));
      await tester.pump();
      await tester.pump(AppMotion.exit + const Duration(milliseconds: 10));
      await tester.pump();

      expect(find.text('paneel'), findsNothing);
    });

    testWidgets('staat er meteen met minder beweging', (tester) async {
      lessMotion(tester);
      await open(tester);
      expect(tester.getTopLeft(find.text('paneel')).dx, 0);
    });
  });

  testWidgets('een pagina die opstijgt, staat er meteen met minder '
      'beweging', (tester) async {
    late BuildContext context;
    Future<Widget> transitionFor() async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      );
      const child = Text('pagina');
      return risingPage(child).transitionsBuilder(
        context,
        const AlwaysStoppedAnimation(0.5),
        const AlwaysStoppedAnimation(0),
        child,
      );
    }

    expect(await transitionFor(), isA<SlideTransition>());
    lessMotion(tester);
    expect(await transitionFor(), isA<Text>());
  });

  testWidgets('met minder beweging is er geen duur', (tester) async {
    late Duration normal;
    late Duration still;
    Future<Duration> read() async {
      late Duration found;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              found = AppMotion.of(context, AppMotion.enter);
              return const SizedBox();
            },
          ),
        ),
      );
      return found;
    }

    normal = await read();
    lessMotion(tester);
    still = await read();
    expect(normal, AppMotion.enter);
    expect(still, Duration.zero);
  });

  testWidgets('een beeld vliegt niet met minder beweging', (tester) async {
    Future<bool> flies() async {
      await tester.pumpWidget(
        const MaterialApp(
          home: AppHero(tag: 'beeld', child: SizedBox()),
        ),
      );
      return tester.widget<HeroMode>(find.byType(HeroMode)).enabled;
    }

    expect(await flies(), isTrue);
    lessMotion(tester);
    expect(await flies(), isFalse);
  });

  group('een oefening uit de bibliotheek', () {
    testWidgets('vliegt van de volledige lijst naar haar pagina, niet van '
        'Recent gebruikt: twee dezelfde op één scherm mag niet', (
      tester,
    ) async {
      final db = createTestDatabase();
      addTearDown(db.close);
      await db.settingsDao.ensureInitialized();
      await db
          .into(db.exercisesTable)
          .insert(
            ExercisesTableCompanion.insert(
              id: 'ex-squat',
              name: 'Barbell Squat',
              primaryMuscle: 'quadriceps',
              secondaryMuscles: const Value('[]'),
              category: 'barbell',
              createdAt: 0,
            ),
          );
      final squat = (await db.exercisesDao.getById('ex-squat'))!;
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          exerciseImagesProvider.overrideWith(
            (ref) => const ExerciseImageManifest(
              format: 'webp',
              animated: {'ex-squat'},
              staticOnly: {},
              withoutImages: {},
            ),
          ),
          recentExercisesProvider.overrideWith((ref) async => [squat]),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        wrapWithContainer(container, const ExerciseLibraryScreen()),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('RECENT GEBRUIKT'), findsOneWidget);
      final heroes = tester.widgetList<Hero>(find.byType(Hero)).toList();
      expect(heroes, hasLength(1));
      expect(heroes.single.tag, exerciseHeroTag('ex-squat'));

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
