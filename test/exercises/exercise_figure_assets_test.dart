import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/core/widgets/exercise_figure.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The figure and its movements are made by
/// `docs/ontwerp/ronde19/bron/app_uit.js` and `app_stil.py`, and drawn by
/// `ExerciseFigure.kt`. This guards what the three agree on (DECISIONS 393).
void main() {
  File asset(String name) => File('$kFigureAssetDir/$name');

  Map<String, dynamic> json(String name) =>
      jsonDecode(asset(name).readAsStringSync()) as Map<String, dynamic>;

  (Map<String, dynamic>, int) movement(String name) {
    final bytes = asset('$name.move').readAsBytesSync();
    final length = ByteData.sublistView(bytes).getUint32(0, Endian.little);
    final header = utf8.decode(bytes.sublist(4, 4 + length));
    return (
      jsonDecode(header) as Map<String, dynamic>,
      bytes.length - 4 - length,
    );
  }

  final figure = json('figure.json');
  final exercises = {
    for (final e
        in (jsonDecode(File('assets/data/exercises.json').readAsStringSync())
                as Map)['exercises']
            as List)
      (e as Map)['id'] as String: e,
  };

  final movements = {...kExerciseFigures.values, ...kFiguresByName.values};

  test('every exercise with a figure is one of the app, and shows one', () {
    expect(kExerciseFigures, hasLength(649));
    expect(kExerciseFigures.values.toSet(), hasLength(614));
    for (final id in kExerciseFigures.keys) {
      expect(exercises, contains(id));
    }
  });

  test('no movement is carried along that no exercise shows', () {
    final files = Directory(kFigureAssetDir)
        .listSync()
        .map((f) => f.uri.pathSegments.last)
        .where((name) => name.endsWith('.move'))
        .map((name) => name.substring(0, name.length - 5));
    expect(files.toSet(), movements);
  });

  for (final name in movements) {
    test('$name has a pose for every bone, at every step', () {
      final (header, poses) = movement(name);
      final bones = (figure['parent'] as List).length;
      final steps = header['steps'] as int;
      expect(poses, steps * bones * 4 * 2, reason: 'four 16-bit numbers each');
      expect(header['pelvis'], hasLength(steps));
    });

    test('$name only uses equipment there is, with a place at every step', () {
      final (header, _) = movement(name);
      final shapes = figure['shapes'] as Map;
      for (final thing in header['things'] as List) {
        final {'shape': shape, 'at': List<dynamic> at} = thing as Map;
        expect(shapes, contains(shape));
        // One place is enough for what stands still.
        expect(at.length, anyOf(1, header['steps']), reason: '$shape');
        // Where it is, how it is turned and how long it is.
        for (final place in at) {
          expect(place, hasLength(8), reason: '$shape');
        }
      }
    });

    test('$name goes down and up, or round and round', () {
      final (header, _) = movement(name);
      expect(header['seconds'], hasLength(anyOf(1, 4)));
    });

    test('$name has its stills, for dark and light', () {
      for (final brightness in Brightness.values) {
        for (final path in [
          figureStill(name, brightness),
          figureThumb(name, brightness),
        ]) {
          expect(File(path).existsSync(), isTrue, reason: path);
        }
      }
    });
  }

  // Exercises that go the same way share a movement. The list does not always
  // give them the same helping muscles; the figure then follows one of them.
  for (final name in kExerciseFigures.values.toSet()) {
    test('$name lights the muscles the exercise trains', () {
      const figureNames = {'bilspieren': 'bil', 'kuiten': 'kuit'};
      final (header, _) = movement(name);
      final lit = {
        for (final (i, value) in (header['muscles'] as List).indexed)
          if ((value as num) > 0) (figure['muscles'] as List)[i]: value,
      };
      String known(Object? muscle) => figureNames[muscle] ?? '$muscle';

      final shown = [
        for (final MapEntry(key: id, value: move) in kExerciseFigures.entries)
          if (move == name) exercises[id]!,
      ];
      for (final exercise in shown) {
        expect(lit[known(exercise['primary_muscle'])], 1);
      }
      expect([
        for (final exercise in shown)
          {
            known(exercise['primary_muscle']),
            for (final m in exercise['secondary_muscles'] as List) known(m),
          },
      ], contains(equals(lit.keys.toSet())));
    });
  }

  test('the figure stands on the colour of a card', () {
    final themes = figure['themes'] as Map;
    Color background(String theme) => Color(
      0xFF000000 |
          int.parse(
            ((themes[theme] as Map)['bg'] as String).substring(1),
            radix: 16,
          ),
    );
    expect(background('dark'), AppTheme.dark.colorScheme.surface);
    expect(background('light'), AppTheme.light.colorScheme.surface);
  });

  test(
    'the shader has room for every muscle, and every muscle is on the body',
    () {
      final muscles = figure['muscles'] as List;
      final body = json('shaders.json')['VS'] as String;
      expect(body, contains('uAct[${muscles.length}]'));

      final points = asset('figure.bin').readAsBytesSync();
      final stride = figure['stride'] as int;
      final seen = <int>{
        for (
          var at = 0;
          at < (figure['vertices'] as int) * stride;
          at += stride
        )
          for (final slot in [0, 1])
            if (points[at + 22 + slot] > 200) points[at + 20 + slot],
      };
      expect(seen, {for (var i = 0; i < muscles.length; i++) i});
    },
  );

  test('the files are as long as the figure says they are', () {
    int of(String key) => figure[key] as int;
    expect(
      asset('figure.bin').lengthSync(),
      of('vertices') * of('stride') + of('indices') * 2,
    );
    expect(
      asset('equipment.bin').lengthSync(),
      of('equipmentVertices') * 28 + of('equipmentIndices') * 2,
    );
    for (final MapEntry(:key, :value) in (figure['shapes'] as Map).entries) {
      final [from as int, count as int] = value as List;
      expect(count, greaterThan(0), reason: '$key');
      expect(from + count, lessThanOrEqualTo(of('equipmentIndices')));
    }
  });
}
