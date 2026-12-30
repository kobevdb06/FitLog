/// The text-editing rules behind the custom numeric keypad.
///
/// Kept as pure Dart with no Flutter import so the awkward cases - a stray
/// second comma, backspacing past the last digit, stepping a blank field -
/// can be tested directly.
library;

/// The Dutch decimal separator. The app never shows a point.
const String kDecimalSeparator = ',';

class KeypadValue {
  const KeypadValue(this.text);

  const KeypadValue.empty() : text = '';

  /// Builds the editing text for an existing value.
  factory KeypadValue.fromNumber(num? value, {int decimals = 2}) {
    if (value == null) return const KeypadValue.empty();
    if (decimals == 0 || value == value.roundToDouble()) {
      return KeypadValue('${value.round()}');
    }
    var text = value.toStringAsFixed(decimals);
    // Trim trailing zeroes, but keep at least one decimal.
    while (text.contains('.') && text.endsWith('0')) {
      text = text.substring(0, text.length - 1);
    }
    if (text.endsWith('.')) text = text.substring(0, text.length - 1);
    return KeypadValue(text.replaceAll('.', kDecimalSeparator));
  }

  /// What the field shows. Empty means "no value".
  final String text;

  bool get isEmpty => text.isEmpty;

  /// The parsed number, or null when the field is blank or half-typed.
  double? get number {
    if (text.isEmpty || text == kDecimalSeparator) return null;
    return double.tryParse(text.replaceAll(kDecimalSeparator, '.'));
  }

  int? get intValue => number?.round();

  KeypadValue appendDigit(
    String digit, {
    int maxIntegerDigits = 5,
    int maxDecimals = 2,
  }) {
    if (digit.length != 1 ||
        digit.codeUnitAt(0) < 0x30 ||
        digit.codeUnitAt(0) > 0x39) {
      return this;
    }

    final parts = text.split(kDecimalSeparator);
    if (parts.length > 1) {
      if (parts[1].length >= maxDecimals) return this;
    } else {
      if (parts[0].length >= maxIntegerDigits) return this;
      // A leading zero is replaced rather than extended.
      if (parts[0] == '0') return KeypadValue(digit);
    }
    return KeypadValue('$text$digit');
  }

  /// Adds the decimal separator, inserting a leading zero when needed.
  KeypadValue appendDecimal({bool allowDecimal = true}) {
    if (!allowDecimal) return this;
    if (text.contains(kDecimalSeparator)) return this;
    if (text.isEmpty) return const KeypadValue('0$kDecimalSeparator');
    return KeypadValue('$text$kDecimalSeparator');
  }

  KeypadValue backspace() {
    if (text.isEmpty) return this;
    return KeypadValue(text.substring(0, text.length - 1));
  }

  KeypadValue clear() => const KeypadValue.empty();

  /// Adds [delta], clamping at [min]. A blank field steps up from zero and
  /// refuses to step down.
  KeypadValue step(
    double delta, {
    double min = 0,
    double max = 99999,
    int decimals = 2,
  }) {
    final current = number;
    if (current == null && delta < 0) return this;

    var next = (current ?? 0) + delta;
    if (next < min) next = min;
    if (next > max) next = max;

    // Kill the floating point dust that 2.5 + 1.25 style arithmetic leaves.
    final factor = _pow10(decimals);
    next = (next * factor).round() / factor;

    return KeypadValue.fromNumber(next, decimals: decimals);
  }

  static double _pow10(int exponent) {
    var result = 1.0;
    for (var i = 0; i < exponent; i++) {
      result *= 10;
    }
    return result;
  }

  @override
  bool operator ==(Object other) => other is KeypadValue && other.text == text;

  @override
  int get hashCode => text.hashCode;

  @override
  String toString() => 'KeypadValue("$text")';
}

/// A time of day while it is typed: hours first, then minutes.
class TimeTyping {
  const TimeTyping._(this._digits, {required this.fresh});

  const TimeTyping.empty() : this._('', fresh: false);

  factory TimeTyping.of(int minutes) {
    final at = minutes % (24 * 60);
    String two(int n) => n.toString().padLeft(2, '0');
    return TimeTyping._('${two(at ~/ 60)}${two(at % 60)}', fresh: true);
  }

  /// Up to four digits: hhmm.
  final String _digits;

  /// It stands there whole, so the next digit starts a new time.
  final bool fresh;

  /// Minutes since midnight. What is not typed yet is a zero: 18 is 18:00.
  int? get minutes {
    if (_digits.isEmpty) return null;
    // A single 1 or 2 is that hour, not ten or twenty.
    if (_digits.length == 1) return int.parse(_digits) * 60;
    final full = _digits.padRight(4, '0');
    return int.parse(full.substring(0, 2)) * 60 + int.parse(full.substring(2));
  }

  /// `18:00`, and `17:4–` on the way there.
  String get shown {
    final full = _digits.padRight(4, '–');
    return '${full.substring(0, 2)}:${full.substring(2)}';
  }

  /// [digit] behind it, or itself when that would be no time.
  TimeTyping digit(String digit, {int length = 4}) {
    final typed = fresh || _digits.length >= length ? '' : _digits;
    final n = int.parse(digit);
    final next = switch (typed.length) {
      // No hour starts with a 3: it is three o'clock.
      0 => n > 2 ? '0$digit' : digit,
      1 when typed == '2' && n > 3 => typed,
      2 when n > 5 => typed,
      _ => '$typed$digit',
    };
    if (next == typed) return this;
    final whole = next.length == length;
    return TimeTyping._(whole ? next.padRight(4, '0') : next, fresh: whole);
  }

  TimeTyping backspace() => _digits.isEmpty
      ? this
      : TimeTyping._(_digits.substring(0, _digits.length - 1), fresh: false);

  TimeTyping step(int by) => TimeTyping.of((minutes ?? 0) + by);

  @override
  bool operator ==(Object other) =>
      other is TimeTyping && other._digits == _digits && other.fresh == fresh;

  @override
  int get hashCode => Object.hash(_digits, fresh);
}
