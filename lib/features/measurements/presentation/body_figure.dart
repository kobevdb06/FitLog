import 'package:flutter/material.dart';

/// A plain figure from the front, in one colour: the muscles as separate
/// shapes, so it reads as a body and not as a paper doll. It is there to
/// find your way by, not to look at.
class BodyFigure extends StatelessWidget {
  const BodyFigure({super.key, required this.color});

  final Color color;

  /// As wide as it is tall, times this.
  static const double aspect = 168 / 418;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AspectRatio(
      aspectRatio: aspect,
      child: CustomPaint(painter: _FigurePainter(color)),
    ),
  );
}

class _FigurePainter extends CustomPainter {
  _FigurePainter(this.color);

  final Color color;

  /// The right half, in a drawing 200 wide of which the middle is at 100;
  /// the left half is its mirror image. Drawn as in the design.
  static const List<String> _half = [
    // neck
    'M100 50 L109 48 L112 63 L133 71 L100 76 Z',
    // schouders
    'M133 72 C150 72 161 86 160 105 C156 112 150 114 147 110 C146 96 140 84 126 76 Z',
    // borst
    'M101.500 79 C112 75 126 76 134 83 C142 92 145 104 143 111 C134 124 114 126 101.500 118 Z',
    // biceps
    'M147 114 C152 118 158 115 161 109 C168 122 171 140 168 155 C162 161 154 159 151 153 C147 142 145 126 147 114 Z',
    // onderarmen
    'M151 158 C156 163 163 163 168 159 C176 176 181 196 181 213 C178 217 173 217 170 214 C161 198 152 180 151 158 Z',
    // hand
    'M171 218 C175 220 180 220 182 217 C188 228 187 240 181 248 C175 245 171 234 171 218 Z',
    // buik
    'M101.500 122 C110 126 118 125 123 122 C125 144 124 170 120 189 C114 200 107 205 101.500 207 Z',
    // zij
    'M126 122 C134 121 140 117 142 114 C142 136 134 152 136 172 C137 182 138 188 139 194 L124 199 C128 176 128 146 126 122 Z',
    // quadriceps
    'M102 212 C112 208 130 202 140 198 C149 222 149 262 139 296 C131 302 120 302 115 296 C107 268 102 240 102 212 Z',
    // knie
    'M117 304 C124 307 132 307 138 303 C140 308 139 312 137 314 C131 317 123 317 117 314 Z',
    // kuiten
    'M115 319 C124 321 134 320 140 315 C147 334 144 360 135 390 L121 390 C116 366 111 342 115 319 Z',
    // voet
    'M120 394 L136 394 C140 404 147 410 145 415 L120 415 Z',
  ];

  static final List<Path> _paths = [for (final shape in _half) _parse(shape)];

  /// Only what the shapes above are written in: M, L, C and Z, absolute.
  static Path _parse(String shape) {
    final path = Path();
    for (final part in RegExp('([MLCZ])([^MLCZ]*)').allMatches(shape)) {
      final n = [
        for (final number in part.group(2)!.trim().split(RegExp(r'\s+')))
          if (number.isNotEmpty) double.parse(number),
      ];
      switch (part.group(1)) {
        case 'M':
          path.moveTo(n[0], n[1]);
        case 'L':
          path.lineTo(n[0], n[1]);
        case 'C':
          for (var i = 0; i < n.length; i += 6) {
            path.cubicTo(
              n[i],
              n[i + 1],
              n[i + 2],
              n[i + 3],
              n[i + 4],
              n[i + 5],
            );
          }
        default:
          path.close();
      }
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    canvas
      ..save()
      ..scale(size.width / 168, size.height / 418)
      ..translate(-16, 0)
      ..drawOval(
        Rect.fromCenter(center: const Offset(100, 27), width: 32, height: 40),
        paint,
      );
    for (final mirrored in [false, true]) {
      canvas.save();
      if (mirrored) {
        canvas
          ..translate(200, 0)
          ..scale(-1, 1);
      }
      for (final path in _paths) {
        canvas.drawPath(path, paint);
      }
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FigurePainter old) => old.color != color;
}
