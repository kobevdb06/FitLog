import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import 'keypad_value.dart';
import 'numeric_keypad.dart';

/// Opens the custom keypad as a bottom sheet and returns the value.
///
/// Used everywhere a single number is edited outside the active workout
/// screen - routine targets, measurements, the bar weight in settings - so the
/// system keyboard never appears for a number anywhere in the app.
///
/// Returns `null` when the sheet is dismissed, and a [KeypadValue] otherwise;
/// an empty value means "clear this field". With [replace], the first digit
/// starts a new number instead of going behind the one that is there.
Future<KeypadValue?> showKeypadSheet({
  required BuildContext context,
  required KeypadFieldKind kind,
  KeypadValue initialValue = const KeypadValue.empty(),
  String? unitLabel,
  String? title,
  List<double>? steps,
  bool replace = false,
}) {
  return showModalBottomSheet<KeypadValue>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    builder: (context) => _KeypadSheet(
      kind: kind,
      initialValue: initialValue,
      unitLabel: unitLabel,
      title: title,
      steps: steps,
      replace: replace,
    ),
  );
}

class _KeypadSheet extends StatefulWidget {
  const _KeypadSheet({
    required this.kind,
    required this.initialValue,
    this.unitLabel,
    this.title,
    this.steps,
    required this.replace,
  });

  final KeypadFieldKind kind;
  final KeypadValue initialValue;
  final String? unitLabel;
  final String? title;
  final List<double>? steps;
  final bool replace;

  @override
  State<_KeypadSheet> createState() => _KeypadSheetState();
}

class _KeypadSheetState extends State<_KeypadSheet> {
  late KeypadValue _value = widget.initialValue;
  late bool _fresh = widget.replace;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: NumericKeypad(
        value: _value,
        kind: widget.kind,
        unitLabel: widget.unitLabel,
        title: widget.title,
        steps: widget.steps,
        fresh: _fresh,
        onChanged: (next) => setState(() {
          _value = next;
          _fresh = false;
        }),
        onDone: () => Navigator.of(context).pop(_value),
      ),
    );
  }
}

/// A time of day, on the same pad and always over 24 hours, whatever the
/// clock of the phone says. Null when you back out.
Future<TimeOfDay?> showDayTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
  required String helpText,
  bool wholeHours = false,
}) async {
  final minutes = await showModalBottomSheet<int>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    builder: (context) => _TimeSheet(
      initial: initialTime.hour * 60 + initialTime.minute,
      title: helpText,
      wholeHours: wholeHours,
    ),
  );
  return minutes == null
      ? null
      : TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
}

class _TimeSheet extends StatefulWidget {
  const _TimeSheet({
    required this.initial,
    required this.title,
    required this.wholeHours,
  });

  final int initial;
  final String title;
  final bool wholeHours;

  @override
  State<_TimeSheet> createState() => _TimeSheetState();
}

class _TimeSheetState extends State<_TimeSheet> {
  late var _value = TimeTyping.of(widget.initial);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.sm),
    child: TimeKeypad(
      value: _value,
      title: widget.title,
      wholeHours: widget.wholeHours,
      onChanged: (next) => setState(() => _value = next),
      onDone: () => Navigator.of(context).pop(_value.minutes),
      onDismiss: () => Navigator.of(context).pop(),
    ),
  );
}
