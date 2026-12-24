/// How something comes on the screen in FitLog, and goes off it
/// (DECISIONS 378). One way each, used everywhere:
///
/// - a page that had to wait for its data fades in: [Arriving], around the
///   [PageLoading] it shows until then;
/// - a part of a page that was not there grows open, and closes: [Reveal];
/// - a row added to a list or taken off it does the same: [MovingRows];
/// - a bar that says how far you are slides to its new length: [MovingBar].
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../theme/app_motion.dart';

/// The circle of a page that is still loading.
///
/// Not there for the first moment: nearly everything is loaded by then, and a
/// circle that comes and goes within a few frames is a flicker.
class PageLoading extends StatefulWidget {
  const PageLoading({super.key, this.color});

  /// Of the circle, where it does not stand on the page: the camera.
  final Color? color;

  /// How long nothing is shown.
  static const Duration patience = Duration(milliseconds: 300);

  @override
  State<PageLoading> createState() => _PageLoadingState();
}

class _PageLoadingState extends State<PageLoading>
    with SingleTickerProviderStateMixin {
  static const _total = Duration(milliseconds: 550);

  late final _controller = AnimationController(vsync: this, duration: _total)
    ..forward();
  late final _opacity = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      PageLoading.patience.inMilliseconds / _total.inMilliseconds,
      1,
      curve: AppMotion.enterCurve,
    ),
  );

  @override
  void dispose() {
    _opacity.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StillComing(
    child: FadeTransition(
      opacity: _opacity,
      child: Center(child: CircularProgressIndicator(color: widget.color)),
    ),
  );
}

/// Stands where something is still to come, and tells the [Arriving] around
/// it when it gives up its place.
class StillComing extends StatefulWidget {
  const StillComing({super.key, this.child = const SizedBox.shrink()});

  final Widget child;

  @override
  State<StillComing> createState() => _ComingState();
}

class _ComingState extends State<StillComing> {
  _ArrivingState? _arriving;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _arriving = context
        .dependOnInheritedWidgetOfExactType<_ArrivingScope>()
        ?.state;
  }

  @override
  void deactivate() {
    // In the build that puts the page in its place, so before it is drawn.
    _arriving?._arrived();
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Around a page, or a part of one, that may still be loading.
///
/// While it is, there is a [PageLoading] somewhere in it. What takes the place
/// of that fades in; what was there from the start is simply there.
class Arriving extends StatefulWidget {
  const Arriving({super.key, required this.child});

  final Widget child;

  @override
  State<Arriving> createState() => _ArrivingState();
}

class _ArrivingState extends State<Arriving>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: AppMotion.enter,
    value: 1,
  );
  late final _opacity = CurvedAnimation(
    parent: _controller,
    curve: AppMotion.enterCurve,
  );
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = AppMotion.reduced(context);
  }

  void _arrived() {
    if (!_still) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _opacity.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _ArrivingScope(
    state: this,
    child: FadeTransition(opacity: _opacity, child: widget.child),
  );
}

class _ArrivingScope extends InheritedWidget {
  const _ArrivingScope({required this.state, required super.child});

  final _ArrivingState state;

  @override
  bool updateShouldNotify(_ArrivingScope oldWidget) => state != oldWidget.state;
}

/// Holds a heavy subtree back until the page has finished sliding in.
///
/// The list of exercises costs 40 to 55 ms to build on a phone, and a frame is
/// 16,7 ms. Built while the page is still moving, that is three or four frames
/// of the transition gone - which is exactly what the stutter is. Nothing here
/// makes it cheaper; it just stops happening while something is animating.
/// Once the page stands still, it fades in.
///
/// Outside a route - a widget test, or a screen embedded somewhere - there is
/// no animation to wait for and the child is built straight away.
class AfterTheSlide extends StatefulWidget {
  const AfterTheSlide({super.key, required this.child});

  final Widget child;

  @override
  State<AfterTheSlide> createState() => _AfterTheSlideState();
}

