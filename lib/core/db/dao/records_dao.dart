import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../calc/one_rm.dart';
import '../../calc/pr.dart';
import '../database.dart';
import '../models.dart';

part 'records_dao.drift.dart';

const _uuid = Uuid();

@DriftAccessor(
  tables: [
    PersonalRecordsTable,
    ExercisesTable,
    BodyMeasurementsTable,
    ProgressPhotosTable,
    WorkoutSetsTable,
    WorkoutExercisesTable,
    WorkoutsTable,
  ],
)
class RecordsDao extends DatabaseAccessor<AppDatabase> with _$RecordsDaoMixin {
  RecordsDao(super.db);

  // --- Personal records -----------------------------------------------------

  Future<Map<PrType, double>> currentBests(String exerciseId) async {
    final rows = await (select(
      personalRecordsTable,
    )..where((t) => t.exerciseId.equals(exerciseId))).get();
    return {for (final r in rows) PrType.fromWire(r.recordType): r.value};
  }

  /// Checks a freshly completed set against the exercise's records and writes
  /// every new one. Returns the records that were actually set.
  Future<List<PrCandidate>> registerSet({
    required String exerciseId,
    required String workoutSetId,
    required SetType setType,
    required bool isCompleted,
    double? weightKg,
    int? reps,
    int? durationSeconds,
    double? distanceM,
    int? achievedAt,
  }) async {
    final bests = await currentBests(exerciseId);
    final records = detectRecordsForSet(
      setType: setType,
      isCompleted: isCompleted,
      weightKg: weightKg,
      reps: reps,
      durationSeconds: durationSeconds,
      distanceM: distanceM,
      currentBests: bests,
    );
    if (records.isEmpty) return const [];

    final at = achievedAt ?? DateTime.now().millisecondsSinceEpoch;
    await transaction(() async {
      for (final record in records) {
        await (delete(personalRecordsTable)..where(
              (t) =>
                  t.exerciseId.equals(exerciseId) &
                  t.recordType.equals(record.type.wire),
            ))
            .go();
        await into(personalRecordsTable).insert(
          PersonalRecordsTableCompanion.insert(
            id: _uuid.v4(),
            exerciseId: exerciseId,
            recordType: record.type.wire,
            value: record.value,
            workoutSetId: Value(workoutSetId),
            achievedAt: at,
          ),
        );
      }
    });
    return records;
  }

  /// Recomputes the records of just [exerciseIds] from the sets that are left.
  ///
  /// Used when a workout is deleted: a record set during that session has to
  /// disappear and the previous best has to come back, without touching the
  /// records of every other exercise.
  Future<void> rebuildRecordsFor(Iterable<String> exerciseIds) async {
    final ids = exerciseIds.toSet();
    if (ids.isEmpty) return;

    await (delete(
      personalRecordsTable,
    )..where((t) => t.exerciseId.isIn(ids))).go();

    await _writeBestOf(await _setsOf(ids));
  }

  /// Once, from v62: an estimated max read off more than twelve reps is no
  /// record any more. Only those rows go, each replaced by the best estimate
  /// the exercise's other sets give; every other record stays exactly as it
  /// is (DECISIONS 244).
  Future<void> replaceUnreliableOneRms() async {
    final wrong = await customSelect(
      'SELECT pr.id AS id, pr.exercise_id AS exercise_id '
      'FROM personal_records pr '
      'JOIN workout_sets ws ON ws.id = pr.workout_set_id '
      'WHERE pr.record_type = ? AND ws.reps > ?',
      variables: [
        Variable.withString(PrType.est1rm.wire),
        Variable.withInt(oneRmReliableRepLimit),
      ],
      readsFrom: {personalRecordsTable, workoutSetsTable},
    ).get();
    if (wrong.isEmpty) return;

    await (delete(personalRecordsTable)..where(
          (t) => t.id.isIn([for (final row in wrong) row.read<String>('id')]),
        ))
        .go();
    await _writeBestOf(
      await _setsOf({for (final row in wrong) row.read<String>('exercise_id')}),
      only: {PrType.est1rm},
    );
  }

