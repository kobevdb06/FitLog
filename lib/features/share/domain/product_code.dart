import 'dart:convert';

import '../../../core/calc/nutrition.dart';

// ASCII FP, followed by one version byte and UTF-8 JSON. Without compression,
// the size limit also bounds the amount of data the JSON reader sees.
const productCodeMagic = [0x46, 0x50];
const productCodeVersion = 1;
const maxProductQrBytes = 2000;

class SharedProduct {
  const SharedProduct({
    required this.name,
    this.brand,
    this.barcode,
    required this.kcal100g,
    this.protein100g,
    this.carbs100g,
    this.fat100g,
    this.fiber100g,
    this.servingName,
    this.servingGrams,
  });

  final String name;
  final String? brand;
  final String? barcode;
  final double kcal100g;
  final double? protein100g;
  final double? carbs100g;
  final double? fat100g;
  final double? fiber100g;
  final String? servingName;
  final double? servingGrams;
}

String encodeProductQr(SharedProduct product) {
  final fields = <String, Object?>{
    'n': product.name,
    if (product.brand != null) 'b': product.brand,
    if (product.barcode != null) 'c': product.barcode,
    'k': product.kcal100g,
    if (product.protein100g != null) 'p': product.protein100g,
    if (product.carbs100g != null) 'h': product.carbs100g,
    if (product.fat100g != null) 'f': product.fat100g,
    if (product.fiber100g != null) 'i': product.fiber100g,
    if (product.servingName != null) 's': product.servingName,
    if (product.servingGrams != null) 'g': product.servingGrams,
  };
  _readFields(fields);
  final qr = base64Url.encode([
    ...productCodeMagic,
    productCodeVersion,
    ...utf8.encode(jsonEncode(fields)),
  ]);
  if (qr.length > maxProductQrBytes) {
    throw const FormatException('Dit product is te groot voor één QR-code.');
  }
  return qr;
}

SharedProduct decodeProductCode(List<int> bytes) {
  if (bytes.length > maxProductQrBytes * 3 ~/ 4) {
    throw const FormatException('Deze productcode is te groot.');
  }
  if (bytes.length < 4 ||
      bytes[0] != productCodeMagic[0] ||
      bytes[1] != productCodeMagic[1]) {
    throw const FormatException('Dit is geen productcode.');
  }
  if (bytes[2] != productCodeVersion) {
    throw const FormatException(
      'Deze productcode vraagt een andere versie van FitLog.',
    );
  }
  final Object? fields;
  try {
    fields = jsonDecode(utf8.decode(bytes.sublist(3)));
  } on FormatException {
    throw const FormatException('Deze productcode is beschadigd.');
  }
  if (fields is! Map<String, Object?>) throw _invalidProduct;
  return _readFields(fields);
}

const _invalidProduct = FormatException(
  'De waarden van dit product kloppen niet.',
);

SharedProduct _readFields(Map<String, Object?> fields) {
  String? readText(String key) {
    final value = fields[key];
    if (value == null) return null;
    if (value is! String || value.trim().isEmpty) throw _invalidProduct;
    return value.trim();
  }

  double? readNumber(String key, double max) {
    final value = fields[key];
    if (value == null) return null;
    if (value is! num || !value.isFinite || value < 0 || value > max) {
      throw _invalidProduct;
    }
    return value.toDouble();
  }

  final barcodeText = readText('c');
  final barcode = barcodeText == null ? null : normalizeBarcode(barcodeText);
  if (barcodeText != null && barcode == null) throw _invalidProduct;
  final servingName = readText('s');
  final servingGrams = readNumber('g', 5000);
  if (servingGrams == 0 || (servingName != null && servingGrams == null)) {
    throw _invalidProduct;
  }
  final protein = readNumber('p', 100);
  final carbs = readNumber('h', 100);
  final fat = readNumber('f', 100);
  // Together no more than 100 g in 100 g, as for a label (329).
  // A hair of room, so a double adding up to exactly 100 is not refused.
  if ((protein ?? 0) + (carbs ?? 0) + (fat ?? 0) > 100 + 1e-6) {
    throw _invalidProduct;
  }
  return SharedProduct(
    name: readText('n') ?? (throw _invalidProduct),
    brand: readText('b'),
    barcode: barcode,
    kcal100g: readNumber('k', 950) ?? (throw _invalidProduct),
    protein100g: protein,
    carbs100g: carbs,
    fat100g: fat,
    fiber100g: readNumber('i', 100),
    servingName: servingName,
    servingGrams: servingGrams,
  );
}
