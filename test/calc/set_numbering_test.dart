import 'package:fitlog/core/calc/set_numbering.dart';
import 'package:fitlog/core/db/enums.dart';
import 'package:flutter_test/flutter_test.dart';

List<String> labelsOf(List<SetType> types) =>
    labelSets(types).map((l) => l.text).toList();

List<int?> workingOf(List<SetType> types) =>
    labelSets(types).map((l) => l.workingIndex).toList();

void main() {
  group('labelSets', () {
    test('numbers plain working sets from one', () {
      expect(labelsOf([SetType.normal, SetType.normal, SetType.normal]), [
        '1',
        '2',
        '3',
      ]);
    });

    test('warm-ups show W and are skipped in the numbering', () {
      expect(
        labelsOf([
          SetType.warmup,
          SetType.warmup,
          SetType.normal,
          SetType.normal,
        ]),
        ['W', 'W', '1', '2'],
      );
    });

    test('a drop hangs from its set, a failure set takes a position', () {
      expect(
        labelsOf([
          SetType.normal,
          SetType.normal,
          SetType.drop,
          SetType.normal,
        ]),
        ['1', '2', 'Drop', '3'],
      );
      expect(labelsOf([SetType.normal, SetType.failure, SetType.normal]), [
        '1',
        'F',
        '3',
      ]);
    });

    test('a warm-up in the middle does not consume a number', () {
      expect(
        labelsOf([
          SetType.normal,
          SetType.warmup,
          SetType.normal,
          SetType.normal,
        ]),
        ['1', 'W', '2', '3'],
      );
    });

    test('changing a type in the middle renumbers everything below it', () {
      final before = [
        SetType.normal,
        SetType.normal,
        SetType.normal,
        SetType.normal,
      ];
      expect(labelsOf(before), ['1', '2', '3', '4']);

      // The user taps set 2 and makes it a warm-up.
      final after = [...before]..[1] = SetType.warmup;
      expect(labelsOf(after), ['1', 'W', '2', '3']);
    });

    test('turning a warm-up back into a working set renumbers again', () {
      final types = [SetType.warmup, SetType.normal, SetType.normal];
      expect(labelsOf(types), ['W', '1', '2']);

      final promoted = [...types]..[0] = SetType.normal;
      expect(labelsOf(promoted), ['1', '2', '3']);
    });

    test('only warm-ups are left without a working index', () {
      expect(
        workingOf([
          SetType.warmup,
          SetType.normal,
          SetType.drop,
          SetType.warmup,
          SetType.normal,
        ]),
        [null, 0, 0, null, 1],
      );
    });

    test('two drops of a set, and none of the next', () {
      final labels = labelSets([
        SetType.normal,
        SetType.drop,
        SetType.drop,
        SetType.failure,
        SetType.drop,
      ]).toList();
      expect(labels.map((l) => l.text), ['1', 'Drop', 'Drop', 'F', 'Drop']);
      expect(labels.map((l) => l.dropIndex), [null, 0, 1, null, 0]);
      expect(dropsUnder(labels, 0), [1, 2]);
      expect(dropsUnder(labels, 1), isEmpty);
      expect(dropsUnder(labels, 3), [4]);
    });

    test('a drop with nothing to hang from is a set', () {
      expect(labelsOf([SetType.warmup, SetType.drop, SetType.normal]), [
        'W',
        '1',
        '2',
      ]);
    });

    test('left and right each have their own drops', () {
      final labels = labelSetsWithSides([
        (SetType.normal, SetSide.left),
        (SetType.drop, SetSide.left),
        (SetType.normal, SetSide.right),
        (SetType.drop, SetSide.right),
      ]);
      expect(dropsUnder(labels, 0), [1]);
      expect(dropsUnder(labels, 2), [3]);
    });

    test('an empty exercise gives no labels', () {
      expect(labelSets(const []), isEmpty);
    });

    test('an exercise of only warm-ups never shows a number', () {
      expect(labelsOf([SetType.warmup, SetType.warmup]), ['W', 'W']);
      expect(workingOf([SetType.warmup, SetType.warmup]), [null, null]);
    });

    test('an attempt has no number, and the sets after it start at 1', () {
      final labels = labelSetsWithSides(
        [
          (SetType.warmup, null),
          (SetType.normal, null),
          (SetType.normal, null),
          (SetType.normal, null),
        ],
        attempts: {1},
      );
      expect(labels.map((l) => l.text), ['W', 'PR', '1', '2']);
      expect(labels[1].isAttempt, isTrue);
      expect(labels[1].workingIndex, isNull);
    });

    test('the warm-up flag matches the set type', () {
      final labels = labelSets([SetType.warmup, SetType.normal]);
      expect(labels.first.isWarmup, isTrue);
      expect(labels.last.isWarmup, isFalse);
    });
  });
}