  /// Every ticked-off set of [ids] a record can come from, oldest first.
  Future<List<QueryRow>> _setsOf(Set<String> ids) {
    return customSelect(
      'SELECT ws.id AS set_id, ws.weight_kg AS weight_kg, ws.reps AS reps, '
      'ws.duration_seconds AS duration_seconds, ws.distance_m AS distance_m, '
      'ws.set_type AS set_type, we.exercise_id AS exercise_id, '
      'we.workout_id AS workout_id, '
      'COALESCE(ws.completed_at, w.started_at) AS achieved_at '
      'FROM workout_sets ws '
      'JOIN workout_exercises we ON we.id = ws.workout_exercise_id '
      'JOIN workouts w ON w.id = we.workout_id '
      // The running session too: its records are written as its sets are
      // ticked off, and a replay without it took them all away the moment
      // any other set was unticked (DECISIONS 243). A session thrown away
      // has no sets left to count.
      'WHERE ws.is_completed = 1 '
      // A set done one arm at a time is not comparable to the same exercise
      // done with both: 15 kg in one hand is not a worse day than 30 kg in
      // two, and letting it into the records would read as one.
      'AND ws.side IS NULL '
      'AND we.exercise_id IN (${List.filled(ids.length, '?').join(', ')}) '
      'ORDER BY achieved_at ASC',
      variables: [for (final id in ids) Variable.withString(id)],
      readsFrom: {workoutSetsTable, workoutExercisesTable, workoutsTable},
    ).get();
  }

  /// Rebuilds every personal record from the stored sets.
  ///
  /// Editing or deleting a past workout can invalidate a record, and there is
  /// no cheap way to know which. Replaying the history is exact and, with a
  /// few thousand sets, fast enough to run on save.
  Future<void> rebuildAllRecords() async {
    final rows = await customSelect(
      'SELECT ws.id AS set_id, ws.weight_kg AS weight_kg, ws.reps AS reps, '
      'ws.duration_seconds AS duration_seconds, ws.distance_m AS distance_m, '
      'ws.set_type AS set_type, ws.is_completed AS is_completed, '
      'we.exercise_id AS exercise_id, '
      'COALESCE(ws.completed_at, w.started_at) AS achieved_at '
      'FROM workout_sets ws '
      'JOIN workout_exercises we ON we.id = ws.workout_exercise_id '
      'JOIN workouts w ON w.id = we.workout_id '
      // The running session too: its records are written as its sets are
      // ticked off, and a replay without it took them all away the moment
      // any other set was unticked (DECISIONS 243). A session thrown away
      // has no sets left to count.
      'WHERE ws.is_completed = 1 '
      'AND ws.side IS NULL '
      'ORDER BY achieved_at ASC',
      readsFrom: {workoutSetsTable, workoutExercisesTable, workoutsTable},
    ).get();

    await transaction(() async {
      await delete(personalRecordsTable).go();
      await _writeBestOf(rows);
    });
  }

  /// Picks the best value per exercise and record type out of [rows] and
  /// writes one row per winner - of the types in [only], when given. Callers
  /// have already cleared what they are replacing.
  Future<void> _writeBestOf(List<QueryRow> rows, {Set<PrType>? only}) async {
    // exercise -> type -> (value, setId, achievedAt)
    final best = <String, Map<PrType, ({double v, String setId, int at})>>{};

    for (final r in rows) {
      final exerciseId = r.read<String>('exercise_id');
      final candidates = prCandidatesForSet(
        setType: SetType.fromWire(r.read<String>('set_type')),
        isCompleted: true,
        weightKg: r.read<double?>('weight_kg'),
        reps: r.read<int?>('reps'),
        durationSeconds: r.read<int?>('duration_seconds'),
        distanceM: r.read<double?>('distance_m'),
      );
      if (candidates.isEmpty) continue;

      final forExercise = best.putIfAbsent(exerciseId, () => {});
      for (final c in candidates) {
        if (only != null && !only.contains(c.type)) continue;
        final current = forExercise[c.type];
        if (current == null || c.value > current.v) {
          forExercise[c.type] = (
            v: c.value,
            setId: r.read<String>('set_id'),
            at: r.read<int>('achieved_at'),
          );
        }
      }
    }

    await batch((b) {
      for (final entry in best.entries) {
        for (final rec in entry.value.entries) {
          b.insert(
            personalRecordsTable,
            PersonalRecordsTableCompanion.insert(
              id: _uuid.v4(),
              exerciseId: entry.key,
              recordType: rec.key.wire,
              value: rec.value.v,
              workoutSetId: Value(rec.value.setId),
              achievedAt: rec.value.at,
            ),
          );
        }
      }
    });
  }

