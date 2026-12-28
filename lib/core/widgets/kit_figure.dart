import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// What you train with, as a picture on the tile you tap (DECISIONS 396).
///
/// In the two colours of [MuscleFigure]: the thing itself in blue, and what
/// belongs to it in grey.
class KitFigure extends StatelessWidget {
  const KitFigure(
    this.name, {
    super.key,
    required this.ground,
    this.inverted = false,
  });

  /// The size it is drawn in.
  static const size = Size(74, 50);

  /// Whether there is a picture of its own of [kit]: not of what you named
  /// yourself.
  static bool knows(String? kit) => _pictures.containsKey(kit);

  /// A name out of the filter: `kabel`, or the wire name of a kind of
  /// exercise, `cardio`.
  final String name;

  /// What it stands on.
  final Color ground;

  /// On the light tile of a dark page, and the other way round.
  final bool inverted;

  @override
  Widget build(BuildContext context) {
    final dark = (Theme.of(context).brightness == Brightness.dark) != inverted;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: size,
          painter: _KitPainter(
            name: name,
            colour: dark ? AppColors.accent : AppColors.lightAccent,
            base: dark ? const Color(0xFF5A667C) : const Color(0xFFA9B4C6),
            ground: ground,
          ),
        ),
      ),
    );
  }
}

class _KitPainter extends CustomPainter {
  const _KitPainter({
    required this.name,
    required this.colour,
    required this.base,
    required this.ground,
  });

  final String name;
  final Color colour;
  final Color base;
  final Color ground;

  @override
  void paint(Canvas canvas, Size size) =>
      (_pictures[name] ?? _other)(_Pen(canvas, colour, base, ground));

  @override
  bool shouldRepaint(_KitPainter old) =>
      old.name != name ||
      old.colour != colour ||
      old.base != base ||
      old.ground != ground;
}

/// Draws with few words, on a sheet of 74 by 50.
class _Pen {
  _Pen(this.canvas, this.colour, this.base, this.ground);

  final Canvas canvas;

  /// The thing itself, what belongs to it, and what shows through.
  final Color colour;
  final Color base;
  final Color ground;

  /// A seam over the blue.
  Color get seam => ground.withValues(alpha: 0.55);

  void box(
    double x,
    double y,
    double width,
    double height,
    double radius,
    Color colour,
  ) => canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(x, y, width, height),
      Radius.circular(radius),
    ),
    Paint()..color = colour,
  );

  void oval(double x, double y, double rx, double ry, Color colour) =>
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2),
        Paint()..color = colour,
      );

  void line(Path path, double width, Color colour) => canvas.drawPath(
    path,
    Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round,
  );

  void fill(Path path, Color colour) =>
      canvas.drawPath(path, Paint()..color = colour);

  /// Draws [draw] turned by [degrees] around a point.
  void turned(double degrees, double x, double y, VoidCallback draw) {
    canvas
      ..save()
      ..translate(x, y)
      ..rotate(degrees * 0.017453292519943295)
      ..translate(-x, -y);
    draw();
    canvas.restore();
  }
}

Path _through(List<Offset> points, {bool close = false}) =>
    Path()..addPolygon(points, close);

