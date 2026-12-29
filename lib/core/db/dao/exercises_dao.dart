import 'package:drift/drift.dart';

import '../database.dart';
import '../models.dart';

part 'exercises_dao.drift.dart';

/// A set of filters for the exercise picker.
class ExerciseFilter {
  const ExerciseFilter({
    this.query = '',
    this.muscles = const {},
    this.mainMuscles = const {},
    this.equipment = const {},
    this.categories = const {},
    this.customCategories = const {},
    this.customOnly = false,
    this.favouritesOnly = false,
    this.includeArchived = false,
  });

  final String query;

  /// Trained by the exercise, as main muscle or along with it.
  final Set<String> muscles;

  /// What the exercise is for. Looking for something for your back, you do
  /// not want everything that happens to touch it.
  final Set<String> mainMuscles;

  /// An exercise without kit on record counts by its category
  /// ([kitOfCategory]).
  final Set<String> equipment;
  final Set<String> categories;

  /// Categories the user named themselves, matched on the exercise's own
  /// label rather than on the built-in category underneath it.
  final Set<String> customCategories;
  final bool customOnly;

  /// Only the exercises you starred.
  final bool favouritesOnly;
  final bool includeArchived;

  bool get isEmpty =>
      query.trim().isEmpty &&
      muscles.isEmpty &&
      mainMuscles.isEmpty &&
      equipment.isEmpty &&
      categories.isEmpty &&
      customCategories.isEmpty &&
      !customOnly &&
      !favouritesOnly;

  ExerciseFilter copyWith({
    String? query,
    Set<String>? muscles,
    Set<String>? mainMuscles,
    Set<String>? equipment,
    Set<String>? categories,
    Set<String>? customCategories,
    bool? customOnly,
    bool? favouritesOnly,
    bool? includeArchived,
  }) {
    return ExerciseFilter(
      query: query ?? this.query,
      muscles: muscles ?? this.muscles,
      mainMuscles: mainMuscles ?? this.mainMuscles,
      equipment: equipment ?? this.equipment,
      categories: categories ?? this.categories,
      customCategories: customCategories ?? this.customCategories,
      customOnly: customOnly ?? this.customOnly,
      favouritesOnly: favouritesOnly ?? this.favouritesOnly,
      includeArchived: includeArchived ?? this.includeArchived,
    );
  }
}

/// The categories that say no more than which kit you use, and that kit as the
/// catalogue names it. The filter had both, so a barbell stood in it twice.
const Map<ExerciseCategory, String> kitOfCategory = {
  ExerciseCategory.barbell: 'halterstang',
  ExerciseCategory.dumbbell: 'dumbbells',
  ExerciseCategory.cable: 'kabel',
  ExerciseCategory.machine: 'machine',
  ExerciseCategory.bodyweight: 'lichaamsgewicht',
};

