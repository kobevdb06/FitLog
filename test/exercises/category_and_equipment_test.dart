import 'package:drift/drift.dart' show Value;
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/db/models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

/// The line under an exercise's name: with what you do it, every word once.
///
/// It showed "Barbell, halterstang": the same thing in two languages.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
  });

  tearDown(() => db.close());

  var next = 0;

  Future<String> lineFor(String category, String? equipment) async {
    final id = 'ex-${next++}';
    await db
        .into(db.exercisesTable)
        .insert(
          ExercisesTableCompanion.insert(
            id: id,
            name: 'Oefening',
            primaryMuscle: 'buik',
            category: category,
            equipment: Value(equipment),
            createdAt: 0,
          ),
        );
    return (await db.exercisesDao.getById(id))!.how.label;
  }

  test('the kit says it all', () async {
    expect(await lineFor('barbell', 'halterstang'), 'Halterstang');
    expect(await lineFor('dumbbell', 'kettlebells'), 'Kettlebells');
    expect(await lineFor('barbell', 'ez-stang'), 'EZ-stang');
    expect(await lineFor('cable', 'weerstandsbanden'), 'Banden');
    expect(await lineFor('machine', 'machine'), 'Machine');
    expect(await lineFor('dumbbell', 'Ringen'), 'Ringen');
  });

  test('and without kit, or with "overig", the category does', () async {
    expect(await lineFor('bodyweight', null), 'Eigen gewicht');
    expect(await lineFor('bodyweight', 'overig'), 'Eigen gewicht');
    expect(await lineFor('duration', null), 'Op tijd');
    expect(await lineFor('duration', 'overig'), 'Op tijd');
    expect(await lineFor('cardio', null), 'Cardio');
  });

  test('a kind that says something else comes behind it', () async {
    expect(
      await lineFor('duration', 'lichaamsgewicht'),
      'Eigen gewicht, op tijd',
    );
    expect(await lineFor('cardio', 'machine'), 'Machine, cardio');
  });

  test('a name of your own stays as you wrote it', () {
    const own = CategoryChoice(ExerciseCategory.duration, 'Slee');
    expect(const ExerciseHow(own, null).label, 'Slee');
    expect(const ExerciseHow(own, 'machine').label, 'Machine, Slee');
  });

  test('inside a sentence it starts small, but for an abbreviation', () {
    const bar = CategoryChoice(ExerciseCategory.barbell);
    expect(const ExerciseHow(bar, 'halterstang').inline, 'halterstang');
    expect(const ExerciseHow(bar, 'ez-stang').inline, 'EZ-stang');
  });

  test('every piece of kit in the catalogue is written down as it was', () {
    const kinds = {
      'halterstang': ExerciseCategory.barbell,
      'ez-stang': ExerciseCategory.barbell,
      'dumbbells': ExerciseCategory.dumbbell,
      'kettlebells': ExerciseCategory.dumbbell,
      'medicijnbal': ExerciseCategory.dumbbell,
      'kabel': ExerciseCategory.cable,
      'weerstandsbanden': ExerciseCategory.cable,
      'machine': ExerciseCategory.machine,
      'lichaamsgewicht': ExerciseCategory.bodyweight,
      'fitnessbal': ExerciseCategory.bodyweight,
      'overig': ExerciseCategory.bodyweight,
    };
    for (final MapEntry(key: kit, value: category) in kinds.entries) {
      final how = ExerciseHow.chosen(kit: kit);
      expect(how.category.base, category, reason: kit);
      expect(how.equipment, kit);
      expect(how.kind, isNull);
    }
  });
}
