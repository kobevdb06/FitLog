import 'package:intl/intl.dart';

import '../calc/calendar.dart';
import '../calc/schedule.dart';
import '../calc/units.dart';
import '../db/enums.dart';

/// Turns stored metric values into Dutch text.
///
/// Every conversion in the app happens here; the database only ever holds
/// kilograms, centimetres, metres and seconds.
class Formatters {
  const Formatters({
    this.weightUnit = WeightUnit.kg,
    this.lengthUnit = LengthUnit.cm,
    this.distanceUnit = DistanceUnit.km,
    this.pulley = 1,
  });

  final WeightUnit weightUnit;
  final LengthUnit lengthUnit;
  final DistanceUnit distanceUnit;

  /// The pulley of the machine these weights are read from: 2 shows 45 kg as
  /// the 90 on its stack, and reads a typed 90 back as 45 (DECISIONS 372).
  /// Totals and estimates do not go by it.
  final double pulley;

  /// The same formatters for a machine with this [pulley].
  Formatters onPulley(double pulley) => pulley == this.pulley
      ? this
      : Formatters(
          weightUnit: weightUnit,
          lengthUnit: lengthUnit,
          distanceUnit: distanceUnit,
          pulley: pulley,
        );

  static const _locale = 'nl';

  static final NumberFormat _decimal = NumberFormat('#,##0.##', _locale);
  static final NumberFormat _oneDecimal = NumberFormat('#,##0.0', _locale);
  static final NumberFormat _integer = NumberFormat('#,##0', _locale);

  // --- Weight ---------------------------------------------------------------

  /// The step the plus/minus buttons use, in the display unit.
  double get weightStep => weightUnit == WeightUnit.kg ? 2.5 : 5;

  String get weightUnitLabel => weightUnit.label;

  /// Kilograms converted into the display unit and rounded to what the app
  /// shows: a hundredth of a kilo or 0.5 lb.
  double toDisplayWeight(double kg) => weightUnit == WeightUnit.kg
      ? displayKg(kg * pulley)
      : displayLb(kg * pulley);

  /// The inverse of [toDisplayWeight], for reading input back.
  double fromDisplayWeight(double value) =>
      (weightUnit == WeightUnit.kg ? value : lbToKg(value)) / pulley;

  /// `100` or `82,5`, without a unit.
  String weightValue(double? kg) {
    if (kg == null) return '-';
    return _decimal.format(toDisplayWeight(kg));
  }

  /// `100 kg`.
  String weight(double? kg) {
    if (kg == null) return '-';
    return '${weightValue(kg)} $weightUnitLabel';
  }

  /// `118,25 kg`: a weight that was worked out rather than lifted, to the
  /// quarter of a kilo. Two decimals of it would claim more than it knows.
  String workedOut(double kg) => weight(roundToStep(kg, 0.25));

  /// `Gewoon 1:1`, `Katrol 2:1`.
  static String pulleyName(double pulley) =>
      '${pulley == 1 ? 'Gewoon' : 'Katrol'} ${_decimal.format(pulley)}:1';

  /// `90 kg telt als 45 kg`: what the stack says, and what [kg] it pulls.
  String pulleyCounts(double kg) =>
      '${weight(kg)} telt als ${onPulley(1).weight(kg)}';

  /// An estimate in the display unit, to the whole kilo or pound: a quarter
  /// of a kilo on a number that is itself a guess claims more than it knows.
  /// Rounded from the number itself, not from the quarter kilo it shows as.
  int estimateValue(double kg) =>
      (weightUnit == WeightUnit.kg ? kg : kgToLb(kg)).round();

  /// `118 kg`, see [estimateValue].
  String estimate(double kg) =>
      '${_integer.format(estimateValue(kg))} $weightUnitLabel';

