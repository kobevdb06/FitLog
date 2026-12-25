import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/calc/cardio.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/rows.dart';
import '../domain/cardio_text.dart';

/// How a setting went over the time of a session. Steps and no slopes: a
/// machine jumps from one setting to the next. Each value has a graph and a
/// scale of its own, under each other on the same time (DECISIONS 384).
class CardioGraph extends StatelessWidget {
  const CardioGraph({
    super.key,
    required this.name,
    required this.changes,
    required this.now,
    this.end,
    this.height = 50,
    this.cursor,
    this.dot = false,
  });

  final String name;
  final List<CardioChange> changes;

  /// How far the line goes.
  final Duration now;

  /// Where the axis ends: at the goal, or at [now] when null.
  final Duration? end;
  final double height;

  /// The moment read off, with a line through it.
  final Duration? cursor;

  /// A dot at the end of the line, while it still grows.
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label:
          '$name over de tijd, van '
          '${Formatters.number(changes.firstOrNull?.amount ?? 0)} naar '
          '${Formatters.number(changes.lastOrNull?.amount ?? 0)}',
      excludeSemantics: true,
      child: CustomPaint(
        size: Size(double.infinity, height),
        painter: _GraphPainter(
          stretches: cardioStretches(changes, now),
          now: now,
          end: end == null || end! < now ? now : end!,
          cursor: cursor,
          line: theme.colorScheme.primary,
          dot: !dot
              ? null
              : theme.brightness == Brightness.dark
              ? Colors.white
              : theme.colorScheme.primary,
          rest: AppColors.trackOf(context),
          ink: theme.colorScheme.onSurface,
          label: theme.textTheme.bodySmall!.copyWith(
            fontSize: 13,
            height: 1,
            color: theme.colorScheme.onSurface,
          ),
          scaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
        ),
      ),
    );
  }
}

class _GraphPainter extends CustomPainter {
  _GraphPainter({
    required this.stretches,
    required this.now,
    required this.end,
    required this.cursor,
    required this.line,
    required this.dot,
    required this.rest,
    required this.ink,
    required this.label,
    required this.scaler,
  });

  final List<CardioStretch> stretches;
  final Duration now;
  final Duration end;
  final Duration? cursor;
  final Color line;
  final Color? dot;
  final Color rest;
  final Color ink;
  final TextStyle label;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final whole = math.max(1, end.inMilliseconds);
    double x(Duration at) => at.inMilliseconds / whole * w;

    final flat = Paint()
      ..color = rest
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    if (stretches.isEmpty) {
      canvas.drawLine(Offset(0, h - 1), Offset(w, h - 1), flat);
      return;
    }

    var low = stretches.map((s) => s.amount).reduce(math.min);
    var high = stretches.map((s) => s.amount).reduce(math.max);
    if (high <= low) (low, high) = (low - 1, high + 1);
    final room = scaler.scale(13) + 15;
    double y(double v) => h - 8 - (v - low) / (high - low) * (h - 8 - room);

    final first = stretches.first;
    final last = stretches.last;
    final path = Path()..moveTo(x(first.from), y(first.amount));
    for (final s in stretches) {
      path
        ..lineTo(x(s.from), y(s.amount))
        ..lineTo(x(s.to), y(s.amount));
    }
    canvas
      ..drawPath(
        Path.from(path)
          ..lineTo(x(last.to), h)
          ..lineTo(x(first.from), h)
          ..close(),
        Paint()..color = line.withValues(alpha: 0.16),
      )
      ..drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round,
      );
    if (end > now) {
      canvas.drawLine(Offset(x(now), h - 1), Offset(w, h - 1), flat);
    }

    final at = cursor;
    for (final s in stretches) {
      if (at != null && at >= s.from && at < s.to) continue;
      final text = TextPainter(
        text: TextSpan(text: Formatters.number(s.amount), style: label),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      // Only where there is room for it, between two steps.
      if (x(s.to) - x(s.from) > text.width + 4) {
        text.paint(
          canvas,
          Offset(
            (x(s.from) + x(s.to) - text.width) / 2,
            y(s.amount) - text.height - 5,
          ),
        );
      }
      text.dispose();
    }

    if (dot case final dot?) {
      canvas.drawCircle(
        Offset(x(last.to), y(last.amount)),
        4.5,
        Paint()..color = dot,
      );
    }
    if (at != null) {
      final s = stretches.lastWhere(
        (s) => s.from <= at,
        orElse: () => stretches.first,
      );
      final pen = Paint()
        ..color = ink
        ..strokeWidth = 1.5;
      canvas
        ..drawLine(Offset(x(at), 0), Offset(x(at), h), pen)
        ..drawCircle(Offset(x(at), y(s.amount)), 5, pen);
    }
  }

  // The list is made anew each time, and it is a handful of steps.
  @override
  bool shouldRepaint(_GraphPainter old) => true;
}

/// The two ends of the time the graphs above it share.
class CardioAxis extends StatelessWidget {
  const CardioAxis({super.key, required this.end});

  final String end;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
      fontSize: 13,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('0:00', style: style),
          Text(end, style: style),
        ],
      ),
    );
  }
}

/// One setting of a session that is over: its average, and how it went.
class CardioCourse extends StatelessWidget {
  const CardioCourse({
    super.key,
    required this.name,
    required this.average,
    required this.changes,
    required this.time,
    this.axis = false,
  });

  final String name;
  final String average;
  final List<CardioChange> changes;
  final Duration time;
  final bool axis;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        kPageInset,
        AppSpacing.xl,
        kPageInset,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            name,
            style: theme.textTheme.titleMedium?.copyWith(fontSize: 18),
          ),
          Text(
            'Gemiddeld $average',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          CardioGraph(name: name, changes: changes, now: time, height: 76),
          if (axis) CardioAxis(end: cardioClock(time)),
        ],
      ),
    );
  }
}
