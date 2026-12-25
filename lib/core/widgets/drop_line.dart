import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// The branch a drop hangs on: down from the number of the set above it, and
/// off to the drop with a dot at its end - as a branch leaves the main line
/// (DECISIONS 382).
///
/// It fills the cell the number would stand in, and reaches up out of it into
/// the row above, so the rows need no room between them.
class DropLine extends StatelessWidget {
  const DropLine({
    super.key,
    required this.first,
    required this.rowHeight,
    this.stem,
    this.numberHeight = 28,
  });

  /// The first drop of its set. The next one goes on where that turned off.
  final bool first;

  /// How high the row above is.
  final double rowHeight;

  /// Where the line runs, from the left. Null is the middle.
  final double? stem;

  /// The room the number of the set above keeps clear.
  final double numberHeight;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _DropLinePainter(
      color: AppColors.accentOf(context),
      above: first ? rowHeight / 2 - numberHeight / 2 : rowHeight / 2 + _bend,
      stem: stem,
    ),
  );

  static const double _bend = 9;
}

class _DropLinePainter extends CustomPainter {
  const _DropLinePainter({
    required this.color,
    required this.above,
    required this.stem,
  });

  final Color color;
  final double above;
  final double? stem;

  @override
  void paint(Canvas canvas, Size size) {
    const bend = DropLine._bend;
    const dot = 3.0;
    final x = stem ?? size.width / 2;
    final y = size.height / 2;
    final end = size.width - dot;
    canvas.drawPath(
      Path()
        ..moveTo(x, -above)
        ..lineTo(x, y - bend)
        ..quadraticBezierTo(x, y, x + bend, y)
        ..lineTo(end, y),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(Offset(end, y), dot, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_DropLinePainter old) =>
      old.color != color || old.above != above || old.stem != stem;
}
