import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../calc/muscle_groups.dart';
import '../theme/app_colors.dart';
import 'common.dart';

/// The part of the body a muscle is in, with that muscle filled in: what you
/// tap to find an exercise (DECISIONS 392).
///
/// Drawn like the map after a workout, but larger and cut to the part it is
/// about. It fades into [ground] at the top and the bottom, so the cut does
/// not show.
class MuscleFigure extends StatelessWidget {
  MuscleFigure.muscle(
    String this.muscle, {
    super.key,
    required this.size,
    required this.ground,
    this.inverted = false,
  }) : lit = {muscle},
       _cut = _cuts[muscle] ?? _whole;

  MuscleFigure.group(
    MuscleGroup group, {
    super.key,
    required this.size,
    required this.ground,
    this.inverted = false,
  }) : muscle = null,
       lit = group.muscles.toSet(),
       _cut =
           _cuts[group.muscles.length == 1
               ? group.muscles.single
               : group.name] ??
           _whole;

  /// Whether there is a picture of [muscle]: not of one you added yourself.
  static bool knows(String? muscle) => _cuts.containsKey(muscle);

  /// The one muscle it shows, or null for a whole group.
  final String? muscle;
  final Set<String> lit;
  final Size size;

  /// What it stands on.
  final Color ground;

  /// On the light button of a dark page, and the other way round.
  final bool inverted;

  final (double, double) _cut;

  @override
  Widget build(BuildContext context) {
    final dark = (Theme.of(context).brightness == Brightness.dark) != inverted;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: size,
          painter: _FigurePainter(
            lit: lit,
            single: muscle,
            cut: _cut,
            ground: ground,
            base: dark ? AppColors.darkTrack : AppColors.lightTrack,
            colour: dark ? AppColors.accent : AppColors.lightAccent,
          ),
        ),
      ),
    );
  }
}

/// A muscle in a list: the body with that muscle on it, or the letters of one
/// you added yourself.
class MusclePicture extends StatelessWidget {
  const MusclePicture({super.key, required this.muscle, this.height = 44});

  final String muscle;
  final double height;

  @override
  Widget build(BuildContext context) {
    final ground = Theme.of(context).colorScheme.surfaceContainerHighest;
    final width = height * 60 / 44;
    if (!MuscleFigure.knows(muscle)) {
      return SizedBox(
        width: width,
        child: Center(
          child: MuscleAvatar(muscle: muscle, size: height * 0.75),
        ),
      );
    }
    return Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: ground,
        borderRadius: BorderRadius.circular(height * 0.27),
      ),
      child: MuscleFigure.muscle(
        muscle,
        size: Size(width - 4, height - 2),
        ground: ground,
      ),
    );
  }
}

class _FigurePainter extends CustomPainter {
  _FigurePainter({
    required this.lit,
    required this.single,
    required this.cut,
    required this.ground,
    required this.base,
    required this.colour,
  });

  final Set<String> lit;
  final String? single;
  final (double, double) cut;
  final Color ground;
  final Color base;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final (middle, width) = cut;
    final scale = size.width / width;
    // A calf is on both sides, but it is the back you know it by.
    final front = single != 'kuiten' && lit.any(_front.containsKey);
    final parts = front ? _front : _back;

    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(size.width / 2 - 100 * scale, size.height / 2)
      ..scale(scale)
      ..translate(0, -middle)
      ..drawOval(const Rect.fromLTRB(84, 7, 116, 47), Paint()..color = base);
    for (final mirrored in [false, true]) {
      canvas.save();
      if (mirrored) {
        canvas
          ..translate(200, 0)
          ..scale(-1, 1);
      }
      for (final MapEntry(key: name, value: path) in parts.entries) {
        // These lie over another muscle: only there when it is about them.
        if (_over.contains(name) && name != single) continue;
        canvas.drawPath(
          path,
          Paint()..color = lit.contains(name) ? colour : base,
        );
      }
      if (front) {
        final line = Paint()
          ..color = ground
          ..strokeWidth = 2.5;
        for (final (y, end) in const <(double, double)>[
          (142, 122),
          (160, 122),
          (178, 120),
        ]) {
          canvas.drawLine(Offset(103, y), Offset(end, y), line);
        }
      }
      canvas.restore();
    }
    canvas.restore();

    final clear = ground.withValues(alpha: 0);
    final all = Offset.zero & size;
    canvas.drawRect(
      all,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [ground, clear, clear, ground],
          stops: const [0, 0.14, 0.8, 1],
        ).createShader(all),
    );
  }

  @override
  bool shouldRepaint(_FigurePainter old) =>
      !setEquals(old.lit, lit) ||
      old.single != single ||
      old.cut != cut ||
      old.ground != ground ||
      old.base != base ||
      old.colour != colour;
}

/// Where the middle of the picture is on the body, and how wide it looks.
const Map<String, (double, double)> _cuts = {
  'borst': (98, 150),
  'back': (112, 168),
  'schouders': (92, 172),
  'arms': (134, 190),
  'legs': (250, 150),
  'buik': (164, 136),
  'lats': (124, 150),
  'bovenrug': (100, 150),
  'trapezius': (88, 150),
  'onderrug': (164, 136),
  'nek': (66, 120),
  'biceps': (124, 170),
  'triceps': (124, 170),
  'onderarmen': (186, 190),
  'quadriceps': (250, 150),
  'hamstrings': (276, 150),
  'bilspieren': (222, 140),
  'kuiten': (350, 140),
  'adductoren': (244, 130),
  'abductoren': (222, 140),
};
const (double, double) _whole = (209, 420);