  /// `80 kg x 8`, the shape used in the "previous" column and in exports.
  ///
  /// Not every exercise is weight times reps: a plank is a time, a run is a
  /// distance and a time. Those are read off the values that are actually
  /// there, so the same summary works for all of them.
  /// An [rpe] is written out: `100 kg × 5, RPE 8`.
  ///
  /// It is what the numbers cannot say. The same 100 kg for 5 is a warm-up on
  /// one day and everything you had on another, and looking back at a row of
  /// identical sets is exactly where you want to know which it was.
  String setSummary({
    double? weightKg,
    int? reps,
    int? durationSeconds,
    double? distanceM,
    double? rpe,
  }) {
    final effort = rpe == null ? '' : ', RPE ${rpeValue(rpe)}';
    if (distanceM != null) {
      final run = distance(distanceM);
      return durationSeconds == null
          ? '$run$effort'
          : '$run, ${duration(durationSeconds)}$effort';
    }
    if (durationSeconds != null && weightKg == null && reps == null) {
      return '${duration(durationSeconds)}$effort';
    }
    if (weightKg == null && reps == null) {
      return rpe == null ? '-' : 'RPE ${rpeValue(rpe)}';
    }
    if (weightKg == null) return '$reps reps$effort';
    if (reps == null) return '${weight(weightKg)}$effort';
    return '${weight(weightKg)} × $reps$effort';
  }

  /// `8` or `8,5` - never `8.0`, which reads as a measurement rather than a
  /// judgement.
  String rpeValue(double? rpe) {
    if (rpe == null) return '-';
    return _decimal.format(rpe);
  }

  /// Large totals read better in tonnes.
  String volume(double kg) {
    final value = weightUnit == WeightUnit.kg ? kg : kgToLb(kg);
    if (value >= 1000) {
      return '${_oneDecimal.format(value / 1000)} '
          '${weightUnit == WeightUnit.kg ? 'ton' : 'k$weightUnitLabel'}';
    }
    return '${_integer.format(value)} $weightUnitLabel';
  }

  /// `1.373`: a volume in the unit of the weights, for under a heading.
  String volumeValue(double kg) =>
      _integer.format(weightUnit == WeightUnit.kg ? kg : kgToLb(kg));

  // --- Length and distance --------------------------------------------------

  String get lengthUnitLabel => lengthUnit.label;

  double toDisplayLength(double cm) =>
      lengthUnit == LengthUnit.cm ? cm : cmToInch(cm);

  double fromDisplayLength(double value) =>
      lengthUnit == LengthUnit.cm ? value : inchToCm(value);

  String length(double? cm) {
    if (cm == null) return '-';
    return '${_decimal.format(toDisplayLength(cm))} $lengthUnitLabel';
  }

  String get distanceUnitLabel => distanceUnit.label;

  /// Metres converted into the display unit.
  double toDisplayDistance(double meters) => distanceUnit == DistanceUnit.km
      ? metersToKm(meters)
      : metersToMiles(meters);

  /// The inverse of [toDisplayDistance], for reading input back.
  double fromDisplayDistance(double value) => distanceUnit == DistanceUnit.km
      ? kmToMeters(value)
      : milesToMeters(value);

  /// `5` or `10,5`, without a unit.
  String distanceValue(double? meters) {
    if (meters == null) return '-';
    return _decimal.format(toDisplayDistance(meters));
  }

  String distance(double? meters) {
    if (meters == null) return '-';
    return '${distanceValue(meters)} ${distanceUnit.label}';
  }

  /// Body measurements carry their own unit.
  String measurement(MeasurementType type, double value) {
    switch (type.unit) {
      case MeasurementUnit.kg:
        return weight(value);
      case MeasurementUnit.cm:
        return length(value);
      case MeasurementUnit.percent:
        return '${_decimal.format(value)} %';
    }
  }

  double toDisplayMeasurement(MeasurementType type, double value) {
    switch (type.unit) {
      case MeasurementUnit.kg:
        return toDisplayWeight(value);
      case MeasurementUnit.cm:
        return toDisplayLength(value);
      case MeasurementUnit.percent:
        return value;
    }
  }

  double fromDisplayMeasurement(MeasurementType type, double value) {
    switch (type.unit) {
      case MeasurementUnit.kg:
        return fromDisplayWeight(value);
      case MeasurementUnit.cm:
        return fromDisplayLength(value);
      case MeasurementUnit.percent:
        return value;
    }
  }

  String measurementUnitLabel(MeasurementType type) {
    switch (type.unit) {
      case MeasurementUnit.kg:
        return weightUnitLabel;
      case MeasurementUnit.cm:
        return lengthUnitLabel;
      case MeasurementUnit.percent:
        return '%';
    }
  }

  // --- Numbers --------------------------------------------------------------

  String count(int value) => _integer.format(value);