  Stream<List<RecordWithExercise>> watchRecords({PrType? type, int? limit}) {
    final query = select(personalRecordsTable).join([
      innerJoin(
        exercisesTable,
        exercisesTable.id.equalsExp(personalRecordsTable.exerciseId),
      ),
    ]);
    if (type != null) {
      query.where(personalRecordsTable.recordType.equals(type.wire));
    }
    query.orderBy([OrderingTerm.desc(personalRecordsTable.achievedAt)]);
    if (limit != null) query.limit(limit);

    return query.watch().map(
      (rows) => rows
          .map(
            (r) => RecordWithExercise(
              record: r.readTable(personalRecordsTable),
              exercise: r.readTable(exercisesTable),
            ),
          )
          .toList(),
    );
  }

  /// The newest record, with its exercise, read once.
  Future<RecordWithExercise?> newestRecord() async {
    final row =
        await (select(personalRecordsTable).join([
                innerJoin(
                  exercisesTable,
                  exercisesTable.id.equalsExp(personalRecordsTable.exerciseId),
                ),
              ])
              ..orderBy([OrderingTerm.desc(personalRecordsTable.achievedAt)])
              ..limit(1))
            .getSingleOrNull();
    return row == null
        ? null
        : RecordWithExercise(
            record: row.readTable(personalRecordsTable),
            exercise: row.readTable(exercisesTable),
          );
  }

  Future<List<PersonalRecordRow>> recordsForExercise(String exerciseId) =>
      (select(personalRecordsTable)
            ..where((t) => t.exerciseId.equals(exerciseId))
            ..orderBy([(t) => OrderingTerm.asc(t.recordType)]))
          .get();

  Stream<List<PersonalRecordRow>> watchRecordsForExercise(String exerciseId) =>
      (select(personalRecordsTable)
            ..where((t) => t.exerciseId.equals(exerciseId))
            ..orderBy([(t) => OrderingTerm.asc(t.recordType)]))
          .watch();

  /// The records achieved during one workout, used by the summary screen.
  Future<List<RecordWithExercise>> recordsForWorkout(String workoutId) async {
    final rows = await customSelect(
      'SELECT pr.* FROM personal_records pr '
      'JOIN workout_sets ws ON ws.id = pr.workout_set_id '
      'JOIN workout_exercises we ON we.id = ws.workout_exercise_id '
      'WHERE we.workout_id = ?',
      variables: [Variable.withString(workoutId)],
      readsFrom: {
        personalRecordsTable,
        workoutSetsTable,
        workoutExercisesTable,
      },
    ).get();
    if (rows.isEmpty) return const [];

    final records = rows.map((r) => personalRecordsTable.map(r.data)).toList();
    final exercises = await (select(
      exercisesTable,
    )..where((t) => t.id.isIn(records.map((r) => r.exerciseId)))).get();
    final byId = {for (final e in exercises) e.id: e};

    return records
        .where((r) => byId.containsKey(r.exerciseId))
        .map(
          (r) => RecordWithExercise(record: r, exercise: byId[r.exerciseId]!),
        )
        .toList();
  }

