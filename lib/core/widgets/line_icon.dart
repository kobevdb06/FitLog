import 'package:flutter/material.dart';

/// The icons of the tabs, drawn as lines so all of them weigh the same
/// (DECISIONS 346). Everywhere else the app uses Material's.
enum LineIcons {
  home('M4 11 L12 4 L20 11 V20 H15 V14 H9 V20 H4 Z'),
  barbell('M3 9 V15 M6 6 V18 M18 6 V18 M21 9 V15 M6 12 H18'),
  trend('M4 18 L9 12 L13 15 L20 6 M15 6 H20 V11'),
  chat('M4 5 H20 V16 H9 L4 20 Z'),
  person(
    'M16 8 A4 4 0 1 1 8 8 A4 4 0 1 1 16 8 M4 21 '
    'C5 16 8 14 12 14 C16 14 19 16 20 21',
  );

  const LineIcons(this.data);

  /// The strokes on a square of 24, in the letters of SVG.
  final String data;
}

/// One of [LineIcons], in the size and the colour of the [IconTheme] it
/// stands in.
class LineIcon extends StatelessWidget {
  const LineIcon(this.icon, {super.key, this.size, this.color});

  final LineIcons icon;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return StrokeIcon(icon.data, size: size, color: color);
  }
}

/// Any drawing of strokes on a square of 24, in the letters of SVG.
class StrokeIcon extends StatelessWidget {
  const StrokeIcon(
    this.data, {
    super.key,
    this.size,
    this.color,
    this.stroke = 2,
  });

  final String data;
  final double? size;
  final Color? color;
  final double stroke;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    return CustomPaint(
      size: Size.square(size ?? theme.size ?? 24),
      painter: _LinePainter(
        data,
        color ?? theme.color ?? Theme.of(context).colorScheme.onSurface,
        stroke,
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  const _LinePainter(this.data, this.color, this.stroke);

  final String data;
  final Color color;
  final double stroke;

  static final Map<String, Path> _paths = {};

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas.drawPath(
      _paths[data] ??= strokePath(data),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.data != data || old.color != color || old.stroke != stroke;
}

/// How many numbers each letter of a path takes.
const _takes = {'M': 2, 'L': 2, 'H': 1, 'V': 1, 'C': 6, 'S': 4, 'Q': 4, 'A': 7};

/// The path of [data]: M, L, H, V, C, S, Q, A and Z, from the corner in capitals
/// and from where the pen is in small letters.
Path strokePath(String data) {
  final path = Path();
  var at = Offset.zero;
  var start = Offset.zero;
  // What steered the end of the last C or S: an S goes on from there.
  Offset? steered;
  for (final part in RegExp('([a-zA-Z])([^a-zA-Z]*)').allMatches(data)) {
    final letter = part[1]!;
    final kind = letter.toUpperCase();
    if (kind == 'Z') {
      path.close();
      at = start;
      continue;
    }
    final n = [
      for (final number in RegExp(r'-?(\d+\.?\d*|\.\d+)').allMatches(part[2]!))
        double.parse(number[0]!),
    ];
    final takes = _takes[kind]!;
    for (var i = 0; i + takes <= n.length; i += takes) {
      final from = letter == kind ? Offset.zero : at;
      Offset point(int j) => from + Offset(n[i + j], n[i + j + 1]);
      final before = steered;
      steered = null;
      switch (kind) {
        case 'M' when i == 0:
          at = start = point(0);
          path.moveTo(at.dx, at.dy);
        case 'M' || 'L':
          at = point(0);
          path.lineTo(at.dx, at.dy);
        case 'H':
          at = Offset(from.dx + n[i], at.dy);
          path.lineTo(at.dx, at.dy);
        case 'V':
          at = Offset(at.dx, from.dy + n[i]);
          path.lineTo(at.dx, at.dy);
        case 'C':
          final (a, b) = (point(0), point(2));
          at = point(4);
          steered = b;
          path.cubicTo(a.dx, a.dy, b.dx, b.dy, at.dx, at.dy);
        case 'S':
          final a = before == null ? at : at * 2 - before;
          final b = point(0);
          at = point(2);
          steered = b;
          path.cubicTo(a.dx, a.dy, b.dx, b.dy, at.dx, at.dy);
        case 'Q':
          final a = point(0);
          at = point(2);
          path.quadraticBezierTo(a.dx, a.dy, at.dx, at.dy);
        case 'A':
          at = point(5);
          path.arcToPoint(
            at,
            radius: Radius.elliptical(n[i], n[i + 1]),
            rotation: n[i + 2],
            largeArc: n[i + 3] == 1,
            clockwise: n[i + 4] == 1,
          );
      }
    }
  }
  return path;
}
