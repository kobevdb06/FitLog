import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/schedule.dart';
import '../../../core/db/database.dart';
import '../../../core/widgets/week_navigator.dart';

part 'cardio_providers.g.dart';

/// The machines of your gym, as you set them up.
@riverpod
Stream<List<CardioMachine>> cardioMachines(Ref ref) =>
    ref.watch(databaseProvider).cardioDao.watchMachines();

@riverpod
Stream<CardioMachine?> cardioMachine(Ref ref, String id) =>
    ref.watch(databaseProvider).cardioDao.watchMachine(id);

/// The session on a machine that is going on, or null.
@Riverpod(keepAlive: true)
Stream<CardioDetail?> runningCardio(Ref ref) =>
    ref.watch(databaseProvider).cardioDao.watchRunning();

@riverpod
Stream<CardioDetail?> cardioSession(Ref ref, String id) =>
    ref.watch(databaseProvider).cardioDao.watchSession(id);

/// Everything done on one machine, the newest first.
@riverpod
Stream<List<CardioDetail>> machineSessions(Ref ref, String machineId) =>
    ref.watch(databaseProvider).cardioDao.watchSessions(machineId: machineId);

/// Everything done, the newest first.
@riverpod
Stream<List<CardioDetail>> finishedCardio(Ref ref) =>
    ref.watch(databaseProvider).cardioDao.watchSessions();

/// The sessions of this week.
List<CardioDetail> cardioThisWeek(List<CardioDetail> all, DateTime now) {
  final from = trainingDayStart(weekStartOf(trainingDay(now)));
  return [
    for (final s in all)
      if (!s.startedAt.isBefore(from)) s,
  ];
}
