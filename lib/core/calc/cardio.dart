/// The arithmetic of a cardio session on a machine: what a machine shows, how
/// long you have been going, and how a value went over that time.
///
/// Nothing here counts seconds. A session is a start, an end and the pauses
/// in between, so the time is right with the screen off or the app closed
/// (DECISIONS 384).
library;

import 'dart:math' as math;

import '../db/enums.dart' show CardioKind;

/// Changes this soon after each other are one: on the way from 9 to 10 you
/// tap ten times, and only the ten was meant.
const Duration kCardioSettles = Duration(seconds: 6);

/// What a value is, for the few the app does something with itself. Any
/// other value is only shown and kept.
enum CardioRole {
  speed('speed'),
  incline('incline'),
  distance('distance'),
  kcal('kcal'),
  heartRate('heart_rate');

  const CardioRole(this.wire);

  final String wire;

  static CardioRole? fromWire(String? value) {
    for (final role in values) {
      if (role.wire == value) return role;
    }
    return null;
  }
}

/// A value a machine usually shows, as the wizard proposes it.
class CardioPreset {
  const CardioPreset(
    this.name,
    this.unit,
    this.icon, {
    this.role,
    this.during = false,
    this.on = true,
  });

  final String name;

  /// Empty where a machine counts in levels.
  final String unit;
  final String icon;
  final CardioRole? role;

  /// A setting you change on the way, rather than a number read at the end.
  final bool during;
  final bool on;
}

const _speed = CardioPreset(
  'Snelheid',
  'km/u',
  'speed',
  role: CardioRole.speed,
  during: true,
);
const _speedOff = CardioPreset(
  'Snelheid',
  'km/u',
  'speed',
  role: CardioRole.speed,
  during: true,
  on: false,
);
const _incline = CardioPreset(
  'Helling',
  '%',
  'incline',
  role: CardioRole.incline,
  during: true,
);
const _inclineOff = CardioPreset(
  'Helling',
  '%',
  'incline',
  role: CardioRole.incline,
  during: true,
  on: false,
);
const _resistance = CardioPreset('Weerstand', '', 'level', during: true);
const _distance = CardioPreset(
  'Afstand',
  'km',
  'distance',
  role: CardioRole.distance,
);
const _kcal = CardioPreset('Calorieën', 'kcal', 'flame', role: CardioRole.kcal);
const _heart = CardioPreset(
  'Hartslag',
  'per min',
  'heart',
  role: CardioRole.heartRate,
  on: false,
);

/// The machines the wizard knows, each with what it usually shows. Which
/// muscles one tires goes by [load], null for a machine of your own: the app
/// does not know what that is.
enum CardioMachineKind {
  treadmill('treadmill', 'Loopband', 'de loopband', CardioKind.running, [
    _speed,
    _incline,
    _distance,
    _kcal,
    _heart,
  ]),
  bike('bike', 'Fiets', 'de fiets', CardioKind.cycling, [
    _resistance,
    _speedOff,
    CardioPreset('Toeren', 'per min', 'rhythm', during: true, on: false),
    _distance,
    _kcal,
    _heart,
  ]),
  crosstrainer(
    'crosstrainer',
    'Crosstrainer',
    'de crosstrainer',
    CardioKind.crosstrainer,
    [
      _resistance,
      _inclineOff,
      CardioPreset('Passen', 'per min', 'steps', during: true, on: false),
      _distance,
      _kcal,
      _heart,
    ],
  ),
  rower('rower', 'Roeitoestel', 'het roeitoestel', CardioKind.rowing, [
    _resistance,
    CardioPreset('Slagen', 'per min', 'rhythm', during: true, on: false),
    _distance,
    _kcal,
    _heart,
  ]),
  stairs('stairs', 'Traploper', 'de traploper', CardioKind.stairs, [
    CardioPreset('Niveau', '', 'level', during: true),
    CardioPreset('Treden', 'per min', 'steps', during: true, on: false),
    CardioPreset('Verdiepingen', '', 'up_down'),
    _kcal,
    _heart,
  ]),
  own('own', 'Eigen toestel', '', null, [
    CardioPreset('Weerstand', '', 'level', during: true, on: false),
    _speedOff,
    _inclineOff,
    CardioPreset(
      'Afstand',
      'km',
      'distance',
      role: CardioRole.distance,
      on: false,
    ),
    _kcal,
    _heart,
  ]);

  const CardioMachineKind(
    this.wire,
    this.label,
    this.withArticle,
    this.load,
    this.presets,
  );

  final String wire;
  final String label;

  /// For in a sentence: "Je verste op de loopband".
  final String withArticle;
  final CardioKind? load;
  final List<CardioPreset> presets;

  static CardioMachineKind fromWire(String? value) {
    for (final kind in values) {
      if (kind.wire == value) return kind;
    }
    return own;
  }
}

