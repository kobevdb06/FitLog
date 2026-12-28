import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/widgets/exercise_figure.dart';
import 'package:flutter_test/flutter_test.dart';

const _squat = '4ccd959a-eb77-57f5-81d1-6e7d73a2859c';

ExerciseRow _exercise(String name, {String id = 'mine', bool own = true}) =>
    ExerciseRow(
      stallMuted: false,
      id: id,
      name: name,
      primaryMuscle: 'borst',
      secondaryMuscles: '[]',
      equipment: null,
      category: 'machine',
      instructions: null,
      isCustom: own,
      imagesGenerated: false,
      categoryOverridden: false,
      isArchived: false,
      isFavourite: false,
      createdAt: 0,
    );

/// An exercise of the app is known by its id, an own one only by the name the
/// user gave it (DECISIONS 394).
void main() {
  test('an own exercise shows the movement its name stands for', () {
    expect(exerciseMovement(_exercise('Pec Fly')), 'butterfly');
    expect(exerciseMovement(_exercise('Cable Lateral Raise')), isNotNull);
  });

  test('capitals, spaces and a remark in brackets do not matter', () {
    expect(exerciseMovement(_exercise('  pec  FLY ')), 'butterfly');
    expect(exerciseMovement(_exercise('Pec Fly (left machine)')), 'butterfly');
  });

  test('an own exercise with another name has no movement', () {
    expect(exerciseMovement(_exercise('Pec Fly on one leg')), isNull);
    expect(exerciseMovement(_exercise('')), isNull);
  });

  test('an exercise of the app goes by its id, not by its name', () {
    expect(
      exerciseMovement(_exercise('Renamed', id: _squat, own: false)),
      'squat',
    );
    expect(exerciseMovement(_exercise('Pec Fly', own: false)), isNull);
  });

  test('the names are written the way they are looked up', () {
    for (final name in kFiguresByName.keys) {
      expect(exerciseMovement(_exercise(name)), kFiguresByName[name]);
    }
  });
}
