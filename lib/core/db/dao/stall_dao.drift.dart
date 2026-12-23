// dart format width=80
// ignore_for_file: type=lint
part of 'stall_dao.dart';

mixin _$StallDaoMixin on DatabaseAccessor<AppDatabase> {
  $ExercisesTableTable get exercisesTable => attachedDatabase.exercisesTable;
  $StallStepsTableTable get stallStepsTable => attachedDatabase.stallStepsTable;
  $RoutineFoldersTableTable get routineFoldersTable =>
      attachedDatabase.routineFoldersTable;
  $RoutinesTableTable get routinesTable => attachedDatabase.routinesTable;
  $WorkoutsTableTable get workoutsTable => attachedDatabase.workoutsTable;
  $ExerciseMachinesTableTable get exerciseMachinesTable =>
      attachedDatabase.exerciseMachinesTable;
  $WorkoutExercisesTableTable get workoutExercisesTable =>
      attachedDatabase.workoutExercisesTable;
  $WorkoutSetsTableTable get workoutSetsTable =>
      attachedDatabase.workoutSetsTable;
  StallDaoManager get managers => StallDaoManager(this);
}

class StallDaoManager {
  final _$StallDaoMixin _db;
  StallDaoManager(this._db);
  $$ExercisesTableTableTableManager get exercisesTable =>
      $$ExercisesTableTableTableManager(
        _db.attachedDatabase,
        _db.exercisesTable,
      );
  $$StallStepsTableTableTableManager get stallStepsTable =>
      $$StallStepsTableTableTableManager(
        _db.attachedDatabase,
        _db.stallStepsTable,
      );
  $$RoutineFoldersTableTableTableManager get routineFoldersTable =>
      $$RoutineFoldersTableTableTableManager(
        _db.attachedDatabase,
        _db.routineFoldersTable,
      );
  $$RoutinesTableTableTableManager get routinesTable =>
      $$RoutinesTableTableTableManager(_db.attachedDatabase, _db.routinesTable);
  $$WorkoutsTableTableTableManager get workoutsTable =>
      $$WorkoutsTableTableTableManager(_db.attachedDatabase, _db.workoutsTable);
  $$ExerciseMachinesTableTableTableManager get exerciseMachinesTable =>
      $$ExerciseMachinesTableTableTableManager(
        _db.attachedDatabase,
        _db.exerciseMachinesTable,
      );
  $$WorkoutExercisesTableTableTableManager get workoutExercisesTable =>
      $$WorkoutExercisesTableTableTableManager(
        _db.attachedDatabase,
        _db.workoutExercisesTable,
      );
  $$WorkoutSetsTableTableTableManager get workoutSetsTable =>
      $$WorkoutSetsTableTableTableManager(
        _db.attachedDatabase,
        _db.workoutSetsTable,
      );
}
