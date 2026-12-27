import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../calc/cardio.dart';
import '../database.dart';

part 'cardio_dao.drift.dart';

const _uuid = Uuid();

extension CardioValueKind on CardioValueRow {
  CardioRole? get what => CardioRole.fromWire(role);
}

/// A machine with everything it can show, in order.
class CardioMachine {
  const CardioMachine({required this.row, required this.values});

  final CardioMachineRow row;
  final List<CardioValueRow> values;

  String get id => row.id;
  String get name => row.name;
  CardioMachineKind get kind => CardioMachineKind.fromWire(row.kind);

  /// "de loopband", or the name you gave it.
  String get inWords => cardioMachineInWords(kind, name);

  List<CardioValueRow> get during => [
    for (final v in values)
      if (v.isOn && v.isDuring) v,
  ];
  List<CardioValueRow> get atEnd => [
    for (final v in values)
      if (v.isOn && !v.isDuring) v,
  ];
}

/// A session with its machine, how its settings went and what it came to.
class CardioDetail {
  const CardioDetail({
    required this.row,
    required this.machine,
    required this.changes,
    required this.results,
  });

  final CardioWorkoutRow row;
  final CardioMachine machine;

  /// By value, oldest first.
  final Map<String, List<CardioChange>> changes;
  final Map<String, double> results;

  String get id => row.id;
  DateTime get startedAt => DateTime.fromMillisecondsSinceEpoch(row.startedAt);
  DateTime? get endedAt => row.endedAt == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(row.endedAt!);
  bool get isRunning => row.endedAt == null;
  bool get isPaused => row.pausedAt != null;
  CardioGoal? get goal => CardioGoal.fromWire(row.goal);

  Duration elapsedAt(DateTime now) => cardioElapsed(
    startedAt: row.startedAt,
    pausedMs: row.pausedMs,
    now: now.millisecondsSinceEpoch,
    pausedAt: row.pausedAt,
    endedAt: row.endedAt,
  );

  /// How long a finished one took.
  Duration get time => elapsedAt(startedAt);

  /// The settings with a course: those that are on, and those that were on
  /// when this was done.
  List<CardioValueRow> get courses => [
    for (final v in machine.values)
      if (v.isDuring && (changes[v.id]?.isNotEmpty ?? false)) v,
  ];

  /// The speeds you set, oldest first; empty on a machine without one.
  List<CardioChange> get speeds {
    for (final v in machine.values) {
      if (v.what == CardioRole.speed && changes[v.id] != null) {
        return changes[v.id]!;
      }
    }
    return const [];
  }

  /// What the machine said for [role], if you wrote it down.
  double? resultOf(CardioRole role) {
    for (final v in machine.values) {
      if (v.what == role && results[v.id] != null) return results[v.id];
    }
    return null;
  }

  /// How far that is by its speed, until [now].
  double? reckonedKm(DateTime now) => cardioDistance(speeds, elapsedAt(now));

  double? get speedNow => speeds.lastOrNull?.amount;

  double? get km => resultOf(CardioRole.distance);
  double? get kcal => resultOf(CardioRole.kcal);

  CardioTotals get totals => (time: time, km: km, kcal: kcal);
}

/// A value as the wizard and the machine's own page hand it over: without an
/// [id] it is new.
class CardioValueDraft {
  CardioValueDraft({
    this.id,
    required this.name,
    required this.unit,
    required this.icon,
    required this.isDuring,
    this.role,
    this.isOn = true,
  });

  factory CardioValueDraft.of(CardioValueRow row) => CardioValueDraft(
    id: row.id,
    name: row.name,
    unit: row.unit,
    icon: row.icon,
    isDuring: row.isDuring,
    role: row.what,
    isOn: row.isOn,
  );

  factory CardioValueDraft.preset(CardioPreset preset) => CardioValueDraft(
    name: preset.name,
    unit: preset.unit,
    icon: preset.icon,
    isDuring: preset.during,
    role: preset.role,
    isOn: preset.on,
  );

  final String? id;
  String name;
  String unit;
  String icon;
  bool isDuring;
  CardioRole? role;
  bool isOn;

  /// Not one the app proposed: it can be changed whole.
  bool isOwnOf(CardioMachineKind kind) =>
      role == null && !kind.presets.any((p) => p.name == name);
}

