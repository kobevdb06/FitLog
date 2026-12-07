import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// A bowl with a leaf, for a day with nothing in it yet: FitLog's green,
/// with grey steam, in both themes (DECISIONS 339).
class EmptyBowl extends StatelessWidget {
  const EmptyBowl({super.key, this.size = 56});

  final double size;

  @override
  Widget build(BuildContext context) {
    final light = Theme.of(context).brightness == Brightness.light;
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: _BowlPainter(
          green: AppColors.successOf(context),
          steam: light ? AppColors.lightEdge : AppColors.darkEdge,
        ),
      ),
    );
  }
}

class _BowlPainter extends CustomPainter {
  _BowlPainter({required this.green, required this.steam});

  final Color green;
  final Color steam;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a grid of 64, like the design.
    canvas.scale(size.width / 64, size.height / 64);
    Paint line(Color colour, double width) => Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final bowl = Path()
      ..moveTo(8, 32)
      ..lineTo(56, 32)
      ..quadraticBezierTo(54, 50, 32, 52)
      ..quadraticBezierTo(10, 50, 8, 32)
      ..close();
    canvas.drawPath(bowl, line(green, 3));
    canvas.drawLine(const Offset(22, 56), const Offset(42, 56), line(green, 3));

    final leaf = Path()
      ..moveTo(30, 31)
      ..quadraticBezierTo(30, 17, 44, 13)
      ..quadraticBezierTo(46, 27, 30, 31)
      ..close();
    canvas.drawPath(leaf, Paint()..color = green.withValues(alpha: 0.25));
    canvas.drawPath(leaf, line(green, 2.5));
    canvas.drawPath(
      Path()
        ..moveTo(30, 31)
        ..quadraticBezierTo(36, 23, 42, 16),
      line(green, 2),
    );

    final wisps = line(steam.withValues(alpha: 0.7), 2);
    canvas.drawPath(
      Path()
        ..moveTo(18, 24)
        ..quadraticBezierTo(15, 20, 18, 16),
      wisps,
    );
    canvas.drawPath(
      Path()
        ..moveTo(24, 22)
        ..quadraticBezierTo(21, 18, 24, 14),
      wisps,
    );
  }

  @override
  bool shouldRepaint(_BowlPainter old) =>
      old.green != green || old.steam != steam;
}
