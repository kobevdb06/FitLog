/// What a supplement is, when it is due, and how faithfully it was taken.
///
/// Pure Dart: the screens, the reminders and the tests all read the same
/// rules from here (DECISIONS 314).
library;

import '../../../core/calc/schedule.dart';
import '../../../core/db/database.dart';

/// The unit a dose is counted in. A capsule is a capsule: nothing is
/// converted, and the stock is kept in the same unit.
enum SupplementUnit {
  g('g', 'g', 'g'),
  mg('mg', 'mg', 'mg'),
  ug('ug', 'µg', 'µg'),
  ie('ie', 'IE', 'IE'),
  ml('ml', 'ml', 'ml'),
  capsule('capsule', 'capsule', 'capsules'),
  tablet('tablet', 'tablet', 'tabletten'),
  scoop('scoop', 'schep', 'scheppen'),
  drop('drop', 'druppel', 'druppels');

  const SupplementUnit(this.wire, this.one, this.many);

  final String wire;
  final String one;
  final String many;

  static SupplementUnit fromWire(String? wire) => values.firstWhere(
    (unit) => unit.wire == wire,
    orElse: () => SupplementUnit.g,
  );

  /// "5 g", "1 capsule", "2 capsules", "2,5 ml".
  String amount(double value) =>
      '${formatSupplementNumber(value)} ${value == 1 ? one : many}';
}

/// A number the Dutch way, without zeros it does not need: 5, 2,5, 0,25.
String formatSupplementNumber(double value) {
  final rounded = (value * 100).round() / 100;
  if (rounded == rounded.roundToDouble()) return rounded.round().toString();
  return rounded
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceAll('.', ',');
}

/// Reads "2,5" and "2.5" alike; null for anything that is not a number
/// above zero.
double? parseSupplementNumber(String text) {
  final value = double.tryParse(text.trim().replaceAll(',', '.'));
  if (value == null || value.isNaN || value <= 0) return null;
  return value;
}

/// What a supplement asks of your stomach.
enum WithFood {
  food('food', 'Bij het eten', 'bij het eten'),
  empty('empty', 'Nuchter', 'nuchter'),
  any('any', 'Maakt niet uit', '');

  const WithFood(this.wire, this.label, this.note);

  final String wire;
  final String label;

  /// What a reminder adds, or nothing.
  final String note;

  static WithFood fromWire(String? wire) =>
      values.firstWhere((v) => v.wire == wire, orElse: () => WithFood.any);
}

/// At an hour, or after a workout.
enum MomentKind {
  time('time'),
  afterWorkout('after_workout');

  const MomentKind(this.wire);

  final String wire;

  static MomentKind fromWire(String? wire) =>
      values.firstWhere((v) => v.wire == wire, orElse: () => MomentKind.time);
}

/// The names the add screen offers, as you would type them.
const List<String> kSupplementSuggestions = [
  'Creatine',
  'Vitamine D3',
  'Magnesium',
  'Omega-3',
  'Eiwitshake',
  'Zink',
  'IJzer',
  'Cafeïne',
];

/// A supplement with its moments, in their order.
class Supplement {
  const Supplement(this.row, this.moments);

  final SupplementRow row;
  final List<SupplementMomentRow> moments;

  String get id => row.id;
  String get name => row.name;
  SupplementUnit get unit => SupplementUnit.fromWire(row.unit);
  WithFood get withFood => WithFood.fromWire(row.withFood);

  /// The training day it was added on: days before it count for nothing.
  int get firstDay =>
      dayKey(trainingDay(DateTime.fromMillisecondsSinceEpoch(row.createdAt)));

  /// Whether it is taken at all on [day], `yyyymmdd`.
  bool activeOn(int day) {
    if (row.paused) return false;
    if (day < firstDay) return false;
    final last = row.lastDay;
    return last == null || day <= last;
  }

  /// Its moments due on [day]: those at an hour on their weekdays, and
  /// those after a workout when you [trained].
  List<SupplementMomentRow> dueOn(int day, {required bool trained}) {
    if (!activeOn(day)) return const [];
    final weekday = dayOf(day).weekday;
    return [
      for (final moment in moments)
        if (switch (MomentKind.fromWire(moment.kind)) {
          MomentKind.time => WeekdaySet(moment.weekdays).has(weekday),
          MomentKind.afterWorkout => trained,
        })
          moment,
    ];
  }

