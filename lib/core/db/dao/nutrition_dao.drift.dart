// dart format width=80
// ignore_for_file: type=lint
part of 'nutrition_dao.dart';

mixin _$NutritionDaoMixin on DatabaseAccessor<AppDatabase> {
  $FoodsTableTable get foodsTable => attachedDatabase.foodsTable;
  $FoodEntriesTableTable get foodEntriesTable =>
      attachedDatabase.foodEntriesTable;
  NutritionDaoManager get managers => NutritionDaoManager(this);
}

class NutritionDaoManager {
  final _$NutritionDaoMixin _db;
  NutritionDaoManager(this._db);
  $$FoodsTableTableTableManager get foodsTable =>
      $$FoodsTableTableTableManager(_db.attachedDatabase, _db.foodsTable);
  $$FoodEntriesTableTableTableManager get foodEntriesTable =>
      $$FoodEntriesTableTableTableManager(
        _db.attachedDatabase,
        _db.foodEntriesTable,
      );
}
