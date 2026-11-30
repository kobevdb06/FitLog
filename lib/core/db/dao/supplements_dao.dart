import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../database.dart';

part 'supplements_dao.drift.dart';

const _uuid = Uuid();

/// A moment as the edit screen hands it over: [id] null for a new one.
class SupplementMomentDraft {
  const SupplementMomentDraft({
    this.id,
    required this.kind,
    this.minuteOfDay,
    required this.amount,
    this.weekdays = 0x7F,
  });

  final String? id;
  final String kind;
  final int? minuteOfDay;
  final double amount;
  final int weekdays;
}

/// Your supplements, when you take them, and what became of each dose
/// (DECISIONS 314).
@DriftAccessor(
  tables: [
    SupplementsTable,
    SupplementMomentsTable,
    SupplementIntakesTable,
    WorkoutsTable,
  ],
)
class SupplementsDao extends DatabaseAccessor<AppDatabase>
    with _$SupplementsDaoMixin {
  SupplementsDao(super.db);

  Stream<List<SupplementRow>> watchSupplements() => (select(
    supplementsTable,
  )..orderBy([(t) => OrderingTerm.asc(t.sortOrder)])).watch();

  Future<List<SupplementRow>> supplements() => (select(
    supplementsTable,
  )..orderBy([(t) => OrderingTerm.asc(t.sortOrder)])).get();

  Stream<List<SupplementMomentRow>> watchMoments() => (select(
    supplementMomentsTable,
  )..orderBy([(t) => OrderingTerm.asc(t.sortOrder)])).watch();

  Future<List<SupplementMomentRow>> moments() => (select(
    supplementMomentsTable,
  )..orderBy([(t) => OrderingTerm.asc(t.sortOrder)])).get();

  Future<SupplementRow?> byId(String id) => (select(
    supplementsTable,
  )..where((t) => t.id.equals(id))).getSingleOrNull();

  /// The intakes of the training days [from] to [to], both `yyyymmdd` and
  /// both included.
  Stream<List<SupplementIntakeRow>> watchIntakes({
    required int from,
    required int to,
  }) => (select(
    supplementIntakesTable,
  )..where((t) => t.day.isBetweenValues(from, to))).watch();

  Future<List<SupplementIntakeRow>> intakes({
    required int from,
    required int to,
  }) => (select(
    supplementIntakesTable,
  )..where((t) => t.day.isBetweenValues(from, to))).get();

  /// One supplement's intakes, the newest first.
  Stream<List<SupplementIntakeRow>> watchIntakesOf(String supplementId) =>
      (select(supplementIntakesTable)
            ..where((t) => t.supplementId.equals(supplementId))
            ..orderBy([
              (t) => OrderingTerm.desc(t.day),
              (t) => OrderingTerm.desc(t.takenAt),
            ]))
          .watch();

  /// When each workout since [since] started: the days you trained, which
  /// is when the doses after a workout are due.
  Stream<List<int>> watchWorkoutStarts(DateTime since) =>
      (selectOnly(workoutsTable)
            ..addColumns([workoutsTable.startedAt])
            ..where(
              workoutsTable.startedAt.isBiggerOrEqualValue(
                since.millisecondsSinceEpoch,
              ),
            ))
          .map((row) => row.read(workoutsTable.startedAt)!)
          .watch();

  Future<List<int>> workoutStarts(DateTime since) =>
      (selectOnly(workoutsTable)
            ..addColumns([workoutsTable.startedAt])
            ..where(
              workoutsTable.startedAt.isBiggerOrEqualValue(
                since.millisecondsSinceEpoch,
              ),
            ))
          .map((row) => row.read(workoutsTable.startedAt)!)
          .get();

  /// Adds a supplement, or changes one: [id] null for a new one. A moment
  /// that keeps its id keeps its history; one left out goes, and the doses
  /// taken for it stay without it.
  Future<String> save({
    String? id,
    required String name,
    required String unit,
    required String withFood,
    double? stock,
    int? lastDay,
    String? note,
    required List<SupplementMomentDraft> moments,
    DateTime? now,
  }) {
    final at = (now ?? DateTime.now()).millisecondsSinceEpoch;
    return transaction(() async {
      final supplementId = id ?? _uuid.v4();
      if (id == null) {
        final last = await (selectOnly(
          supplementsTable,
        )..addColumns([supplementsTable.sortOrder.max()])).getSingle();
        final order = (last.read(supplementsTable.sortOrder.max()) ?? -1) + 1;
        await into(supplementsTable).insert(
          SupplementsTableCompanion.insert(
            id: supplementId,
            name: name,
            unit: unit,
            withFood: Value(withFood),
            stock: Value(stock),
            lastDay: Value(lastDay),
            note: Value(note),
            sortOrder: order,
            createdAt: at,
            updatedAt: at,
          ),
        );
      } else {
        final before = await byId(id);
        await (update(supplementsTable)..where((t) => t.id.equals(id))).write(
          SupplementsTableCompanion(
            name: Value(name),
            unit: Value(unit),
            withFood: Value(withFood),
            stock: Value(stock),
            // More than there was: bought again, so a warning may come again.
            stockWarnedAt: stock != null && stock > (before?.stock ?? 0)
                ? const Value(null)
                : const Value.absent(),
            lastDay: Value(lastDay),
            note: Value(note),
            updatedAt: Value(at),
          ),
        );
      }

      final kept = {for (final m in moments) ?m.id};
      await (delete(supplementMomentsTable)..where(
            (t) => t.supplementId.equals(supplementId) & t.id.isNotIn(kept),
          ))
          .go();
      for (final (order, moment) in moments.indexed) {
        await into(supplementMomentsTable).insertOnConflictUpdate(
          SupplementMomentsTableCompanion.insert(
            id: moment.id ?? _uuid.v4(),
            supplementId: supplementId,
            kind: moment.kind,
            minuteOfDay: Value(moment.minuteOfDay),
            amount: moment.amount,
            weekdays: Value(moment.weekdays),
            sortOrder: order,
          ),
        );
      }
      return supplementId;
    });
  }

  /// Gone, with everything you noted for it.
  Future<void> deleteSupplement(String id) =>
      (delete(supplementsTable)..where((t) => t.id.equals(id))).go();

  Future<void> setPaused(String id, {required bool paused}) =>
      (update(supplementsTable)..where((t) => t.id.equals(id))).write(
        SupplementsTableCompanion(
          paused: Value(paused),
          updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
        ),
      );

  /// What you have now, after buying more; a warning may come again.
  Future<void> restock(String id, double stock) =>
      (update(supplementsTable)..where((t) => t.id.equals(id))).write(
        SupplementsTableCompanion(
          stock: Value(stock),
          stockWarnedAt: const Value(null),
          updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
        ),
      );

  Future<void> markStockWarned(String id, DateTime at) =>
      (update(supplementsTable)..where((t) => t.id.equals(id))).write(
        SupplementsTableCompanion(
          stockWarnedAt: Value(at.millisecondsSinceEpoch),
        ),
      );

  /// Taken, at [at], [amount] of it: the stock goes down by as much, and by
  /// the difference when it was taken already.
  Future<void> take({
    required String supplementId,
    required String momentId,
    required int day,
    required double amount,
    required DateTime at,
  }) => _note(
    supplementId: supplementId,
    momentId: momentId,
    day: day,
    amount: amount,
    takenAt: at.millisecondsSinceEpoch,
  );

  /// Skipped on purpose: what a taken dose had used comes back.
  Future<void> skip({
    required String supplementId,
    required String momentId,
    required int day,
    required double amount,
  }) => _note(
    supplementId: supplementId,
    momentId: momentId,
    day: day,
    amount: amount,
    takenAt: null,
  );

  /// Not taken after all: open again, and the stock as it was.
  Future<void> clear({
    required String supplementId,
    required String momentId,
    required int day,
  }) => transaction(() async {
    final existing = await _intake(supplementId, momentId, day);
    if (existing == null) return;
    if (existing.takenAt != null) {
      await _changeStock(supplementId, existing.amount);
    }
    await (delete(
      supplementIntakesTable,
    )..where((t) => t.id.equals(existing.id))).go();
  });

  Future<void> _note({
    required String supplementId,
    required String momentId,
    required int day,
    required double amount,
    required int? takenAt,
  }) => transaction(() async {
    final existing = await _intake(supplementId, momentId, day);
    final usedBefore = existing?.takenAt != null ? existing!.amount : 0.0;
    final usedNow = takenAt != null ? amount : 0.0;
    if (usedNow != usedBefore) {
      await _changeStock(supplementId, usedBefore - usedNow);
    }
    await into(supplementIntakesTable).insertOnConflictUpdate(
      SupplementIntakesTableCompanion.insert(
        id: existing?.id ?? _uuid.v4(),
        supplementId: supplementId,
        momentId: Value(momentId),
        day: day,
        takenAt: Value(takenAt),
        skipped: Value(takenAt == null),
        amount: amount,
        createdAt: existing?.createdAt ?? DateTime.now().millisecondsSinceEpoch,
      ),
    );
  });

  Future<SupplementIntakeRow?> _intake(
    String supplementId,
    String momentId,
    int day,
  ) =>
      (select(supplementIntakesTable)..where(
            (t) =>
                t.supplementId.equals(supplementId) &
                t.momentId.equals(momentId) &
                t.day.equals(day),
          ))
          .getSingleOrNull();

  /// Adds [by] to the stock, when there is one; never below zero.
  Future<void> _changeStock(String supplementId, double by) async {
    final row = await byId(supplementId);
    final stock = row?.stock;
    if (stock == null) return;
    final next = stock + by;
    await (update(supplementsTable)..where((t) => t.id.equals(supplementId)))
        .write(SupplementsTableCompanion(stock: Value(next < 0 ? 0 : next)));
  }
}
