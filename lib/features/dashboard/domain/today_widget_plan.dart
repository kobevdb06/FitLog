/// What the training widget on the home screen shows (DECISIONS 377), worked
/// out here so the widget itself only draws.
///
/// It gets words for today and the week ahead, and for a running workout.
/// With a PIN on FitLog no name goes in at all: the home screen is outside
/// it.
library;

import 'dart:convert';

import '../../../core/calc/calendar.dart';
import '../../../core/calc/schedule.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/util/home_widgets.dart';
import 'today_plan.dart';

/// How many days the widget gets: a week without opening FitLog still shows
/// each day's training.
const int kTodayWidgetDays = 8;

/// How many exercises can stand on it by name; the rest is counted.
const int kTodayWidgetNames = 3;

/// A routine as the widget names it.
class WidgetRoutine {
  const WidgetRoutine({required this.exercises, required this.minutes});

  final List<String> exercises;
  final int minutes;

  String get amount => exercises.isEmpty
      ? 'Nog geen oefeningen'
      : Formatters.amount(exercises.length, 'oefening', 'oefeningen');

  String get amountAndTime =>
      minutes == 0 || exercises.isEmpty ? amount : '$amount, $minutes min';
}

/// The plan as the widget keeps it. [days] are training days, today first.
String todayWidgetPlan({
  required List<DateTime> days,
  required bool pin,
  required TodayPlan Function(DateTime day) planOn,
  required Map<String, WidgetRoutine> routines,
  required int Function(DateTime day) trainedInWeekOf,
  WorkoutDetail? running,
  WorkoutRow? doneToday,
  WorkoutRow? last,
}) {
  final words = _Words(pin: pin, routines: routines);
  return jsonEncode({
    if (running != null) 'running': words.running(running),
    'days': {
      for (final (i, day) in days.indexed)
        '${day.year * 10000 + day.month * 100 + day.day}': words.day(
          day,
          planOn(day),
          trained: trainedInWeekOf(day),
          done: i == 0 ? doneToday : null,
          last: last,
        ),
    },
  });
}

class _Words {
  const _Words({required this.pin, required this.routines});

  final bool pin;
  final Map<String, WidgetRoutine> routines;

  Map<String, Object?> running(WorkoutDetail workout) {
    final sets = workout.totalSets - workout.skippedSets;
    final now = workout.exercises
        .where((e) => e.sets.any((s) => !s.isSettled))
        .firstOrNull;
    final amount = '${workout.doneSets} van $sets sets';
    return {
      'title': pin ? 'Je bent bezig' : workout.workout.name,
      'sub': sets == 0 ? 'Nog geen sets' : '$amount gedaan',
      'small': sets == 0 ? 'Nog geen sets' : amount,
      if (!pin && now != null) 'line': 'Nu ${now.exercise.name}',
      if (sets > 0) 'progress': [workout.doneSets, sets],
      'button': _button('Verder', 'resume'),
    };
  }

  Map<String, Object?> day(
    DateTime day,
    TodayPlan plan, {
    required int trained,
    WorkoutRow? done,
    WorkoutRow? last,
  }) {
    // What stands on today and is still to do goes before what is behind
    // you; without a plan for today, a workout today was today's.
    if (done != null && plan.kind != TodayPlanKind.scheduled) {
      return _done(plan, done);
    }
    return switch (plan.kind) {
      TodayPlanKind.scheduled || TodayPlanKind.plan => _training(plan),
      TodayPlanKind.allDone => {
        'title': 'Training gedaan',
        'sub': 'Alles van vandaag is gedaan',
        'small': 'Alles van vandaag',
        'done': true,
        'line': ?_next(plan),
        'smallLine': ?_next(plan),
      },
      TodayPlanKind.rest => _rest(plan, trained),
      TodayPlanKind.planWeekDone => {
        'title': 'Deze week is klaar',
        'sub': 'Alle trainingen zijn gedaan',
        'small': 'Alles is gedaan',
        if (plan.schema!.week < plan.schema!.weeks) ...{
          'line': 'Maandag begint week ${plan.schema!.week + 1}',
          'smallLine': 'Maandag week ${plan.schema!.week + 1}',
        },
      },
      TodayPlanKind.favourites || TodayPlanKind.suggested => {
        'title': 'Niets gepland',
        'sub': 'Kies zelf een routine',
        'small': 'Kies een routine',
        if (!pin && last != null)
          'line': 'Laatst ${last.name}, ${_ago(last, day)}',
        'button': _button('Kies', 'train', quiet: true),
      },
      TodayPlanKind.none => {
        'title': 'Nog geen routine',
        'sub': 'Maak er een in FitLog',
        'small': 'Maak er een',
        'button': _button('Open', 'train', quiet: true),
      },
    };
  }

