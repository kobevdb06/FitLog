import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'dialogs.dart';

/// The hues all the way round, back to the first.
const List<Color> kHues = [
  Color(0xFFFF0000),
  Color(0xFFFFFF00),
  Color(0xFF00FF00),
  Color(0xFF00FFFF),
  Color(0xFF0000FF),
  Color(0xFFFF00FF),
  Color(0xFFFF0000),
];

/// The darkest a colour of your own gets: below this it is black, and gone on
/// the dark theme.
const double kDarkest = 0.3;

/// Picks a colour off the wheel, starting at [initial]. [name] is what it is
/// for, shown in the preview. Null when left without choosing.
Future<Color?> pickOwnColour(
  BuildContext context, {
  Color? initial,
  required String name,
}) => showAppSheet<Color>(
  context: context,
  title: 'Eigen kleur',
  large: true,
  builder: (context) => _OwnColour(
    initial: initial ?? AppColors.routinePalette.first,
    name: name,
  ),
);

class _OwnColour extends StatefulWidget {
  const _OwnColour({required this.initial, required this.name});

  final Color initial;
  final String name;

  @override
  State<_OwnColour> createState() => _OwnColourState();
}

class _OwnColourState extends State<_OwnColour> {
  // Apart rather than one HSVColor: in the middle of the wheel there is no
  // hue left, and coming back out it would start at red.
  late double _hue;
  late double _saturation;
  late double _value;

  @override
  void initState() {
    super.initState();
    final start = HSVColor.fromColor(widget.initial);
    _hue = start.hue;
    _saturation = start.saturation;
    _value = max(start.value, kDarkest);
  }