  /// `1 set`, `3 sets`: a number with the word that goes with it. Always
  /// both forms written out - Dutch plurals do not follow one rule.
  static String amount(int value, String one, String many) =>
      value == 1 ? '1 $one' : '$value $many';

  String decimal(double value) => _decimal.format(value);

  /// [text] with its spaces made non-breaking: `12 okt` or `-1,5 kg` in a
  /// line that wraps stays on one line, rather than leaving `okt` or `kg`
  /// alone at the start of the next.
  static String unbroken(String text) => text.replaceAll(' ', ' ');

  /// `Buik`: a muscle group's name where it stands on its own - a label, a
  /// chip, a row. Stored as `buik`, which is how it reads inside a sentence
  /// ("borst en triceps herstellen nog").
  static String muscle(String name) => capitalised(name);

  /// [text] with a capital in front, for a heading or a label.
  static String capitalised(String text) =>
      text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';

  /// `52,5`, `60`: a number with no unit, as on the axis of a chart.
  static String number(double value) => _decimal.format(value);

  // --- Time -----------------------------------------------------------------

  /// `12:34` below an hour, `1:02:03` above it.
  static String duration(int seconds) {
    final d = Duration(seconds: seconds.abs());
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    String two(int v) => v.toString().padLeft(2, '0');
    if (h > 0) return '$h:${two(m)}:${two(s)}';
    return '${two(m)}:${two(s)}';
  }

  /// `2 min 30 s`, `2 min` or `45 s`: a short stretch of time in words, to
  /// the second, as a rest is set.
  static String minutesSeconds(int seconds) {
    final minutes = seconds.abs() ~/ 60;
    final rest = seconds.abs() % 60;
    if (minutes == 0) return '$rest s';
    return rest == 0 ? '$minutes min' : '$minutes min $rest s';
  }

  /// `1 u 12 min` or `45 min`, for summaries.
  static String durationWords(int seconds) {
    final d = Duration(seconds: seconds.abs());
    if (d.inHours > 0) {
      final minutes = d.inMinutes.remainder(60);
      return minutes == 0 ? '${d.inHours} u' : '${d.inHours} u $minutes min';
    }
    if (d.inMinutes > 0) return '${d.inMinutes} min';
    return '${d.inSeconds} s';
  }

  static final DateFormat _dayMonth = DateFormat('d MMM', _locale);
  static final DateFormat _fullDate = DateFormat('d MMMM yyyy', _locale);
  static final DateFormat _shortDate = DateFormat('d MMM yyyy', _locale);
  static final DateFormat _weekday = DateFormat('EEEE', _locale);
  static final DateFormat _weekdayShort = DateFormat('E', _locale);
  static final DateFormat _weekdayDayMonth = DateFormat('EEEE d MMMM', _locale);
  static final DateFormat _monthYear = DateFormat('MMMM yyyy', _locale);
  static final DateFormat _month = DateFormat('MMM', _locale);
  static final DateFormat _time = DateFormat('HH:mm', _locale);

  static String date(DateTime at) => _shortDate.format(at);

  static String fullDate(DateTime at) => _fullDate.format(at);

  static String dayMonth(DateTime at) => _dayMonth.format(at);

  static String monthYear(DateTime at) => _monthYear.format(at);

  static final DateFormat _dayMonthWords = DateFormat('d MMMM', _locale);
  static final DateFormat _monthName = DateFormat('MMMM', _locale);

  /// `17 december`.
  static String dayMonthWords(DateTime at) => _dayMonthWords.format(at);

  /// `december`.
  static String monthName(DateTime at) => _monthName.format(at);

  /// A month above a list: with its year when it is not this one.
  static String monthHeading(DateTime month) =>
      month.year == DateTime.now().year ? monthName(month) : monthYear(month);

  /// `Za 12 dec`: a day in a row of a list, with a comma or nothing after it,
  /// so without the point of the short month; with the year when it is not
  /// this one.
  static String dayInList(DateTime at, {DateTime? now}) {
    final day = capitalised(weekdayDayMonthShort(at)).replaceAll('.', '');
    return at.year == (now ?? DateTime.now()).year ? day : '$day ${at.year}';
  }

  /// `Donderdag 17 dec`: the same with the day written out.
  static String longDayInList(DateTime at, {DateTime? now}) {
    final day = capitalised('${weekday(at)} ${dayMonth(at)}')
        .replaceAll('.', '');
    return at.year == (now ?? DateTime.now()).year ? day : '$day ${at.year}';
  }

