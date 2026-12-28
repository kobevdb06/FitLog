import 'dart:async';

import 'package:fitlog/core/db/database.dart';
import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/core/widgets/app_hero.dart';
import 'package:fitlog/core/widgets/exercise_figure.dart';
import 'package:fitlog/core/widgets/exercise_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const _squat = '4ccd959a-eb77-57f5-81d1-6e7d73a2859c';

/// Android's side of the channel: it writes down what it is asked.
class _Android {
  final calls = <MethodCall>[];
  final alive = <int>{};
  var _next = 7;

  /// Held back, for what happens before the first picture is there.
  Completer<void>? wait;

  /// A phone that cannot draw it.
  bool broken = false;

  Future<Object?> answer(MethodCall call) async {
    calls.add(call);
    switch (call.method) {
      case 'create':
        await wait?.future;
        if (broken) throw PlatformException(code: 'figure');
        alive.add(_next);
        return _next++;
      case 'dispose':
        alive.remove((call.arguments as Map)['id']);
    }
    return null;
  }

  List<Object?> argument(String method, String name) => [
    for (final call in calls)
      if (call.method == method && (call.arguments as Map).containsKey(name))
        (call.arguments as Map)[name],
  ];

  /// Whether the last thing asked was to move.
  bool get playing => argument('set', 'playing').lastOrNull as bool? ?? false;
}

