import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/features/chat/presentation/coach_screen.dart';
import 'package:fitlog/features/chat/presentation/coach_session.dart';
import 'package:fitlog/features/plans/presentation/plan_coach_parts.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// The conversation runs on behind the field and behind the bar of a running
/// workout, to the end of the page (DECISIONS 402).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  /// What the shell says the bar of a running workout takes.
  const bar = 76.0;
  const page = Size(360, 700);

  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    db = createTestDatabase();
    await db.settingsDao.ensureInitialized();
    await db.settingsDao.setApiKey('AQ.Ab8RNiZhX2Mkg');
    await db.chatDao.createThread('t-1', 'Lang gesprek');
    for (var i = 0; i < 20; i++) {
      await db.chatDao.addMessage(
        id: 'm-$i',
        threadId: 't-1',
        role: i.isEven ? 'user' : 'assistant',
        content: 'Bericht $i\n\nMet nog een regel eronder.',
      );
    }
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> pump(WidgetTester tester, {String? thread}) async {
    tester.view.physicalSize = page;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(bottom: bar);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      wrapWithContainer(container, const CoachScreen(plans: PlanCoachParts())),
    );
    await settleAll(tester);
    if (thread != null) {
      container.read(coachSessionControllerProvider.notifier).show(thread);
      await settleAll(tester);
    }
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  Finder conversation() => find.byType(CustomScrollView);

  /// The rounded field with its two buttons.
  Finder ask() => find.byKey(const ValueKey('ask'));

  double newestBottom(WidgetTester tester) =>
      tester.getRect(find.textContaining('Bericht 19')).bottom;

  testWidgets('een gesprek loopt door tot onderaan', (tester) async {
    await pump(tester, thread: 't-1');

    expect(tester.getRect(conversation()).bottom, page.height);
    // The field itself stays clear of the running workout.
    expect(tester.getRect(ask()).bottom, lessThanOrEqualTo(page.height - bar));
    // And the newest line of the field.
    expect(newestBottom(tester), lessThan(tester.getRect(ask()).top));
    await leave(tester);
  });

  testWidgets('wat je leest schuift achter het veld door', (tester) async {
    await pump(tester, thread: 't-1');
    final before = newestBottom(tester);
    await tester.drag(conversation(), const Offset(0, 120));
    await settleAll(tester);

    expect(newestBottom(tester), greaterThan(before));
    expect(newestBottom(tester), greaterThan(tester.getRect(ask()).top));
    await leave(tester);
  });

  testWidgets('het veld is heel licht doorschijnend', (tester) async {
    await pump(tester, thread: 't-1');
    final box = tester.widget<Container>(ask()).decoration! as BoxDecoration;

    expect(box.color!.a, lessThan(1));
    expect(box.color!.a, greaterThan(0.8));
    // Not the colour of a card, or its edge was gone with one behind it.
    expect(
      box.color!.withValues(alpha: 1),
      isNot(AppTheme.dark.colorScheme.surface),
    );
    await leave(tester);
  });

  testWidgets('groeit het veld, dan blijft het laatste bericht erboven', (
    tester,
  ) async {
    await pump(tester, thread: 't-1');
    final one = tester.getRect(ask()).height;
    await tester.enterText(find.byType(TextField), 'een\ntwee\ndrie\nvier');
    await settleAll(tester);

    expect(tester.getRect(ask()).height, greaterThan(one));
    expect(newestBottom(tester), lessThan(tester.getRect(ask()).top));
    await leave(tester);
  });

  testWidgets('een kort gesprek begint bovenaan', (tester) async {
    await db.chatDao.createThread('t-2', 'Kort');
    await db.chatDao.addMessage(
      id: 'k-1',
      threadId: 't-2',
      role: 'user',
      content: 'Hallo coach',
    );
    await pump(tester, thread: 't-2');

    expect(tester.getRect(find.text('Hallo coach')).top, lessThan(160));
    await leave(tester);
  });

  testWidgets('de voorstellen op een leeg gesprek ook', (tester) async {
    await pump(tester);
    final list = find.ancestor(
      of: find.text('Vraag je coach').first,
      matching: find.byType(ListView),
    );

    expect(tester.getRect(list).bottom, page.height);
    // At the end of them the last one comes clear of the field.
    await tester.drag(list, const Offset(0, -2000));
    await settleAll(tester);
    final last = find.byType(ListTile);
    expect(
      tester.getRect(last.last).bottom,
      lessThan(tester.getRect(ask()).top),
    );
    await leave(tester);
  });

  testWidgets('een letter tekent alleen het veld opnieuw', (tester) async {
    await pump(tester, thread: 't-1');
    await tester.tap(find.byType(TextField));
    await settleAll(tester);
    final painted = <RenderObject>{};
    debugOnProfilePaint = painted.add;
    addTearDown(() => debugOnProfilePaint = null);

    await tester.enterText(find.byType(TextField), 'H');
    await tester.pump();
    debugOnProfilePaint = null;

    expect(painted.whereType<RenderEditable>(), isNotEmpty);
    // Not the conversation behind it.
    expect(painted.whereType<RenderViewportBase>(), isEmpty);
    await leave(tester);
  });
}
