import 'dart:convert';

import 'package:fitlog/features/share/domain/product_code.dart';
import 'package:fitlog/features/share/domain/scanned_qr.dart';
import 'package:flutter_test/flutter_test.dart';

String productQr(String json, {int version = productCodeVersion}) =>
    base64Url.encode([...productCodeMagic, version, ...utf8.encode(json)]);

void main() {
  test(
    'a product round-trips with a normalized barcode and optional values',
    () {
      const original = SharedProduct(
        name: 'Yoghurt met citroën',
        brand: 'Huismerk',
        barcode: '036000291452',
        kcal100g: 75.125,
        protein100g: 8.5,
        fat100g: 0,
        fiber100g: 1.3,
        servingName: '1 potje',
        servingGrams: 125.25,
      );
      final qr = encodeProductQr(original);
      final product = (decodeScannedQr(qr) as ScannedProduct).product;
      expect(product.name, original.name);
      expect(product.brand, original.brand);
      expect(product.barcode, '0036000291452');
      expect(product.kcal100g, original.kcal100g);
      expect(product.protein100g, original.protein100g);
      expect(product.carbs100g, isNull);
      expect(product.fat100g, 0);
      expect(product.fiber100g, original.fiber100g);
      expect(product.servingName, original.servingName);
      expect(product.servingGrams, original.servingGrams);
    },
  );

  test('zero kcal and no barcode are valid', () {
    final code = encodeProductQr(
      const SharedProduct(name: 'Water', kcal100g: 0),
    );
    final product = (decodeScannedQr(code) as ScannedProduct).product;
    expect(product.kcal100g, 0);
    expect(product.barcode, isNull);
  });

  test('both directions enforce the byte budget after base64 encoding', () {
    final name = 'ë' * 800;
    expect(
      () => encodeProductQr(SharedProduct(name: name, kcal100g: 50)),
      throwsFormatException,
    );
    final tooBig = productQr(jsonEncode({'n': name, 'k': 50}));
    expect(tooBig.length, greaterThan(maxProductQrBytes));
    expect(decodeScannedQr(tooBig), isA<UnknownQr>());
  });

  test('corrupt, unknown, and unsupported codes have a typed outcome', () {
    for (final code in [
      'https://example.com/',
      '%%%%',
      base64Url.encode([0x46, 0x58, 1, 0]),
      productQr('{'),
      productQr('{"n":"Yoghurt","k":75}', version: 2),
    ]) {
      expect(decodeScannedQr(code), isA<UnknownQr>(), reason: code);
    }
  });

  test('macros adding up to exactly 100 g are fine', () {
    expect(
      decodeScannedQr(
        productQr('{"n":"Noten","k":600,"p":10,"h":58.02,"f":31.98}'),
      ),
      isNot(isA<UnknownQr>()),
    );
  });

  test('invalid fields are rejected on scan', () {
    for (final json in [
      '{"n":"Yoghurt"}',
      '{"n":"Yoghurt","k":null}',
      '{"n":"Yoghurt","k":-1}',
      '{"n":"Yoghurt","k":1e999}',
      '{"n":"Yoghurt","k":951}',
      '{"n":"Yoghurt","k":75,"p":101}',
      '{"n":"Yoghurt","k":75,"p":70,"h":60}',
      '{"n":"Yoghurt","k":75,"p":10,"h":58.02,"f":32}',
      '{"n":"Yoghurt","k":75,"f":"4"}',
      '{"n":"Yoghurt","k":75,"c":"0036000291453"}',
      '{"n":"Yoghurt","k":75,"g":5001}',
      '{"n":"Yoghurt","k":75,"g":0}',
      '{"n":"Yoghurt","k":75,"s":"Potje"}',
      '{"n":" ","k":75}',
    ]) {
      expect(decodeScannedQr(productQr(json)), isA<UnknownQr>(), reason: json);
    }
  });

  test('a fixed FL v1 routine code still decodes', () {
    const oldQr =
        'RkwBeJyrVipTsjLUUcpTslIKKC3OUNJRSlWyiq4GCzil5iWDRHKB7KT8ouISIDsZxE4sSkrNyQHyioFqY2tjawG9UhRo';
    final result = decodeScannedQr(oldQr) as ScannedRoutine;
    expect(result.routine.name, 'Push');
    expect(result.routine.exercises.single.name, 'Bench');
  });
}