/// An exercise that moves in 3D instead of two photos (DECISIONS 393).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initialiseTestLocale);

  const channel = MethodChannel('be.fitlog.app/figure');
  late _Android android;

  setUp(() {
    android = _Android();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, android.answer);
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
  });

  ExerciseRow exercise({String id = _squat, bool isCustom = false}) =>
      ExerciseRow(
        stallMuted: false,
        id: id,
        name: 'Barbell Squat',
        primaryMuscle: 'quadriceps',
        secondaryMuscles: '[]',
        equipment: null,
        category: 'barbell',
        instructions: null,
        isCustom: isCustom,
        imagesGenerated: false,
        categoryOverridden: false,
        isArchived: false,
        isFavourite: false,
        createdAt: 0,
      );

  const manifest = ExerciseImageManifest(
    format: 'webp',
    animated: {_squat, 'other'},
    staticOnly: {},
    withoutImages: {},
  );

  Widget page({
    ExerciseRow? row,
    ThemeData? theme,
    bool ticking = true,
    Widget? below,
    ScrollController? controller,
  }) => appFrame(
    Material(
      child: TickerMode(
        enabled: ticking,
        child: ListView(
          controller: controller,
          children: [
            ExerciseAnimation(exercise: row ?? exercise(), manifest: manifest),
            ?below,
          ],
        ),
      ),
    ),
    theme: theme,
  );

  List<String> assets(WidgetTester tester) => [
    for (final image in tester.widgetList<Image>(find.byType(Image)))
      switch (image.image) {
        ResizeImage(:final AssetImage imageProvider) => imageProvider.assetName,
        AssetImage(:final assetName) => assetName,
        _ => '',
      },
  ];

  final play = find.byIcon(Icons.play_arrow_rounded);

  testWidgets('the squat moves in 3D', (tester) async {
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();

    expect(tester.widget<Texture>(find.byType(Texture)).textureId, 7);
    expect(android.argument('create', 'movement'), ['squat']);
    expect(android.playing, isTrue);
    expect(play, findsNothing);
  });

  testWidgets('it is drawn in as many pixels as it takes on screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();

    expect(android.argument('create', 'width'), [1080]);
    expect(android.argument('create', 'height'), [810]);
  });

  testWidgets('until the first picture is there, a still stands in', (
    tester,
  ) async {
    android.wait = Completer();
    await tester.pumpWidget(page());
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(Texture), findsNothing);
    expect(assets(tester), ['assets/figure/squat_dark.webp']);

    android.wait!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(Texture), findsOneWidget);
  });

  // Android fits the whole height of the figure in a lower frame, such as the
  // sheet during a workout. A still that fills it would be cut off, and would
  // jump as soon as the figure starts to move.
  testWidgets('the still is as large as the figure that moves', (tester) async {
    android.wait = Completer();
    await tester.pumpWidget(
      appFrame(
        Material(
          child: ListView(
            children: [
              ExerciseAnimation(
                exercise: exercise(),
                manifest: manifest,
                height: 180,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));

    final still = find.byType(Image);
    final frame = tester.getSize(still);
    expect(frame.height, 180);
    expect(frame.width, greaterThan(240));
    final fitted = applyBoxFit(
      tester.widget<Image>(still).fit!,
      const Size(1080, 810),
      frame,
    );
    expect(fitted.source, const Size(1080, 810), reason: 'nothing cut off');
    expect(fitted.destination, const Size(240, 180));

    android.wait!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('a tap holds it still, and a tap lets it move on', (
    tester,
  ) async {
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();

    await tester.tap(find.byType(ExerciseAnimation));
    await tester.pump();
    expect(android.playing, isFalse);
    expect(play, findsOneWidget);
    expect(
      tester.getSize(
        find.ancestor(of: play, matching: find.byType(PlayButton)),
      ),
      const Size(48, 48),
    );

    await tester.tap(play);
    await tester.pump();
    expect(android.playing, isTrue);
    expect(play, findsNothing);
  });

  testWidgets('with less motion asked for it starts still', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();

    expect(android.playing, isFalse);
    expect(play, findsOneWidget);
  });

  group('it only draws while you can see it', () {
    testWidgets('not on another tab or under another page', (tester) async {
      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      await tester.pumpWidget(page(ticking: false));
      expect(android.playing, isFalse);
      await tester.pumpWidget(page());
      expect(android.playing, isTrue);
    });

    testWidgets('not while another app is in front', (tester) async {
      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      expect(android.playing, isFalse);
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      expect(android.playing, isTrue);
    });

    testWidgets('not when it is scrolled off the screen', (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        page(controller: controller, below: const SizedBox(height: 3000)),
      );
      await tester.pumpAndSettle();
      final height = tester.getSize(find.byType(ExerciseAnimation)).height;

      controller.jumpTo(height + 20);
      await tester.pump();
      expect(android.playing, isFalse);

      controller.jumpTo(height - 20);
      await tester.pump();
      expect(android.playing, isTrue);
    });

    testWidgets('and a pause of your own outlives all that', (tester) async {
      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ExerciseAnimation));
      await tester.pumpWidget(page(ticking: false));
      await tester.pumpWidget(page());
      expect(android.playing, isFalse);
    });
  });

  testWidgets('leaving the page puts the drawing away', (tester) async {
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(android.alive, isEmpty);
  });

  testWidgets('also when you leave before it was ready', (tester) async {
    android.wait = Completer();
    await tester.pumpWidget(page());
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    android.wait!.complete();
    await tester.pump();
    await tester.pump();
    expect(android.argument('create', 'movement'), hasLength(1));
    expect(android.alive, isEmpty);
  });

  testWidgets('it follows the theme', (tester) async {
    await tester.pumpWidget(page(theme: AppTheme.light));
    await tester.pumpAndSettle();
    expect(android.argument('create', 'theme'), ['light']);

    await tester.pumpWidget(page(theme: AppTheme.dark));
    await tester.pumpAndSettle();
    expect(android.argument('set', 'theme').last, 'dark');
  });

  group('the photos are the way back', () {
    testWidgets('on a phone that cannot draw it', (tester) async {
      android.broken = true;
      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      expect(find.byType(Texture), findsNothing);
      expect(assets(tester), ['assets/exercises/$_squat.webp']);
    });

    testWidgets('when it goes wrong along the way', (tester) async {
      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(const MethodCall('failed', {'id': 7})),
        (_) {},
      );
      await tester.pumpAndSettle();
      expect(assets(tester), ['assets/exercises/$_squat.webp']);
      expect(android.alive, isEmpty);
    });
  });

  testWidgets('an exercise without a movement keeps its photos', (
    tester,
  ) async {
    await tester.pumpWidget(page(row: exercise(id: 'other')));
    await tester.pumpAndSettle();
    expect(android.calls, isEmpty);
    expect(assets(tester), ['assets/exercises/other.webp']);
  });

  testWidgets('a list shows a still of the movement, in its theme', (
    tester,
  ) async {
    for (final (theme, name) in [
      (AppTheme.dark, 'dark'),
      (AppTheme.light, 'light'),
    ]) {
      await tester.pumpWidget(
        appFrame(
          Center(
            child: ExerciseThumb(exercise: exercise(), manifest: manifest),
          ),
          theme: theme,
        ),
      );
      await tester.pumpAndSettle();
      expect(assets(tester), ['assets/figure/squat_${name}_thumb.webp']);
    }
    expect(android.calls, isEmpty);
  });

  testWidgets('flying from the list to its page draws it once', (tester) async {
    await tester.pumpWidget(
      appFrame(
        Builder(
          builder: (context) => GestureDetector(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Material(
                  child: ListView(
                    children: [
                      AppHero(
                        tag: 'squat',
                        inFlight: const FigureStill(movement: 'squat'),
                        child: ExerciseAnimation(
                          exercise: exercise(),
                          manifest: manifest,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            child: Center(
              child: AppHero(
                tag: 'squat',
                child: ExerciseThumb(exercise: exercise(), manifest: manifest),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(ExerciseThumb));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(android.argument('create', 'movement'), hasLength(1));

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(android.argument('create', 'movement'), hasLength(1));
    expect(android.alive, isEmpty);
  });
}
