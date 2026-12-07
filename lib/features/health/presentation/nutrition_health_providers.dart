import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/app/app_state.dart';
import '../../../core/db/database.dart';
import '../data/nutrition_health_sync.dart';

final nutritionHealthClientProvider = Provider<NutritionHealthClient>(
  (_) => HealthConnectNutritionClient(),
);

final nutritionHealthSyncProvider = Provider<NutritionHealthSync>((ref) {
  final sync = NutritionHealthSync(
    ref.watch(databaseProvider),
    ref.watch(nutritionHealthClientProvider),
    () => ref.mounted && ref.read(appControllerProvider) is AppReady,
  );
  ref.onDispose(sync.dispose);
  return sync;
});

final nutritionHealthQueueProvider =
    StreamProvider.autoDispose<List<NutritionHealthQueueRow>>(
      (ref) => ref.watch(databaseProvider).nutritionDao.watchHealthQueue(),
    );
