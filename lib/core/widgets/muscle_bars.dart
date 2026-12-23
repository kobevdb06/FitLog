import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import '../formatting/formatters.dart';

/// One muscle's line in [MuscleBars].
class MuscleBar {
  const MuscleBar({
    required this.muscle,
    required this.value,
    required this.label,
    this.usual = 0,
    this.lagging = false,
    this.difference,
  });

  final String muscle;

  /// How long the bar is.
  final double value;

  /// Where the mark goes: what is usual for the muscle. 0 for no mark.
  final double usual;

  /// The number at the end of the line.
  final String label;

  /// Clearly short of [usual]: the bar and the number turn amber.
  final bool lagging;

  /// `+12`, `gelijk`: against another stretch of time, quietly after
  /// [label]. Null for no such column.
  final String? difference;
}

/// A bar per muscle, with a mark where its usual is. A muscle clearly short
/// of its usual is coloured.
///
/// The bars share one scale, the usual marks included, so the longest bar or
/// mark reaches the end of the line.
class MuscleBars extends StatelessWidget {
  const MuscleBars({super.key, required this.bars, this.gap = 5});

  final List<MuscleBar> bars;

  /// Room above and under every line.
  final double gap;

  // What TalkBack says: a chart was a picture without words
  // (DECISIONS 292).
  @override
  Widget build(BuildContext context) => Semantics(
    label:
        'Per spier: ${bars.map((b) => '${b.muscle} ${b.label}${b.difference == null ? '' : ' (${b.difference})'}').join(', ')}',
    excludeSemantics: true,
    child: _chart(context),
  );

  Widget _chart(BuildContext context) {
    final theme = Theme.of(context);
    final scale = bars
        .expand((m) => [m.value, m.usual])
        .fold<double>(1, (a, b) => a > b ? a : b);
    // Room for "12,5" in a large font, without a wider column for a short
    // number in a small one.
    final scaler = MediaQuery.textScalerOf(context);
    final labelWidth = scaler.scale(36);
    // And the names as wide as the widest of them - a fixed 96 cut
    // "Hamstrings" to "Hamstrin…" in a large font - but never more than
    // two fifths of the line, so the bars keep their room.
    final nameStyle = theme.textTheme.bodyMedium;
    var widest = 0.0;
    for (final m in bars) {
      final painter = TextPainter(
        text: TextSpan(text: Formatters.muscle(m.muscle), style: nameStyle),
        textScaler: scaler,
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      if (painter.width > widest) widest = painter.width;
      painter.dispose();
    }

    var wide = 0.0;
    for (final m in bars) {
      if (m.difference == null) continue;
      final painter = TextPainter(
        text: TextSpan(text: m.difference, style: theme.textTheme.bodySmall),
        textScaler: scaler,
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      if (painter.width > wide) wide = painter.width;
      painter.dispose();
    }

    return LayoutBuilder(
      builder: (context, constraints) => _bars(
        theme,
        scale,
        labelWidth,
        differenceWidth: wide == 0 ? 0 : wide + 12,
        nameWidth: (widest + 8).clamp(0.0, constraints.maxWidth * 0.4),
      ),
    );
  }

  Widget _bars(
    ThemeData theme,
    double scale,
    double labelWidth, {
    required double nameWidth,
    required double differenceWidth,
  }) {
    return Column(
      children: [
        for (final m in bars)
          Padding(
            padding: EdgeInsets.symmetric(vertical: gap),
            child: Row(
              children: [
                SizedBox(
                  width: nameWidth,
                  child: Text(
                    Formatters.muscle(m.muscle),
                    style: theme.textTheme.bodyMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final colour = m.lagging
                          ? AppColors.recordOf(context)
                          : theme.colorScheme.primary;
                      return SizedBox(
                        height: 14,
                        child: Stack(
                          alignment: Alignment.centerLeft,
                          children: [
                            Container(
                              height: 5,
                              decoration: BoxDecoration(
                                color: AppColors.trackOf(context),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            AnimatedContainer(
                              duration: AppMotion.of(context, AppMotion.move),
                              curve: AppMotion.moveCurve,
                              width: box.maxWidth * m.value / scale,
                              height: 5,
                              decoration: BoxDecoration(
                                color: colour,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            if (m.usual > 0)
                              Positioned(
                                left: (box.maxWidth * m.usual / scale - 1)
                                    .clamp(0, box.maxWidth - 2),
                                child: Container(
                                  width: 2,
                                  height: 14,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                SizedBox(
                  width: labelWidth,
                  child: Text(
                    m.label,
                    textAlign: TextAlign.right,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      // The record amber of this theme (DECISIONS 305).
                      color: m.lagging ? theme.colorScheme.tertiary : null,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (differenceWidth > 0)
                  SizedBox(
                    width: differenceWidth,
                    child: Text(
                      m.difference ?? '',
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