class _AfterTheSlideState extends State<AfterTheSlide> {
  bool _settled = false;
  Animation<double>? _watching;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_settled) return;

    final route = ModalRoute.of(context);
    final animation = route?.animation;
    // Flutter lays a new page out for one frame without showing it, to find
    // where heroes land, and says meanwhile that the page has arrived. Taken
    // at its word, the list was built in the first frame after all, and again
    // when its history came in (DECISIONS 363).
    final measuring = route?.offstage ?? false;
    if (animation == null || (animation.isCompleted && !measuring)) {
      _settled = true;
      return;
    }
    if (measuring) {
      // Shown without a movement, no status will follow.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (animation.isCompleted) _onStatus(animation.status);
      });
    }
    if (identical(animation, _watching)) return;
    _watching?.removeStatusListener(_onStatus);
    _watching = animation..addStatusListener(_onStatus);
  }

  void _onStatus(AnimationStatus status) {
    // Only ever forwards. Leaving the page runs the same animation backwards,
    // and blanking the list on the way out would be a flash of nothing.
    if (status != AnimationStatus.completed || _settled || !mounted) return;
    setState(() => _settled = true);
  }

  @override
  void dispose() {
    _watching?.removeStatusListener(_onStatus);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Arriving(child: _settled ? widget.child : const StillComing());
}

/// One thing that takes the place of another: a button that becomes what it
/// did. The new one fades in, and the height goes along.
///
/// For the parts of a page. Two pages never fade through each other
/// (DECISIONS 367).
class Swap extends StatelessWidget {
  const Swap({super.key, required this.shown, required this.child});

  /// Which of them it is; only another one moves.
  final Object shown;

  final Widget child;

  @override
  Widget build(BuildContext context) => SmoothHeight(
    child: AnimatedSwitcher(
      duration: AppMotion.of(context, AppMotion.enter),
      reverseDuration: Duration.zero,
      switchInCurve: AppMotion.enterCurve,
      // Never both: they would lie over each other.
      layoutBuilder: (current, _) => current ?? const SizedBox.shrink(),
      child: KeyedSubtree(key: ValueKey(shown), child: child),
    ),
  );
}

/// Lets [child] grow or shrink to its new height, so what is under it moves
/// along instead of jumping.
class SmoothHeight extends StatelessWidget {
  const SmoothHeight({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: AppMotion.of(context, AppMotion.move),
    curve: AppMotion.moveCurve,
    alignment: Alignment.topCenter,
    child: child,
  );
}

/// A part of a page that is not always there.
///
/// With a [child] it grows open and fades in, and what is under it makes
/// room. Without one it closes again, still showing what it was. What is
/// there when the page opens does not move, unless [fromNothing].
class Reveal extends StatefulWidget {
  const Reveal({
    super.key,
    required this.child,
    this.fromNothing = false,
    this.onGone,
  });

  /// Null while there is nothing to show.
  final Widget? child;

  /// Whether it opens on its first frame too: a row that was just added.
  final bool fromNothing;

  /// Called once it has closed.
  final VoidCallback? onGone;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: AppMotion.enter,
    reverseDuration: AppMotion.exit,
    value: widget.child == null || widget.fromNothing ? 0 : 1,
  )..addStatusListener(_onStatus);
  late final _open = CurvedAnimation(
    parent: _controller,
    curve: AppMotion.enterCurve,
    reverseCurve: AppMotion.exitCurve,
  );

  /// What it shows, for as long as it is closing.
  late Widget? _shown = widget.child;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    // Now, and not when it is first asked for: by then there may be a child,
    // and it would start open.
    _controller;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.child != null) _move();
  }

  @override
  void didUpdateWidget(Reveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.child != null) _shown = widget.child;
    if ((widget.child == null) != (oldWidget.child == null)) _move();
  }

  void _move() {
    final open = widget.child != null;
    if (AppMotion.reduced(context)) {
      // The status is told during this build; the frame after is soon enough.
      _controller.value = open ? 1 : 0;
    } else if (open) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  void _onStatus(AnimationStatus status) {
    if (!status.isDismissed || widget.child != null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.child != null || !_controller.isDismissed) return;
      setState(() => _shown = null);
      widget.onGone?.call();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    _open.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    if (shown == null) return const SizedBox.shrink();
    final leaving = widget.child == null;
    return _Grow(
      open: _open,
      child: FadeTransition(
        opacity: _open,
        // On its way out it is no longer something to tap or read out.
        child: IgnorePointer(
          ignoring: leaving,
          child: ExcludeSemantics(excluding: leaving, child: shown),
        ),
      ),
    );
  }
}

/// Gives [child] the part of its height that [open] says, from the top.
class _Grow extends SingleChildRenderObjectWidget {
  const _Grow({required this.open, required super.child});

  final Animation<double> open;

  @override
  _RenderGrow createRenderObject(BuildContext context) => _RenderGrow(open);

  @override
  void updateRenderObject(BuildContext context, _RenderGrow renderObject) =>
      renderObject.open = open;
}

class _RenderGrow extends RenderProxyBox {
  _RenderGrow(this._open);

