/// Which supplement reminders to plan, worked out from what is due.
///
/// One per hour with something still to take, for the coming
/// [kReminderDays] training days. Planned again whenever the app opens or
/// something changes, so a dose taken early takes its reminder with it
/// (DECISIONS 315).
library;

import '../../../core/calc/schedule.dart';
import '../../../core/db/database.dart';
import '../../../core/util/notification_service.dart';
import 'supplement.dart';

/// How far ahead reminders are planned: a fortnight without opening FitLog
/// still has them.
const int kReminderDays = 14;

class PlannedReminder {
  const PlannedReminder({
    required this.id,
    required this.at,
    required this.day,
    required this.minute,
    required this.title,
    required this.body,
  });

  final int id;
  final DateTime at;

  /// The training day, `yyyymmdd`, and the hour, in minutes.
  final int day;
  final int minute;
  final String title;
  final String body;

  /// What the notification carries: where it is from, and its own words
  /// for showing it again later; [pin] when "Genomen" has to open the app.
  String payload({required bool pin}) =>
      '${NotificationService.supplementPayloadPrefix}$day:$minute:'
      '${pin ? 1 : 0}\n$title\n$body';
}

/// The reminders from [now] on. Today's leave out what was already taken or
/// skipped; an hour with nothing left to take has none.
List<PlannedReminder> planReminders({
  required DateTime now,
  required List<Supplement> supplements,
  required List<SupplementIntakeRow> intakes,
  int days = kReminderDays,
}) {
  final today = dayKey(trainingDay(now));
  final planned = <PlannedReminder>[];
  for (var offset = 0; offset < days; offset++) {
    final day = addDays(today, offset);
    // Only the hours: a dose after a workout is on the summary of that
    // workout, which you are looking at anyway.
    final groups = dosesOn(
      day,
      supplements,
      offset == 0 ? intakes : const [],
      trained: false,
    );
    for (final group in groups) {
      if (group.afterWorkout) continue;
      final open = [
        for (final dose in group.doses)
          if (!dose.settled) dose,
      ];
      if (open.isEmpty) continue;
      final at = reminderTime(day, group.minute);
      if (!at.isAfter(now)) continue;
      planned.add(
        PlannedReminder(
          id: NotificationService.supplementNotificationId(
            dayOf(day),
            group.minute,
          ),
          at: at,
          day: day,
          minute: group.minute,
          title: 'Je supplementen van ${clockLabel(group.minute)}',
          body: reminderBody(open),
        ),
      );
    }
  }
  return planned;
}

/// When a reminder of training day [day] at [minute] goes off: an hour
/// before the day turns is on the calendar day after.
DateTime reminderTime(int day, int minute) {
  final date = dayOf(day);
  final next = minute < kDayStartHour * 60 ? 1 : 0;
  return DateTime(
    date.year,
    date.month,
    date.day + next,
    minute ~/ 60,
    minute % 60,
  );
}

/// "Magnesium 2 capsules, Omega-3 1 capsule · bij het eten".
String reminderBody(List<DueDose> doses) {
  final names = [
    for (final dose in doses)
      '${dose.supplement.name} ${dose.supplement.unit.amount(dose.moment.amount)}',
  ].join(', ');
  final food = {for (final dose in doses) dose.supplement.withFood};
  return food.length == 1 && food.single != WithFood.any
      ? '$names · ${food.single.note}'
      : names;
}
