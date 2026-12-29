import 'package:flutter/material.dart';

/// The edge of a field: none. A field is a plane like a card, with its name
/// inside, and on the page it has the shadow of a card too (DECISIONS 397).
class FieldBorder extends UnderlineInputBorder {
  const FieldBorder({required super.borderRadius, this.shadows = const []})
    : super(borderSide: BorderSide.none);

  final List<BoxShadow> shadows;

  @override
  FieldBorder copyWith({BorderSide? borderSide, BorderRadius? borderRadius}) =>
      FieldBorder(
        borderRadius: borderRadius ?? this.borderRadius,
        shadows: shadows,
      );

  @override
  FieldBorder scale(double t) => this;

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) =>
      a is FieldBorder ? this : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) =>
      b is FieldBorder ? b : super.lerpTo(b, t);

  /// The plane is there already when this is painted, so the shadow stays
  /// outside it.
  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0.0,
    double gapPercentage = 0.0,
    TextDirection? textDirection,
  }) {
    if (shadows.isEmpty) return;
    final plane = borderRadius.toRRect(rect);
    canvas
      ..save()
      ..clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(rect.inflate(40))
          ..addRRect(plane),
      );
    for (final shadow in shadows) {
      canvas.drawRRect(
        plane.shift(shadow.offset).inflate(shadow.spreadRadius),
        shadow.toPaint(),
      );
    }
    canvas.restore();
  }

  @override
  bool operator ==(Object other) =>
      other is FieldBorder &&
      other.borderRadius == borderRadius &&
      other.shadows == shadows;

  @override
  int get hashCode => Object.hash(borderRadius, Object.hashAll(shadows));
}
