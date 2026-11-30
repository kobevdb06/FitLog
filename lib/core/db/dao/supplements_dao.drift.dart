// dart format width=80
// ignore_for_file: type=lint
part of 'supplements_dao.dart';

mixin _$SupplementsDaoMixin on DatabaseAccessor<AppDatabase> {
  $SupplementsTableTable get supplementsTable =>
      attachedDatabase.supplementsTable;
  $SupplementMomentsTableTable get supplementMomentsTable =>
      attachedDatabase.supplementMomentsTable;
  $SupplementIntakesTableTable get supplementIntakesTable =>
      attachedDatabase.supplementIntakesTable;
  $RoutineFoldersTableTable get routineFoldersTable =>
      attachedDatabase.routineFoldersTable;
  $RoutinesTableTable get routinesTable => attachedDatabase.routinesTable;
  $WorkoutsTableTable get workoutsTable => attachedDatabase.workoutsTable;
  SupplementsDaoManager get managers => SupplementsDaoManager(this);
}

class SupplementsDaoManager {
  final _$SupplementsDaoMixin _db;
  SupplementsDaoManager(this._db);
  $$SupplementsTableTableTableManager get supplementsTable =>
      $$SupplementsTableTableTableManager(
        _db.attachedDatabase,
        _db.supplementsTable,
      );
  $$SupplementMomentsTableTableTableManager get supplementMomentsTable =>
      $$SupplementMomentsTableTableTableManager(
        _db.attachedDatabase,
        _db.supplementMomentsTable,
      );
  $$SupplementIntakesTableTableTableManager get supplementIntakesTable =>
      $$SupplementIntakesTableTableTableManager(
        _db.attachedDatabase,
        _db.supplementIntakesTable,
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
