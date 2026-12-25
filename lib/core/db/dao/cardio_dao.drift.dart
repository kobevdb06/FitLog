// dart format width=80
// ignore_for_file: type=lint
part of 'cardio_dao.dart';

mixin _$CardioDaoMixin on DatabaseAccessor<AppDatabase> {
  $CardioMachinesTableTable get cardioMachinesTable =>
      attachedDatabase.cardioMachinesTable;
  $CardioValuesTableTable get cardioValuesTable =>
      attachedDatabase.cardioValuesTable;
  $CardioWorkoutsTableTable get cardioWorkoutsTable =>
      attachedDatabase.cardioWorkoutsTable;
  $CardioChangesTableTable get cardioChangesTable =>
      attachedDatabase.cardioChangesTable;
  $CardioResultsTableTable get cardioResultsTable =>
      attachedDatabase.cardioResultsTable;
  $RoutineFoldersTableTable get routineFoldersTable =>
      attachedDatabase.routineFoldersTable;
  $RoutinesTableTable get routinesTable => attachedDatabase.routinesTable;
  $WorkoutsTableTable get workoutsTable => attachedDatabase.workoutsTable;
  CardioDaoManager get managers => CardioDaoManager(this);
}

class CardioDaoManager {
  final _$CardioDaoMixin _db;
  CardioDaoManager(this._db);
  $$CardioMachinesTableTableTableManager get cardioMachinesTable =>
      $$CardioMachinesTableTableTableManager(
        _db.attachedDatabase,
        _db.cardioMachinesTable,
      );
  $$CardioValuesTableTableTableManager get cardioValuesTable =>
      $$CardioValuesTableTableTableManager(
        _db.attachedDatabase,
        _db.cardioValuesTable,
      );
  $$CardioWorkoutsTableTableTableManager get cardioWorkoutsTable =>
      $$CardioWorkoutsTableTableTableManager(
        _db.attachedDatabase,
        _db.cardioWorkoutsTable,
      );
  $$CardioChangesTableTableTableManager get cardioChangesTable =>
      $$CardioChangesTableTableTableManager(
        _db.attachedDatabase,
        _db.cardioChangesTable,
      );
  $$CardioResultsTableTableTableManager get cardioResultsTable =>
      $$CardioResultsTableTableTableManager(
        _db.attachedDatabase,
        _db.cardioResultsTable,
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
}
