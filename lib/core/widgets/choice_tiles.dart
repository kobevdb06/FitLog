import 'dart:math';

import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import 'kit_figure.dart';
import 'muscle_figure.dart';

/// One thing to choose on a sheet, with a picture of it: kit, or a muscle.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    this.kit,
    this.muscle,
    required this.label,
    this.selected = false,
    required this.onTap,
  });

  final String? kit;
  final String? muscle;
  final String label;
  final bool selected;

  /// Null for one that cannot be chosen now.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ground = selected ? scheme.onSurface : scheme.surfaceContainerHighest;
    final ink = selected ? theme.scaffoldBackgroundColor : scheme.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      child: Opacity(
        opacity: onTap == null ? 0.45 : 1,
        child: Material(
          color: ground,
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (kit != null)
                    KitFigure(kit!, ground: ground, inverted: selected)
                  else if (MuscleFigure.knows(muscle))
                    MuscleFigure.muscle(
                      muscle!,
                      size: KitFigure.size,
                      ground: ground,
                      inverted: selected,
                    )
                  else
                    SizedBox(
                      height: KitFigure.size.height,
                      child: Icon(
                        Icons.more_horiz_rounded,
                        size: 26,
                        color: ink,
                      ),
                    ),
                  _TileName(label, colour: ink),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The last tile, with a dashed edge: to add one of your own.
class AddTile extends StatelessWidget {
  const AddTile({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colour = Theme.of(context).colorScheme.onSurfaceVariant;
    return CustomPaint(
      painter: _Dashes(colour),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                SizedBox(
                  height: KitFigure.size.height,
                  child: Icon(Icons.add, size: 26, color: colour),
                ),
                _TileName(label, colour: colour),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TileName extends StatelessWidget {
  const _TileName(this.label, {required this.colour});

  final String label;
  final Color colour;

  @override
  Widget build(BuildContext context) => Text(
    label,
    maxLines: 1,
    softWrap: false,
    // Only what you named yourself can be too long for a tile.
    overflow: TextOverflow.ellipsis,
    style: Theme.of(context).textTheme.labelLarge?.copyWith(
      fontSize: 14,
      height: 1.3,
      fontWeight: FontWeight.w600,
      color: colour,
    ),
  );
}

class _Dashes extends CustomPainter {
  const _Dashes(this.colour);

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final edge = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.75),
          const Radius.circular(AppSpacing.radiusLg),
        ),
      );
    final paint = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final metric in edge.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 9) {
        canvas.drawPath(
          metric.extractPath(at, min(at + 5, metric.length)),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.colour != colour;
}

/// Tiles of one size, three next to each other, or two when the letters are
/// large.
class TileGrid extends StatelessWidget {
  const TileGrid(this.children, {super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final text = MediaQuery.textScalerOf(context).scale(14);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: LayoutBuilder(
        builder: (context, constraints) {
          double width(int columns) =>
              (constraints.maxWidth - AppSpacing.sm * (columns - 1)) / columns;
          // The longest name is about six and a half times as wide as a
          // letter is high.
          final columns = width(3) >= text * 6.5 + 12 ? 3 : 2;
          return Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final child in children)
                SizedBox(
                  // A hair less, or rounding puts the last one on a new line.
                  width: width(columns) - 0.01,
                  height: text * 1.3 + 72,
                  child: child,
                ),
            ],
          );
        },
      ),
    );
  }
}