  /// One record per exercise that [workoutId] set, with the best before it.
  ///
  /// A heavier set usually beats four kinds at once, and four lines about one
  /// set say nothing more: the one people mean by "stronger" goes first. The
  /// table keeps only the best of now, so the one before is read from the
  /// sets themselves.
  Future<List<BeatenRecord>> beatenRecords(String workoutId) async {
    const order = [
      PrType.maxWeight,
      PrType.maxDistance,
      PrType.maxDuration,
      PrType.est1rm,
      PrType.maxReps,
      PrType.maxSetVolume,
    ];
    final byExercise = <String, RecordWithExercise>{};
    for (final record in await recordsForWorkout(workoutId)) {
      final kept = byExercise[record.exercise.id];
      if (kept == null ||
          order.indexOf(record.type) < order.indexOf(kept.type)) {
        byExercise[record.exercise.id] = record;
      }
    }
    if (byExercise.isEmpty) return const [];

    final sets = await _setsOf(byExercise.keys.toSet());
    RecordSet? worth(QueryRow row, PrType type) {
      final weightKg = row.read<double?>('weight_kg');
      final reps = row.read<int?>('reps');
      final durationSeconds = row.read<int?>('duration_seconds');
      final distanceM = row.read<double?>('distance_m');
      final value = prCandidatesForSet(
        setType: SetType.fromWire(row.read<String>('set_type')),
        isCompleted: true,
        weightKg: weightKg,
        reps: reps,
        durationSeconds: durationSeconds,
        distanceM: distanceM,
      ).where((c) => c.type == type).firstOrNull?.value;
      return value == null
          ? null
          : RecordSet(
              value: value,
              weightKg: weightKg,
              reps: reps,
              durationSeconds: durationSeconds,
              distanceM: distanceM,
            );
    }

    return [
      for (final MapEntry(key: exerciseId, value: record) in byExercise.entries)
        () {
          RecordSet? now;
          RecordSet? before;
          for (final row in sets) {
            if (row.read<String>('exercise_id') != exerciseId) continue;
            final set = worth(row, record.type);
            if (set == null) continue;
            if (row.read<String>('set_id') == record.record.workoutSetId) {
              now = set;
            } else if (row.read<String>('workout_id') != workoutId &&
                row.read<int>('achieved_at') < record.record.achievedAt &&
                (before == null || set.value > before.value)) {
              before = set;
            }
          }
          return BeatenRecord(
            exercise: record.exercise,
            type: record.type,
            now: now ?? RecordSet(value: record.record.value),
            before: before,
          );
        }(),
    ];
  }

  /// The ids of sets that produced a record, for the badge on the set row.
  Future<Set<String>> recordSetIds(String workoutId) =>
      _recordSetIds(workoutId).get().then((ids) => ids.toSet());

  /// The same as it changes: a record is set, and lost, while the session it
  /// is in is on screen.
  Stream<Set<String>> watchRecordSetIds(String workoutId) =>
      _recordSetIds(workoutId).watch().map((ids) => ids.toSet());

  Selectable<String> _recordSetIds(String workoutId) => customSelect(
    'SELECT DISTINCT pr.workout_set_id AS id FROM personal_records pr '
    'JOIN workout_sets ws ON ws.id = pr.workout_set_id '
    'JOIN workout_exercises we ON we.id = ws.workout_exercise_id '
    'WHERE we.workout_id = ? AND pr.workout_set_id IS NOT NULL',
    variables: [Variable.withString(workoutId)],
    readsFrom: {personalRecordsTable, workoutSetsTable, workoutExercisesTable},
  ).map((r) => r.read<String>('id'));

  // --- Body measurements ----------------------------------------------------

  Stream<List<BodyMeasurementRow>> watchMeasurements({
    MeasurementType? type,
    int? limit,
  }) {
    final q = select(bodyMeasurementsTable);
    if (type != null) q.where((t) => t.type.equals(type.wire));
    q.orderBy([(t) => OrderingTerm.desc(t.measuredAt)]);
    if (limit != null) q.limit(limit);
    return q.watch();
  }

  Future<List<BodyMeasurementRow>> measurements({
    MeasurementType? type,
    int? limit,
  }) {
    final q = select(bodyMeasurementsTable);
    if (type != null) q.where((t) => t.type.equals(type.wire));
    q.orderBy([(t) => OrderingTerm.desc(t.measuredAt)]);
    if (limit != null) q.limit(limit);
    return q.get();
  }