const _over = {'bovenrug', 'nek', 'abductoren', 'adductoren'};

final Map<String, Path> _front = _paths(_frontData);
final Map<String, Path> _back = _paths(_backData);

Map<String, Path> _paths(Map<String, String> data) => {
  for (final MapEntry(:key, :value) in data.entries) key: _parse(value),
};

/// The few commands the data below uses, all with absolute points.
Path _parse(String data) {
  final path = Path();
  final parts = data.split(' ');
  var x = 0.0;
  var y = 0.0;
  var i = 0;
  var command = '';
  double next() => double.parse(parts[i++]);
  while (i < parts.length) {
    // `M100` and `100` both occur: a command stands against its first number.
    final part = parts[i];
    if (part.startsWith(RegExp('[A-Z]'))) {
      command = part[0];
      if (part.length == 1) {
        i++;
      } else {
        parts[i] = part.substring(1);
      }
    }
    switch (command) {
      case 'M':
        x = next();
        y = next();
        path.moveTo(x, y);
      case 'L':
        x = next();
        y = next();
        path.lineTo(x, y);
      case 'C':
        final (a, b, c, d) = (next(), next(), next(), next());
        x = next();
        y = next();
        path.cubicTo(a, b, c, d, x, y);
      case 'Z':
        path.close();
      default:
        throw FormatException('Onbekend padcommando', data);
    }
  }
  return path;
}

// The right half of each side, on a body of 200 by 418; the left half is its
// mirror image.
const Map<String, String> _frontData = {
  'neck': 'M100 50 L109 48 L112 63 L133 71 L100 76 Z',
  'schouders': 'M133 72 C150 72 161 86 160 105 C156 112 150 114 147 110 C146 96 140 84 126 76 Z',
  'borst': 'M101.500 79 C112 75 126 76 134 83 C142 92 145 104 143 111 C134 124 114 126 101.500 118 Z',
  'biceps': 'M147 114 C152 118 158 115 161 109 C168 122 171 140 168 155 C162 161 154 159 151 153 C147 142 145 126 147 114 Z',
  'onderarmen': 'M151 158 C156 163 163 163 168 159 C176 176 181 196 181 213 C178 217 173 217 170 214 C161 198 152 180 151 158 Z',
  'hand': 'M171 218 C175 220 180 220 182 217 C188 228 187 240 181 248 C175 245 171 234 171 218 Z',
  'buik': 'M101.500 122 C110 126 118 125 123 122 C125 144 124 170 120 189 C114 200 107 205 101.500 207 Z',
  'zij': 'M126 122 C134 121 140 117 142 114 C142 136 134 152 136 172 C137 182 138 188 139 194 L124 199 C128 176 128 146 126 122 Z',
  'quadriceps': 'M102 212 C112 208 130 202 140 198 C149 222 149 262 139 296 C131 302 120 302 115 296 C107 268 102 240 102 212 Z',
  'knie': 'M117 304 C124 307 132 307 138 303 C140 308 139 312 137 314 C131 317 123 317 117 314 Z',
  'kuiten': 'M115 319 C124 321 134 320 140 315 C147 334 144 360 135 390 L121 390 C116 366 111 342 115 319 Z',
  'voet': 'M120 394 L136 394 C140 404 147 410 145 415 L120 415 Z',
  'adductoren':
      'M102 213 C109 219 114 238 113 262 L108 272 C104 252 102 232 102 213 Z',
};

const Map<String, String> _backData = {
  'schouders': 'M133 72 C150 72 161 86 160 105 C156 112 150 114 147 110 C146 96 140 84 126 76 Z',
  'onderarmen': 'M151 158 C156 163 163 163 168 159 C176 176 181 196 181 213 C178 217 173 217 170 214 C161 198 152 180 151 158 Z',
  'hand': 'M171 218 C175 220 180 220 182 217 C188 228 187 240 181 248 C175 245 171 234 171 218 Z',
  'kuiten': 'M115 319 C124 321 134 320 140 315 C147 334 144 360 135 390 L121 390 C116 366 111 342 115 319 Z',
  'voet': 'M120 394 L136 394 C140 404 147 410 145 415 L120 415 Z',
  'lats': 'M103 128 C112 104 124 88 136 84 C143 94 146 106 144 113 C143 136 134 152 131 168 C118 162 108 148 103 128 Z',
  'onderrug': 'M101 136 C108 154 118 166 131 172 L134 191 L101 201 Z',
  'bilspieren': 'M101.500 206 C114 198 130 194 140 198 C148 214 146 234 138 244 C124 250 108 248 102 240 Z',
  'hamstrings': 'M103 250 C114 254 128 253 140 248 C146 268 144 288 138 306 C130 312 121 312 115 306 C108 288 104 268 103 250 Z',
  'triceps': 'M147 114 C152 118 158 115 161 109 C168 122 171 140 168 155 C162 161 154 159 151 153 C147 142 145 126 147 114 Z',
  'trapezius': 'M101 50 L109 48 L112 63 L133 72 C122 84 111 100 101 126 Z',
  'bovenrug': 'M101 92 L112 78 C122 74 134 78 140 88 C144 96 145 104 144 112 C130 114 114 118 101 126 Z',
  'nek': 'M100 42 L108 42 L110 60 L116 66 L100 74 Z',
  'abductoren': 'M122 203 C130 199 136 197 140 198 C147 212 147 230 142 246 C134 236 126 220 122 203 Z',
};