@DriftAccessor(
  tables: [
    ExercisesTable,
    WorkoutExercisesTable,
    WorkoutsTable,
    CustomMusclesTable,
    CustomEquipmentTable,
    CustomCategoriesTable,
  ],
)
class ExercisesDao extends DatabaseAccessor<AppDatabase>
    with _$ExercisesDaoMixin {
  ExercisesDao(super.db);

  Stream<List<ExerciseRow>> watchExercises([
    ExerciseFilter filter = const ExerciseFilter(),
  ]) {
    return _filtered(filter).watch();
  }

  Future<List<ExerciseRow>> getExercises([
    ExerciseFilter filter = const ExerciseFilter(),
  ]) {
    return _filtered(filter).get();
  }

  SimpleSelectStatement<$ExercisesTableTable, ExerciseRow> _filtered(
    ExerciseFilter filter,
  ) {
    final q = select(exercisesTable);

    if (!filter.includeArchived) {
      q.where((t) => t.isArchived.equals(false));
    }
    final term = filter.query.trim();
    if (term.isNotEmpty) {
      final pattern = '%${term.replaceAll('%', r'\%')}%';

      // Looking for the kit is looking for the exercise: "barbell" should
      // bring up everything you do with one, not only what happens to carry
      // the word in its name. The equipment is stored in Dutch and the type in
      // English, so the term is tried against the stored equipment, the stored
      // type, and the Dutch label the filter chips show for that type.
      final lower = term.toLowerCase();
      final categories = ExerciseCategory.values
          .where(
            (c) =>
                c.wire.contains(lower) ||
                c.label.toLowerCase().contains(lower) ||
                (kitOfCategory[c]?.contains(lower) ?? false),
          )
          .map((c) => c.wire)
          .toSet();

      q.where((t) {
        final matches =
            t.name.like(pattern) |
            t.equipment.like(pattern) |
            t.customCategory.like(pattern);
        return categories.isEmpty
            ? matches
            : matches | t.category.isIn(categories);
      });
    }
    if (filter.muscles.isNotEmpty) {
      // The primary muscle is the one people filter on; secondary muscles are
      // stored as a JSON array and matched textually.
      q.where(
        (t) =>
            t.primaryMuscle.isIn(filter.muscles) |
            filter.muscles
                .map((m) => t.secondaryMuscles.like('%"$m"%'))
                .reduce((a, b) => a | b),
      );
    }
    if (filter.mainMuscles.isNotEmpty) {
      q.where((t) => t.primaryMuscle.isIn(filter.mainMuscles));
    }
    if (filter.equipment.isNotEmpty) {
      final kit = {for (final name in filter.equipment) name.toLowerCase()};
      final categories = {
        for (final MapEntry(:key, :value) in kitOfCategory.entries)
          if (kit.contains(value)) key.wire,
      };
      q.where(
        (t) =>
            t.equipment.lower().isIn(kit) |
            (t.equipment.isNull() & t.category.isIn(categories)),
      );
    }
    // One question, "what kind": your own categories and the built-in ones
    // are answers to it side by side.
    if (filter.categories.isNotEmpty || filter.customCategories.isNotEmpty) {
      q.where(
        (t) =>
            t.category.isIn(filter.categories) |
            t.customCategory.isIn(filter.customCategories),
      );
    }
    if (filter.customOnly) {
      q.where((t) => t.isCustom.equals(true));
    }
    if (filter.favouritesOnly) {
      q.where((t) => t.isFavourite.equals(true));
    }

    q.orderBy([(t) => OrderingTerm.asc(t.name)]);
    return q;
  }

  Future<ExerciseRow?> getById(String id) =>
      (select(exercisesTable)..where((t) => t.id.equals(id))).getSingleOrNull();

  Stream<ExerciseRow?> watchById(String id) => (select(
    exercisesTable,
  )..where((t) => t.id.equals(id))).watchSingleOrNull();

  Future<List<ExerciseRow>> getByIds(Iterable<String> ids) {
    if (ids.isEmpty) return Future.value(const []);
    return (select(exercisesTable)..where((t) => t.id.isIn(ids))).get();
  }

  Future<int> countExercises() async {
    final count = exercisesTable.id.count();
    final row = await (selectOnly(
      exercisesTable,
    )..addColumns([count])).getSingle();
    return row.read(count) ?? 0;
  }

  /// Distinct values present in the catalogue, used to build the filter chips.
  /// Every muscle group you can pick: the ones the catalogue uses plus the
  /// ones you added yourself.
  ///
  /// The union, not one or the other. A group you added stays on the list
  /// before any exercise uses it and after the last one stops; a group the
  /// catalogue uses is there whether or not you ever wrote it down.
  Future<List<String>> distinctPrimaryMuscles() async {
    final rows = await customSelect(
      'SELECT m FROM ('
      '  SELECT DISTINCT primary_muscle AS m FROM exercises '
      '  WHERE is_archived = 0'
      '  UNION SELECT name AS m FROM custom_muscles'
      ') ORDER BY m',
      readsFrom: {exercisesTable, customMusclesTable},
    ).get();
    return rows.map((r) => r.read<String>('m')).toList();
  }

  /// The same for kit.
  Future<List<String>> distinctEquipment() async {
    final rows = await customSelect(
      'SELECT e FROM ('
      '  SELECT DISTINCT equipment AS e FROM exercises '
      '  WHERE is_archived = 0 AND equipment IS NOT NULL'
      '  UNION SELECT name AS e FROM custom_equipment'
      ') ORDER BY e',
      readsFrom: {exercisesTable, customEquipmentTable},
    ).get();
    return rows.map((r) => r.read<String>('e')).toList();
  }

  Stream<List<String>> watchPrimaryMuscles() => customSelect(
    'SELECT m FROM ('
    '  SELECT DISTINCT primary_muscle AS m FROM exercises '
    '  WHERE is_archived = 0'
    '  UNION SELECT name AS m FROM custom_muscles'
    ') ORDER BY m',
    readsFrom: {exercisesTable, customMusclesTable},
  ).watch().map((rows) => [for (final r in rows) r.read<String>('m')]);

  Stream<List<String>> watchEquipment() => customSelect(
    'SELECT e FROM ('
    '  SELECT DISTINCT equipment AS e FROM exercises '
    '  WHERE is_archived = 0 AND equipment IS NOT NULL'
    '  UNION SELECT name AS e FROM custom_equipment'
    ') ORDER BY e',
    readsFrom: {exercisesTable, customEquipmentTable},
  ).watch().map((rows) => [for (final r in rows) r.read<String>('e')]);

  /// Adds a muscle group of your own. Lower case, because that is the key the
  /// colours, the recovery estimate and every exercise row join on.
  Future<void> addCustomMuscle(String name) async {
    final trimmed = name.trim().toLowerCase();
    if (trimmed.isEmpty) return;
    await into(customMusclesTable).insertOnConflictUpdate(
      CustomMusclesTableCompanion.insert(
        name: trimmed,
        createdAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  Future<void> addCustomEquipment(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    await into(customEquipmentTable).insertOnConflictUpdate(
      CustomEquipmentTableCompanion.insert(
        name: trimmed,
        createdAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  /// A category of the user's own, and the built-in one it counts as.
  Future<void> addCustomCategory(String name, String base) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    await into(customCategoriesTable).insertOnConflictUpdate(
      CustomCategoriesTableCompanion.insert(
        name: trimmed,
        base: base,
        createdAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  Future<void> removeCustomCategory(String name) async {
    await (delete(
      customCategoriesTable,
    )..where((t) => t.name.equals(name))).go();
  }

  Future<void> removeCustomMuscle(String name) async {
    await (delete(customMusclesTable)..where((t) => t.name.equals(name))).go();
  }

  Future<void> removeCustomEquipment(String name) async {
    await (delete(
      customEquipmentTable,
    )..where((t) => t.name.equals(name))).go();
  }

  /// Which of your own entries are still only yours, and which the catalogue
  /// has since taken over.
  Stream<List<CustomMuscleRow>> watchCustomMuscles() => (select(
    customMusclesTable,
  )..orderBy([(t) => OrderingTerm.asc(t.name)])).watch();

  Stream<List<CustomEquipmentRow>> watchCustomEquipment() => (select(
    customEquipmentTable,
  )..orderBy([(t) => OrderingTerm.asc(t.name)])).watch();

  Stream<List<CustomCategoryRow>> watchCustomCategories() => (select(
    customCategoriesTable,
  )..orderBy([(t) => OrderingTerm.asc(t.name)])).watch();

  Future<List<CustomCategoryRow>> customCategories() => (select(
    customCategoriesTable,
  )..orderBy([(t) => OrderingTerm.asc(t.name)])).get();

  /// How many exercises use a muscle group, primary or secondary.
  ///
  /// Removing one that is in use would leave those exercises pointing at a
  /// name nothing else knows.
  Future<int> exercisesUsingMuscle(String name) async {
    final rows = await customSelect(
      'SELECT COUNT(*) AS n FROM exercises '
      'WHERE is_archived = 0 AND (primary_muscle = ? '
      "OR secondary_muscles LIKE '%\"' || ? || '\"%')",
      variables: [Variable.withString(name), Variable.withString(name)],
      readsFrom: {exercisesTable},
    ).getSingle();
    return rows.read<int>('n');
  }

  Future<int> exercisesUsingEquipment(String name) async {
    final rows = await customSelect(
      'SELECT COUNT(*) AS n FROM exercises '
      'WHERE is_archived = 0 AND equipment = ?',
      variables: [Variable.withString(name)],
      readsFrom: {exercisesTable},
    ).getSingle();
    return rows.read<int>('n');
  }

  Future<int> exercisesUsingCategory(String name) async {
    final rows = await customSelect(
      'SELECT COUNT(*) AS n FROM exercises '
      'WHERE is_archived = 0 AND custom_category = ?',
      variables: [Variable.withString(name)],
      readsFrom: {exercisesTable},
    ).getSingle();
    return rows.read<int>('n');
  }

  /// The exercises used most recently, newest first.
  Future<List<String>> recentExerciseIds({int limit = 12}) async {
    final rows = await customSelect(
      'SELECT we.exercise_id AS id, MAX(w.started_at) AS last_used '
      'FROM workout_exercises we '
      'JOIN workouts w ON w.id = we.workout_id '
      'GROUP BY we.exercise_id ORDER BY last_used DESC LIMIT ?',
      variables: [Variable.withInt(limit)],
      readsFrom: {workoutExercisesTable, workoutsTable},
    ).get();
    return rows.map((r) => r.read<String>('id')).toList();
  }

  /// What you did yourself for the same main muscle as [exerciseId] in the
  /// last year, and could do in its place: most sessions first, then by name.
  /// Not what is in [exclude] or archived (DECISIONS 344, 392).
  Future<List<ExerciseRow>> doneInsteadOf(
    String exerciseId, {
    Set<String> exclude = const {},
    required DateTime now,
    int limit = 10,
  }) async {
    final out = {exerciseId, ...exclude};
    final yearAgo = DateTime(now.year - 1, now.month, now.day);
    final rows = await customSelect(
      'SELECT e.* FROM exercises e '
      'JOIN exercises old ON old.id = ? '
      'JOIN ('
      '  SELECT we.exercise_id AS id, COUNT(DISTINCT w.id) AS times '
      '  FROM workouts w '
      '  JOIN workout_exercises we ON we.workout_id = w.id '
      '  WHERE w.ended_at IS NOT NULL AND w.started_at >= ? '
      '  AND EXISTS (SELECT 1 FROM workout_sets ws '
      '    WHERE ws.workout_exercise_id = we.id AND ws.is_completed = 1) '
      '  GROUP BY we.exercise_id'
      ') done ON done.id = e.id '
      'WHERE e.primary_muscle = old.primary_muscle AND e.is_archived = 0 '
      'AND e.id NOT IN (${List.filled(out.length, '?').join(', ')}) '
      'ORDER BY done.times DESC, e.name COLLATE NOCASE LIMIT ?',
      variables: [
        Variable.withString(exerciseId),
        Variable.withInt(yearAgo.millisecondsSinceEpoch),
        for (final id in out) Variable.withString(id),
        Variable.withInt(limit),
      ],
    ).get();
    return [for (final row in rows) exercisesTable.map(row.data)];
  }

  /// Every frame file a user-made exercise points at.
  ///
  /// The startup reconcile needs these: the frames live in the same directory
  /// as the progress photos, so without them they look like orphans and get
  /// deleted.
  Future<Set<String>> imageFileNames() async {
    final query = selectOnly(exercisesTable)
      ..addColumns([exercisesTable.startImageFile, exercisesTable.endImageFile])
      ..where(
        exercisesTable.startImageFile.isNotNull() |
            exercisesTable.endImageFile.isNotNull(),
      );
    final rows = await query.get();
    return {
      for (final row in rows) ...[
        row.read(exercisesTable.startImageFile),
        row.read(exercisesTable.endImageFile),
      ],
    }.whereType<String>().toSet();
  }

  /// Clears one frame that no longer has a file behind it.
  Future<void> clearImageFile(String fileName) async {
    await (update(exercisesTable)
          ..where((t) => t.startImageFile.equals(fileName)))
        .write(const ExercisesTableCompanion(startImageFile: Value(null)));
    await (update(exercisesTable)
          ..where((t) => t.endImageFile.equals(fileName)))
        .write(const ExercisesTableCompanion(endImageFile: Value(null)));
  }

  Future<void> insertExercise(ExercisesTableCompanion exercise) =>
      into(exercisesTable).insert(exercise);

  /// Inserts the whole bundled catalogue in one transaction.
  /// The catalogue in; an exercise that is there already stays as it is.
  Future<void> insertSeed(List<ExercisesTableCompanion> exercises) async {
    await batch(
      (b) => b.insertAll(
        exercisesTable,
        exercises,
        mode: InsertMode.insertOrIgnore,
      ),
    );
  }

  Future<void> updateExercise(
    String id,
    ExercisesTableCompanion changes,
  ) async {
    await (update(
      exercisesTable,
    )..where((t) => t.id.equals(id))).write(changes);
  }

  /// Changes how an exercise is done, and remembers that you said so.
  ///
  /// Also for exercises from the catalogue, which is the point: when the
  /// bundled type is wrong there is no other way to put it right, and waiting
  /// for a new version of the app is not one. The mark keeps a later catalogue
  /// correction from quietly undoing the choice.
  Future<void> setCategory(
    String id,
    CategoryChoice category, {
    Value<String?> equipment = const Value.absent(),
  }) async {
    await (update(exercisesTable)..where((t) => t.id.equals(id))).write(
      ExercisesTableCompanion(
        category: Value(category.base.wire),
        customCategory: Value(category.name),
        equipment: equipment,
        categoryOverridden: const Value(true),
      ),
    );
  }

  /// Sets the weight you work towards on an exercise, or takes it away.
  Future<void> setGoal(String id, double? kg) async {
    await (update(exercisesTable)..where((t) => t.id.equals(id))).write(
      ExercisesTableCompanion(goalKg: Value(kg)),
    );
  }

  /// Gives those of [ids] that are new to you the pulley the settings say:
  /// a cable or machine exercise you never did, that is in no routine yet and
  /// has no pulley of its own. For anything else its weights already mean
  /// something (DECISIONS 372).
  Future<void> settlePulleys(Iterable<String> ids) async {
    final settings = await db.settingsDao.getSettings();
    if (settings.defaultPulley == 1) return;
    final fresh = [
      for (final row in await getByIds(ids))
        if (row.pulley == null && row.showsPulley(settings)) row.id,
    ];
    for (final id in fresh) {
      await customUpdate(
        'UPDATE exercises SET pulley = ? WHERE id = ? '
        'AND NOT EXISTS (SELECT 1 FROM workout_exercises WHERE exercise_id = ?) '
        'AND NOT EXISTS (SELECT 1 FROM routine_exercises WHERE exercise_id = ?)',
        variables: [
          Variable.withReal(settings.defaultPulley),
          Variable.withString(id),
          Variable.withString(id),
          Variable.withString(id),
        ],
        updates: {exercisesTable},
      );
    }
  }

  /// The exercises whose pulley the settings list: those with one of their
  /// own, and those you did on a stack the settings show it for.
  Stream<List<ExerciseRow>> watchWithPulley() => customSelect(
    'SELECT e.* FROM exercises e '
    'WHERE e.is_archived = 0 AND (e.pulley IS NOT NULL OR ('
    "((e.category = 'cable' AND COALESCE(e.equipment, '') != 'weerstandsbanden'"
    ' AND (SELECT pulley_on_cables FROM app_settings LIMIT 1) = 1) '
    "OR (e.category = 'machine' "
    'AND (SELECT pulley_on_machines FROM app_settings LIMIT 1) = 1)) '
    'AND EXISTS (SELECT 1 FROM workout_exercises we '
    'JOIN workouts w ON w.id = we.workout_id '
    'WHERE we.exercise_id = e.id AND w.ended_at IS NOT NULL))) '
    'ORDER BY e.name COLLATE NOCASE',
    readsFrom: {
      exercisesTable,
      db.appSettingsTable,
      db.workoutExercisesTable,
      db.workoutsTable,
    },
  ).watch().map((rows) => [for (final r in rows) exercisesTable.map(r.data)]);

  /// The goals there are, by exercise.
  Stream<Map<String, double>> watchGoals() =>
      (select(exercisesTable)..where((t) => t.goalKg.isNotNull())).watch().map(
        (rows) => {for (final row in rows) row.id: row.goalKg!},
      );

  Future<void> setFavourite(String id, {required bool favourite}) async {
    await (update(exercisesTable)..where((t) => t.id.equals(id))).write(
      ExercisesTableCompanion(isFavourite: Value(favourite)),
    );
  }

  Future<void> setArchived(String id, {required bool archived}) async {
    await (update(exercisesTable)..where((t) => t.id.equals(id))).write(
      ExercisesTableCompanion(isArchived: Value(archived)),
    );
  }

  /// Only ever used for exercises the user created that were never logged.
  Future<int> deleteExercise(String id) =>
      (delete(exercisesTable)..where((t) => t.id.equals(id))).go();

  Future<int> timesUsed(String exerciseId) async {
    final count = workoutExercisesTable.id.count();
    final row =
        await (selectOnly(workoutExercisesTable)
              ..addColumns([count])
              ..where(workoutExercisesTable.exerciseId.equals(exerciseId)))
            .getSingle();
    return row.read(count) ?? 0;
  }

  /// Whether a routine holds [exerciseId]: then it cannot go, or the
  /// routine points at nothing (DECISIONS 283).
  Future<bool> inAnyRoutine(String exerciseId) async {
    final routineExercisesTable = attachedDatabase.routineExercisesTable;
    final count = routineExercisesTable.id.count();
    final row =
        await (selectOnly(routineExercisesTable)
              ..addColumns([count])
              ..where(routineExercisesTable.exerciseId.equals(exerciseId)))
            .getSingle();
    return (row.read(count) ?? 0) > 0;
  }
}