  /// "5 g · elke dag om 08:00 · bij het eten".
  String get summary {
    final parts = <String>[];
    final amounts = {for (final m in moments) m.amount};
    if (amounts.length == 1) parts.add(unit.amount(amounts.single));
    final when = [for (final m in moments) momentLabel(m)];
    if (when.isNotEmpty) parts.add(when.join(', '));
    if (withFood != WithFood.any) parts.add(withFood.note);
    return parts.join(', ');
  }
}

/// "elke dag om 08:00", "ma, wo, vr om 07:30", "na je workout".
String momentLabel(SupplementMomentRow moment) {
  if (MomentKind.fromWire(moment.kind) == MomentKind.afterWorkout) {
    return 'na je workout';
  }
  final days = WeekdaySet(moment.weekdays);
  final at = clockLabel(moment.minuteOfDay ?? 0);
  return '${weekdaysLabel(days)} om $at';
}

/// "elke dag", "ma, wo, vr".
String weekdaysLabel(WeekdaySet days) {
  if (days.mask == 0x7F) return 'elke dag';
  const short = ['ma', 'di', 'wo', 'do', 'vr', 'za', 'zo'];
  return [for (final d in days.weekdays) short[d - 1]].join(', ');
}

/// "08:00".
String clockLabel(int minuteOfDay) {
  final hour = (minuteOfDay ~/ 60) % 24;
  final minute = minuteOfDay % 60;
  return '${hour.toString().padLeft(2, '0')}:'
      '${minute.toString().padLeft(2, '0')}';
}

/// A training day as `yyyymmdd`: sortable, and the same in every time zone.
int dayKey(DateTime day) => day.year * 10000 + day.month * 100 + day.day;

DateTime dayOf(int key) => DateTime(key ~/ 10000, key ~/ 100 % 100, key % 100);

/// The day [count] days after [key].
int addDays(int key, int count) {
  final day = dayOf(key);
  return dayKey(DateTime(day.year, day.month, day.day + count));
}

/// Where a moment is placed on a training day: an hour before the day turns
/// belongs to the evening before, so it sorts last.
int dayOrder(SupplementMomentRow moment) {
  if (MomentKind.fromWire(moment.kind) == MomentKind.afterWorkout) {
    return kAfterWorkoutOrder;
  }
  final minute = moment.minuteOfDay ?? 0;
  return minute < kDayStartHour * 60 ? minute + 24 * 60 : minute;
}

/// "Na je workout" stands between the day and the evening.
const int kAfterWorkoutOrder = 17 * 60 - 1;

/// One moment of one supplement on one day, with what became of it.
class DueDose {
  const DueDose({
    required this.supplement,
    required this.moment,
    required this.intake,
  });

  final Supplement supplement;
  final SupplementMomentRow moment;
  final SupplementIntakeRow? intake;

  bool get taken => intake?.takenAt != null;
  bool get skipped => intake != null && intake!.skipped;
  bool get settled => taken || skipped;
}

/// The doses of one moment of the day, under one heading.
class DoseGroup {
  const DoseGroup({required this.order, required this.doses});

  /// [dayOrder] of its moments: the same for all of them.
  final int order;
  final List<DueDose> doses;

  bool get afterWorkout => order == kAfterWorkoutOrder;

  /// Minutes after midnight, for a group at an hour.
  int get minute => order % (24 * 60);

  /// "Ochtend · 08:00", "Na je workout".
  String get title {
    if (afterWorkout) return 'Na je workout';
    final hour = minute ~/ 60;
    final part = hour >= kDayStartHour && hour < 12
        ? 'Ochtend'
        : hour >= 12 && hour < 17
        ? 'Middag'
        : hour >= 17
        ? 'Avond'
        : 'Nacht';
    return '$part, ${clockLabel(minute)}';
  }

  /// What the group asks of your stomach, when all of it asks the same.
  WithFood get withFood {
    final all = {for (final d in doses) d.supplement.withFood};
    return all.length == 1 ? all.single : WithFood.any;
  }
}

/// Everything due on [day], grouped by moment in the order of the day.
///
/// [intakes] are that day's; [trained] says whether you worked out, which
/// is when the doses after a workout are due.
List<DoseGroup> dosesOn(
  int day,
  List<Supplement> supplements,
  List<SupplementIntakeRow> intakes, {
  required bool trained,
}) {
  final byMoment = <String, SupplementIntakeRow>{
    for (final intake in intakes)
      if (intake.day == day && intake.momentId != null)
        intake.momentId!: intake,
  };
  final groups = <int, List<DueDose>>{};
  for (final supplement in supplements) {
    for (final moment in supplement.dueOn(day, trained: trained)) {
      (groups[dayOrder(moment)] ??= []).add(
        DueDose(
          supplement: supplement,
          moment: moment,
          intake: byMoment[moment.id],
        ),
      );
    }
  }
  final orders = groups.keys.toList()..sort();
  return [
    for (final order in orders) DoseGroup(order: order, doses: groups[order]!),
  ];
}

