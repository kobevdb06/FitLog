import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../calc/routine_time.dart';
import '../../calc/schedule.dart';
import '../database.dart';
import '../models.dart';

part 'routines_dao.drift.dart';

const _uuid = Uuid();

/// The shape the routine editor hands back when it saves.
class RoutineDraft {
  const RoutineDraft({
    required this.name,
    this.notes,
    this.folderId,
    this.colorIndex,
    required this.exercises,
  });

  final String name;
  final String? notes;
  final String? folderId;

  /// A position in `AppColors.routinePalette`, a colour of your own as an
  /// opaque ARGB value, or null for no colour (DECISIONS 354).
  final int? colorIndex;
  final List<RoutineExerciseDraft> exercises;
}

class RoutineExerciseDraft {
  const RoutineExerciseDraft({
    required this.exerciseId,
    this.restSeconds,
    this.supersetGroup,
    this.notes,
    required this.sets,
  });

  final String exerciseId;
  final int? restSeconds;
  final int? supersetGroup;
  final String? notes;
  final List<RoutineSetDraft> sets;
}

class RoutineSetDraft {
  const RoutineSetDraft({
    this.setType = SetType.normal,
    this.targetReps,
    this.targetWeightKg,
    this.targetDurationSeconds,
    this.targetDistanceM,
  });

  final SetType setType;
  final int? targetReps;
  final double? targetWeightKg;
  final int? targetDurationSeconds;
  final double? targetDistanceM;
}

/// The content of a routine as a kept version stores it.
///
/// Where the routine lives and its colour are not in it: putting a version
/// back changes what is in the routine, not where it sits.
Map<String, Object?> routineContentToJson(RoutineDraft draft) => {
  'name': draft.name,
  'notes': draft.notes,
  'exercises': [
    for (final e in draft.exercises)
      {
        'exercise_id': e.exerciseId,
        'rest_seconds': e.restSeconds,
        'superset_group': e.supersetGroup,
        'notes': e.notes,
        'sets': [
          for (final s in e.sets)
            {
              'type': s.setType.wire,
              'reps': s.targetReps,
              'weight_kg': s.targetWeightKg,
              'seconds': s.targetDurationSeconds,
              'meters': s.targetDistanceM,
            },
        ],
      },
  ],
};

RoutineDraft routineContentFromJson(
  Map<String, Object?> json, {
  String? folderId,
  int? colorIndex,
}) => RoutineDraft(
  name: '${json['name']}',
  notes: json['notes'] as String?,
  folderId: folderId,
  colorIndex: colorIndex,
  exercises: [
    for (final e in (json['exercises'] as List? ?? const []).cast<Map>())
      RoutineExerciseDraft(
        exerciseId: '${e['exercise_id']}',
        restSeconds: (e['rest_seconds'] as num?)?.toInt(),
        supersetGroup: (e['superset_group'] as num?)?.toInt(),
        notes: e['notes'] as String?,
        sets: [
          for (final s in (e['sets'] as List? ?? const []).cast<Map>())
            RoutineSetDraft(
              setType: SetType.fromWire('${s['type'] ?? 'normal'}'),
              targetReps: (s['reps'] as num?)?.toInt(),
              targetWeightKg: (s['weight_kg'] as num?)?.toDouble(),
              targetDurationSeconds: (s['seconds'] as num?)?.toInt(),
              targetDistanceM: (s['meters'] as num?)?.toDouble(),
            ),
        ],
      ),
  ],
);

/// A routine as it stands, as the draft the editor would save.
RoutineDraft draftOf(RoutineDetail detail) => RoutineDraft(
  name: detail.routine.name,
  notes: detail.routine.notes,
  folderId: detail.routine.folderId,
  colorIndex: detail.routine.colorIndex,
  exercises: [
    for (final e in detail.exercises)
      RoutineExerciseDraft(
        exerciseId: e.exercise.id,
        restSeconds: e.routineExercise.restSeconds,
        supersetGroup: e.routineExercise.supersetGroup,
        notes: e.routineExercise.notes,
        sets: [
          for (final s in e.sets)
            RoutineSetDraft(
              setType: SetType.fromWire(s.setType),
              targetReps: s.targetReps,
              targetWeightKg: s.targetWeightKg,
              targetDurationSeconds: s.targetDurationSeconds,
              targetDistanceM: s.targetDistanceM,
            ),
        ],
      ),
  ],
);

