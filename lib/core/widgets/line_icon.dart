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

  /// The strokes on a square of 24, in the letters of SVG: M, L, H, V, C, A
  /// and Z, each with its own numbers and always from the top left corner.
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
    final theme = IconTheme.of(context);
    return CustomPaint(
      size: Size.square(size ?? theme.size ?? 24),
      painter: _LinePainter(
        icon,
        color ?? theme.color ?? Theme.of(context).colorScheme.onSurface,
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  const _LinePainter(this.icon, this.color);

  final LineIcons icon;
  final Color color;

  static final Map<LineIcons, Path> _paths = {};

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas.drawPath(
      _paths[icon] ??= _parse(icon.data),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  static Path _parse(String data) {
    final path = Path();
    var at = Offset.zero;
    for (final part in RegExp(r'([MLHVCAZ])([^MLHVCAZ]*)').allMatches(data)) {
      final n = [
        for (final number in part[2]!.trim().split(RegExp(r'\s+')))
          if (number.isNotEmpty) double.parse(number),
      ];
      switch (part[1]) {
        case 'M':
          at = Offset(n[0], n[1]);
          path.moveTo(at.dx, at.dy);
        case 'L':
          at = Offset(n[0], n[1]);
          path.lineTo(at.dx, at.dy);
        case 'H':
          at = Offset(n[0], at.dy);
          path.lineTo(at.dx, at.dy);
        case 'V':
          at = Offset(at.dx, n[0]);
          path.lineTo(at.dx, at.dy);
        case 'C':
          at = Offset(n[4], n[5]);
          path.cubicTo(n[0], n[1], n[2], n[3], n[4], n[5]);
        case 'A':
          at = Offset(n[5], n[6]);
          path.arcToPoint(
            at,
            radius: Radius.elliptical(n[0], n[1]),
            rotation: n[2],
            largeArc: n[3] == 1,
            clockwise: n[4] == 1,
          );
        case 'Z':
          path.close();
      }
    }
    return path;
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.icon != icon || old.color != color;
}
