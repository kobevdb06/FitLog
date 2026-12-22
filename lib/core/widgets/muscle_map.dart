import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// A front and back silhouette with the trained muscle groups filled in.
///
/// Drawn with a [CustomPainter] rather than SVG assets: the approved package
/// list has no SVG renderer, and a handful of shapes reads better at this size
/// than a detailed anatomical drawing would.
///
/// One colour, stronger where more work went: a colour per muscle made it the
/// loudest thing on the screen (DECISIONS 346).
class MuscleMap extends StatelessWidget {
  const MuscleMap({
    super.key,
    required this.intensityByMuscle,
    this.height = 200,
  });

  /// Muscle name (Dutch, as produced by the seed) to 0..1 share of the volume.
  final Map<String, double> intensityByMuscle;

  final double height;

  // What TalkBack says: a chart was a picture without words
  // (DECISIONS 292).
  @override
  Widget build(BuildContext context) => Semantics(
    label:
        'Spierkaart: ${[for (final e in intensityByMuscle.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
          if (e.value > 0) e.key].join(', ')}',
    excludeSemantics: true,
    child: _chart(context),
  );

  Widget _chart(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: height,
      child: CustomPaint(
        painter: _MuscleMapPainter(
          intensityByMuscle: intensityByMuscle,
          baseColor: theme.brightness == Brightness.dark
              ? theme.colorScheme.surfaceContainerHighest
              : AppColors.trackOf(context),
          colour: theme.colorScheme.primary,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _MuscleMapPainter extends CustomPainter {
  _MuscleMapPainter({
    required this.intensityByMuscle,
    required this.baseColor,
    required this.colour,
  });

  final Map<String, double> intensityByMuscle;
  final Color baseColor;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    // Two bodies side by side, as close as they stand well.
    const unitW = 100.0;
    const unitH = 192.0;
    final scale = math.min(size.width / (2 * unitW), size.height / unitH);
    canvas
      ..save()
      ..translate(
        size.width / 2 - unitW * scale,
        (size.height - unitH * scale) / 2,
      )
      ..scale(scale);
    _paintBody(canvas, _front);
    canvas.translate(unitW, 0);
    _paintBody(canvas, _back);
    canvas.restore();
  }

  void _paintBody(Canvas canvas, List<(Path, List<String>)> half) {
    final base = Paint()..color = baseColor;
    // The head and the neck are never a muscle group.
    canvas
      ..drawOval(const Rect.fromLTRB(41, 3, 59, 25), base)
      ..drawRRect(
        RRect.fromLTRBR(45, 24, 55, 31, const Radius.circular(3)),
        base,
      );
    for (final mirrored in [false, true]) {
      canvas.save();
      if (mirrored) {
        canvas
          ..translate(100, 0)
          ..scale(-1, 1);
      }
      for (final (path, muscles) in half) {
        canvas.drawPath(path, Paint()..color = _colorFor(muscles));
      }
      canvas.restore();
    }
  }

  Color _colorFor(List<String> muscles) {
    var best = 0.0;
    for (final m in muscles) {
      best = math.max(best, intensityByMuscle[m] ?? 0);
    }
    if (best <= 0) return baseColor;
    // Never fainter than a third, so a lightly worked group still reads as
    // touched.
    return Color.lerp(baseColor, colour, (0.35 + best * 0.65).clamp(0, 1))!;
  }

  @override
  bool shouldRepaint(_MuscleMapPainter oldDelegate) =>
      oldDelegate.intensityByMuscle != intensityByMuscle ||
      oldDelegate.baseColor != baseColor ||
      oldDelegate.colour != colour;
}

// The left half of each side, on a body of 100 by 192; the right half is its
// mirror image.
final List<(Path, List<String>)> _front = [
  (_chest, const ['borst']),
  (_shoulder, const ['schouders']),
  (_upperArm, const ['biceps']),
  (_forearm, const ['onderarmen']),
  (_belly, const ['buik']),
  (_thigh, const ['quadriceps', 'adductoren']),
  (_calf, const ['kuiten']),
];

final List<(Path, List<String>)> _back = [
  (_trapezius, const ['trapezius', 'bovenrug', 'nek']),
  (_shoulder, const ['schouders']),
  (_lat, const ['lats', 'bovenrug']),
  (_upperArm, const ['triceps']),
  (_forearm, const ['onderarmen']),
  (_lowerBack, const ['onderrug']),
  (_glute, const ['bilspieren', 'abductoren']),
  (_hamstring, const ['hamstrings']),
  (_calf, const ['kuiten']),
];

final Path _chest = Path()
  ..moveTo(49, 37)
  ..lineTo(49, 57)
  ..cubicTo(44, 61, 35, 60, 33, 53)
  ..cubicTo(32, 46, 36, 39, 42, 36)
  ..close();

final Path _shoulder = Path()
  ..moveTo(40, 34)
  ..cubicTo(31, 33, 25, 38, 24, 47)
  ..cubicTo(24, 51, 28, 52, 31, 49)
  ..lineTo(37, 40)
  ..close();

final Path _upperArm = Path()
  ..moveTo(24, 53)
  ..cubicTo(21, 59, 20, 66, 21, 72)
  ..cubicTo(24, 76, 28, 74, 29, 70)
  ..lineTo(32, 55)
  ..cubicTo(30, 51, 26, 50, 24, 53)
  ..close();

final Path _forearm = Path()
  ..moveTo(20, 77)
  ..cubicTo(17, 84, 15, 92, 15, 100)
  ..cubicTo(16, 104, 19, 104, 20, 101)
  ..lineTo(27, 80)
  ..cubicTo(27, 76, 22, 75, 20, 77)
  ..close();

final Path _belly = Path()
  ..moveTo(49, 61)
  ..lineTo(49, 97)
  ..cubicTo(43, 96, 38, 91, 37, 84)
  ..lineTo(36, 63)
  ..cubicTo(40, 64, 45, 63, 49, 61)
  ..close();

final Path _thigh = Path()
  ..moveTo(36, 95)
  ..cubicTo(33, 108, 33, 126, 37, 142)
  ..cubicTo(40, 145, 45, 145, 46, 141)
  ..lineTo(49, 103)
  ..cubicTo(44, 102, 39, 99, 36, 95)
  ..close();

final Path _calf = Path()
  ..moveTo(37, 149)
  ..cubicTo(35, 160, 37, 174, 40, 186)
  ..cubicTo(42, 188, 45, 188, 45, 185)
  ..lineTo(47, 150)
  ..cubicTo(44, 147, 40, 147, 37, 149)
  ..close();

final Path _trapezius = Path()
  ..moveTo(49, 32)
  ..cubicTo(46, 34, 43, 35, 41, 36)
  ..lineTo(49, 55)
  ..close();

final Path _lat = Path()
  ..moveTo(38, 41)
  ..lineTo(49, 59)
  ..lineTo(49, 82)
  ..cubicTo(42, 80, 36, 70, 35, 58)
  ..cubicTo(34, 51, 35, 45, 38, 41)
  ..close();

final Path _lowerBack = Path()
  ..moveTo(49, 86)
  ..lineTo(49, 97)
  ..lineTo(39, 97)
  ..cubicTo(38, 92, 38, 85, 40, 80)
  ..cubicTo(43, 84, 46, 86, 49, 86)
  ..close();

final Path _glute = Path()
  ..moveTo(49, 100)
  ..lineTo(49, 116)
  ..cubicTo(44, 120, 36, 118, 35, 111)
  ..cubicTo(34, 106, 36, 101, 39, 100)
  ..close();

final Path _hamstring = Path()
  ..moveTo(36, 121)
  ..cubicTo(34, 129, 35, 138, 38, 145)
  ..cubicTo(41, 147, 45, 146, 46, 143)
  ..lineTo(49, 121)
  ..cubicTo(45, 123, 40, 123, 36, 121)
  ..close();
