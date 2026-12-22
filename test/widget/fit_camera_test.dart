import 'package:fitlog/core/camera/fit_camera.dart';
import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/core/widgets/fit_camera_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Camera implements FitCamera {
  _Camera(this.log);

  final List<String> log;
  bool front = false;
  bool torch = false;
  int shots = 0;

  @override
  Future<void> open({bool front = false}) async {
    this.front = front;
    log.add(front ? 'open front' : 'open back');
  }

  @override
  double get aspectRatio => 3 / 4;

  @override
  Widget preview() => const ColoredBox(color: Colors.grey);

  @override
  bool get hasTorch => !front;

  @override
  bool get canSwitch => true;

  @override
  Future<void> setTorch(bool on) async {
    torch = on;
    log.add(on ? 'torch on' : 'torch off');
  }

  @override
  Future<String> takePicture() async {
    shots++;
    log.add('shot');
    return 'shot-$shots.jpg';
  }

  @override
  Future<void> close() async => log.add('close');
}

/// FitLog's own camera, shared by every place that takes a photo
/// (DECISIONS 340-341): open at once, a shot, then Opnieuw or the confirm
/// button; on a 360 dp phone with large text.
void main() {
  late List<String> log;

  Future<BuildContext> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    late BuildContext context;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [fitCameraProvider.overrideWithValue(() => _Camera(log))],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (c) {
              context = c;
              return const Scaffold();
            },
          ),
        ),
      ),
    );
    return context;
  }

  setUp(() => log = []);

  testWidgets('a page of its own: open at once, a shot, Gebruiken gives the '
      'path', (tester) async {
    final context = await pump(tester);
    final result = takeFitPhoto(context, title: 'Voortgangsfoto');
    await tester.pumpAndSettle();
    expect(find.text('Voortgangsfoto'), findsOneWidget);
    expect(log, ['open back']);
    expect(find.text('Gebruiken'), findsNothing);
    // The shutter is under your thumb, not in the middle of the picture.
    final shutter = tester.getBottomLeft(find.bySemanticsLabel('Foto maken'));
    expect(shutter.dy, greaterThan(740));

    await tester.tap(find.bySemanticsLabel('Foto maken'));
    await tester.pumpAndSettle();
    expect(log, ['open back', 'shot', 'close']);
    expect(find.text('Opnieuw'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Gebruiken'));
    await tester.pumpAndSettle();
    expect(await result, 'shot-1.jpg');
    expect(find.text('Voortgangsfoto'), findsNothing);
  });

  testWidgets('Opnieuw opens the camera again; back gives nothing', (
    tester,
  ) async {
    final context = await pump(tester);
    final result = takeFitPhoto(context, title: 'Foto voor de coach');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Foto maken'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Opnieuw'));
    await tester.pumpAndSettle();
    expect(log.last, 'open back');
    expect(find.text('Gebruiken'), findsNothing);

    // A page of its own closes with the cross.
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(await result, isNull);
    expect(log.last, 'close');
  });

  testWidgets('the camera at the front is a tap away, without a lamp', (
    tester,
  ) async {
    final context = await pump(tester);
    takeFitPhoto(context, title: 'Voortgangsfoto', gallery: false);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Uit je galerij'), findsNothing);
    await tester.tap(find.byTooltip('Lamp aan'));
    await tester.pumpAndSettle();
    expect(log, contains('torch on'));

    await tester.tap(find.byTooltip('Camera vooraan'));
    await tester.pumpAndSettle();
    expect(log.last, 'open front');
    expect(find.byTooltip('Lamp aan'), findsNothing);
    expect(find.byTooltip('Camera achteraan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
