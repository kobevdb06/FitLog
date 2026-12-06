// Build-time tool. Get both USDA CSV archives from the source below and
// extract them under build/usda/, keeping the directories named below.
// The catalogue records the preparation and exact USDA record for each food.
// Run from the project root: dart run tool/build_food_seed.dart

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:csv/csv.dart';
import 'package:uuid/uuid.dart';

const _source = 'https://fdc.nal.usda.gov/download-datasets/';
const _outputPath = 'assets/data/foods.json';
const _catalogPath = 'tool/food_catalog.csv';

/// Keep this namespace and the catalogue keys stable across USDA releases.
const foodSeedNamespace = '1c01073a-afbc-451c-aeab-2c897dd96c45';

const _datasets = {
  'SR Legacy': (
    release: '2018-04',
    directory: 'FoodData_Central_sr_legacy_food_csv_2018-04',
    type: 'sr_legacy_food',
  ),
  'Foundation Foods': (
    release: '2026-04-30',
    directory: 'FoodData_Central_foundation_food_csv_2026-04-30',
    type: 'foundation_food',
  ),
};

const _energy = 1008;
const _energyGeneral = 2047;
const _energySpecific = 2048;
const _energyKj = 1062;
const _protein = 1003;
const _fat = 1004;
const _carbs = 1005;
const _fiber = 1079;
const _nutrients = {
  _energy,
  _energyGeneral,
  _energySpecific,
  _energyKj,
  _protein,
  _fat,
  _carbs,
  _fiber,
};

Stream<CsvRow> _rows(String path) =>
    File(path)
        .openRead()
        .transform(utf8.decoder)
        .transform(Csv(fieldDelimiter: ',', parseHeaders: true).decoder)
        .cast<CsvRow>();

Future<Map<int, Map<int, double>>> _readNutrients(Set<int> wanted) async {
  final nutrientsByFood = <int, Map<int, double>>{};
  for (final dataset in _datasets.values) {
    final path = 'build/usda/${dataset.directory}';
    final ids = <int>{};
    await for (final row in _rows('$path/food.csv')) {
      if (row['data_type'] != dataset.type) continue;
      final id = int.parse(row['fdc_id'] as String);
      if (wanted.contains(id)) ids.add(id);
    }

    await for (final row in _rows('$path/food_nutrient.csv')) {
      final id = int.parse(row['fdc_id'] as String);
      if (!ids.contains(id)) continue;
      final nutrient = int.parse(row['nutrient_id'] as String);
      if (!_nutrients.contains(nutrient)) continue;
      final amount = double.tryParse((row['amount'] as String?) ?? '');
      if (amount == null || !amount.isFinite || amount < 0) continue;
      final values = nutrientsByFood.putIfAbsent(id, () => {});
      final previous = values[nutrient];
      if (previous != null && previous != amount) {
        throw FormatException(
          'Conflicting amounts for FDC $id nutrient $nutrient',
        );
      }
      values[nutrient] = amount;
    }
  }
  return nutrientsByFood;
}

Future<void> main() async {
  final catalog = await _rows(_catalogPath).toList();
  final ids = {for (final row in catalog) int.parse(row['fdc_id'] as String)};
  final nutrientsByFood = await _readNutrients(ids);
  final foods = <Map<String, Object?>>[];
  final keys = <String>{};
  final keyPattern = RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$');
  for (final row in catalog) {
    final key = row['key'] as String;
    final name = row['name'] as String;
    final preparation = row['bereiding'] as String;
    final id = int.parse(row['fdc_id'] as String);
    if (!keyPattern.hasMatch(key) ||
        !keys.add(key) ||
        name.trim().isEmpty ||
        preparation.trim().isEmpty) {
      throw FormatException('Invalid catalogue key, name or preparation: $key');
    }

    final values = nutrientsByFood[id] ?? const {};
    final kj = values[_energyKj];
    final kcal =
        values[_energy] ??
        values[_energyGeneral] ??
        values[_energySpecific] ??
        (kj == null ? null : kj / 4.184);
    if (kcal == null) {
      stderr.writeln(
        'Skipped $key (FDC $id): no energy in the selected USDA releases.',
      );
      continue;
    }

    final protein = values[_protein];
    final fat = values[_fat];
    final fiber = values[_fiber];
    final totalCarbs = values[_carbs];
    final carbs = totalCarbs == null || fiber == null
        ? null
        : math.max(0.0, totalCarbs - fiber);
    if ((protein ?? 0) + (carbs ?? 0) + (fat ?? 0) + (fiber ?? 0) >
        100.000000001) {
      throw FormatException('Nutrients exceed 100 g for $key (FDC $id)');
    }

    final servingName = ((row['serving_name'] as String?) ?? '').trim();
    final gramsText = ((row['serving_grams'] as String?) ?? '').trim();
    final grams = gramsText.isEmpty ? null : double.tryParse(gramsText);
    if (servingName.isEmpty != gramsText.isEmpty ||
        (gramsText.isNotEmpty &&
            (grams == null || !grams.isFinite || grams <= 0))) {
      throw FormatException('Invalid serving for $key (FDC $id)');
    }

    foods.add({
      'key': key,
      'id': const Uuid().v5(foodSeedNamespace, 'fitlog-food:$key'),
      'name': name,
      'fdc_id': id,
      'kcal_100g': kcal,
      'protein_100g': protein,
      'carbs_100g': carbs,
      'fat_100g': fat,
      'fiber_100g': fiber,
      'serving_name': servingName.isEmpty ? null : servingName,
      'serving_grams': grams,
    });
  }

  final output = {
    'source': _source,
    'license': 'USDA FoodData Central, public domain (CC0)',
    'dataset_releases': _datasets.map(
      (name, dataset) => MapEntry(name, dataset.release),
    ),
    'generated_at': DateTime.now().toUtc().toIso8601String(),
    'foods': foods,
  };
  const encoder = JsonEncoder.withIndent('  ');
  await File(_outputPath).writeAsString('${encoder.convert(output)}\n');
  stdout.writeln(
    'Wrote ${foods.length} foods to $_outputPath (${catalog.length - foods.length} skipped).',
  );
}