  Map<String, Object?> _training(TodayPlan plan) {
    final lead = plan.lead!.routine;
    final routine = routines[lead.id];
    // Two on one day: the other one says more than what is in this one. In
    // a schema the others are for the rest of the week.
    final then = plan.kind == TodayPlanKind.scheduled
        ? plan.rest.where((p) => !p.doneToday).firstOrNull
        : null;
    final names = routine?.exercises ?? const <String>[];
    return {
      'title': pin ? 'Trainingsdag' : lead.name,
      'sub': routine?.amountAndTime ?? '',
      'small': routine?.amount ?? '',
      if (then != null)
        'line': pin ? 'Daarna nog een' : 'Daarna ${then.routine.name}'
      else if (pin)
        'line': 'De oefeningen zie je in FitLog'
      else if (names.isNotEmpty) ...{
        'names': names.take(kTodayWidgetNames).toList(),
        'amount': names.length,
      },
      'button': _button('Start', '${WidgetTarget.startPrefix}${lead.id}'),
    };
  }

  Map<String, Object?> _done(TodayPlan plan, WorkoutRow done) {
    final next = switch (plan.kind) {
      TodayPlanKind.plan when !pin => 'Hierna ${plan.lead!.routine.name}',
      TodayPlanKind.planWeekDone => 'Deze week is klaar',
      _ => _next(plan),
    };
    final facts =
        '${Formatters.durationWords(done.durationSeconds)}, '
        '${Formatters.amount(done.totalSets, 'set', 'sets')}';
    return {
      'title': pin ? 'Training gedaan' : '${done.name} is gedaan',
      // Where that does not fit, the name beside the tick says the same.
      if (!pin) 'shortTitle': done.name,
      'sub': facts,
      'small': facts,
      'done': true,
      'line': ?next,
      'smallLine': ?next,
    };
  }

  Map<String, Object?> _rest(TodayPlan plan, int trained) {
    final next = _next(plan);
    final routine = routines[plan.nextRoutines.firstOrNull?.id];
    return {
      'title': 'Rustdag',
      'sub': trained == 0
          ? 'Vandaag staat er niets'
          : 'Je trainde al ${Formatters.amount(trained, 'keer', 'keer')} '
                'deze week',
      'small': next ?? 'Vandaag niets',
      if (next != null)
        'line': routine == null || plan.nextRoutines.length > 1
            ? next
            : '$next, ${routine.amount.toLowerCase()}',
    };
  }

  /// `Morgen Pull`, `Zaterdag Boven en Core`; with a PIN `Morgen training`.
  String? _next(TodayPlan plan) {
    if (plan.nextRoutines.isEmpty) return null;
    final when = Formatters.nextDayWords(
      plan.daysUntilNext!,
      plan.nextWeekday!,
    );
    return pin
        ? '$when training'
        : '$when ${plan.nextRoutines.map((r) => r.name).join(' en ')}';
  }

  static String _ago(WorkoutRow last, DateTime day) {
    final on = trainingDay(DateTime.fromMillisecondsSinceEpoch(last.startedAt));
    return calendarDays(on, day) < DateTime.daysPerWeek
        ? Formatters.weekday(on)
        : Formatters.dayMonthWords(on);
  }

  static Map<String, Object?> _button(
    String label,
    String open, {
    bool quiet = false,
  }) => {'label': label, 'open': open, if (quiet) 'quiet': true};
}
