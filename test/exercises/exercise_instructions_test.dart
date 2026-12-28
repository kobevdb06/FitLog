import 'dart:convert';
import 'dart:io';

import 'package:fitlog/core/db/instructions_mark.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/build_exercise_seed.dart' show keepDutchInstructions;

/// The explanations in the catalogue are Dutch, and every one carries the
/// mark of the English text it replaces (DECISIONS 395).
void main() {
  final exercises =
      ((jsonDecode(File('assets/data/exercises.json').readAsStringSync())
                  as Map<String, dynamic>)['exercises']
              as List)
          .cast<Map<String, dynamic>>();
  final told = [
    for (final e in exercises)
      if (e['instructions'] != null) e,
  ];

  test('every explanation has the mark of the text it replaces', () {
    expect(told.length, greaterThan(800));
    for (final e in told) {
      expect(
        e['instructions_was'],
        matches(RegExp(r'^[0-9a-f]{16}$')),
        reason: '${e['name']}',
      );
      expect(
        instructionsMark(e['instructions'] as String),
        isNot(e['instructions_was']),
        reason: '${e['name']} is nog de oude tekst',
      );
    }
  });

  test('no explanation is still in English', () {
    final english = RegExp(
      r'\b(the|and|with|your|you|this|that|will|be|are|for|from|into|should|'
      r'slowly|while|then|until|repeat|exercise|movement|arms|legs|feet|hands|'
      r'position|inhale|exhale)\b',
      caseSensitive: false,
    );
    for (final e in told) {
      expect(
        english.firstMatch(e['instructions'] as String)?[0],
        isNull,
        reason: '${e['name']}',
      );
    }
  });

  group('building the catalogue again', () {
    Map<String, dynamic> fresh(String id, String? text) => {
      'id': id,
      'name': id,
      'instructions': text,
    };
    final shipped = [
      {
        'id': 'a',
        'name': 'a',
        'instructions': 'Ga staan.',
        'instructions_was': instructionsMark('Stand up.'),
      },
    ];

    test('keeps the Dutch and the mark', () {
      final list = [fresh('a', 'Stand up.')];
      final open = keepDutchInstructions(list, shipped);

      expect(list.single['instructions'], 'Ga staan.');
      expect(list.single['instructions_was'], instructionsMark('Stand up.'));
      expect(open.untranslated, isEmpty);
      expect(open.changed, isEmpty);
    });

    test('says which text is new and which one changed', () {
      final list = [
        fresh('a', 'Stand up straight.'),
        fresh('b', 'Sit.'),
        fresh('c', null),
      ];
      final open = keepDutchInstructions(list, shipped);

      expect(open.changed, ['a']);
      expect(list.first['instructions'], 'Ga staan.');
      expect(
        list.first['instructions_was'],
        instructionsMark('Stand up.'),
        reason: 'dat is wat oudere installaties hebben',
      );
      expect(open.untranslated, ['b']);
    });
  });
}
