import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../db/models.dart';
import '../formatting/formatters.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';

/// A line over time. Used for estimated 1RM, volume and body weight.
class TrendLineChart extends StatelessWidget {
  const TrendLineChart({
    super.key,
    required this.points,
    this.height = 200,
    this.color,
    this.valueLabel,
    this.emptyMessage = 'Nog geen gegevens',
    this.displayScale = 1,
    this.dateRange,
    this.edgeToEdge = false,
    this.markAt,
  });

  final List<ChartPoint> points;
  final double height;

  /// A dashed line down at this moment, where it falls in the chart: what
  /// the page is about began there.
  final DateTime? markAt;

  /// The accent of the theme when null.
  final Color? color;

  /// Optional fixed axis range that also lets a single point be shown.
  final ({DateTime start, DateTime end})? dateRange;

  /// From one side of the screen to the other, without numbers on the left:
  /// where the page already says the number, and a touch says the others.
  final bool edgeToEdge;

  /// Formats the value shown in the tooltip and on the left axis.
  final String Function(double value)? valueLabel;

  /// How many of the units [valueLabel] shows go in one of [points]: 2,2 for
  /// kilos shown in pounds. The steps on the left are round in what you
  /// see; they were round in kilos, and read "209,5 · 220,5 · 231,5" in
  /// pounds (DECISIONS 278).
  final double displayScale;

  /// What stands where the line would be, when there are no points.
  final String emptyMessage;

  String _said() {
    final say = valueLabel ?? Formatters.number;
    if (points.length < 2) {
      if (points.isEmpty || dateRange == null) {
        return 'Grafiek: nog te weinig gegevens';
      }
      final point = points.single;
      return 'Grafiek: ${Formatters.dayMonth(point.at)}, ${say(point.value)}';
    }
    final highest = points.map((p) => p.value).reduce((a, b) => a > b ? a : b);
    return 'Grafiek van ${Formatters.dayMonth(points.first.at)} tot '
        '${Formatters.dayMonth(points.last.at)}: van '
        '${say(points.first.value)} naar ${say(points.last.value)}, '
        'hoogste ${say(highest)}';
  }

  // What TalkBack says: a chart was a picture without words
  // (DECISIONS 292).
  @override
  Widget build(BuildContext context) =>
      Semantics(label: _said(), excludeSemantics: true, child: _chart(context));

