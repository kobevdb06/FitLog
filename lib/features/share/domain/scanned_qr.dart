import 'dart:convert';

import 'product_code.dart';
import 'routine_code.dart';

sealed class ScannedQr {
  const ScannedQr();
}

final class ScannedRoutine extends ScannedQr {
  const ScannedRoutine(this.routine);

  final SharedRoutine routine;
}

final class ScannedProduct extends ScannedQr {
  const ScannedProduct(this.product);

  final SharedProduct product;
}

final class UnknownQr extends ScannedQr {
  const UnknownQr([this.message = 'Dit is geen FitLog-code.']);

  final String message;
}

ScannedQr decodeScannedQr(String raw) {
  // Keep the full budget for existing routine codes.
  if (raw.length > kQrCapacityBytes) {
    return const UnknownQr('Die QR-code is te groot.');
  }
  final List<int> bytes;
  try {
    bytes = base64Url.decode(raw);
  } on FormatException {
    return const UnknownQr();
  }
  try {
    if (bytes.length < 2 || bytes[0] != kRoutineCodeMagic[0]) {
      return const UnknownQr();
    }
    if (bytes[1] == productCodeMagic[1]) {
      if (raw.length > maxProductQrBytes) {
        return const UnknownQr('Deze productcode is te groot.');
      }
      return ScannedProduct(decodeProductCode(bytes));
    }
    if (bytes[1] == kRoutineCodeMagic[1]) {
      return ScannedRoutine(decodeRoutine(bytes));
    }
  } on InvalidRoutineCodeException catch (error) {
    return UnknownQr(error.message);
  } on FormatException catch (error) {
    return UnknownQr(error.message);
  }
  return const UnknownQr();
}
