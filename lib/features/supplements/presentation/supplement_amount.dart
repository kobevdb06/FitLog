import 'package:flutter/widgets.dart';

import '../../../core/widgets/keypad_sheet.dart';
import '../../../core/widgets/keypad_value.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../domain/supplement.dart';

/// An amount in [unit] on the pad of the app; null when you back out, or
/// leave nothing above zero.
Future<double?> askSupplementAmount(
  BuildContext context, {
  required String title,
  required SupplementUnit unit,
  double? current,
  bool stock = false,
}) async {
  final result = await showKeypadSheet(
    context: context,
    kind: KeypadFieldKind.distance,
    title: title,
    unitLabel: unit.many,
    initialValue: KeypadValue(
      current == null ? '' : formatSupplementNumber(current),
    ),
    steps: stock ? const [10, 50] : const [0.5, 1],
    replace: true,
  );
  final value = result?.number;
  return value == null || value <= 0 ? null : value;
}