  Color get _colour =>
      HSVColor.fromAHSV(1, _hue, _saturation, _value).toColor();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.xs),
        Center(
          child: ColourWheel(
            hue: _hue,
            saturation: _saturation,
            colour: _colour,
            onChanged: (hue, saturation) => setState(() {
              _hue = hue;
              _saturation = saturation;
            }),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.lg,
            AppSpacing.xl,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ExcludeSemantics(
                child: Text('Helderheid', style: theme.textTheme.bodyMedium),
              ),
              Semantics(
                label: 'Helderheid',
                child: SliderTheme(
                  data: SliderThemeData(
                    trackHeight: 14,
                    padding: EdgeInsets.zero,
                    trackShape: _BrightnessTrack(
                      from: HSVColor.fromAHSV(
                        1,
                        _hue,
                        _saturation,
                        kDarkest,
                      ).toColor(),
                      to: HSVColor.fromAHSV(1, _hue, _saturation, 1).toColor(),
                    ),
                    thumbShape: _RingedThumb(_colour),
                    overlayShape: SliderComponentShape.noOverlay,
                  ),
                  child: SizedBox(
                    height: AppSpacing.minTouch,
                    child: Slider(
                      value: _value,
                      min: kDarkest,
                      semanticFormatterCallback: (value) =>
                          '${(value * 100).round()} procent',
                      onChanged: (value) => setState(() => _value = value),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              const Divider(),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Zo ziet het eruit',
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  EdgedDot(colour: _colour, size: 10),
                  const SizedBox(width: AppSpacing.sm),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.sizeOf(context).width * 0.3,
                    ),
                    child: Text(
                      widget.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  // A day in the calendar, as it would be there.
                  ExcludeSemantics(
                    child: Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.dayTintOf(context, _colour),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '17',
                        textScaler: TextScaler.noScaling,
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.md,
            0,
          ),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, AppSpacing.mainButton),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Annuleren'),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                flex: 4,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(_colour),
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Gebruiken'),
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

/// All the hues around the edge, white in the middle: drag or tap to pick.
class ColourWheel extends StatelessWidget {
  const ColourWheel({
    super.key,
    required this.hue,
    required this.saturation,
    required this.colour,
    required this.onChanged,
    this.size = 236,
  });

  /// In degrees, from the top and clockwise.
  final double hue;

  /// 0 in the middle, 1 on the edge.
  final double saturation;

  /// What the handle holds: the colour with its brightness.
  final Color colour;
  final void Function(double hue, double saturation) onChanged;
  final double size;

  static const double _handle = 34;

  void _pick(Offset at) {
    final from = at - Offset(size / 2, size / 2);
    final hue = (atan2(from.dx, -from.dy) * 180 / pi) % 360;
    onChanged(
      from.distance < 1 ? this.hue : hue,
      min(from.distance / (size / 2), 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final angle = hue * pi / 180;
    final handle =
        Offset(size / 2, size / 2) +
        Offset(sin(angle), -cos(angle)) * (saturation * size / 2);
    return Semantics(
      label: 'Kleurenwiel',
      value: colourName(HSVColor.fromAHSV(1, hue, saturation, 1).toColor()),
      increasedValue: 'volgende tint',
      decreasedValue: 'vorige tint',
      onIncrease: () => onChanged((hue + 15) % 360, max(saturation, 0.6)),
      onDecrease: () => onChanged((hue - 15) % 360, max(saturation, 0.6)),
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        gestures: {
          _AtOnce: GestureRecognizerFactoryWithHandlers<_AtOnce>(
            _AtOnce.new,
            (recognizer) => recognizer
              ..onDown = ((details) => _pick(details.localPosition))
              ..onUpdate = (details) => _pick(details.localPosition),
          ),
        },
        child: SizedBox.square(
          dimension: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              const Positioned.fill(child: CustomPaint(painter: _Wheel())),
              Positioned(
                left: handle.dx - _handle / 2,
                top: handle.dy - _handle / 2,
                child: Container(
                  width: _handle,
                  height: _handle,
                  decoration: BoxDecoration(
                    color: colour,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 4),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x66000000),
                        blurRadius: 6,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A drag that is one from the first touch: the sheet around the wheel
/// scrolls and closes with a drag too, and would take it.
class _AtOnce extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class _Wheel extends CustomPainter {
  const _Wheel();

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas
      ..drawOval(
        box,
        Paint()
          ..shader = const SweepGradient(
            colors: kHues,
            transform: GradientRotation(-pi / 2),
          ).createShader(box),
      )
      ..drawOval(
        box,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0xFFFFFFFF), Color(0x00FFFFFF)],
          ).createShader(box),
      );
  }

  @override
  bool shouldRepaint(_Wheel old) => false;
}

/// From the dark end of a colour to the bright one, all the way: the part
/// behind the thumb is not another colour.
class _BrightnessTrack extends RoundedRectSliderTrackShape {
  const _BrightnessTrack({required this.from, required this.to});

  final Color from;
  final Color to;

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
    double additionalActiveTrackHeight = 0,
  }) {
    final height = sliderTheme.trackHeight!;
    final track = Rect.fromLTWH(
      offset.dx,
      thumbCenter.dy - height / 2,
      parentBox.size.width,
      height,
    );
    context.canvas.drawRRect(
      RRect.fromRectAndRadius(track, Radius.circular(height / 2)),
      Paint()..shader = LinearGradient(colors: [from, to]).createShader(track),
    );
  }
}

/// The same handle as on the wheel.
class _RingedThumb extends SliderComponentShape {
  const _RingedThumb(this.colour);

  final Color colour;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size.fromRadius(17);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    context.canvas
      ..drawCircle(
        center + const Offset(0, 1),
        17,
        Paint()
          ..color = const Color(0x66000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      )
      ..drawCircle(center, 17, Paint()..color = Colors.white)
      ..drawCircle(center, 13, Paint()..color = colour);
  }
}

/// A dot in [colour], with a thin edge where the colour hardly shows on a
/// card: white on white, black on black.
class EdgedDot extends StatelessWidget {
  const EdgedDot({super.key, required this.colour, required this.size});

  final Color colour;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: colour,
      shape: BoxShape.circle,
      border:
          AppColors.contrast(colour, Theme.of(context).colorScheme.surface) < 2
          ? Border.all(color: AppColors.edgeOf(context))
          : null,
    ),
  );
}

/// What a colour is called, for a screen reader.
String colourName(Color colour) {
  final hsv = HSVColor.fromColor(colour);
  if (hsv.saturation < 0.12) {
    return hsv.value > 0.9
        ? 'wit'
        : hsv.value < 0.35
        ? 'donkergrijs'
        : 'grijs';
  }
  return switch (hsv.hue) {
    < 15 || >= 345 => 'rood',
    < 45 => 'oranje',
    < 70 => 'geel',
    < 160 => 'groen',
    < 190 => 'groenblauw',
    < 255 => 'blauw',
    < 290 => 'paars',
    _ => 'roze',
  };
}