/// Cardio on the machines of your gym (DECISIONS 384).
@DriftAccessor(
  tables: [
    CardioMachinesTable,
    CardioValuesTable,
    CardioWorkoutsTable,
    CardioChangesTable,
    CardioResultsTable,
    WorkoutsTable,
  ],
)
class CardioDao extends DatabaseAccessor<AppDatabase> with _$CardioDaoMixin {
  CardioDao(super.db);

  /// Reads again whenever something about cardio is written.
  Stream<T> _watch<T>(Future<T> Function() read) => customSelect(
    'SELECT 1',
    readsFrom: {
      cardioMachinesTable,
      cardioValuesTable,
      cardioWorkoutsTable,
      cardioChangesTable,
      cardioResultsTable,
    },
  ).watch().asyncMap((_) => read());

  // --- Machines --------------------------------------------------------------

  Future<List<CardioMachine>> machines({bool removed = false}) async {
    final rows =
        await (select(cardioMachinesTable)
              ..where(
                (t) =>
                    removed ? const Constant(true) : t.isRemoved.equals(false),
              )
              ..orderBy([
                (t) => OrderingTerm.asc(t.sortOrder),
                (t) => OrderingTerm.asc(t.createdAt),
              ]))
            .get();
    final values = await (select(
      cardioValuesTable,
    )..orderBy([(t) => OrderingTerm.asc(t.sortOrder)])).get();
    return [
      for (final row in rows)
        CardioMachine(
          row: row,
          values: [
            for (final v in values)
              if (v.machineId == row.id) v,
          ],
        ),
    ];
  }

  Stream<List<CardioMachine>> watchMachines() => _watch(machines);

  Future<CardioMachine?> machine(String id) async =>
      (await machines(removed: true)).where((m) => m.id == id).firstOrNull;

  Stream<CardioMachine?> watchMachine(String id) => _watch(() => machine(id));

