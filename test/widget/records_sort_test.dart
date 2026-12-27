import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/features/progress/presentation/records_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  testWidgets(
    'the highest value never puts metres above kilos (DECISIONS 368)',
    (tester) async {
      final db = createTestDatabase();
      addTearDown(db.close);
      await db.settingsDao.ensureInitialized();
      for (final (id, type, value) in [
        ('Loop', PrType.maxDistance, 5000.0),
        ('Bankdrukken', PrType.maxWeight, 80.0),
        ('Squat', PrType.maxWeight, 120.0),
      ]) {
        await db.exercisesDao.insertExercise(
          ExercisesTableCompanion.insert(
            id: id,
            name: id,
            primaryMuscle: 'borst',
            category: ExerciseCategory.barbell.wire,
            createdAt: 0,
          ),
        );
        await db
            .into(db.personalRecordsTable)
            .insert(
              PersonalRecordsTableCompanion.insert(
                id: id,
                exerciseId: id,
                recordType: type.wire,
                value: value,
                achievedAt: 0,
              ),
            );
      }
      final container = ProviderContainer(
        overrides: [databaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        wrapWithContainer(container, const RecordsScreen()),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Volgorde'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hoogste waarde'));
      await tester.pumpAndSettle();

      double top(String text) => tester.getTopLeft(find.text(text).last).dy;
      expect(top('Met gewicht'), lessThan(top('Squat')));
      expect(top('Squat'), lessThan(top('Bankdrukken')));
      expect(top('Bankdrukken'), lessThan(top('Zonder gewicht')));
      expect(top('Zonder gewicht'), lessThan(top('Loop')));
    },
  );
}
