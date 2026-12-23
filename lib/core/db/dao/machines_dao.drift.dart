// dart format width=80
// ignore_for_file: type=lint
part of 'machines_dao.dart';

mixin _$MachinesDaoMixin on DatabaseAccessor<AppDatabase> {
  $ExercisesTableTable get exercisesTable => attachedDatabase.exercisesTable;
  $ExerciseMachinesTableTable get exerciseMachinesTable =>
      attachedDatabase.exerciseMachinesTable;
  $RoutineFoldersTableTable get routineFoldersTable =>
      attachedDatabase.routineFoldersTable;
  $RoutinesTableTable get routinesTable => attachedDatabase.routinesTable;
  $WorkoutsTableTable get workoutsTable => attachedDatabase.workoutsTable;
  $WorkoutExercisesTableTable get workoutExercisesTable =>
      attachedDatabase.workoutExercisesTable;
  $WorkoutSetsTableTable get workoutSetsTable =>
      attachedDatabase.workoutSetsTable;
  MachinesDaoManager get managers => MachinesDaoManager(this);
}

class MachinesDaoManager {
  final _$MachinesDaoMixin _db;
  MachinesDaoManager(this._db);
  $$ExercisesTableTableTableManager get exercisesTable =>
      $$ExercisesTableTableTableManager(
        _db.attachedDatabase,
        _db.exercisesTable,
      );
  $$ExerciseMachinesTableTableTableManager get exerciseMachinesTable =>
      $$ExerciseMachinesTableTableTableManager(
        _db.attachedDatabase,
        _db.exerciseMachinesTable,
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
