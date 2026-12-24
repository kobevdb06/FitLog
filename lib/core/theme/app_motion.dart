import 'package:flutter/widgets.dart';

/// How FitLog moves: one place for how long and along which curve, so the
/// same kind of movement takes the same time everywhere (DECISIONS 311).
///
/// What comes in eases out: quick, then landing softly. What goes away
/// eases in, and a fifth sooner, so closing never waits. What moves from
/// one place to another eases in and out. With less motion asked for in
/// Android's settings, nothing slides or grows: it is simply there.
abstract final class AppMotion {
  /// A small change of state: a dot that fills, a colour.
  static const Duration fast = Duration(milliseconds: 150);

  /// A panel, a sheet, the keypad or a view coming in.
  static const Duration enter = Duration(milliseconds: 250);

  /// The same going away.
  static const Duration exit = Duration(milliseconds: 200);

  /// Something on screen going to another place, or a list scrolling to it.
  static const Duration move = Duration(milliseconds: 250);

  /// A confirmation that is meant to be seen: a set ticked off in the panel.
  static const Duration emphasis = Duration(milliseconds: 450);

  static const Curve enterCurve = Curves.easeOutCubic;
  static const Curve exitCurve = Curves.easeInCubic;
  static const Curve moveCurve = Curves.easeInOutCubic;

  /// Only for a moment worth celebrating; everyday screens do not bounce.
  static const Curve celebrateCurve = Curves.elasticOut;

  /// What opens over the page: a menu, a question.
  static const AnimationStyle popup = AnimationStyle(
    duration: enter,
    reverseDuration: exit,
    curve: enterCurve,
    reverseCurve: exitCurve,
  );

  /// A row that unfolds.
  static const AnimationStyle unfold = AnimationStyle(
    duration: move,
    reverseDuration: exit,
    curve: moveCurve,
    reverseCurve: exitCurve,
  );

  /// Whether Android asks for less motion.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// [duration], or none when Android asks for less motion.
  static Duration of(BuildContext context, Duration duration) =>
      reduced(context) ? Duration.zero : duration;
}
