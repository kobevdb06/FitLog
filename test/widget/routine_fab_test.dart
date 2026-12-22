import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/db/models.dart';
import 'package:fitlog/features/routines/presentation/routine_detail_screen.dart';
import 'package:fitlog/features/routines/presentation/routine_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// `Start workout`, at the bottom of the page of a routine.
///
/// It needs nothing but the id, so it is there from the first frame, and it
/// is not there for a routine that is gone.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  late AppDatabase db;
  late ProviderContainer container;
  late String routineId;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    routineId = await db.routinesDao.createRoutine(
      const RoutineDraft(name: 'Push', exercises: []),
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> pumpDetail(WidgetTester tester, String id) async {
    await tester.pumpWidget(
      wrapWithContainer(container, RoutineDetailScreen(routineId: id)),
    );
  }

  testWidgets('it is there while the routine is still being read', (
    tester,
  ) async {
    // Held in the loading state on purpose: in a test the database answers
    // before the first assertion, and this is exactly the moment that broke.
    final loading = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        routineDetailProvider(routineId)
            .overrideWith((ref) => const Stream<RoutineDetail?>.empty()),
      ],
    );
    addTearDown(loading.dispose);

    await tester.pumpWidget(
      wrapWithContainer(loading, RoutineDetailScreen(routineId: routineId)),
    );
    await tester.pump();

    expect(find.text('Start workout'), findsOneWidget);
  });

  testWidgets('and stays once the routine has been read', (tester) async {
    await pumpDetail(tester, routineId);
    await tester.pumpAndSettle();

    expect(find.text('Start workout'), findsOneWidget);
  });

  testWidgets('but not for a routine that is gone', (tester) async {
    await pumpDetail(tester, 'bestaat-niet');
    await tester.pumpAndSettle();

    expect(find.text('Routine niet gevonden'), findsOneWidget);
    expect(
      find.text('Start workout'),
      findsNothing,
      reason: 'er valt niets te starten',
    );
  });
}
