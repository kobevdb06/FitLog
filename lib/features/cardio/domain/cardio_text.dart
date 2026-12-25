import '../../../core/calc/calendar.dart';
import '../../../core/calc/cardio.dart';
import '../../../core/calc/schedule.dart';
import '../../../core/db/database.dart';
import '../../../core/formatting/formatters.dart';

/// `4,80`: a distance always with both its decimals, as a machine shows it.
String cardioKm(double km) => km.toStringAsFixed(2).replaceAll('.', ',');

/// A value the way it is shown: `9,5`, `6`, `4,80`, and a stripe when
/// nothing is known yet.
String cardioAmount(double? amount, CardioRole? role) =>
    switch ((amount, role)) {
      (null, _) => '–',
      (final km?, CardioRole.distance) => cardioKm(km),
      (final v?, _) => Formatters.number(v),
    };

/// `32:10` or `1:02:10`: how long you were going, without a zero in front.
String cardioClock(Duration time) {
  final text = Formatters.duration(time.inSeconds);
  return text.startsWith('0') ? text.substring(1) : text;
}

/// `410 kcal`; without a unit just the number.
String withUnit(String amount, String unit) =>
    unit.isEmpty ? amount : '$amount $unit';

/// `vandaag`, `dinsdag`, `17 december`: the day of a session, in a sentence.
String cardioDay(DateTime at, DateTime now) {
  final day = trainingDay(at);
  final days = calendarDays(day, trainingDay(now));
  return switch (days) {
    0 => 'vandaag',
    1 => 'gisteren',
    > 1 && < 7 => Formatters.weekday(day),
    _ when day.year == now.year => Formatters.dayMonthWords(day),
    _ => Formatters.fullDate(day),
  };
}

/// `30 min, 4,80 km`, and with [kcal] what it burned.
String cardioInShort(CardioDetail session, {bool kcal = false}) => [
  Formatters.durationWords(session.time.inSeconds),
  if (session.km case final km?) '${cardioKm(km)} km',
  if (session.kcal case final burned? when kcal)
    '${Formatters.number(burned)} kcal',
].map(Formatters.unbroken).join(', ');

/// `Je verste op de loopband`: what the summary opens with.
String cardioHeadline(CardioDetail session, Map<CardioRecord, double> records) {
  final on = 'op ${session.machine.inWords}';
  if (records.containsKey(CardioRecord.distance)) return 'Je verste $on';
  if (records.containsKey(CardioRecord.time)) return 'Je langste $on';
  if (cardioGoalReached(session, session.time) ?? false) return 'Doel gehaald';
  return 'Goed gedaan';
}

/// Whether the goal is reached after [time]; null without one. A distance
/// goes by what the machine said, or else by the speed.
bool? cardioGoalReached(CardioDetail session, Duration time) {
  final amount = session.row.goalAmount;
  if (amount == null) return null;
  return switch (session.goal) {
    CardioGoal.time => time.inMilliseconds >= amount * 60000,
    CardioGoal.distance =>
      (session.km ?? session.reckonedKm(session.startedAt.add(time)) ?? 0) >=
          amount - 0.005,
    null => null,
  };
}

/// What stands under the name while a session runs.
String cardioLeft(CardioDetail session, DateTime now) {
  if (session.isPaused) return 'Gepauzeerd';
  final amount = session.row.goalAmount;
  final time = session.elapsedAt(now);
  switch (session.goal) {
    case null:
      return 'Vrij';
    case CardioGoal.time:
      final left = Duration(milliseconds: (amount! * 60000).round()) - time;
      return left <= Duration.zero
          ? 'Je doel is gehaald'
          : 'Nog ${cardioClock(left)} tot je doel';
    case CardioGoal.distance:
      final left = amount! - (session.reckonedKm(now) ?? 0);
      if (left <= 0) return 'Je doel is gehaald';
      final needs = cardioTimeFor(left, session.speedNow);
      final words = 'Nog ${cardioKm(left)} km';
      return needs == null
          ? words
          : '$words, ongeveer ${Formatters.durationWords(needs.inSeconds)}';
  }
}

/// `10` or `5,5`: a goal without decimals it does not have.
String cardioGoalAmount(double amount) => Formatters.number(amount);

/// The session as text, for sharing.
String cardioAsText(CardioDetail session) => [
  '${session.machine.name}, ${Formatters.weekdayDayMonth(session.startedAt)}',
  cardioClock(session.time),
  for (final value in session.machine.values)
    if (session.results[value.id] case final amount?)
      '${value.name}: ${withUnit(cardioAmount(amount, value.what), value.unit)}',
  for (final value in session.courses)
    '${value.name}: gemiddeld ${cardioAverageText(session, value)}',
].join('\n');

/// `9,7 km/u`, weighed by how long each setting stood.
String cardioAverageText(CardioDetail session, CardioValueRow value) {
  final average = cardioAverage(session.changes[value.id]!, session.time)!;
  return withUnit(
    Formatters.number((average * 10).roundToDouble() / 10),
    value.unit,
  );
}
