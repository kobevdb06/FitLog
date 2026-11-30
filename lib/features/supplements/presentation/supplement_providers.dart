import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/schedule.dart';
import '../../../core/db/database.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/util/supplement_ticks.dart';
import '../data/supplement_reminders.dart';
import '../data/supplement_widget.dart';
import '../domain/supplement.dart';

part 'supplement_providers.g.dart';

/// How many days the faithfulness looks back over.
const int kFaithDays = 30;

@riverpod
Stream<List<SupplementRow>> supplementRows(Ref ref) =>
    ref.watch(databaseProvider).supplementsDao.watchSupplements();

@riverpod
Stream<List<SupplementMomentRow>> supplementMomentRows(Ref ref) =>
    ref.watch(databaseProvider).supplementsDao.watchMoments();

/// Your supplements with their moments, in your order.
@riverpod
Future<List<Supplement>> supplements(Ref ref) async => assembleSupplements(
  await ref.watch(supplementRowsProvider.future),
  await ref.watch(supplementMomentRowsProvider.future),
);

@riverpod
Future<Supplement?> supplement(Ref ref, String id) async {
  for (final supplement in await ref.watch(supplementsProvider.future)) {
    if (supplement.id == id) return supplement;
  }
  return null;
}

/// The training days you worked out on, the last sixty: when the doses
/// after a workout are due. A workout still running counts.
@riverpod
Stream<Set<int>> trainedDays(Ref ref) {
  final today = ref.watch(currentDayProvider);
  final since = DateTime(today.year, today.month, today.day - 60);
  return ref
      .watch(databaseProvider)
      .supplementsDao
      .watchWorkoutStarts(since)
      .map(
        (starts) => {
          for (final start in starts)
            dayKey(trainingDay(DateTime.fromMillisecondsSinceEpoch(start))),
        },
      );
}

/// The intakes of the last [kFaithDays] training days, today included.
@riverpod
Stream<List<SupplementIntakeRow>> recentIntakes(Ref ref) {
  final today = dayKey(ref.watch(currentDayProvider));
  return ref
      .watch(databaseProvider)
      .supplementsDao
      .watchIntakes(from: addDays(today, 1 - kFaithDays), to: today);
}

/// Today's doses, by moment, in the order of the day.
@riverpod
Future<List<DoseGroup>> todayDoses(Ref ref) async {
  final today = dayKey(ref.watch(currentDayProvider));
  final supplements = await ref.watch(supplementsProvider.future);
  final intakes = await ref.watch(recentIntakesProvider.future);
  final trained = await ref.watch(trainedDaysProvider.future);
  return dosesOn(today, supplements, intakes, trained: trained.contains(today));
}

/// How often you trained a week, over the last four.
@riverpod
Future<double> workoutsPerWeek(Ref ref) async {
  final today = dayKey(ref.watch(currentDayProvider));
  final trained = await ref.watch(trainedDaysProvider.future);
  final from = addDays(today, -27);
  return trained.where((d) => d >= from && d <= today).length / 4;
}

/// How faithfully one supplement was taken, the last [kFaithDays] days.
@riverpod
Future<Faithfulness?> faithfulness(Ref ref, String id) async {
  final supplement = await ref.watch(supplementProvider(id).future);
  if (supplement == null) return null;
  return Faithfulness.of(
    supplement,
    today: dayKey(ref.watch(currentDayProvider)),
    intakes: await ref.watch(recentIntakesProvider.future),
    trainedDays: await ref.watch(trainedDaysProvider.future),
    days: kFaithDays,
  );
}

/// Every intake of one supplement, the newest first.
@riverpod
Stream<List<SupplementIntakeRow>> supplementHistory(Ref ref, String id) =>
    ref.watch(databaseProvider).supplementsDao.watchIntakesOf(id);

/// The reminders, planned against the open database.
@Riverpod(keepAlive: true)
SupplementReminders supplementReminders(Ref ref) => SupplementReminders(
  db: ref.watch(databaseProvider),
  notices: const NotificationSupplementNotices(),
  ticks: PendingSupplementTicks.resolve,
  hasPin: () async => !await wordsInNotifications(ref),
  widget: const ChannelSupplementWidget(),
);

/// Everything you do to your supplements, and the reminders planned again
/// after it. Kept alive: a closure over a disposed ref is what broke the
/// question after a workout (DECISIONS 309).
@Riverpod(keepAlive: true)
SupplementActions supplementActions(Ref ref) => SupplementActions(
  dao: () => ref.read(databaseProvider).supplementsDao,
  reminders: () => ref.read(supplementRemindersProvider),
);

class SupplementActions {
  const SupplementActions({required this.dao, required this.reminders});

  final SupplementsDao Function() dao;
  final SupplementReminders Function() reminders;

  void _replan() => unawaited(reminders().sync());

  /// Taken now, or at [at], as much as the moment says or [amount].
  Future<void> take(
    DueDose dose, {
    required int day,
    DateTime? at,
    double? amount,
  }) async {
    await dao().take(
      supplementId: dose.supplement.id,
      momentId: dose.moment.id,
      day: day,
      amount: amount ?? dose.moment.amount,
      at: at ?? DateTime.now(),
    );
    _replan();
  }

  Future<void> skip(DueDose dose, {required int day}) async {
    await dao().skip(
      supplementId: dose.supplement.id,
      momentId: dose.moment.id,
      day: day,
      amount: dose.moment.amount,
    );
    _replan();
  }

  /// Open again.
  Future<void> clear(DueDose dose, {required int day}) async {
    await dao().clear(
      supplementId: dose.supplement.id,
      momentId: dose.moment.id,
      day: day,
    );
    _replan();
  }

  /// Open again, by what it was for: the way back from a card in the
  /// coach.
  Future<void> clearDose({
    required String supplementId,
    required String momentId,
    required int day,
  }) async {
    await dao().clear(supplementId: supplementId, momentId: momentId, day: day);
    _replan();
  }

  /// A tap on its circle: taken, or open again when it was settled.
  Future<void> toggle(DueDose dose, {required int day}) =>
      dose.settled ? clear(dose, day: day) : take(dose, day: day);

  Future<String> save({
    String? id,
    required String name,
    required SupplementUnit unit,
    required WithFood withFood,
    double? stock,
    int? lastDay,
    String? note,
    required List<SupplementMomentDraft> moments,
  }) async {
    final saved = await dao().save(
      id: id,
      name: name,
      unit: unit.wire,
      withFood: withFood.wire,
      stock: stock,
      lastDay: lastDay,
      note: note,
      moments: moments,
    );
    _replan();
    return saved;
  }

  Future<void> delete(String id) async {
    await dao().deleteSupplement(id);
    _replan();
  }

  Future<void> setPaused(String id, {required bool paused}) async {
    await dao().setPaused(id, paused: paused);
    _replan();
  }

  Future<void> restock(String id, double stock) async {
    await dao().restock(id, stock);
    _replan();
  }
}
