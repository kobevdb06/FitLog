import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../db/database.dart';
import 'exercise_movements.dart';

export 'exercise_movements.dart';

/// Where the 3D figure lives, with what it does and its still pictures. All
/// of it is made in `docs/ontwerp/ronde19/bron` (DECISIONS 393).
const String kFigureAssetDir = 'assets/figure';

/// The movement of [exercise], or null when it has none. An own exercise is
/// known by its name only: capitals, spaces and a remark in brackets do not
/// matter.
String? exerciseMovement(ExerciseRow exercise) => exercise.isCustom
    ? kFiguresByName[exercise.name
          .replaceAll(RegExp(r'\(.*?\)'), ' ')
          .trim()
          .replaceAll(RegExp(r'\s+'), ' ')
          .toLowerCase()]
    : kExerciseFigures[exercise.id];

/// The first picture of [movement], as large as the page shows it.
String figureStill(String movement, Brightness brightness) =>
    '$kFigureAssetDir/${movement}_${brightness.name}.webp';

/// The same, square and small, for a list.
String figureThumb(String movement, Brightness brightness) =>
    '$kFigureAssetDir/${movement}_${brightness.name}_thumb.webp';

/// [movement] standing still: until the first picture is drawn, and while it
/// flies in from a list.
class FigureStill extends StatelessWidget {
  const FigureStill({
    super.key,
    required this.movement,
    this.fit = BoxFit.cover,
  });

  final String movement;

  final BoxFit fit;

  @override
  Widget build(BuildContext context) => Image.asset(
    figureStill(movement, Theme.of(context).brightness),
    fit: fit,
    gaplessPlayback: true,
    excludeFromSemantics: true,
    errorBuilder: (context, error, stack) => const SizedBox.expand(),
  );
}

/// The figure doing an exercise, drawn by Android into a texture
/// (`ExerciseFigure.kt`).
///
/// It only moves while you can see it: not on another tab, under another
/// page, behind another app or scrolled off the screen. A phone that cannot
/// draw it says so through [onFailed].
class ExerciseFigure extends StatefulWidget {
  const ExerciseFigure({
    super.key,
    required this.movement,
    required this.playing,
    required this.onFailed,
  });

  final String movement;

  /// Whether it should move as long as it is in sight.
  final bool playing;

  final VoidCallback onFailed;

  @override
  State<ExerciseFigure> createState() => _ExerciseFigureState();
}

class _ExerciseFigureState extends State<ExerciseFigure> {
  late final AppLifecycleListener _lifecycle;
  bool _inFront = true;
  bool _inView = true;
  bool _viewChecking = false;
  ScrollPosition? _scroll;

  /// The page sliding in. It is only drawn once that is done: the slide
  /// stays smooth, and a picture that flies in is not made twice.
  Animation<double>? _arriving;

  /// Off on another tab and under another page.
  bool _ticking = true;
  Brightness _brightness = Brightness.dark;

  int? _id;

  /// How many pixels the one that is drawn, or on its way, has.
  Size? _pixels;

  /// What Android was told last.
  bool _moving = false;
  Brightness? _theme;

