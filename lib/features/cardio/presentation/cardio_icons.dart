import 'package:flutter/material.dart';

import '../../../core/calc/cardio.dart';
import '../../../core/widgets/line_icon.dart';

/// The icons a value can have. A value of your own picks one from this list;
/// it is kept as [wire].
enum CardioIcons {
  speed('speed', 'Snelheid', 'M4.5 17a8.5 8.5 0 1 1 15 0M12 14.5l4-5'),
  incline('incline', 'Helling', 'M3 19h18V8z'),
  weight('weight', 'Gewicht', 'M3 9v6M6 6v12M18 6v12M21 9v6M6 12h12'),
  flame(
    'flame',
    'Vlam',
    'M12 3c1 4 6 6 6 11a6 6 0 0 1-12 0c0-3 2-4 2-6 2 1 3 2 3 4 1-2 2-5 '
        '1-9z',
  ),
  heart(
    'heart',
    'Hart',
    'M12 20l-7.5-7.5a4.7 4.7 0 0 1 7.5-5.5 4.7 4.7 0 0 1 7.5 5.5z',
  ),
  power('power', 'Kracht', 'M13 3L5 14h6l-1 7 8-11h-6z'),
  drop(
    'drop',
    'Druppel',
    'M12 3.5c3 4 6 7 6 10.5a6 6 0 0 1-12 0c0-3.5 3-6.5 6-10.5z',
  ),
  clock(
    'clock',
    'Klok',
    'M20.5 12a8.5 8.5 0 1 1-17 0 8.5 8.5 0 0 1 17 0zM12 7v5l3 2',
  ),
  distance('distance', 'Afstand', 'M3 8h18v8H3zM7 8v3M11 8v4M15 8v3M18 8v3'),
  rhythm(
    'rhythm',
    'Ritme',
    'M4 11a8 8 0 0 1 14-4l2 2M20 4v5h-5M20 13a8 8 0 0 1-14 4l-2-2M4 20'
        'v-5h5',
  ),
  wind(
    'wind',
    'Wind',
    'M3 9h11a2.5 2.5 0 1 0-2.5-2.5M3 13h15a2.5 2.5 0 1 1-2.5 2.5M3 17h7',
  ),
  mountain('mountain', 'Berg', 'M2.5 19L9 7l4 7 2.5-4 6 9z'),
  warmth('warmth', 'Warmte', 'M10 14V5a2 2 0 0 1 4 0v9a4 4 0 1 1-4 0z'),
  level('level', 'Niveau', 'M5 20v-5M10 20v-9M15 20V7M20 20V4'),
  target(
    'target',
    'Doel',
    'M20.5 12a8.5 8.5 0 1 1-17 0 8.5 8.5 0 0 1 17 0zM15.5 12a3.5 3.5 0 '
        '1 1-7 0 3.5 3.5 0 0 1 7 0z',
  ),
  star(
    'star',
    'Ster',
    'M12 4l2.5 5.2 5.7.8-4.1 4 1 5.7-5.1-2.7-5.1 2.7 1-5.7-4.1-4 '
        '5.7-.8z',
  ),
  steps(
    'steps',
    'Stappen',
    'M8 4c2 0 3 2 3 4.5S10 13 10 13H6.5S5 11 5 8.5 6 4 8 4zM6.5 16H10'
        'a1.7 1.7 0 0 1-3.5 0zM16 7c2 0 3 2 3 4.5S17.5 16 17.5 16'
        'H14s-1-2-1-4.5S14 7 16 7zM14 19h3.5a1.7 1.7 0 0 1-3.5 0z',
  ),
  slider('slider', 'Regelaar', 'M4 8h9M17 8h3M4 16h3M11 16h9M15 6v4M9 14v4'),
  layers('layers', 'Lagen', 'M12 4l9 5-9 5-9-5zM3 14l9 5 9-5'),
  upDown(
    'up_down',
    'Op en neer',
    'M8 20V5M4.5 8.5L8 5l3.5 3.5M16 4v15M12.5 15.5L16 19l3.5-3.5',
  );

  const CardioIcons(this.wire, this.label, this.data);

  final String wire;
  final String label;
  final String data;

  static CardioIcons fromWire(String? value) {
    for (final icon in values) {
      if (icon.wire == value) return icon;
    }
    return slider;
  }
}

/// The icon of a value, by the name it is stored under.
class CardioIcon extends StatelessWidget {
  const CardioIcon(this.wire, {super.key, this.size = 24, this.color});

  final String wire;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => StrokeIcon(
    CardioIcons.fromWire(wire).data,
    size: size,
    color: color,
    stroke: 1.9,
  );
}

String _machine(CardioMachineKind kind) => switch (kind) {
  CardioMachineKind.treadmill =>
    'M12.7 4a1.7 1.7 0 1 1-3.4 0 1.7 1.7 0 0 1 3.4 0zM3 20.5h13l3.5-2'
        'M19.5 18.5V8.5H16M10.5 8.5l-1 5 3 2v3M9.5 13.5l-1.5 3-3 .5M10.5 '
        '8.5L7.5 10v2.5M10.5 8.5l2.5 2.5h2',
  CardioMachineKind.bike =>
    'M8.5 17a3 3 0 1 1-6 0 3 3 0 0 1 6 0zM21.5 17a3 3 0 1 1-6 0 3 3 0 '
        '0 1 6 0zM5.5 17l3.5-7h6l3.5 7M9 10L8 7H6M12 17l3-7-1-4h3',
  CardioMachineKind.crosstrainer =>
    'M13.7 4a1.7 1.7 0 1 1-3.4 0 1.7 1.7 0 0 1 3.4 0zM12 8.5v5.5M12 14'
        'l-3 5M12 14l3 5M6 20.5h5M13 17.5h5M5.5 6v7.5l6.5-3.5M18.5 6v7.5'
        'L12 10',
  CardioMachineKind.rower =>
    'M9.7 5a1.7 1.7 0 1 1-3.4 0 1.7 1.7 0 0 1 3.4 0zM2 20.5h20M8 9'
        'l-1.5 7h5.5l5 3M8 9.5l5 3 7-1.5M20 7.5v7M4.5 16.5H8M18.5 20.5l-2-4',
  CardioMachineKind.stairs =>
    'M10.7 4a1.7 1.7 0 1 1-3.4 0 1.7 1.7 0 0 1 3.4 0zM3 20.5h5v-4h5v-4'
        'h5v-4h3M9 8.5v4.5M9 8.5l4 1.5',
  CardioMachineKind.own => 'M12 5v14M5 12h14',
};

/// A machine, drawn with someone on it. One of your own is a dial once it
/// has a name, and a plus while you can still add it.
class MachineIcon extends StatelessWidget {
  const MachineIcon(
    this.kind, {
    super.key,
    this.size = 30,
    this.adding = false,
  });

  final CardioMachineKind kind;
  final double size;
  final bool adding;

  @override
  Widget build(BuildContext context) => StrokeIcon(
    kind == CardioMachineKind.own && !adding
        ? CardioIcons.speed.data
        : _machine(kind),
    size: size,
    stroke: 1.8,
  );
}