  /// `okt.`: a month on its own, under a bar.
  static String month(DateTime at) => _month.format(at);

  static String weekday(DateTime at) => _weekday.format(at);

  /// `zondag 13 september` - a day written out, for a heading over a group.
  static String weekdayDayMonth(DateTime at) => _weekdayDayMonth.format(at);

  /// `zo 18 okt.` - the same, short enough for a chip on a narrow phone.
  static String weekdayDayMonthShort(DateTime at) =>
      '${weekdayShort(at.weekday)} ${_dayMonth.format(at)}';

  static String time(DateTime at) => _time.format(at);

  static String weekdayName(int weekday) {
    // 1 = Monday .. 7 = Sunday. 5 January 2026 is a Monday.
    return _weekday.format(DateTime(2026, 1, 4 + weekday));
  }

  /// `ma`, `di`, ... - short enough to put seven of them next to each other.
  static String weekdayShort(int weekday) =>
      _weekdayShort.format(DateTime(2026, 1, 4 + weekday));

  /// When the next planned day is: `Morgen`, otherwise its own name.
  ///
  /// A weekday a whole week out is still only called by its name. Saying "over
  /// 7 dagen" would be more precise and less useful: the name is what you plan
  /// around.
  static String nextDayWords(int daysUntil, int weekday) {
    if (daysUntil == 1) return 'Morgen';
    final name = weekdayName(weekday);
    if (name.isEmpty) return name;
    return name[0].toUpperCase() + name.substring(1);
  }

  /// What a routine's schedule says, as a line you can read out loud.
  ///
  /// `Niet ingepland`, `Elke dag`, `Elke maandag en donderdag`.
  static String scheduleSentence(WeekdaySet days) {
    if (days.isEmpty) return 'Niet ingepland';
    if (days.length == DateTime.daysPerWeek) return 'Elke dag';
    return 'Elke ${weekdayList(days)}';
  }

  /// `maandag`, `maandag en donderdag`, `maandag, woensdag en vrijdag`.
  ///
  /// Written out rather than abbreviated: this ends up in a sentence, and a
  /// sentence made of two-letter stumps reads like a train timetable.
  static String weekdayList(WeekdaySet days) {
    final names = [for (final day in days.weekdays) weekdayName(day)];
    if (names.isEmpty) return '';
    if (names.length == 1) return names.single;
    return '${names.sublist(0, names.length - 1).join(', ')} en ${names.last}';
  }

  /// `Vandaag`, `Gisteren`, `3 dagen geleden`, then a plain date.
  static String relativeDay(DateTime at, {DateTime? now}) {
    final days = calendarDays(at, now ?? DateTime.now());
    if (days == 0) return 'Vandaag';
    if (days == 1) return 'Gisteren';
    if (days > 1 && days < 7) return '$days dagen geleden';
    if (days == -1) return 'Morgen';
    return date(at);
  }

  /// [relativeDay] for a workout, by the day you trained on: at one in the
  /// night, the session of an hour ago is still from today (DECISIONS 371).
  ///
  /// For the moment itself; a value that is a training day already goes to
  /// [relativeDay] with the training day of now.
  static String trainedDay(DateTime at, {DateTime? now}) =>
      relativeDay(trainingDay(at), now: trainingDay(now ?? DateTime.now()));

  /// `Vandaag om 18:30` for history headers.
  static String relativeDayTime(DateTime at, {DateTime? now}) =>
      '${relativeDay(at, now: now)} om ${time(at)}';

  /// `nog 2 d 6 u`, counting down to the end of a recovery window.
  static String remainingWords(Duration left) {
    if (left <= Duration.zero) return 'klaar';
    if (left.inHours < 1) return 'nog ${left.inMinutes} min';
    if (left.inHours < 24) return 'nog ${left.inHours} u';
    final days = left.inDays;
    final hours = left.inHours.remainder(24);
    return hours == 0 ? 'nog $days d' : 'nog $days d $hours u';
  }

  /// `sinds 3 dagen`, used by the streak line.
  static String daysAgoWords(int days) {
    if (days <= 0) return 'vandaag';
    if (days == 1) return 'gisteren';
    return '$days dagen geleden';
  }
}