final Map<String, void Function(_Pen)> _pictures = {
  'halterstang': (p) {
    p.box(3, 23.5, 68, 3, 1.5, p.base);
    p.box(12, 8, 6, 34, 2.5, p.colour);
    p.box(19.5, 13, 4.5, 24, 2, p.colour);
    p.box(56, 8, 6, 34, 2.5, p.colour);
    p.box(50, 13, 4.5, 24, 2, p.colour);
  },
  'dumbbells': (p) => p.turned(-24, 37, 25, () {
    p.box(27, 22, 20, 6, 2, p.base);
    p.box(20, 11, 9, 28, 3, p.colour);
    p.box(13, 15, 6, 20, 2.5, p.colour);
    p.box(45, 11, 9, 28, 3, p.colour);
    p.box(55, 15, 6, 20, 2.5, p.colour);
  }),
  'kabel': (p) {
    p.box(14, 4, 6, 42, 2, p.base);
    p.box(14, 4, 30, 5, 2, p.base);
    p.box(8, 42, 24, 4, 2, p.base);
    p.oval(45, 9, 5.5, 5.5, p.base);
    p.oval(45, 9, 2, 2, p.ground);
    p.line(_through(const [Offset(50, 10), Offset(50, 26)]), 2.2, p.colour);
    p.line(
      _through(const [
        Offset(50, 25),
        Offset(41, 36),
        Offset(59, 36),
      ], close: true),
      2.6,
      p.colour,
    );
    p.box(38, 34, 24, 5, 2.5, p.colour);
  },
  'machine': (p) {
    p.box(45, 4, 3, 42, 1.5, p.base);
    p.box(63, 4, 3, 42, 1.5, p.base);
    p.box(43, 3, 25, 4, 2, p.base);
    p.line(_through(const [Offset(55.5, 7), Offset(55.5, 21)]), 2, p.base);
    for (var i = 0; i < 4; i++) {
      p.box(49.5, 22 + 6.3 * i, 12, 5, 1.2, p.colour);
    }
    p.turned(-8, 13, 21, () => p.box(10, 10, 7, 22, 3, p.colour));
    p.box(13, 30, 22, 6, 3, p.colour);
    p.line(_through(const [Offset(24, 38), Offset(24, 44)]), 3.5, p.base);
    p.line(_through(const [Offset(14, 45), Offset(36, 45)]), 3.5, p.base);
  },
  'lichaamsgewicht': (p) {
    p.box(9, 3, 56, 4, 2, p.base);
    p.oval(37, 14.5, 5, 5, p.colour);
    for (final side in const [-1.0, 1.0]) {
      Offset at(double x, double y) => Offset(37 + side * x, y);
      p.line(_through([at(12, 6.5), at(13.5, 16.5), at(6.5, 24)]), 4, p.colour);
      p.line(_through([at(3, 35), at(4, 47)]), 4.2, p.colour);
    }
    p.fill(
      Path()
        ..moveTo(28.5, 22.5)
        ..relativeQuadraticBezierTo(8.5, -3, 17, 0)
        ..relativeLineTo(-3.5, 13)
        ..relativeLineTo(-10, 0)
        ..close(),
      p.colour,
    );
  },
  'ez-stang': (p) {
    p.line(
      _through(const [
        Offset(3, 25),
        Offset(23, 25),
        Offset(28, 20),
        Offset(34, 30),
        Offset(40, 30),
        Offset(46, 20),
        Offset(51, 25),
        Offset(71, 25),
      ]),
      3.2,
      p.base,
    );
    p.box(13, 11, 6.5, 28, 2.5, p.colour);
    p.box(54.5, 11, 6.5, 28, 2.5, p.colour);
  },
  'fitnessbal': (p) {
    p.oval(37, 46, 17, 2.5, p.base);
    p.oval(37, 24, 21, 21, p.colour);
    for (final (x, y, width, sag) in const [
      (18.0, 16.0, 38.0, 8.0),
      (16.5, 25.0, 41.0, 9.0),
      (19.5, 34.5, 35.0, 7.0),
    ]) {
      p.line(
        Path()
          ..moveTo(x, y)
          ..relativeQuadraticBezierTo(width / 2, sag, width, 0),
        1.8,
        p.seam,
      );
    }
  },
  'foamroller': (p) => p.turned(-14, 37, 25, () {
    p.box(9, 13, 54, 24, 11, p.colour);
    for (final x in const [31.0, 40.0, 49.0]) {
      p.line(_through([Offset(x, 14), Offset(x, 36)]), 1.8, p.seam);
    }
    p.oval(17.5, 25, 8.5, 12, p.base);
    p.oval(17.5, 25, 4, 6, p.ground);
  }),
  'kettlebells': (p) {
    p.line(
      Path()
        ..moveTo(28, 24)
        ..cubicTo(23, 12, 26, 5, 37, 5)
        ..cubicTo(48, 5, 51, 12, 46, 24),
      5,
      p.base,
    );
    p.fill(
      Path()
        ..moveTo(37, 16.5)
        ..cubicTo(47, 16.5, 53, 23, 53, 31.5)
        ..cubicTo(53, 37.5, 50, 42, 46, 46)
        ..lineTo(28, 46)
        ..cubicTo(24, 42, 21, 37.5, 21, 31.5)
        ..cubicTo(21, 23, 27, 16.5, 37, 16.5)
        ..close(),
      p.colour,
    );
  },
  'medicijnbal': (p) {
    p.oval(37, 45, 13, 2.3, p.base);
    p.oval(37, 26, 17, 17, p.colour);
    p.line(_through(const [Offset(37, 10), Offset(37, 42)]), 2, p.seam);
    p.line(_through(const [Offset(21, 26), Offset(53, 26)]), 2, p.seam);
    p.oval(37, 26, 7, 7, p.base);
  },
  'weerstandsbanden': (p) {
    p.line(
      Path()
        ..moveTo(19, 15)
        ..cubicTo(19, 44, 55, 44, 55, 15),
      4,
      p.colour,
    );
    for (final x in const [19.0, 55.0]) {
      p.line(
        _through([
          Offset(x, 15),
          Offset(x - 7, 6),
          Offset(x + 7, 6),
        ], close: true),
        2.6,
        p.base,
      );
      p.box(x - 9, 3, 18, 5.5, 2.7, p.base);
    }
  },
  'overig': _other,
  'assisted_bodyweight': (p) {
    p.oval(31, 14, 4.4, 4.4, p.colour);
    p.fill(
      Path()
        ..moveTo(23, 39.5)
        ..lineTo(23, 29)
        ..cubicTo(23, 24.5, 26, 21.5, 31, 21.5)
        ..cubicTo(36, 21.5, 39, 24.5, 39, 29)
        ..lineTo(39, 39.5)
        ..close(),
      p.colour,
    );
    p.line(_through(const [Offset(47.5, 38), Offset(47.5, 19)]), 3.8, p.base);
    p.line(
      _through(const [Offset(42, 24.5), Offset(47.5, 19), Offset(53, 24.5)]),
      3.8,
      p.base,
    );
  },
  'duration': (p) {
    p.line(_through(const [Offset(33, 7.5), Offset(41, 7.5)]), 3.8, p.base);
    p.line(_through(const [Offset(37, 8), Offset(37, 14)]), 3.8, p.base);
    p.oval(37, 27.5, 14, 14, p.colour);
    p.line(
      _through(const [Offset(37, 20), Offset(37, 27.5), Offset(42, 31)]),
      3.2,
      p.ground,
    );
  },
  'cardio': (p) {
    p.fill(
      Path()
        ..moveTo(37, 40)
        ..cubicTo(26, 32, 22, 26.5, 22, 20.5)
        ..cubicTo(22, 11.5, 33.5, 9, 37, 17)
        ..cubicTo(40.5, 9, 52, 11.5, 52, 20.5)
        ..cubicTo(52, 26.5, 48, 32, 37, 40)
        ..close(),
      p.colour,
    );
    p.line(
      _through(const [
        Offset(24, 25.5),
        Offset(30.5, 25.5),
        Offset(33.5, 19),
        Offset(38.5, 30.5),
        Offset(41.5, 25.5),
        Offset(50, 25.5),
      ]),
      2.8,
      p.ground,
    );
  },
};

void _other(_Pen p) {
  for (final x in const [24.0, 37.0, 50.0]) {
    p.oval(x, 25, 4, 4, p.colour);
  }
}
