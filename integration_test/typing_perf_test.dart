/// Hoe lang duurt één letter in het veld van de coach, naast een kaal veld?
///
/// Draaien, op een emulator:
///   flutter drive --driver=test_driver/integration_test.dart
///     --target=integration_test/typing_perf_test.dart -d DEVICE --profile
library;

import 'package:drift/native.dart';
import 'package:fitlog/core/app/app_controller.dart';
import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/features/chat/presentation/coach_screen.dart';
import 'package:fitlog/features/chat/presentation/coach_session.dart';
import 'package:fitlog/features/plans/presentation/plan_coach_parts.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final frames = <FrameTiming>[];

  Future<void> rust(WidgetTester tester, int times) async {
    for (var i = 0; i < times; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<String> typ(WidgetTester tester) async {
    final field = find.byType(TextField);
    await tester.tap(field);
    await rust(tester, 20);
    await tester.enterText(field, 'a');
    await rust(tester, 15);
    frames.clear();
    var text = 'a';
    for (var i = 0; i < 40; i++) {
      text += i % 6 == 5 ? ' ' : 'e';
      await tester.enterText(field, text);
      await tester.pump(const Duration(milliseconds: 120));
    }
    await rust(tester, 15);
    // Alleen de frames waarin iets getekend is.
    String mid(Duration Function(FrameTiming) of) {
      final all = [for (final f in frames) of(f).inMicroseconds / 1000]..sort();
      if (all.isEmpty) return '-';
      return '${all[all.length ~/ 2].toStringAsFixed(1)}/'
          '${all[(all.length * 0.9).floor()].toStringAsFixed(1)}';
    }

    return 'frames ${frames.length}, bouw ${mid((f) => f.buildDuration)}, '
        'raster ${mid((f) => f.rasterDuration)}, '
        'totaal ${mid((f) => f.totalSpan)} (midden/90%)';
  }

  testWidgets('typen', (tester) async {
    Intl.defaultLocale = 'nl';
    await initializeDateFormatting('nl');
    binding.addTimingsCallback(frames.addAll);
    final db = AppDatabase(NativeDatabase.memory());
    await db.settingsDao.ensureInitialized();
    await db.settingsDao.setApiKey('AQ.Ab8RNiZhX2Mkg');
    await db.chatDao.createThread('lang', 'Lang gesprek');
    for (var i = 0; i < 30; i++) {
      await db.chatDao.addMessage(
        id: 'm$i',
        threadId: 'lang',
        role: i.isEven ? 'user' : 'assistant',
        content: i.isEven
            ? 'Hoeveel sets doe ik best?'
            : 'Ongeveer **tien tot twintig** sets per week.\n\n- borst\n- rug\n'
                  '- benen\n\nVerdeel ze over twee dagen en rust genoeg.',
      );
    }
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    Future<void> show(Widget home) => tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.dark,
          locale: const Locale('nl'),
          supportedLocales: const [Locale('nl')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: home,
        ),
      ),
    );

    final uit = <String, dynamic>{};
    await show(const Scaffold(body: SafeArea(child: TextField())));
    await rust(tester, 20);
    uit['kaal veld'] = await typ(tester);
    await show(const CoachScreen(plans: PlanCoachParts()));
    await rust(tester, 30);
    uit['coach, leeg'] = await typ(tester);
    container.read(coachSessionControllerProvider.notifier).show('lang');
    await rust(tester, 30);
    uit['coach, lang gesprek'] = await typ(tester);
    uit.forEach((k, v) => debugPrint('METING $k: $v'));
    binding.reportData = uit;
  });
}