  @override
  void initState() {
    super.initState();
    final state = WidgetsBinding.instance.lifecycleState;
    _inFront = state == null || _visible(state);
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        _inFront = _visible(state);
        _sync();
      },
    );
  }

  /// Behind the notification panel it is still in sight.
  static bool _visible(AppLifecycleState state) =>
      state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ticking = TickerMode.valuesOf(context).enabled;
    _brightness = Theme.of(context).brightness;
    final arriving = ModalRoute.of(context)?.animation;
    if (arriving != _arriving) {
      _arriving?.removeStatusListener(_arrived);
      _arriving = arriving?..addStatusListener(_arrived);
    }
    final scroll = Scrollable.maybeOf(context)?.position;
    if (scroll != _scroll) {
      _scroll?.removeListener(_checkView);
      _scroll = scroll?..addListener(_checkView);
    }
    _sync();
  }

  @override
  void didUpdateWidget(ExerciseFigure old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _arriving?.removeStatusListener(_arrived);
    _scroll?.removeListener(_checkView);
    _putAway();
    super.dispose();
  }

  void _arrived(AnimationStatus status) {
    if (status.isCompleted && _pixels == null) setState(() {});
  }

  /// Whether any of it is on screen, once the list has moved.
  void _checkView() {
    if (_viewChecking) return;
    _viewChecking = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _viewChecking = false;
      if (!mounted) return;
      final figure = context.findRenderObject();
      final list = Scrollable.maybeOf(context)?.context.findRenderObject();
      if (figure is! RenderBox || list is! RenderBox) return;
      if (!figure.hasSize || !list.hasSize) return;
      final place = figure.localToGlobal(Offset.zero, ancestor: list);
      _inView = (place & figure.size).overlaps(Offset.zero & list.size);
      _sync();
    });
  }

  /// Tells Android what changed, if anything did.
  void _sync() {
    final id = _id;
    if (id == null) return;
    final moving = widget.playing && _inFront && _inView && _ticking;
    if (_brightness == _theme && moving == _moving) return;
    _theme = _brightness;
    _moving = moving;
    unawaited(_Figures.set(id, playing: moving, theme: _brightness));
  }

  Future<void> _create(Size pixels) async {
    if (!mounted || pixels == _pixels || pixels.isEmpty) return;
    if (!(_arriving?.isCompleted ?? true)) return;
    _putAway();
    _pixels = pixels;
    final theme = _brightness;
    final id = await _Figures.create(
      widget.movement,
      theme: theme,
      pixels: pixels,
      onFailed: _failed,
    );
    // You left, or the page took another size, while it was being made.
    if (!mounted || _pixels != pixels) {
      if (id != null) unawaited(_Figures.dispose(id));
      return;
    }
    if (id == null) return widget.onFailed();
    setState(() => _id = id);
    _theme = theme;
    _moving = false;
    _sync();
  }

  void _failed() {
    if (!mounted) return;
    _putAway();
    widget.onFailed();
  }

  void _putAway() {
    final id = _id;
    _id = null;
    _pixels = null;
    if (id != null) unawaited(_Figures.dispose(id));
  }

  @override
  Widget build(BuildContext context) {
    final density = MediaQuery.devicePixelRatioOf(context);
    final id = _id;
    return LayoutBuilder(
      builder: (context, box) {
        final pixels = Size(
          (box.maxWidth * density).roundToDouble(),
          (box.maxHeight * density).roundToDouble(),
        );
        if (pixels != _pixels) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _create(pixels));
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            // As large as Android draws it: in a lower frame all of it stays in
            // sight, with the card on both sides.
            FigureStill(movement: widget.movement, fit: BoxFit.contain),
            if (id != null) Texture(textureId: id),
          ],
        );
      },
    );
  }
}

/// The channel to the figures Android draws.
abstract final class _Figures {
  static const _channel = MethodChannel('be.fitlog.app/figure');

  /// Who to tell when a figure goes wrong after it was made.
  static final _onFailed = <int, VoidCallback>{};

  /// The texture of a new figure, once its first picture is in it, or null on
  /// a phone that cannot draw it.
  static Future<int?> create(
    String movement, {
    required Brightness theme,
    required Size pixels,
    required VoidCallback onFailed,
  }) async {
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'failed') return;
      _onFailed[(call.arguments as Map)['id']]?.call();
    });
    try {
      final id = await _channel.invokeMethod<int>('create', {
        'movement': movement,
        'theme': theme.name,
        'width': pixels.width.toInt(),
        'height': pixels.height.toInt(),
      });
      if (id != null) _onFailed[id] = onFailed;
      return id;
    } on Exception {
      return null;
    }
  }

  static Future<void> set(
    int id, {
    required bool playing,
    required Brightness theme,
  }) => _tell('set', {'id': id, 'playing': playing, 'theme': theme.name});

  static Future<void> dispose(int id) {
    _onFailed.remove(id);
    return _tell('dispose', {'id': id});
  }

  static Future<void> _tell(String method, Map<String, Object> what) async {
    try {
      await _channel.invokeMethod<void>(method, what);
    } on Exception {
      // The engine is going away, and the figure with it.
    }
  }
}