/// "de loopband", or the name you gave it.
String cardioMachineInWords(CardioMachineKind kind, String name) =>
    name == kind.label && kind != CardioMachineKind.own
    ? kind.withArticle
    : name;

/// What you aim at. Free has none.
enum CardioGoal {
  time('time'),
  distance('distance');

  const CardioGoal(this.wire);

  final String wire;

  static CardioGoal? fromWire(String? value) {
    for (final goal in values) {
      if (goal.wire == value) return goal;
    }
    return null;
  }
}

/// How long you have been going at [now], without the pauses.
Duration cardioElapsed({
  required int startedAt,
  required int pausedMs,
  required int now,
  int? pausedAt,
  int? endedAt,
}) => Duration(
  milliseconds: math.max(
    0,
    (endedAt ?? pausedAt ?? now) - startedAt - pausedMs,
  ),
);

/// A value from a moment on: [at] is time you were going, not the clock.
class CardioChange {
  const CardioChange(this.at, this.amount);

  final Duration at;
  final double amount;

  @override
  bool operator ==(Object other) =>
      other is CardioChange && other.at == at && other.amount == amount;

  @override
  int get hashCode => Object.hash(at, amount);

  @override
  String toString() => '$amount vanaf $at';
}

/// [changes] - oldest first - with [amount] from [at] on. Soon after the
/// last one it takes that one's place, and a value that was already standing
/// is no change.
List<CardioChange> withCardioChange(
  List<CardioChange> changes,
  Duration at,
  double amount,
) {
  final out = [...changes];
  var from = at;
  if (out.isNotEmpty && at - out.last.at < kCardioSettles) {
    from = out.removeLast().at;
  }
  if (out.isEmpty || out.last.amount != amount) {
    out.add(CardioChange(from, amount));
  }
  return out;
}

/// One stretch in which a value stood still.
typedef CardioStretch = ({Duration from, Duration to, double amount});

/// [changes] up to [end], as the steps of the graph.
List<CardioStretch> cardioStretches(List<CardioChange> changes, Duration end) =>
    [
      for (final (i, change) in changes.indexed)
        if (change.at < end || i == 0)
          (
            from: change.at,
            to: i + 1 < changes.length && changes[i + 1].at < end
                ? changes[i + 1].at
                : (end > change.at ? end : change.at),
            amount: change.amount,
          ),
    ];

/// The average until [end], each value for as long as it stood.
double? cardioAverage(List<CardioChange> changes, Duration end) {
  if (changes.isEmpty) return null;
  var sum = 0.0;
  var time = 0;
  for (final s in cardioStretches(changes, end)) {
    final ms = (s.to - s.from).inMilliseconds;
    sum += s.amount * ms;
    time += ms;
  }
  return time == 0 ? changes.last.amount : sum / time;
}

/// How far that is at the speeds of [changes], in km.
double? cardioDistance(List<CardioChange> speeds, Duration end) {
  if (speeds.isEmpty) return null;
  var km = 0.0;
  for (final s in cardioStretches(speeds, end)) {
    km += s.amount * (s.to - s.from).inMilliseconds / 3600000;
  }
  return km;
}

/// What stood at [at]; null before the first.
double? cardioAt(List<CardioChange> changes, Duration at) {
  double? amount;
  for (final change in changes) {
    if (change.at > at && amount != null) break;
    amount = change.amount;
  }
  return amount;
}

/// How long [km] takes at [speed]; null when you stand still.
Duration? cardioTimeFor(double km, double? speed) => speed == null || speed <= 0
    ? null
    : Duration(milliseconds: (km / speed * 3600000).round());

/// What a tap on minus or plus does to a value.
double cardioStep(CardioRole? role) => switch (role) {
  CardioRole.speed => 0.1,
  CardioRole.incline => 0.5,
  _ => 1,
};

/// [amount] with [steps] steps more, never below nothing and without the dust
/// of adding tenths.
double cardioStepped(double amount, CardioRole? role, int steps) {
  final next = amount + steps * cardioStep(role);
  return next <= 0 ? 0 : (next * 100).roundToDouble() / 100;
}

/// What a session came to, for comparing it with the ones before.
typedef CardioTotals = ({Duration time, double? km, double? kcal});

enum CardioRecord { distance, time }

/// What was better than ever on this machine, against [before]. A first time
/// beats nothing.
Map<CardioRecord, double> cardioRecords(
  CardioTotals now,
  Iterable<CardioTotals> before,
) {
  double best(double? Function(CardioTotals) of) =>
      [for (final b in before) ?of(b)].fold(0, math.max);
  final far = best((t) => t.km);
  final long = best((t) => t.time.inSeconds.toDouble());
  return {
    // In what is on screen: ten metres further is, one is not.
    if (now.km case final km? when far > 0 && (km - far) >= 0.01)
      CardioRecord.distance: far,
    if (long > 0 && now.time.inSeconds > long) CardioRecord.time: long,
  };
}