  /// The newest value per measurement type.
  Stream<Map<MeasurementType, BodyMeasurementRow>> watchLatestMeasurements() {
    return customSelect(
      'SELECT bm.* FROM body_measurements bm '
      'JOIN (SELECT type, MAX(measured_at) AS m FROM body_measurements '
      '      GROUP BY type) latest '
      'ON latest.type = bm.type AND latest.m = bm.measured_at',
      readsFrom: {bodyMeasurementsTable},
    ).watch().map((rows) {
      final result = <MeasurementType, BodyMeasurementRow>{};
      for (final r in rows) {
        final row = bodyMeasurementsTable.map(r.data);
        result[MeasurementType.fromWire(row.type)] = row;
      }
      return result;
    });
  }

  Future<String> addMeasurement({
    required MeasurementType type,
    required double value,
    required DateTime measuredAt,
    String? note,
  }) async {
    final id = _uuid.v4();
    await into(bodyMeasurementsTable).insert(
      BodyMeasurementsTableCompanion.insert(
        id: id,
        measuredAt: measuredAt.millisecondsSinceEpoch,
        type: type.wire,
        value: value,
        note: Value(note),
      ),
    );
    return id;
  }

  Future<void> deleteMeasurement(String id) async {
    await (delete(bodyMeasurementsTable)..where((t) => t.id.equals(id))).go();
  }

  // --- Progress photos ------------------------------------------------------

  Stream<List<ProgressPhotoRow>> watchPhotos() => (select(
    progressPhotosTable,
  )..orderBy([(t) => OrderingTerm.desc(t.takenAt)])).watch();

  Future<List<ProgressPhotoRow>> photos() => (select(
    progressPhotosTable,
  )..orderBy([(t) => OrderingTerm.desc(t.takenAt)])).get();

  Future<String> addPhoto({
    required String fileName,
    required PhotoPose pose,
    required DateTime takenAt,
    String? note,
  }) async {
    final id = _uuid.v4();
    await into(progressPhotosTable).insert(
      ProgressPhotosTableCompanion.insert(
        id: id,
        takenAt: takenAt.millisecondsSinceEpoch,
        fileName: fileName,
        pose: pose.wire,
        note: Value(note),
      ),
    );
    return id;
  }

  Future<ProgressPhotoRow?> photoById(String id) => (select(
    progressPhotosTable,
  )..where((t) => t.id.equals(id))).getSingleOrNull();

  Stream<ProgressPhotoRow?> watchPhoto(String id) => (select(
    progressPhotosTable,
  )..where((t) => t.id.equals(id))).watchSingleOrNull();

  /// Everything about a photo except the picture itself.
  ///
  /// Every field is passed on every call, because this is what an edit screen
  /// hands back and each of the four can be cleared: a note wiped, a session
  /// unlinked. A partial companion would make "not mentioned" and "emptied"
  /// the same thing.
  Future<void> updatePhoto(
    String id, {
    required PhotoPose pose,
    required DateTime takenAt,
    required String? note,
    required String? workoutId,
  }) async {
    await (update(progressPhotosTable)..where((t) => t.id.equals(id))).write(
      ProgressPhotosTableCompanion(
        pose: Value(pose.wire),
        takenAt: Value(takenAt.millisecondsSinceEpoch),
        note: Value(note),
        workoutId: Value(workoutId),
      ),
    );
  }

  Future<void> deletePhoto(String id) async {
    await (delete(progressPhotosTable)..where((t) => t.id.equals(id))).go();
  }

  /// The body weight recorded closest to [at], used when comparing photos.
  ///
  /// [ownOnly] leaves out what a scale wrote to Health Connect: for the
  /// coach, when that is not shared with it.
  Future<BodyMeasurementRow?> weightNearest(
    DateTime at, {
    bool ownOnly = false,
  }) async {
    final rows = await customSelect(
      "SELECT * FROM body_measurements WHERE type = 'weight' "
      '${ownOnly ? 'AND source IS NULL ' : ''}'
      'ORDER BY ABS(measured_at - ?) ASC LIMIT 1',
      variables: [Variable.withInt(at.millisecondsSinceEpoch)],
      readsFrom: {bodyMeasurementsTable},
    ).get();
    if (rows.isEmpty) return null;
    return bodyMeasurementsTable.map(rows.first.data);
  }
}
