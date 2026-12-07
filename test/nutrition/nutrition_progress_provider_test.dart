import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/calc/nutrition.dart';
import 'package:fitlog/core/db/dao/nutrition_dao.dart';
import 'package:fitlog/core/db/enums.dart';
import 'package:fitlog/core/providers/core_providers.dart';
import 'package:fitlog/features/progress/presentation/progress_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/helpers.dart';

void main() {
  test(
    'intake and latest daily weight follow the 04:00 training day',
    () async {
      final db = createTestDatabase();
      addTearDown(db.close);
      final container = ProviderContainer(
        overrides: [databaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);
      final clock = container.read(currentDayProvider.notifier);
      final beforeTurn = DateTime(2026, 12, 1, 3, 59);
      final afterTurn = DateTime(2026, 12, 1, 4);
      clock.refresh(beforeTurn);

      Future<void> log(
        int day,
        List<Macros> macros,
      ) => db.nutritionDao.logEntries(
        [for (final value in macros) EntryDraft(name: 'Test', macros: value)],
        day: day,
        meal: Meal.snack,
        source: EntrySource.quick,
      );
      await log(20261102, [const Macros(kcal: 9, protein: 1)]);
      await log(20261103, [const Macros(kcal: 50, protein: 0)]);
      await log(nutritionDay(beforeTurn), [
        const Macros(kcal: 100),
        const Macros(kcal: 40, protein: 10),
      ]);
      await log(nutritionDay(afterTurn), [const Macros(kcal: 200)]);

      Future<void> weigh(DateTime at, double value) =>
          db.recordsDao.addMeasurement(
            type: MeasurementType.weight,
            value: value,
            measuredAt: at,
          );
      await weigh(DateTime(2026, 11, 30, 18), 80);
      await weigh(beforeTurn, 81);
      await weigh(afterTurn, 82);
      await db.recordsDao.addMeasurement(
        type: MeasurementType.waist,
        value: 83,
        measuredAt: afterTurn,
      );

      final intake = container.listen(
        nutritionProgressIntakeProvider,
        (_, _) {},
      );
      final weights = container.listen(
        nutritionProgressWeightsProvider,
        (_, _) {},
      );
      final before = await container.read(
        nutritionProgressIntakeProvider.future,
      );
      await container.read(bodyWeightSeriesProvider.future);

      expect(before, hasLength(28));
      expect(before.first.date, DateTime(2026, 11, 3));
      expect(before.first.protein, 0);
      expect(before[1].date, DateTime(2026, 11, 4));
      expect(before[1].kcal, isNull);
      expect(before[1].protein, isNull);
      expect(before.last.date, DateTime(2026, 11, 30));
      expect(before.last.kcal, 140);
      expect(before.last.protein, 10);
      expect(before.last.proteinIncomplete, isTrue);
      expect(weights.read().map((p) => (p.at, p.value)), [
        (DateTime(2026, 11, 30), 81.0),
      ]);

      clock.refresh(afterTurn);
      final after = await container.read(
        nutritionProgressIntakeProvider.future,
      );
      expect(intake.read().requireValue, after);
      expect(after, hasLength(28));
      expect(after.first.date, DateTime(2026, 11, 4));
      expect(after.last.date, DateTime(2026, 12, 1));
      expect(after.last.kcal, 200);
      expect(after.last.protein, isNull);
      expect(weights.read().map((p) => (p.at, p.value)), [
        (DateTime(2026, 11, 30), 81.0),
        (DateTime(2026, 12, 1), 82.0),
      ]);
    },
  );
}