/// How one day went for one supplement.
enum DayState {
  /// Nothing was due.
  none,

  /// Every dose taken.
  taken,

  /// Nothing forgotten, but at least one skipped on purpose.
  skipped,

  /// A dose neither taken nor skipped, on a day that is over.
  missed,

  /// Today, with a dose still to take.
  open,
}

/// [supplement] on [day], given its intakes and whether you trained.
DayState dayState(
  Supplement supplement,
  int day, {
  required int today,
  required List<SupplementIntakeRow> intakes,
  required bool trained,
}) {
  final due = supplement.dueOn(day, trained: trained);
  if (due.isEmpty) return DayState.none;
  var skipped = false;
  for (final moment in due) {
    final intake = intakes.where(
      (i) =>
          i.day == day &&
          i.supplementId == supplement.id &&
          i.momentId == moment.id,
    );
    if (intake.isEmpty) return day >= today ? DayState.open : DayState.missed;
    if (intake.first.takenAt == null) skipped = true;
  }
  return skipped ? DayState.skipped : DayState.taken;
}

/// The last [days] days for one supplement, oldest first, ending today.
class Faithfulness {
  const Faithfulness({
    required this.states,
    required this.taken,
    required this.counted,
    required this.streak,
  });

  factory Faithfulness.of(
    Supplement supplement, {
    required int today,
    required List<SupplementIntakeRow> intakes,
    required Set<int> trainedDays,
    int days = 30,
  }) {
    final states = [
      for (var back = days - 1; back >= 0; back--)
        () {
          final day = addDays(today, -back);
          return dayState(
            supplement,
            day,
            today: today,
            intakes: intakes,
            trained: trainedDays.contains(day),
          );
        }(),
    ];
    var taken = 0;
    var counted = 0;
    for (final state in states) {
      switch (state) {
        case DayState.taken:
          taken++;
          counted++;
        case DayState.skipped || DayState.missed:
          counted++;
        case DayState.none || DayState.open:
      }
    }
    // Back from today; a day with nothing due is passed over, and today
    // still open does not end it yet.
    var streak = 0;
    for (final state in states.reversed) {
      if (state == DayState.taken) {
        streak++;
      } else if (state == DayState.none || state == DayState.open) {
        continue;
      } else {
        break;
      }
    }
    return Faithfulness(
      states: states,
      taken: taken,
      counted: counted,
      streak: streak,
    );
  }

  /// Oldest first; the last is today.
  final List<DayState> states;

  /// Days with every dose taken.
  final int taken;

  /// Days on which something was due, today left out while it is open.
  final int counted;

  /// Days in a row with every dose taken.
  final int streak;

  /// 0 to 100, or null before there is anything to count.
  int? get percent => counted == 0 ? null : (taken * 100 / counted).round();
}

/// How much of [supplement] goes in an average day: the doses at an hour on
/// their weekdays, and those after a workout as often as you train.
double dailyUse(Supplement supplement, {required double workoutsPerWeek}) {
  var perWeek = 0.0;
  for (final moment in supplement.moments) {
    perWeek += switch (MomentKind.fromWire(moment.kind)) {
      MomentKind.time =>
        moment.amount * WeekdaySet(moment.weekdays).weekdays.length,
      MomentKind.afterWorkout => moment.amount * workoutsPerWeek,
    };
  }
  return perWeek / 7;
}

/// How many more days the stock lasts, or null when it is not counted or
/// nothing is used.
int? daysLeft(Supplement supplement, {required double workoutsPerWeek}) {
  final stock = supplement.row.stock;
  if (stock == null || supplement.row.paused) return null;
  final use = dailyUse(supplement, workoutsPerWeek: workoutsPerWeek);
  if (use <= 0) return null;
  return (stock / use).floor();
}

/// When the stock is low enough to say so.
const int kLowStockDays = 7;

/// A supplement not saved yet, to open the edit screen on: what the coach
/// proposed, for Aanpassen.
class SupplementDraft {
  const SupplementDraft({
    required this.name,
    required this.unit,
    required this.withFood,
    required this.moments,
    this.stock,
    this.lastDay,
    this.note,
  });

  final String name;
  final SupplementUnit unit;
  final WithFood withFood;
  final List<SupplementMomentDraft> moments;
  final double? stock;

  /// `yyyymmdd`.
  final int? lastDay;
  final String? note;
}
