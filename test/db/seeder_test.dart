import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/db/models.dart';
import 'package:fitlog/core/db/seeder.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('the bundled catalogue holds more than 800 exercises', () async {
    final seeded = await ExerciseSeeder(db).seedIfNeeded();
    expect(seeded, greaterThan(800));
    expect(await db.exercisesDao.countExercises(), greaterThan(800));
  });

  test('a start that died between the catalogue and its flag starts again '
      '(DECISIONS 258)', () async {
    // The catalogue in, the flag not yet: the next start hit every key
    // twice, and the app never opened again.
    final raw = await rootBundle.loadString(kExerciseSeedAsset);
    final seeder = ExerciseSeeder(db);
    await seeder.seedFromJson(raw);

    final again = await seeder.seedIfNeeded();

    expect(again, isNonNegative);
    expect((await db.settingsDao.getSettings()).exercisesSeeded, isTrue);
  });

  test('seeding runs only once', () async {
    final seeder = ExerciseSeeder(db);
    final first = await seeder.seedIfNeeded();
    final second = await seeder.seedIfNeeded();

    expect(first, greaterThan(800));
    expect(second, 0);
    expect(await db.exercisesDao.countExercises(), first);
    expect((await db.settingsDao.getSettings()).exercisesSeeded, isTrue);
  });

  group('a correction to the catalogue', () {
    /// The plank, as it was typed before holds were recognised.
    Future<ExerciseRow> plank() async => (await db.exercisesDao.getExercises(
      const ExerciseFilter(query: 'Plank'),
    )).firstWhere((e) => e.name == 'Plank');

    test('a hold is logged in seconds, not in reps', () async {
      await ExerciseSeeder(db).seedIfNeeded();

      expect(
        ExerciseCategory.fromWire((await plank()).category),
        ExerciseCategory.duration,
      );
    });

    test('reaches a database that was seeded before it', () async {
      final seeder = ExerciseSeeder(db);
      await seeder.seedIfNeeded();

      // Put the database back the way an older install left it: the plank
      // typed as a body-weight exercise, and no catalogue version recorded.
      await db.exercisesDao.updateExercise(
        (await plank()).id,
        const ExercisesTableCompanion(category: Value('bodyweight')),
      );
      await db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(seedVersion: Value(0)),
      );

      final changed = await seeder.refreshIfNeeded();

      expect(changed, greaterThan(0));
      expect((await plank()).category, 'duration');
      expect((await db.settingsDao.getSettings()).seedVersion, kSeedVersion);
    });

    test('runs only once', () async {
      final seeder = ExerciseSeeder(db);
      await seeder.seedIfNeeded();
      await db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(seedVersion: Value(0)),
      );

      expect(await seeder.refreshIfNeeded(), 0, reason: 'niets te corrigeren');
      expect(await seeder.refreshIfNeeded(), 0);
    });

    test('leaves a type the user picked themselves alone', () async {
      final seeder = ExerciseSeeder(db);
      await seeder.seedIfNeeded();

      // You decided the plank is a body-weight exercise after all.
      await db.exercisesDao.setCategory(
        (await plank()).id,
        const CategoryChoice(ExerciseCategory.bodyweight),
      );
      await db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(seedVersion: Value(0)),
      );

      await seeder.refreshIfNeeded();

      expect(
        (await plank()).category,
        'bodyweight',
        reason: 'de catalogus overschrijft jouw keuze niet',
      );
    });

    test('leaves an exercise the user made alone', () async {
      final seeder = ExerciseSeeder(db);
      await seeder.seedIfNeeded();

      await db.exercisesDao.insertExercise(
        ExercisesTableCompanion.insert(
          id: 'mine-1',
          name: 'Mijn plank',
          primaryMuscle: 'buik',
          category: 'bodyweight',
          createdAt: 0,
          isCustom: const Value(true),
        ),
      );
      await db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(seedVersion: Value(0)),
      );

      await seeder.refreshIfNeeded();

      final mine = (await db.exercisesDao.getExercises(
        const ExerciseFilter(customOnly: true),
      )).single;
      expect(mine.category, 'bodyweight');
    });
  });

  group('the explanations in Dutch (DECISIONS 395)', () {
    const english =
        'Facing a high pulley with a rope or dual handles attached, pull the '
        'weight directly towards your face, separating your hands as you do '
        'so. Keep your upper arms parallel to the ground.';

    Future<ExerciseRow> facePull() async => (await db.exercisesDao.getExercises(
      const ExerciseFilter(query: 'Face Pull'),
    )).firstWhere((e) => e.name == 'Face Pull');

    /// The database the way an install from before the translation holds it,
    /// with [text] as the explanation of the face pull.
    Future<ExerciseSeeder> olderInstall(String? text) async {
      final seeder = ExerciseSeeder(db);
      await seeder.seedIfNeeded();
      await db.exercisesDao.updateExercise(
        (await facePull()).id,
        ExercisesTableCompanion(instructions: Value(text)),
      );
      await db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(seedVersion: Value(1)),
      );
      return seeder;
    }

    test('a new install has them at once', () async {
      await ExerciseSeeder(db).seedIfNeeded();

      expect(
        (await facePull()).instructions,
        startsWith('Ga met je gezicht naar een hoge katrol'),
      );
      expect((await db.settingsDao.getSettings()).seedVersion, kSeedVersion);
    });

    test('an older install gets them, and nothing else changes', () async {
      final seeder = await olderInstall(english);
      final before = await facePull();

      expect(await seeder.refreshIfNeeded(), 1);

      final after = await facePull();
      expect(
        after.instructions,
        startsWith('Ga met je gezicht naar een hoge katrol'),
      );
      expect(
        after,
        before.copyWith(instructions: Value(after.instructions)),
        reason: 'alleen de uitleg verandert',
      );
    });

    test('a second start does nothing', () async {
      final seeder = await olderInstall(english);
      await seeder.refreshIfNeeded();
      // Put back by hand: a second pass would translate it again.
      await db.exercisesDao.updateExercise(
        (await facePull()).id,
        const ExercisesTableCompanion(instructions: Value(english)),
      );

      expect(await seeder.refreshIfNeeded(), 0);
      expect((await facePull()).instructions, english);
    });

    test('a text you changed stays, by however little', () async {
      for (final mine in ['$english ', 'Trek naar je neus.', '', null]) {
        final seeder = await olderInstall(mine);

        expect(await seeder.refreshIfNeeded(), 0);
        expect((await facePull()).instructions, mine);
      }
    });

    test('an exercise of your own stays, even with that very text', () async {
      final seeder = await olderInstall('iets anders');
      await db.exercisesDao.updateExercise(
        (await facePull()).id,
        const ExercisesTableCompanion(
          instructions: Value(english),
          isCustom: Value(true),
        ),
      );

      expect(await seeder.refreshIfNeeded(), 0);
      expect((await facePull()).instructions, english);
    });

    test('a type you picked stays while the text is translated', () async {
      final seeder = await olderInstall(english);
      await db.exercisesDao.setCategory(
        (await facePull()).id,
        const CategoryChoice(ExerciseCategory.bodyweight),
      );

      expect(await seeder.refreshIfNeeded(), 1);

      final after = await facePull();
      expect(after.category, 'bodyweight');
      expect(after.instructions, isNot(english));
    });
  });

  test('muscle groups and equipment are in Dutch', () async {
    await ExerciseSeeder(db).seedIfNeeded();

    final muscles = await db.exercisesDao.distinctPrimaryMuscles();
    expect(muscles, contains('borst'));
    expect(muscles, contains('schouders'));
    expect(muscles, contains('bilspieren'));
    expect(muscles, isNot(contains('chest')));
    expect(muscles, isNot(contains('shoulders')));

    final equipment = await db.exercisesDao.distinctEquipment();
    expect(equipment, contains('halterstang'));
    expect(equipment, contains('lichaamsgewicht'));
    expect(equipment, isNot(contains('barbell')));
  });

  test('exercise names stay in English', () async {
    await ExerciseSeeder(db).seedIfNeeded();
    final results = await db.exercisesDao.getExercises(
      const ExerciseFilter(query: 'Barbell Bench Press'),
    );
    expect(results, isNotEmpty);
  });

  test('every seeded exercise has a valid category', () async {
    await ExerciseSeeder(db).seedIfNeeded();
    final all = await db.exercisesDao.getExercises();
    final valid = ExerciseCategory.values.map((c) => c.wire).toSet();
    for (final e in all) {
      expect(valid, contains(e.category), reason: e.name);
      expect(e.primaryMuscle, isNotEmpty);
      expect(e.isCustom, isFalse);
    }
  });

  test('search and filters narrow the catalogue', () async {
    await ExerciseSeeder(db).seedIfNeeded();

    final squats = await db.exercisesDao.getExercises(
      const ExerciseFilter(query: 'squat'),
    );
    expect(squats, isNotEmpty);
    for (final e in squats) {
      expect(e.name.toLowerCase(), contains('squat'));
    }

    final chest = await db.exercisesDao.getExercises(
      const ExerciseFilter(muscles: {'borst'}),
    );
    expect(chest, isNotEmpty);
    final total = await db.exercisesDao.countExercises();
    expect(chest.length, lessThan(total));

    final barbellChest = await db.exercisesDao.getExercises(
      const ExerciseFilter(muscles: {'borst'}, categories: {'barbell'}),
    );
    expect(barbellChest, isNotEmpty);
    expect(barbellChest.length, lessThanOrEqualTo(chest.length));
    for (final e in barbellChest) {
      expect(e.category, 'barbell');
    }
  });

  test(
    'a missing asset surfaces as an error rather than an empty seed',
    () async {
      expect(
        () =>
            ExerciseSeeder(db).seedIfNeeded(assetKey: 'assets/data/nope.json'),
        throwsA(isA<FlutterError>()),
      );
    },
  );
}