  Widget _chart(BuildContext context) {
    final theme = Theme.of(context);
    final color = this.color ?? theme.colorScheme.primary;
    if (points.isEmpty || (points.length < 2 && dateRange == null)) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            points.isEmpty
                ? emptyMessage
                : 'Nog te weinig gegevens voor een lijn',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final first = (dateRange?.start ?? points.first.at).millisecondsSinceEpoch
        .toDouble();
    final last = (dateRange?.end ?? points.last.at).millisecondsSinceEpoch
        .toDouble();
    final values = points.map((p) => p.value).toList();
    final minValue = values.reduce((a, b) => a < b ? a : b);
    final maxValue = values.reduce((a, b) => a > b ? a : b);
    final padding = ((maxValue - minValue) * 0.15).clamp(1.0, double.infinity);
    // Four dates, or three where the letters are large: the outer two stand
    // inside the chart and need the room.
    final steps = MediaQuery.textScalerOf(context).scale(1) > 1.2 ? 2 : 3;
    final step = ((last - first) / steps).clamp(1, double.infinity).toDouble();
    // The numbers on the left are round and evenly apart, and the top and
    // bottom of the chart are on them. Left to the chart, the lowest and
    // highest value were labels too: "62.4" over "52.0", or "58" over a
    // "57.5" just below it.
    final scale = displayScale > 0 ? displayScale : 1.0;
    final shown = _niceStep(
      (maxValue + padding - (minValue - padding)) * scale,
    );
    final tick = shown / scale;
    final lowest =
        ((minValue - padding) * scale / shown).floorToDouble() * shown / scale;
    final minY = lowest < 0 ? 0.0 : lowest;
    final maxY =
        ((maxValue + padding) * scale / shown).ceilToDouble() * shown / scale;

    return Container(
      height: height,
      // The line comes in from the left and stops at now, short of the edge.
      padding: edgeToEdge ? const EdgeInsets.only(right: 24) : null,
      child: LineChart(
        LineChartData(
          minX: first,
          maxX: last,
          // The dates step from the first point, not from 1970: counted from
          // there, a step could land two days after the first date and print
          // over it ("29 aug" on "31 aug").
          baselineX: first,
          minY: minY,
          maxY: maxY,
          gridData: FlGridData(
            show: !edgeToEdge,
            drawVerticalLine: false,
            horizontalInterval: tick,
            getDrawingHorizontalLine: (_) =>
                FlLine(color: theme.colorScheme.outline, strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          extraLinesData: ExtraLinesData(
            verticalLines: [
              if (markAt?.millisecondsSinceEpoch.toDouble() case final x?
                  when x >= first && x <= last)
                VerticalLine(
                  x: x,
                  strokeWidth: 1,
                  dashArray: [4, 4],
                  color: theme.colorScheme.onSurfaceVariant,
                ),
            ],
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: !edgeToEdge,
                // As wide as the numbers are at this text size: "12.500" at
                // 1,4 did not fit in 44 (DECISIONS 293).
                reservedSize: MediaQuery.textScalerOf(context).scale(44),
                interval: tick,
                getTitlesWidget: (value, meta) => Text(
                  valueLabel?.call(value) ?? Formatters.number(value),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                interval: step,
                getTitlesWidget: (value, meta) {
                  // The last step lands on the last date, give or take a
                  // rounding, and the last date is drawn anyway.
                  if (value != meta.max && meta.max - value < step / 2) {
                    return const SizedBox.shrink();
                  }
                  return SideTitleWidget(
                    meta: meta,
                    space: AppSpacing.xs,
                    // The first and the last inside the card or the screen,
                    // not half over its edge.
                    fitInside: SideTitleFitInsideData.fromTitleMeta(
                      meta,
                      distanceFromEdge: edgeToEdge && value == meta.min
                          ? 24
                          : 0,
                    ),
                    child: Text(
                      Formatters.dayMonth(
                        DateTime.fromMillisecondsSinceEpoch(value.round()),
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => theme.colorScheme.surfaceContainerHighest,
              getTooltipItems: (spots) => spots
                  .map(
                    (spot) => LineTooltipItem(
                      '${valueLabel?.call(spot.y) ?? spot.y.toStringAsFixed(1)}'
                      '\n${Formatters.date(DateTime.fromMillisecondsSinceEpoch(spot.x.round()))}',
                      theme.textTheme.bodySmall ?? const TextStyle(),
                    ),
                  )
                  .toList(),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [
                for (final p in points)
                  FlSpot(p.at.millisecondsSinceEpoch.toDouble(), p.value),
              ],
              // Soft corners, but never higher or lower than a point.
              isCurved: true,
              curveSmoothness: 0.25,
              preventCurveOverShooting: true,
              color: color,
              barWidth: 2.5,
              isStrokeCapRound: true,
              // Only the newest gets a dot: that is the one you look for.
              dotData: FlDotData(
                checkToShowDot: (spot, bar) => spot == bar.spots.last,
                getDotPainter: (spot, percent, bar, index) =>
                    FlDotCirclePainter(
                      radius: 4.5,
                      color: theme.brightness == Brightness.dark
                          ? Colors.white
                          : color,
                      strokeWidth: 5,
                      strokeColor: color.withValues(alpha: 0.25),
                    ),
              ),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    color.withValues(alpha: 0.22),
                    color.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ],
        ),
        duration: AppMotion.of(context, AppMotion.move),
        curve: AppMotion.moveCurve,
      ),
    );
  }
}

/// One bar per bucket. Used for weekly volume and workouts per week.
class SimpleBarChart extends StatelessWidget {
  const SimpleBarChart({
    super.key,
    required this.values,
    required this.labels,
    this.height = 160,
    this.color,
    this.valueLabel,
    this.labelEvery = 1,
    this.lastUnfinished = false,
    this.barWidth = 14,
    this.target,
    this.barLabel,
  });

  final List<double?> values;
  final List<String> labels;
  final double height;

  /// The accent of the theme when null.
  final Color? color;
  final String Function(double value)? valueLabel;
  final double barWidth;
  final double? target;

  /// Formats a particular bar when its label depends on more than its value.
  final String Function(int index, double value)? barLabel;

  /// Whether the newest bar is a week or month still going. It stands out in
  /// the accent and the ones before it are quieter: half a week reads as now,
  /// not as a dip.
  final bool lastUnfinished;

  /// A label under every so many bars, counted back from the newest so the
  /// newest always has one. Thirteen dates in a row do not fit on a phone.
  final int labelEvery;

  String _said() {
    if (values.isEmpty) return 'Staafdiagram: nog geen gegevens';
    final items = [
      for (final (i, value) in values.indexed)
        if (value != null)
          '${i < labels.length ? labels[i] : ''} '
                  '${barLabel?.call(i, value) ?? valueLabel?.call(value) ?? Formatters.number(value)}'
              .trim(),
      if (target case final goal?)
        'Doel ${valueLabel?.call(goal) ?? Formatters.number(goal)}',
    ];
    if (items.isEmpty) return 'Staafdiagram: nog geen gegevens';
    return 'Staafdiagram: ${items.join(', ')}';
  }

  // What TalkBack says: a chart was a picture without words
  // (DECISIONS 292).
  @override
  Widget build(BuildContext context) =>
      Semantics(label: _said(), excludeSemantics: true, child: _chart(context));

  Widget _chart(BuildContext context) {
    final theme = Theme.of(context);
    final color = this.color ?? theme.colorScheme.primary;
    if (values.isEmpty || (target == null && values.every((v) => v == null))) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            'Nog geen gegevens',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final maxValue = values.nonNulls.fold(target ?? 0.0, math.max);

    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: maxValue <= 0 ? 1 : maxValue * 1.2,
          gridData: const FlGridData(show: false),
          extraLinesData: ExtraLinesData(
            horizontalLines: [
              if (target case final goal?)
                HorizontalLine(
                  y: goal,
                  strokeWidth: 1.5,
                  dashArray: [4, 3],
                  color: theme.colorScheme.onSurfaceVariant,
                ),
            ],
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: const AxisTitles(),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 26,
                getTitlesWidget: (value, meta) {
                  final index = value.round();
                  if (index < 0 ||
                      index >= labels.length ||
                      (labels.length - 1 - index) % labelEvery != 0) {
                    return const SizedBox.shrink();
                  }
                  return SideTitleWidget(
                    meta: meta,
                    space: AppSpacing.xs,
                    fitInside: SideTitleFitInsideData.fromTitleMeta(
                      meta,
                      distanceFromEdge: 0,
                    ),
                    child: Text(
                      labels[index],
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => theme.colorScheme.surfaceContainerHighest,
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                if (group.x >= values.length || values[group.x] == null) {
                  return null;
                }
                return BarTooltipItem(
                  barLabel?.call(group.x, rod.toY) ??
                      valueLabel?.call(rod.toY) ??
                      rod.toY.round().toString(),
                  theme.textTheme.bodySmall ?? const TextStyle(),
                );
              },
            ),
          ),
          barGroups: [
            for (final (i, value) in values.indexed)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    // A spacer keeps empty days the same width as logged days.
                    toY: value ?? 0,
                    color: value == null
                        ? Colors.transparent
                        : value <= 0
                        ? theme.colorScheme.surfaceContainerHighest
                        : lastUnfinished && i != values.length - 1
                        ? AppColors.pastBarOf(context)
                        : color,
                    width: barWidth,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              ),
          ],
        ),
        duration: AppMotion.of(context, AppMotion.move),
        curve: AppMotion.moveCurve,
      ),
    );
  }
}

/// Seven days as wide bars with the day under each: the one that counts now
/// in full colour, the others behind it. A day without a value keeps its
/// place as a thin line.
class DayBars extends StatelessWidget {
  const DayBars({
    super.key,
    required this.values,
    required this.labels,
    required this.current,
    required this.say,
    this.height = 100,
  });

  final List<double?> values;
  final List<String> labels;

  /// Which one is in full colour; null for none of them.
  final int? current;

  /// The value of a day in words, for a screen reader.
  final String Function(double value) say;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final most = values.nonNulls.fold(0.0, math.max);
    return Semantics(
      label: [
        for (final (i, value) in values.indexed)
          if (value != null) '${labels[i]} ${say(value)}',
      ].join(', '),
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (i, value) in values.indexed) ...[
            if (i > 0) const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    height: value == null || most <= 0
                        ? 2
                        : math.max(4, height * value / most),
                    decoration: BoxDecoration(
                      color: value == null
                          ? AppColors.trackOf(context)
                          : i == current
                          ? AppColors.accentOf(context)
                          : AppColors.pastBarOf(context),
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      labels[i],
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: i == current
                            ? theme.colorScheme.onSurface
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A line without axes or labels: the shape of a series at a glance, one
/// step per value, with a dot on the newest.
class Sparkline extends StatelessWidget {
  const Sparkline({
    super.key,
    required this.values,
    this.height = 32,
    this.color,
  });

  final List<double> values;
  final double height;

  /// The accent of the theme when null.
  final Color? color;

  // What TalkBack says: a chart was a picture without words
  // (DECISIONS 292).
  @override
  Widget build(BuildContext context) => Semantics(
    label: values.length < 2
        ? 'Verloop: nog te weinig gegevens'
        : 'Verloop van ${Formatters.number(values.first)} naar '
              '${Formatters.number(values.last)}',
    excludeSemantics: true,
    child: _chart(context),
  );

  Widget _chart(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _SparklinePainter(
          values,
          color ?? Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  const _SparklinePainter(this.values, this.color);

  final List<double> values;
  final Color color;

  /// Room for the dot, so it is not cut off at the edges.
  static const double _inset = 3;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final low = values.reduce((a, b) => a < b ? a : b);
    final high = values.reduce((a, b) => a > b ? a : b);
    final width = size.width - 2 * _inset;
    final height = size.height - 2 * _inset;

    Offset at(int i) => Offset(
      _inset + width * i / (values.length - 1),
      // A flat series is a flat line through the middle, not along the floor.
      high == low
          ? size.height / 2
          : _inset + height * (1 - (values[i] - low) / (high - low)),
    );

    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(at(values.length - 1), _inset, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SparklinePainter old) =>
      old.color != color || !_same(old.values, values);

  static bool _same(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// A tiny inline bar chart without axes, for the dashboard card.
class MiniBarChart extends StatelessWidget {
  const MiniBarChart({
    super.key,
    required this.values,
    this.height = 56,
    this.color,
  });

  final List<double> values;
  final double height;

  /// The accent of the theme when null.
  final Color? color;

  // What TalkBack says: a chart was a picture without words
  // (DECISIONS 292).
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Staafjes: ${values.map(Formatters.number).join(', ')}',
    excludeSemantics: true,
    child: _chart(context),
  );

  Widget _chart(BuildContext context) {
    final theme = Theme.of(context);
    final color = this.color ?? theme.colorScheme.primary;
    final maxValue = values.isEmpty
        ? 0.0
        : values.reduce((a, b) => a > b ? a : b);

    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++) ...[
            Expanded(
              child: Container(
                height: maxValue <= 0
                    ? 3
                    : (values[i] / maxValue * height).clamp(3, height),
                decoration: BoxDecoration(
                  color: values[i] > 0
                      ? color.withValues(alpha: 0.85)
                      : theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            if (i != values.length - 1) const SizedBox(width: 4),
          ],
        ],
      ),
    );
  }
}

/// A round step for about three lines across [range]: 1, 2, 2,5 or 5 times
/// a power of ten.
double _niceStep(double range) {
  if (range <= 0) return 1;
  final raw = range / 3;
  final magnitude = math
      .pow(10, (math.log(raw) / math.ln10).floor())
      .toDouble();
  for (final nice in const [1.0, 2.0, 2.5, 5.0, 10.0]) {
    if (raw <= nice * magnitude) return nice * magnitude;
  }
  return 10 * magnitude;
}

/// One line from the left edge of the screen to a dot near the right one,
/// without axes: how something went, at a glance.
///
/// The numbers belong to a chart you open. This one only says up, down or
/// level, and stands on the page itself rather than in a card.
class EdgeLineChart extends StatelessWidget {
  const EdgeLineChart({
    super.key,
    required this.values,
    required this.said,
    this.height = 120,
  });

  /// At least two, the oldest first.
  final List<double> values;

  /// The chart in words, for a screen reader.
  final String said;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: said,
      excludeSemantics: true,
      child: CustomPaint(
        size: Size(double.infinity, height),
        painter: _EdgeLinePainter(
          values: values,
          line: theme.colorScheme.primary,
          dot: theme.brightness == Brightness.dark
              ? Colors.white
              : theme.colorScheme.primary,
        ),
      ),
    );
  }
}

class _EdgeLinePainter extends CustomPainter {
  const _EdgeLinePainter({
    required this.values,
    required this.line,
    required this.dot,
  });

  final List<double> values;
  final Color line;
  final Color dot;

  /// Where the last point stands, from the right.
  static const _right = 42.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final low = values.reduce(math.min);
    final high = values.reduce(math.max);
    final top = 12.0;
    final bottom = size.height - 38;
    final end = size.width - _right;
    double y(double value) => high == low
        ? (top + bottom) / 2
        : bottom - (value - low) / (high - low) * (bottom - top);
    final points = [
      for (final (i, value) in values.indexed)
        Offset(end * i / (values.length - 1), y(value)),
    ];

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final from = points[i - 1];
      final to = points[i];
      // Flat at every point: soft, and never past a value.
      final bend = (to.dx - from.dx) * 0.35;
      path.cubicTo(from.dx + bend, from.dy, to.dx - bend, to.dy, to.dx, to.dy);
    }

    // Under the line a glow that runs out downwards and towards the dot.
    final fill = Path.from(path)
      ..lineTo(end, size.height)
      ..lineTo(0, size.height)
      ..close();
    final area = Offset.zero & size;
    canvas
      ..saveLayer(area, Paint())
      ..drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [line.withValues(alpha: 0.28), line.withValues(alpha: 0)],
          ).createShader(area),
      )
      ..drawRect(
        area,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = LinearGradient(
            colors: const [Colors.white, Colors.white, Colors.transparent],
            stops: [0, 0.55, end / size.width],
          ).createShader(area),
      )
      ..restore()
      ..drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      )
      ..drawCircle(
        points.last,
        9,
        Paint()..color = line.withValues(alpha: 0.25),
      )
      ..drawCircle(points.last, 4.5, Paint()..color = dot);
  }

  @override
  bool shouldRepaint(_EdgeLinePainter old) =>
      old.values != values || old.line != line || old.dot != dot;
}
