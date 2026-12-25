// dart format width=80
// ignore_for_file: type=lint
part of 'health_dao.dart';

mixin _$HealthDaoMixin on DatabaseAccessor<AppDatabase> {
  $SleepEntriesTableTable get sleepEntriesTable =>
      attachedDatabase.sleepEntriesTable;
  $BodyMeasurementsTableTable get bodyMeasurementsTable =>
      attachedDatabase.bodyMeasurementsTable;
  $DailyVitalsTableTable get dailyVitalsTable =>
      attachedDatabase.dailyVitalsTable;
  $CardioSessionsTableTable get cardioSessionsTable =>
      attachedDatabase.cardioSessionsTable;
  $CardioMachinesTableTable get cardioMachinesTable =>
      attachedDatabase.cardioMachinesTable;
  $CardioWorkoutsTableTable get cardioWorkoutsTable =>
      attachedDatabase.cardioWorkoutsTable;
  $RoutineFoldersTableTable get routineFoldersTable =>
      attachedDatabase.routineFoldersTable;
  $RoutinesTableTable get routinesTable => attachedDatabase.routinesTable;
  $WorkoutsTableTable get workoutsTable => attachedDatabase.workoutsTable;
  HealthDaoManager get managers => HealthDaoManager(this);
}

class HealthDaoManager {
  final _$HealthDaoMixin _db;
  HealthDaoManager(this._db);
  $$SleepEntriesTableTableTableManager get sleepEntriesTable =>
      $$SleepEntriesTableTableTableManager(
        _db.attachedDatabase,
        _db.sleepEntriesTable,
      );
  $$BodyMeasurementsTableTableTableManager get bodyMeasurementsTable =>
      $$BodyMeasurementsTableTableTableManager(
        _db.attachedDatabase,
        _db.bodyMeasurementsTable,
      );
  $$DailyVitalsTableTableTableManager get dailyVitalsTable =>
      $$DailyVitalsTableTableTableManager(
        _db.attachedDatabase,
        _db.dailyVitalsTable,
      );
  $$CardioSessionsTableTableTableManager get cardioSessionsTable =>
      $$CardioSessionsTableTableTableManager(
        _db.attachedDatabase,
        _db.cardioSessionsTable,
      );
  $$CardioMachinesTableTableTableManager get cardioMachinesTable =>
      $$CardioMachinesTableTableTableManager(
        _db.attachedDatabase,
        _db.cardioMachinesTable,
      );
  $$CardioWorkoutsTableTableTableManager get cardioWorkoutsTable =>
      $$CardioWorkoutsTableTableTableManager(
        _db.attachedDatabase,
        _db.cardioWorkoutsTable,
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