@DriftAccessor(
  tables: [
    RoutineFoldersTable,
    RoutinesTable,
    RoutineExercisesTable,
    RoutineSetsTable,
    RoutineVersionsTable,
    ExercisesTable,
    WorkoutsTable,
  ],
)
class RoutinesDao extends DatabaseAccessor<AppDatabase>
    with _$RoutinesDaoMixin {
  RoutinesDao(super.db);

  /// The weights of [exerciseId] in every kept version times [factor]: when
  /// its pulley is corrected, going back to a version must not bring the
  /// uncorrected weights along (DECISIONS 372).
  Future<void> scaleKeptWeights(String exerciseId, double factor) async {
    for (final row in await select(routineVersionsTable).get()) {
      final json = jsonDecode(row.content) as Map<String, Object?>;
      var changed = false;
      for (final e in (json['exercises'] as List? ?? const []).cast<Map>()) {
        if (e['exercise_id'] != exerciseId) continue;
        for (final s in (e['sets'] as List? ?? const []).cast<Map>()) {
          if (s['weight_kg'] case final num kg) {
            s['weight_kg'] = kg * factor;
            changed = true;
          }
        }
      }
      if (!changed) continue;
      await (update(
        routineVersionsTable,
      )..where((t) => t.id.equals(row.id))).write(
        RoutineVersionsTableCompanion(content: Value(jsonEncode(json))),
      );
    }
  }

  // --- Folders --------------------------------------------------------------

  Stream<List<RoutineFolderRow>> watchFolders() => (select(
    routineFoldersTable,
  )..orderBy([(t) => OrderingTerm.asc(t.sortOrder)])).watch();

  Future<List<RoutineFolderRow>> getFolders() => (select(
    routineFoldersTable,
  )..orderBy([(t) => OrderingTerm.asc(t.sortOrder)])).get();

  Future<String> createFolder(String name) async {
    final id = _uuid.v4();
    final max = routineFoldersTable.sortOrder.max();
    final row = await (selectOnly(
      routineFoldersTable,
    )..addColumns([max])).getSingle();
    await into(routineFoldersTable).insert(
      RoutineFoldersTableCompanion.insert(
        id: id,
        name: name,
        sortOrder: (row.read(max) ?? -1) + 1,
      ),
    );
    return id;
  }

  Future<void> renameFolder(String id, String name) async {
    await (update(routineFoldersTable)..where((t) => t.id.equals(id))).write(
      RoutineFoldersTableCompanion(name: Value(name)),
    );
  }

  Future<void> setFolderCollapsed(String id, bool collapsed) async {
    await (update(routineFoldersTable)..where((t) => t.id.equals(id))).write(
      RoutineFoldersTableCompanion(isCollapsed: Value(collapsed)),
    );
  }

  /// Deleting a folder does not delete its routines: the foreign key is
  /// `ON DELETE SET NULL`, so they move to the top level.
  Future<void> deleteFolder(String id) async {
    await (delete(routineFoldersTable)..where((t) => t.id.equals(id))).go();
  }

  Future<void> reorderFolders(List<String> orderedIds) async {
    await batch((b) {
      for (var i = 0; i < orderedIds.length; i++) {
        b.update(
          routineFoldersTable,
          RoutineFoldersTableCompanion(sortOrder: Value(i)),
          where: (t) => t.id.equals(orderedIds[i]),
        );
      }
    });
  }

  // --- Routines -------------------------------------------------------------

  /// Your own routines - or, with [planId], the sessions of that schema,
  /// which live under Schema's rather than among them.
  Stream<List<RoutineSummary>> watchRoutines({String? planId}) {
    final query = customSelect(
      'SELECT r.*, '
      '(SELECT COUNT(*) FROM routine_exercises re WHERE re.routine_id = r.id) '
      'AS exercise_count, '
      '(SELECT COUNT(*) FROM routine_sets rs '
      ' JOIN routine_exercises re2 ON re2.id = rs.routine_exercise_id '
      " WHERE re2.routine_id = r.id AND rs.set_type != 'drop') AS set_count "
      'FROM routines r '
      '${planId == null ? 'WHERE r.plan_id IS NULL' : 'WHERE r.plan_id = ?'} '
      'ORDER BY r.sort_order ASC',
      variables: [if (planId != null) Variable.withString(planId)],
      // The exercises too: a muscle changed on one changes the card.
      readsFrom: {
        routinesTable,
        routineExercisesTable,
        routineSetsTable,
        exercisesTable,
      },
    );
    return query.watch().asyncMap((rows) async {
      // Every planned set with its muscle and its rest, in one read, for the
      // muscles on the card and how long the routine takes.
      final sets = await customSelect(
        'SELECT re.routine_id AS routine_id, re.sort_order AS position, '
        're.rest_seconds AS rest, e.primary_muscle AS muscle, '
        'rs.target_duration_seconds AS seconds '
        'FROM routine_sets rs '
        'JOIN routine_exercises re ON re.id = rs.routine_exercise_id '
        'JOIN exercises e ON e.id = re.exercise_id '
        "WHERE rs.set_type != 'drop' "
        'ORDER BY re.routine_id, re.sort_order, rs.sort_order',
      ).get();
      final timing = <String, List<PlannedSetTime>>{};
      final muscleSets = <String, Map<String, int>>{};
      for (final row in sets) {
        final routine = row.read<String>('routine_id');
        timing
            .putIfAbsent(routine, () => [])
            .add(
              PlannedSetTime(
                exercise: row.read<int>('position'),
                restSeconds: row.read<int?>('rest'),
                durationSeconds: row.read<int?>('seconds'),
              ),
            );
        final counts = muscleSets.putIfAbsent(routine, () => {});
        final muscle = row.read<String>('muscle');
        counts[muscle] = (counts[muscle] ?? 0) + 1;
      }

      return rows.map((r) {
        final routine = routinesTable.map(r.data);
        // Most sets first; a tie keeps the order the routine meets them in.
        final counts = muscleSets[routine.id] ?? const {};
        final met = counts.keys.toList();
        final muscles = [...met]
          ..sort((a, b) {
            final bySets = counts[b]!.compareTo(counts[a]!);
            return bySets != 0 ? bySets : met.indexOf(a) - met.indexOf(b);
          });
        return RoutineSummary(
          routine: routine,
          exerciseCount: r.read<int>('exercise_count'),
          setCount: r.read<int>('set_count'),
          muscles: muscles,
          timing: timing[routine.id] ?? const [],
        );
      }).toList();
    });
  }

  /// What a session added afterwards can start from: your own routines, then
  /// the sessions of the schema you are following.
  Future<List<RoutineRow>> routinesToLog() async {
    final rows = await customSelect(
      'SELECT r.* FROM routines r '
      'LEFT JOIN training_plans p ON p.id = r.plan_id '
      'WHERE r.plan_id IS NULL OR p.status = ? '
      'ORDER BY r.plan_id IS NOT NULL, r.sort_order',
      variables: [Variable.withString(PlanStatus.running.wire)],
    ).get();
    return [for (final row in rows) routinesTable.map(row.data)];
  }

  Future<RoutineRow?> getRoutine(String id) =>
      (select(routinesTable)..where((t) => t.id.equals(id))).getSingleOrNull();

  Stream<RoutineDetail?> watchRoutineDetail(String routineId) {
    final routine = (select(
      routinesTable,
    )..where((t) => t.id.equals(routineId))).watchSingleOrNull();
    return routine.asyncMap((r) async {
      if (r == null) return null;
      return RoutineDetail(
        routine: r,
        exercises: await _loadRoutineExercises(routineId),
      );
    });
  }

  Future<RoutineDetail?> getRoutineDetail(String routineId) async {
    final routine = await getRoutine(routineId);
    if (routine == null) return null;
    return RoutineDetail(
      routine: routine,
      exercises: await _loadRoutineExercises(routineId),
    );
  }

  Future<List<RoutineExerciseDetail>> _loadRoutineExercises(
    String routineId,
  ) async {
    final joined =
        await (select(routineExercisesTable)
              ..where((t) => t.routineId.equals(routineId))
              ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
            .join([
              innerJoin(
                exercisesTable,
                exercisesTable.id.equalsExp(routineExercisesTable.exerciseId),
              ),
            ])
            .get();

    if (joined.isEmpty) return const [];

    final ids = joined
        .map((r) => r.readTable(routineExercisesTable).id)
        .toList();
    final allSets =
        await (select(routineSetsTable)
              ..where((t) => t.routineExerciseId.isIn(ids))
              ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
            .get();

    return joined
        .map((row) {
          final re = row.readTable(routineExercisesTable);
          return RoutineExerciseDetail(
            routineExercise: re,
            exercise: row.readTable(exercisesTable),
            sets: allSets
                .where((s) => s.routineExerciseId == re.id)
                .toList(growable: false),
          );
        })
        .toList(growable: false);
  }

  /// Creates a routine and everything under it in one transaction: under
  /// [id] when given - the session of a schema put back as who it was - and
  /// a new one otherwise.
  Future<String> createRoutine(RoutineDraft draft, {String? id}) async {
    final made = id ?? _uuid.v4();
    final now = DateTime.now().millisecondsSinceEpoch;
    await transaction(() async {
      final max = routinesTable.sortOrder.max();
      final row = await (selectOnly(
        routinesTable,
      )..addColumns([max])).getSingle();
      await into(routinesTable).insert(
        RoutinesTableCompanion.insert(
          id: made,
          name: draft.name,
          notes: Value(draft.notes),
          folderId: Value(draft.folderId),
          colorIndex: Value(draft.colorIndex),
          sortOrder: (row.read(max) ?? -1) + 1,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await _writeRoutineExercises(made, draft.exercises);
    });
    return made;
  }

  /// Replaces the full content of a routine. The editor always saves the whole
  /// routine, which keeps sort orders and superset groups consistent.
  Future<void> updateRoutine(String routineId, RoutineDraft draft) async {
    await transaction(() async {
      await (update(routinesTable)..where((t) => t.id.equals(routineId))).write(
        RoutinesTableCompanion(
          name: Value(draft.name),
          notes: Value(draft.notes),
          folderId: Value(draft.folderId),
          colorIndex: Value(draft.colorIndex),
          updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
        ),
      );
      // Cascades to routine_sets.
      await (delete(
        routineExercisesTable,
      )..where((t) => t.routineId.equals(routineId))).go();
      await _writeRoutineExercises(routineId, draft.exercises);
    });
  }

  Future<void> _writeRoutineExercises(
    String routineId,
    List<RoutineExerciseDraft> exercises,
  ) async {
    for (var i = 0; i < exercises.length; i++) {
      final e = exercises[i];
      final reId = _uuid.v4();
      await into(routineExercisesTable).insert(
        RoutineExercisesTableCompanion.insert(
          id: reId,
          routineId: routineId,
          exerciseId: e.exerciseId,
          sortOrder: i,
          restSeconds: Value(e.restSeconds),
          supersetGroup: Value(e.supersetGroup),
          notes: Value(e.notes),
        ),
      );
      await batch((b) {
        for (var j = 0; j < e.sets.length; j++) {
          final s = e.sets[j];
          b.insert(
            routineSetsTable,
            RoutineSetsTableCompanion.insert(
              id: _uuid.v4(),
              routineExerciseId: reId,
              sortOrder: j,
              setType: Value(s.setType.wire),
              targetReps: Value(s.targetReps),
              targetWeightKg: Value(s.targetWeightKg),
              targetDurationSeconds: Value(s.targetDurationSeconds),
              targetDistanceM: Value(s.targetDistanceM),
            ),
          );
        }
      });
    }
  }

  Future<void> setRoutineFolder(String routineId, String? folderId) async {
    await (update(routinesTable)..where((t) => t.id.equals(routineId))).write(
      RoutinesTableCompanion(
        folderId: Value(folderId),
        updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  Future<void> deleteRoutine(String routineId) async {
    await (delete(routinesTable)..where((t) => t.id.equals(routineId))).go();
  }

  Future<String> duplicateRoutine(String routineId) async {
    final detail = await getRoutineDetail(routineId);
    if (detail == null) {
      throw StateError('Routine $routineId bestaat niet');
    }
    final draft = draftOf(detail);
    return createRoutine(
      RoutineDraft(
        name: '${detail.routine.name} (kopie)',
        notes: draft.notes,
        folderId: draft.folderId,
        exercises: draft.exercises,
      ),
    );
  }

  // --- The coach's folder ---------------------------------------------------

  /// The folder whose routines the coach may change, or null while there is
  /// none.
  Future<RoutineFolderRow?> coachFolder() =>
      (select(routineFoldersTable)
            ..where((t) => t.isCoach.equals(true))
            ..limit(1))
          .getSingleOrNull();

  /// That folder, made if it is not there yet.
  Future<String> ensureCoachFolder() async {
    final existing = await coachFolder();
    if (existing != null) return existing.id;
    final id = await createFolder('Coach');
    await (update(routineFoldersTable)..where((t) => t.id.equals(id))).write(
      const RoutineFoldersTableCompanion(isCoach: Value(true)),
    );
    return id;
  }

  /// The routines in the coach's folder, in their order.
  Future<List<RoutineRow>> coachRoutines() async {
    final folder = await coachFolder();
    if (folder == null) return const [];
    return (select(routinesTable)
          ..where((t) => t.folderId.equals(folder.id))
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .get();
  }

  // --- Earlier versions -----------------------------------------------------

  /// How many earlier versions a routine keeps. Enough to go back a good
  /// way; not a history of everything forever.
  static const int keptVersions = 20;

  /// Keeps [routineId] as it is now, so it can be put back. [note] says
  /// what was about to change.
  Future<void> keepVersion(String routineId, String note) async {
    final detail = await getRoutineDetail(routineId);
    if (detail == null) return;
    await into(routineVersionsTable).insert(
      RoutineVersionsTableCompanion.insert(
        id: _uuid.v4(),
        routineId: routineId,
        savedAt: DateTime.now().millisecondsSinceEpoch,
        note: Value(note),
        content: jsonEncode(routineContentToJson(draftOf(detail))),
      ),
    );

    final kept =
        await (select(routineVersionsTable)
              ..where((t) => t.routineId.equals(routineId))
              ..orderBy([
                (t) => OrderingTerm.desc(t.savedAt),
                // Two kept in the same millisecond: the later one is newer.
                (t) => OrderingTerm.desc(t.rowId),
              ]))
            .get();
    for (final old in kept.skip(keptVersions)) {
      await (delete(
        routineVersionsTable,
      )..where((t) => t.id.equals(old.id))).go();
    }
  }

  /// The kept versions of [routineId], newest first.
  Stream<List<RoutineVersionRow>> watchVersions(String routineId) =>
      (select(routineVersionsTable)
            ..where((t) => t.routineId.equals(routineId))
            ..orderBy([
              (t) => OrderingTerm.desc(t.savedAt),
              // Two kept in the same millisecond: the later one is newer.
              (t) => OrderingTerm.desc(t.rowId),
            ]))
          .watch();

  /// Puts [versionId] back, after keeping the routine as it is now - so
  /// putting back can itself be undone.
  ///
  /// An exercise that no longer exists is left out rather than failing the
  /// whole version; how many were, comes back.
  Future<int> restoreVersion(String versionId) {
    return transaction(() async {
      final version = await (select(
        routineVersionsTable,
      )..where((t) => t.id.equals(versionId))).getSingleOrNull();
      if (version == null) return 0;
      final current = await getRoutine(version.routineId);
      if (current == null) return 0;

      final draft = routineContentFromJson(
        (jsonDecode(version.content) as Map).cast<String, Object?>(),
        folderId: current.folderId,
        colorIndex: current.colorIndex,
      );
      final known = {
        for (final row
            in await (select(exercisesTable)..where(
                  (t) => t.id.isIn([
                    for (final e in draft.exercises) e.exerciseId,
                  ]),
                ))
                .get())
          row.id,
      };
      final missing = draft.exercises
          .where((e) => !known.contains(e.exerciseId))
          .length;

      await keepVersion(
        version.routineId,
        'Voor je een vorige versie terugzette',
      );
      await updateRoutine(
        version.routineId,
        RoutineDraft(
          name: draft.name,
          notes: draft.notes,
          folderId: draft.folderId,
          colorIndex: draft.colorIndex,
          exercises: [
            for (final e in draft.exercises)
              if (known.contains(e.exerciseId)) e,
          ],
        ),
      );
      return missing;
    });
  }

  Future<void> reorderRoutines(List<String> orderedIds) async {
    await batch((b) {
      for (var i = 0; i < orderedIds.length; i++) {
        b.update(
          routinesTable,
          RoutinesTableCompanion(sortOrder: Value(i)),
          where: (t) => t.id.equals(orderedIds[i]),
        );
      }
    });
  }

  Future<void> markPerformed(String routineId, int at) async {
    await (update(routinesTable)..where((t) => t.id.equals(routineId))).write(
      RoutinesTableCompanion(lastPerformedAt: Value(at)),
    );
  }

  /// Stars a routine, or takes the star away.
  Future<void> setFavourite(String routineId, {required bool favourite}) async {
    await (update(routinesTable)..where((t) => t.id.equals(routineId))).write(
      RoutinesTableCompanion(isFavourite: Value(favourite)),
    );
  }

  /// Plans a routine on a set of weekdays, or on none at all.
  ///
  /// Its own write rather than a field on [RoutineDraft], so that editing the
  /// exercises in a routine cannot quietly unplan it and so that a routine
  /// shared over QR arrives without a schedule attached.
  Future<void> setScheduledDays(String routineId, WeekdaySet days) async {
    await (update(routinesTable)..where((t) => t.id.equals(routineId))).write(
      RoutinesTableCompanion(scheduledDays: Value(days.mask)),
    );
  }

  /// Every routine that is planned on at least one day, in your own order.
  ///
  /// Which day is which is decided by the caller: the whole week is a handful
  /// of rows, and reading them all keeps "what is on tomorrow" a question the
  /// dashboard can answer without going back to the database.
  Stream<List<RoutineRow>> watchScheduledRoutines() => _scheduled().watch();

  /// The same, read once.
  Future<List<RoutineRow>> scheduledRoutines() => _scheduled().get();

  SimpleSelectStatement<$RoutinesTableTable, RoutineRow> _scheduled() =>
      select(routinesTable)
        ..where((t) => t.scheduledDays.isBiggerThanValue(0))
        ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]);

  /// The starred routines, the ones you do most often first.
  ///
  /// You may star as many as you like, but the launcher only has room for a
  /// few, so they are ranked by how many sessions you have actually started
  /// from each - the honest measure of "my usual workout", and one the app
  /// already has without asking. Ties go to the one done most recently, and
  /// then to the order you put them in yourself.
  Future<List<RoutineRow>> favouritesByUse({int limit = 3}) async {
    final rows = await customSelect(
      'SELECT r.id AS id, COUNT(w.id) AS uses '
      'FROM routines r '
      'LEFT JOIN workouts w ON w.routine_id = r.id AND w.ended_at IS NOT NULL '
      'WHERE r.is_favourite = 1 AND r.plan_id IS NULL '
      'GROUP BY r.id '
      'ORDER BY uses DESC, r.last_performed_at DESC, r.sort_order ASC '
      'LIMIT ?',
      variables: [Variable.withInt(limit)],
      readsFrom: {routinesTable, workoutsTable},
    ).get();
    if (rows.isEmpty) return const [];

    final ids = [for (final r in rows) r.read<String>('id')];
    final found = await (select(
      routinesTable,
    )..where((t) => t.id.isIn(ids))).get();
    // The IN query comes back in whatever order sqlite likes; the ranking is
    // the point, so put them back the way they were asked for.
    final byId = {for (final r in found) r.id: r};
    return [
      for (final id in ids)
        if (byId[id] != null) byId[id]!,
    ];
  }

  /// The same ranking, kept up to date.
  ///
  /// Watched rather than read once because both halves move on their own: you
  /// star a routine, and every finished session changes the order underneath.
  Stream<List<RoutineRow>> watchFavouritesByUse({int limit = 3}) {
    return customSelect(
      'SELECT COUNT(*) AS n FROM routines WHERE is_favourite = 1',
      readsFrom: {routinesTable, workoutsTable},
    ).watch().asyncMap((_) => favouritesByUse(limit: limit));
  }

  /// The routine to suggest on the dashboard: the one that has not been done
  /// for the longest time, falling back to the first routine in the list.
  Future<RoutineRow?> suggestedRoutine() => _suggested().getSingleOrNull();

  /// The same, kept up to date.
  ///
  /// Watched rather than read once because every finished session moves it:
  /// the routine you just did is the one you left alone least.
  Stream<RoutineRow?> watchSuggestedRoutine() =>
      _suggested().watchSingleOrNull();

  // The ones never done first, in your own order; then the one done longest
  // ago.
  SimpleSelectStatement<$RoutinesTableTable, RoutineRow> _suggested() =>
      select(routinesTable)
        ..where((t) => t.planId.isNull())
        ..orderBy([
          (t) => OrderingTerm.asc(t.lastPerformedAt.isNotNull()),
          (t) => OrderingTerm.asc(t.lastPerformedAt),
          (t) => OrderingTerm.asc(t.sortOrder),
        ])
        ..limit(1);
}