  Animation<double> _open;
  set open(Animation<double> value) {
    if (value == _open) return;
    if (attached) {
      _open.removeListener(markNeedsLayout);
      value.addListener(markNeedsLayout);
    }
    _open = value;
    markNeedsLayout();
  }

  final _clip = LayerHandle<ClipRectLayer>();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _open.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _open.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      super.computeMinIntrinsicHeight(width) * _open.value;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      super.computeMaxIntrinsicHeight(width) * _open.value;

  Size _sized(BoxConstraints constraints, Size child) =>
      constraints.constrain(Size(child.width, child.height * _open.value));

  @override
  Size computeDryLayout(BoxConstraints constraints) => _sized(
    constraints,
    child?.getDryLayout(constraints.copyWith(minHeight: 0)) ?? Size.zero,
  );

  @override
  void performLayout() {
    final box = child;
    if (box == null) {
      size = constraints.smallest;
      return;
    }
    box.layout(constraints.copyWith(minHeight: 0), parentUsesSize: true);
    size = _sized(constraints, box.size);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    // Cut off only on the way: a card's shadow falls outside its own box.
    if (_open.value >= 1) {
      _clip.layer = null;
      super.paint(context, offset);
      return;
    }
    if (size.isEmpty) return;
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      super.paint,
      oldLayer: _clip.layer,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(PercentProperty('open', _open.value));
  }
}

/// Rows in a column, where one that is added opens and one that goes closes.
///
/// For the short lists you change by hand. What is there when the page opens
/// does not move, and neither does another list altogether: with a different
/// [of] - another day, another search - the new rows are simply there.
class MovingRows<T> extends StatefulWidget {
  const MovingRows({
    super.key,
    required this.items,
    required this.idOf,
    required this.builder,
    this.of,
  });

  final List<T> items;

  /// What makes a row the same row as before.
  final Object Function(T item) idOf;

  final Widget Function(BuildContext context, int index, T item) builder;

  /// What the list is of.
  final Object? of;

  @override
  State<MovingRows<T>> createState() => _MovingRowsState<T>();
}

class _MovingRowsState<T> extends State<MovingRows<T>> {
  /// Every row on screen in order, those that are closing among them.
  late List<Object> _order = [for (final i in widget.items) widget.idOf(i)];

  /// The rows that were not there from the start.
  final Set<Object> _added = {};

  @override
  void didUpdateWidget(MovingRows<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final now = [for (final i in widget.items) widget.idOf(i)];
    if (widget.of != oldWidget.of) {
      _order = now;
      _added.clear();
      return;
    }
    final here = now.toSet();
    _added.addAll(here.difference(_order.toSet()));
    // A row on its way out stays behind the one it stood under.
    final merged = [...now];
    Object? above;
    for (final id in _order) {
      if (!here.contains(id)) {
        merged.insert(above == null ? 0 : merged.indexOf(above) + 1, id);
      }
      above = id;
    }
    _order = merged;
  }

  @override
  Widget build(BuildContext context) {
    final at = {
      for (final (index, item) in widget.items.indexed)
        widget.idOf(item): index,
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final id in _order)
          Reveal(
            key: ValueKey(id),
            fromNothing: _added.contains(id),
            onGone: () => setState(() {
              _order = [..._order]..remove(id);
              _added.remove(id);
            }),
            child: switch (at[id]) {
              final index? => widget.builder(
                context,
                index,
                widget.items[index],
              ),
              null => null,
            },
          ),
      ],
    );
  }
}

/// How far something is, as a bar: it slides to a new value.
class MovingBar extends StatelessWidget {
  const MovingBar({
    super.key,
    required this.value,
    this.minHeight,
    this.color,
    this.backgroundColor,
    this.borderRadius,
  });

  final double value;
  final double? minHeight;
  final Color? color;
  final Color? backgroundColor;
  final BorderRadiusGeometry? borderRadius;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: value.clamp(0, 1).toDouble()),
    duration: AppMotion.of(context, AppMotion.move),
    curve: AppMotion.moveCurve,
    builder: (context, value, _) => LinearProgressIndicator(
      value: value,
      minHeight: minHeight,
      color: color,
      backgroundColor: backgroundColor,
      borderRadius: borderRadius,
    ),
  );
}

/// For [Image.frameBuilder]: a picture that still had to be read fades in
/// where it popped up. One that is in memory already is there at once.
Widget pictureIn(
  BuildContext context,
  Widget child,
  int? frame,
  bool wasSynchronous,
) => wasSynchronous
    ? child
    : AnimatedOpacity(
        opacity: frame == null ? 0 : 1,
        duration: AppMotion.of(context, AppMotion.fast),
        curve: AppMotion.enterCurve,
        child: child,
      );
