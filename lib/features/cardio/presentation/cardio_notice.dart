import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/calc/cardio.dart';
import '../../../core/db/dao/cardio_dao.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/util/notification_service.dart';
import '../domain/cardio_text.dart';
import 'cardio_providers.dart';

part 'cardio_notice.g.dart';

/// Keeps the notification of a running session in step with it. Android
/// counts the time in it by itself, so it is only posted again when you pause,
/// go on or stop.
@Riverpod(keepAlive: true)
void cardioNotice(Ref ref) {
  (String, bool, int)? shown;
  ref.listen(runningCardioProvider, (_, next) {
    if (!next.hasValue) return;
    final session = next.value;
    final state = session == null
        ? null
        : (session.id, session.isPaused, session.row.pausedMs);
    if (state == shown) return;
    shown = state;
    final service = NotificationService.instance;
    if (session == null) {
      service.cancelCardio();
      return;
    }
    service.showCardio(
      title: session.machine.name,
      body: cardioNoticeWords(session),
      since: session.isPaused
          ? null
          : session.startedAt.add(Duration(milliseconds: session.row.pausedMs)),
    );
  }, fireImmediately: true);
}

/// `Gepauzeerd op 21:40`, or what you aim at.
String cardioNoticeWords(CardioDetail session) {
  if (session.isPaused) {
    return 'Gepauzeerd op ${cardioClock(session.elapsedAt(DateTime.now()))}';
  }
  final amount = session.row.goalAmount;
  return switch (session.goal) {
    null => 'Je cardiosessie loopt',
    CardioGoal.time => 'Doel: ${Formatters.number(amount!)} min',
    CardioGoal.distance => 'Doel: ${cardioGoalAmount(amount!)} km',
  };
}