  /// Stores a machine as it was set up. One of the known kinds that was
  /// taken away before comes back with its sessions, rather than twice.
  Future<String> saveMachine({
    String? id,
    required CardioMachineKind kind,
    required String name,
    required List<CardioValueDraft> values,
  }) => transaction(() async {
    var machineId = id;
    if (machineId == null && kind != CardioMachineKind.own) {
      machineId =
          (await (select(cardioMachinesTable)
                    ..where((t) => t.kind.equals(kind.wire))
                    ..limit(1))
                  .getSingleOrNull())
              ?.id;
    }
    if (machineId == null) {
      machineId = _uuid.v4();
      final last = cardioMachinesTable.sortOrder.max();
      final top = await (selectOnly(
        cardioMachinesTable,
      )..addColumns([last])).getSingle();
      await into(cardioMachinesTable).insert(
        CardioMachinesTableCompanion.insert(
          id: machineId,
          name: name,
          kind: kind.wire,
          sortOrder: (top.read(last) ?? -1) + 1,
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    } else {
      await (update(
        cardioMachinesTable,
      )..where((t) => t.id.equals(machineId!))).write(
        CardioMachinesTableCompanion(
          name: Value(name),
          isRemoved: const Value(false),
        ),
      );
    }

    final there = await (select(
      cardioValuesTable,
    )..where((t) => t.machineId.equals(machineId!))).get();
    for (final (i, value) in values.indexed) {
      // The same value again, of a machine that came back.
      final known =
          value.id ??
          there
              .where((v) => v.name == value.name && v.role == value.role?.wire)
              .firstOrNull
              ?.id;
      await into(cardioValuesTable).insertOnConflictUpdate(
        CardioValuesTableCompanion.insert(
          id: known ?? _uuid.v4(),
          machineId: machineId,
          name: value.name,
          unit: value.unit,
          icon: value.icon,
          role: Value(value.role?.wire),
          isDuring: value.isDuring,
          isOn: Value(value.isOn),
          sortOrder: i,
        ),
      );
    }
    return machineId;
  });

  /// Out of the list; what was done on it stays.
  Future<void> removeMachine(String id) =>
      (update(cardioMachinesTable)..where((t) => t.id.equals(id))).write(
        const CardioMachinesTableCompanion(isRemoved: Value(true)),
      );

  // --- The running session ---------------------------------------------------

  Future<CardioWorkoutRow?> runningRow() =>
      (select(cardioWorkoutsTable)
            ..where((t) => t.endedAt.isNull())
            ..limit(1))
          .getSingleOrNull();

  Stream<CardioDetail?> watchRunning() => _watch(() async {
    final row = await runningRow();
    return row == null ? null : session(row.id);
  });

  /// Starts on [machineId] with the settings of [starts]. Throws while
  /// something else runs, cardio or a workout: one session at a time.
  Future<String> start({
    required String machineId,
    CardioGoal? goal,
    double? goalAmount,
    Map<String, double> starts = const {},
    DateTime? now,
  }) => transaction(() async {
    if (await runningRow() != null || await db.workoutsDao.isRunning()) {
      throw StateError('Er loopt al een sessie');
    }
    final id = _uuid.v4();
    await into(cardioWorkoutsTable).insert(
      CardioWorkoutsTableCompanion.insert(
        id: id,
        machineId: machineId,
        startedAt: (now ?? DateTime.now()).millisecondsSinceEpoch,
        goal: Value(goal?.wire),
        goalAmount: Value(goal == null ? null : goalAmount),
      ),
    );
    for (final MapEntry(:key, :value) in starts.entries) {
      await into(cardioChangesTable).insert(
        CardioChangesTableCompanion.insert(
          workoutId: id,
          valueId: key,
          atMs: 0,
          amount: value,
        ),
      );
    }
    return id;
  });

  /// [change] turns what stands there into what it becomes, from now on.
  Future<void> changeValue(
    String workoutId,
    String valueId,
    double Function(double? amount) change, {
    DateTime? now,
  }) => transaction(() async {
    final detail = await session(workoutId);
    if (detail == null || !detail.isRunning) return;
    final before = detail.changes[valueId] ?? const [];
    final after = withCardioChange(
      before,
      // The first time it is filled in, it stood like that from the start.
      before.isEmpty ? Duration.zero : detail.elapsedAt(now ?? DateTime.now()),
      change(before.lastOrNull?.amount),
    );
    await (delete(cardioChangesTable)..where(
          (t) => t.workoutId.equals(workoutId) & t.valueId.equals(valueId),
        ))
        .go();
    for (final c in after) {
      await into(cardioChangesTable).insert(
        CardioChangesTableCompanion.insert(
          workoutId: workoutId,
          valueId: valueId,
          atMs: c.at.inMilliseconds,
          amount: c.amount,
        ),
      );
    }
  });

  Future<void> pause(String workoutId, {DateTime? now}) =>
      (update(cardioWorkoutsTable)..where(
            (t) =>
                t.id.equals(workoutId) &
                t.endedAt.isNull() &
                t.pausedAt.isNull(),
          ))
          .write(
            CardioWorkoutsTableCompanion(
              pausedAt: Value((now ?? DateTime.now()).millisecondsSinceEpoch),
            ),
          );

  Future<void> resume(String workoutId, {DateTime? now}) =>
      transaction(() async {
        final row = await _row(workoutId);
        final since = row?.pausedAt;
        if (row == null || since == null || row.endedAt != null) return;
        final at = (now ?? DateTime.now()).millisecondsSinceEpoch;
        await (update(
          cardioWorkoutsTable,
        )..where((t) => t.id.equals(workoutId))).write(
          CardioWorkoutsTableCompanion(
            pausedAt: const Value(null),
            // A clock that was set back is no pause below nothing.
            pausedMs: Value(row.pausedMs + (at > since ? at - since : 0)),
          ),
        );
      });

  /// Ends it at the moment it was stopped, with what the machine said.
  Future<void> finish(
    String workoutId,
    Map<String, double> results, {
    DateTime? now,
  }) => transaction(() async {
    final row = await _row(workoutId);
    if (row == null) return;
    if (row.endedAt == null) {
      await (update(
        cardioWorkoutsTable,
      )..where((t) => t.id.equals(workoutId))).write(
        CardioWorkoutsTableCompanion(
          endedAt: Value(
            row.pausedAt ?? (now ?? DateTime.now()).millisecondsSinceEpoch,
          ),
          pausedAt: const Value(null),
        ),
      );
    }
    await (delete(
      cardioResultsTable,
    )..where((t) => t.workoutId.equals(workoutId))).go();
    for (final MapEntry(:key, :value) in results.entries) {
      await into(cardioResultsTable).insert(
        CardioResultsTableCompanion.insert(
          workoutId: workoutId,
          valueId: key,
          amount: value,
        ),
      );
    }
  });

  /// With everything of it, and what the coach said about it.
  Future<void> deleteSession(String workoutId) => transaction(() async {
    await (delete(
      cardioWorkoutsTable,
    )..where((t) => t.id.equals(workoutId))).go();
    await db.coachPromptsDao.deleteMomentAnswer(CoachMoment.cardio, workoutId);
  });

  Future<void> setEffort(String workoutId, PerceivedEffort? effort) =>
      (update(cardioWorkoutsTable)..where((t) => t.id.equals(workoutId))).write(
        CardioWorkoutsTableCompanion(perceivedEffort: Value(effort?.wire)),
      );

  Future<void> setNotes(String workoutId, String? notes) =>
      (update(cardioWorkoutsTable)..where((t) => t.id.equals(workoutId))).write(
        CardioWorkoutsTableCompanion(notes: Value(notes)),
      );

  Future<void> setHeartRate(
    String workoutId, {
    required int average,
    required int highest,
  }) =>
      (update(cardioWorkoutsTable)..where((t) => t.id.equals(workoutId))).write(
        CardioWorkoutsTableCompanion(
          avgHeartRate: Value(average),
          maxHeartRate: Value(highest),
        ),
      );

  // --- Reading back ----------------------------------------------------------

  Future<CardioWorkoutRow?> _row(String id) => (select(
    cardioWorkoutsTable,
  )..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<CardioDetail?> session(String id) async {
    final row = await _row(id);
    return row == null ? null : (await _details([row])).firstOrNull;
  }

  Stream<CardioDetail?> watchSession(String id) => _watch(() => session(id));

  /// Finished sessions, the newest first.
  Future<List<CardioDetail>> sessions({
    String? machineId,
    DateTime? from,
    DateTime? to,
    int? limit,
  }) async {
    final query = select(cardioWorkoutsTable)
      ..where(
        (t) => Expression.and([
          t.endedAt.isNotNull(),
          if (machineId != null) t.machineId.equals(machineId),
          if (from != null)
            t.startedAt.isBiggerOrEqualValue(from.millisecondsSinceEpoch),
          if (to != null)
            t.startedAt.isSmallerThanValue(to.millisecondsSinceEpoch),
        ]),
      )
      ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]);
    if (limit != null) query.limit(limit);
    return _details(await query.get());
  }

  Stream<List<CardioDetail>> watchSessions({
    String? machineId,
    DateTime? from,
    DateTime? to,
    int? limit,
  }) => _watch(
    () => sessions(machineId: machineId, from: from, to: to, limit: limit),
  );

  Future<List<CardioDetail>> _details(List<CardioWorkoutRow> rows) async {
    if (rows.isEmpty) return const [];
    final ids = [for (final row in rows) row.id];
    final byMachine = {for (final m in await machines(removed: true)) m.id: m};
    final changes = <String, Map<String, List<CardioChange>>>{};
    final results = <String, Map<String, double>>{};
    // SQLite takes only so many variables in one question.
    for (var i = 0; i < ids.length; i += 500) {
      final some = ids.skip(i).take(500).toList();
      for (final c
          in await (select(cardioChangesTable)
                ..where((t) => t.workoutId.isIn(some))
                ..orderBy([
                  (t) => OrderingTerm.asc(t.atMs),
                  (t) => OrderingTerm.asc(t.id),
                ]))
              .get()) {
        ((changes[c.workoutId] ??= {})[c.valueId] ??= []).add(
          CardioChange(Duration(milliseconds: c.atMs), c.amount),
        );
      }
      for (final r in await (select(
        cardioResultsTable,
      )..where((t) => t.workoutId.isIn(some))).get()) {
        (results[r.workoutId] ??= {})[r.valueId] = r.amount;
      }
    }
    return [
      for (final row in rows)
        CardioDetail(
          row: row,
          machine: byMachine[row.machineId]!,
          changes: changes[row.id] ?? const {},
          results: results[row.id] ?? const {},
        ),
    ];
  }
}
