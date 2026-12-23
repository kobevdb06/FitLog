import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';

/// What a card shows of itself while the cards are being put in order.
class ReorderSummary {
  const ReorderSummary({
    this.leading,
    required this.title,
    this.subtitle,
    this.subtitleColor,
    this.trailing,
    this.accent,
  });

  final Widget? leading;
  final String title;
  final String? subtitle;
  final Color? subtitleColor;

  /// At the end of the row: the menu of the card.
  final Widget? trailing;

  /// The colour of its border, as on the card itself: a superset.
  final Color? accent;
}

/// Cards that go in another order by the handle on each of them: the
/// exercises of a session, and of a routine.
///
/// Picking one up folds every card to a single row. A card full of sets is
/// taller than what is left of the screen below your finger, and a list
/// scrolls by itself while what you hold sticks out over its edge - so it ran
/// to the very end, and whatever you picked up landed last.
///
/// The cards close and slide up together, to one list that starts at the top
/// of the screen; the one you hold goes along to its own place in it and
/// moves with your finger from there (DECISIONS 361). Letting go opens them
/// again, with the list where it was and the card you moved in sight.
class ReorderableCards extends StatefulWidget {
  const ReorderableCards({
    super.key,
    required this.itemCount,
    required this.keyOf,
    required this.cardBuilder,
    required this.summaryOf,
    this.onReorder,
    this.onOrder,
    this.itemPadding = EdgeInsets.zero,
    this.header,
    this.footer,
  });

  final int itemCount;

  /// A key that stays with an item wherever it moves.
  final Key Function(int index) keyOf;

  /// The full card, with [handle] where it is picked up.
  final Widget Function(BuildContext context, int index, Widget handle)
  cardBuilder;

  /// The card folded to one row.
  final ReorderSummary Function(int index) summaryOf;

  /// [to] is where it ends up once it has left [from], as [List.insert]
  /// takes it.
  final void Function(int from, int to)? onReorder;

  /// The whole order after a move, by [keyOf]: for an owner that writes it
  /// away, and could still be a move behind when the next drag ends. A
  /// (from, to) on a list that old put the wrong card in place (DECISIONS
  /// 286).
  final void Function(List<Key> order)? onOrder;

  final EdgeInsets itemPadding;

  /// Above the cards and below them, scrolling with them.
  final Widget? header;
  final Widget? footer;

  @override
  State<ReorderableCards> createState() => _ReorderableCardsState();
}

/// How long the cards take to close or open: long enough to see where they
/// go, short enough not to wait for.
const Duration kFoldTime = Duration(milliseconds: 220);
const Curve _kFoldCurve = Cubic(0.2, 0.8, 0.2, 1);

enum _Phase { rest, closing, closed, opening }

class _ReorderableCardsState extends State<ReorderableCards>
    with SingleTickerProviderStateMixin {
  final _scroll = ScrollController();
  final _list = GlobalKey<SliverReorderableListState>();

  /// One per item, to find where it is on screen. They also carry a card
  /// into the lifted copy and back, so nothing in it starts over.
  final _boxes = <Key, GlobalKey>{};

  /// The order on screen while the owner catches up with a move: a session
  /// writes it to the database first, and for a frame or two the old order
  /// would come back.
  List<Key>? _moved;

  /// The cards themselves, to measure while they close.
  final _folds = <Key, GlobalKey>{};
  final _header = GlobalKey();

  _Phase _phase = _Phase.rest;
  Key? _held;

  /// 0 with the cards open, 1 with all of them closed.
  late final _closed = AnimationController(vsync: this);

  /// Where the list is scrolled to at either end of the movement.
  double _openAt = 0;
  double _closedAt = 0;

  /// How far your finger got before the drag itself started.
  final _drift = ValueNotifier<double>(0);

  /// Whether the lifted card was drawn in this drag.
  bool _shown = false;

  /// What the card you hold moves for each pixel your finger does.
  _Gear _gear = const _Gear();

  bool get _folded => _phase != _Phase.rest;

  @override
  void initState() {
    super.initState();
    _closed.addListener(_follow);
  }

  @override
  void dispose() {
    _closed.dispose();
    _drift.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<Key> get _ownerKeys => [
    for (var i = 0; i < widget.itemCount; i++) widget.keyOf(i),
  ];

  /// The owner's indices in the order they are shown.
  List<int> _order() {
    final keys = _ownerKeys;
    final moved = _moved;
    if (moved != null) {
      final caughtUp =
          moved.length == keys.length &&
          Iterable<int>.generate(keys.length).every((i) => moved[i] == keys[i]);
      final sameItems =
          moved.length == keys.length && moved.toSet().containsAll(keys);
      if (!caughtUp && sameItems) {
        final at = {for (var i = 0; i < keys.length; i++) keys[i]: i};
        return [for (final key in moved) at[key]!];
      }
      _moved = null;
    }
    return [for (var i = 0; i < keys.length; i++) i];
  }

  GlobalKey _boxFor(Key key) =>
      _boxes.putIfAbsent(key, () => GlobalKey(debugLabel: 'card $key'));

  _RenderFold? _foldOf(Key key) {
    final box = _folds[key]?.currentContext?.findRenderObject();
    return box is _RenderFold && box.attached && box.hasSize ? box : null;
  }

  void _press(int index, Key key, PointerDownEvent event) {
    final list = _list.currentState;
    if (list == null || _folded) return;
    late final _FoldFirstDrag recognizer;
    recognizer = _FoldFirstDrag(
      debugOwner: this,
      onAccepted: () => _fold(key, event.position.dy, recognizer),
      onDrift: (offset) => _drift.value = offset.dy,
      onAbandoned: () => _abandon(key),
    );
    // The phone's own touch slop, the one the list scrolls with: Android's is
    // smaller than Flutter's default, and a scroll that knows it sooner wins
    // every drag before it starts.
    recognizer.gestureSettings = MediaQuery.maybeGestureSettingsOf(context);
    list.startItemDragReorder(
      index: index,
      event: event,
      recognizer: recognizer,
    );
    final lift = recognizer.onStart!;
    recognizer.onStart = (position) {
      final drag = lift(position);
      _shown = false;
      return drag == null
          ? null
          : _GearedDrag(drag, _gear, onOver: () => _dropped(key));
    };
  }

  /// Let go of so soon that the lifted card was never drawn: then there is
  /// none to say it is gone, and the cards would stay closed.
  void _dropped(Key key) => SchedulerBinding.instance.addPostFrameCallback((_) {
    if (!_shown) _unfold(key);
  });

  /// Closes the cards, and starts the drag once they are: the list takes the
  /// size of what you hold at that moment, and it has to be the closed size.
  void _fold(Key key, double finger, _FoldFirstDrag recognizer) {
    if (!_scroll.hasClients) {
      recognizer.ready();
      return;
    }
    _drift.value = 0;
    _gear = const _Gear();
    _openAt = _closedAt = _scroll.position.pixels;
    setState(() {
      _phase = _Phase.closing;
      _held = key;
    });
    // First a frame with every card laid out, also the ones out of sight:
    // only then is it known how high each of them is.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _phase != _Phase.closing || !_scroll.hasClients) return;
      _measure(key, finger);
      unawaited(
        _closed
            .animateTo(
              1,
              duration: AppMotion.of(context, kFoldTime),
              curve: _kFoldCurve,
            )
            .then((_) => _allClosed(recognizer)),
      );
    });
  }

  void _allClosed(_FoldFirstDrag recognizer) {
    if (!mounted || _phase != _Phase.closing) return;
    setState(() => _phase = _Phase.closed);
    // The drag takes the row where it is laid out: a frame later.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _phase != _Phase.closed) return;
      recognizer.ready();
      // From here the list itself moves the row with your finger.
      _drift.value = 0;
    });
  }

  /// Where the closed list stands: at its top, unless it is longer than the
  /// screen and the card you hold would be under the edge. And how far the
  /// card has to be able to go, next to how far your finger still can.
  void _measure(Key key, double finger) {
    final keys = [for (final i in _order()) widget.keyOf(i)];
    final at = keys.indexOf(key);
    final row = _foldOf(key)?.rowHeight;
    if (at < 0 || row == null) return;
    final step = row + widget.itemPadding.vertical;
    final view = _scroll.position.viewportDimension;
    _closedAt = math.max(0, (at + 1) * step - view);

    final list = context.findRenderObject();
    if (list is! RenderBox || !list.hasSize) return;
    final top = list.localToGlobal(Offset.zero).dy;
    final media = MediaQuery.of(context);
    final now = at * step - _closedAt;
    final last = math.min((keys.length - 1) * step - _closedAt, view - row / 2);
    // Closer to the edges Android takes the touch for itself.
    const edge = 32.0;
    _gear = _Gear(
      up: _Gear.needed(now, finger - math.max(top, media.padding.top)),
      down: _Gear.needed(
        last - now,
        media.size.height - media.padding.bottom - edge - finger,
      ),
    );
  }

  /// Keeps the list scrolled along with the closing or opening cards.
  void _follow() {
    if (!_scroll.hasClients) return;
    if (_phase != _Phase.closing && _phase != _Phase.opening) return;
    _scroll.position.jumpTo(lerpDouble(_openAt, _closedAt, _closed.value)!);
  }

  /// The finger was gone before the drag could start. A flick that quick
  /// still says where to: past how many cards it went.
  void _abandon(Key key) {
    if (!mounted || !_folded) return;
    final keys = [for (final i in _order()) widget.keyOf(i)];
    final at = keys.indexOf(key);
    final row = _foldOf(key)?.rowHeight;
    if (at >= 0 && row != null) {
      final step = row + widget.itemPadding.vertical;
      final to = (at + (_gear.of(_drift.value) / step).round()).clamp(
        0,
        keys.length - 1,
      );
      if (to != at) _moveItem(at, to);
    }
    _unfold(key);
  }

  /// Opens the cards again. The list goes back to where it was, or as little
  /// from there as it takes to have the card you moved in sight.
  void _unfold(Key? key) {
    if (!mounted || (_phase != _Phase.closing && _phase != _Phase.closed)) {
      return;
    }
    if (_scroll.hasClients && _phase == _Phase.closed) {
      _closedAt = _scroll.position.pixels;
    }
    setState(() {
      _phase = _Phase.opening;
      _held = null;
    });
    _drift.value = 0;
    // Laid out open first, out of sight: that is what they open to.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _phase != _Phase.opening) return;
      if (_scroll.hasClients && key != null) _openAt = _openFor(key);
      unawaited(
        _closed
            .animateTo(
              0,
              duration: AppMotion.of(context, kFoldTime),
              curve: _kFoldCurve,
            )
            .then((_) {
              if (!mounted || _phase != _Phase.opening) return;
              setState(() => _phase = _Phase.rest);
            }),
      );
    });
  }

  double _openFor(Key key) {
    var above = 0.0;
    var top = 0.0;
    var shrunk = 0.0;
    var row = 0.0;
    var passed = false;
    for (final i in _order()) {
      final k = widget.keyOf(i);
      final fold = _foldOf(k);
      if (fold == null) continue;
      if (k == key) {
        top = above;
        row = fold.rowHeight ?? 0;
        passed = true;
      }
      above += fold.cardHeight + widget.itemPadding.vertical;
      shrunk += fold.cardHeight - fold.size.height;
    }
    if (!passed) return _openAt;
    final header = _header.currentContext?.findRenderObject();
    final headerHeight = header is RenderBox && header.hasSize
        ? header.size.height
        : 0.0;
    top += headerHeight;
    final position = _scroll.position;
    final view = position.viewportDimension;
    // As long as the open list will be, without the room that is there only
    // while it moves.
    final end =
        position.maxScrollExtent - view + shrunk + headerHeight * _closed.value;
    var at = _openAt;
    if (top + row + widget.itemPadding.vertical > at + view) {
      at = top + row + widget.itemPadding.vertical - view;
    }
    if (top < at) at = top;
    return at.clamp(0.0, math.max(0.0, end));
  }

  void _moveItem(int from, int to) {
    final order = _order();
    final keys = [for (final i in order) widget.keyOf(i)];
    keys.insert(to, keys.removeAt(from));
    setState(() => _moved = keys);
    // The owner has caught up with the last move by the time a new drag
    // ends, so what is on screen is its own order.
    widget.onReorder?.call(order[from], to);
    widget.onOrder?.call(keys);
  }

  @override
  Widget build(BuildContext context) {
    final order = _order();
    final keys = [for (final i in order) widget.keyOf(i)];
    if (!_folded) {
      _boxes.removeWhere((key, _) => !keys.contains(key));
      _folds.removeWhere((key, _) => !keys.contains(key));
    }
    final closed = _phase == _Phase.closed;

    return CustomScrollView(
      controller: _scroll,
      // While they move, every card counts: the ones out of sight are what
      // the others slide up along.
      scrollCacheExtent: _folded ? const ScrollCacheExtent.pixels(1e5) : null,
      slivers: [
        if (widget.header case final header?)
          SliverToBoxAdapter(
            child: SizeTransition(
              sizeFactor: ReverseAnimation(_closed),
              alignment: Alignment.bottomCenter,
              child: KeyedSubtree(key: _header, child: header),
            ),
          ),
        DecoratedSliver(
          decoration: _Slots(
            count: closed ? order.length : 0,
            inset: widget.itemPadding,
            color: AppColors.slotOf(context),
          ),
          sliver: SliverReorderableList(
            key: _list,
            itemCount: order.length,
            onReorderItem: _moveItem,
            proxyDecorator: (child, index, animation) {
              _shown = true;
              return _Lifted(onGone: () => _unfold(_held), child: child);
            },
            itemBuilder: (context, index) {
              final source = order[index];
              final key = keys[index];
              final handle = ReorderHandle(
                onPointerDown: (event) => _press(index, key, event),
              );
              final summary = _folded ? widget.summaryOf(source) : null;
              final box = KeyedSubtree(
                key: _boxFor(key),
                child: Padding(
                  padding: widget.itemPadding,
                  child: _Fold(
                    key: _folds.putIfAbsent(
                      key,
                      () => GlobalKey(debugLabel: 'fold $key'),
                    ),
                    closed: _closed,
                    ground: key == _held
                        ? AppColors.raisedOf(context)
                        : Theme.of(context).colorScheme.surface,
                    shadows: AppColors.cardShadowOf(context),
                    children: [
                      // Kept while closed, out of sight: what is half typed
                      // in a card is still there when it opens.
                      Offstage(
                        key: const ValueKey('card'),
                        offstage: closed,
                        child: _FoldScope(
                          folded: _folded,
                          child: widget.cardBuilder(context, source, handle),
                        ),
                      ),
                      if (summary != null)
                        FoldedCard(
                          key: const ValueKey('row'),
                          summary: summary,
                          handle: handle,
                        ),
                    ],
                  ),
                ),
              );
              return KeyedSubtree(
                key: key,
                child: key != _held
                    ? box
                    // In your hand from the moment you pick it up, also
                    // while the list is still closing.
                    : _LiftedScope(
                        child: AnimatedBuilder(
                          animation: Listenable.merge([_drift, _closed]),
                          builder: (context, child) => Transform.translate(
                            offset: Offset(
                              0,
                              _gear.of(_drift.value) * _closed.value,
                            ),
                            child: child,
                          ),
                          child: box,
                        ),
                      ),
              );
            },
          ),
        ),
        if (widget.footer != null) SliverToBoxAdapter(child: widget.footer),
        // Room to be scrolled as far as the list was, until it has arrived.
        if (_phase == _Phase.closing || _phase == _Phase.opening)
          SliverToBoxAdapter(
            child: LayoutBuilder(
              builder: (context, _) => SizedBox(
                height: _scroll.hasClients
                    ? _scroll.position.viewportDimension
                    : 0,
              ),
            ),
          ),
      ],
    );
  }
}

/// How much further the card goes than your finger, up and down. The list
/// starts at the top of the screen and your finger is wherever it was: with
/// too little screen left on one side of it, the last place could not be
/// reached at the pace of your finger.
class _Gear {
  const _Gear({this.up = 1, this.down = 1});

  final double up;
  final double down;

  static double needed(double way, double room) =>
      way <= 0 ? 1 : (way / math.max(room, 24)).clamp(1.0, 8.0);

  double of(double finger) => finger * (finger < 0 ? up : down);
}

/// The list's own drag, told what the card does instead of the finger.
class _GearedDrag implements Drag {
  _GearedDrag(this._drag, this._gear, {required this.onOver});

  final Drag _drag;
  final _Gear _gear;
  final VoidCallback onOver;
  double _finger = 0;

  @override
  void update(DragUpdateDetails details) {
    final before = _gear.of(_finger);
    _finger += details.delta.dy;
    _drag.update(
      DragUpdateDetails(
        sourceTimeStamp: details.sourceTimeStamp,
        delta: Offset(details.delta.dx, _gear.of(_finger) - before),
        globalPosition: details.globalPosition,
      ),
    );
  }

  @override
  void end(DragEndDetails details) {
    _drag.end(details);
    onOver();
  }

  @override
  void cancel() {
    _drag.cancel();
    onOver();
  }
}

/// A card and the row it closes to, with the height somewhere in between.
class _Fold extends MultiChildRenderObjectWidget {
  const _Fold({
    super.key,
    required this.closed,
    required this.ground,
    required this.shadows,
    required super.children,
  });

  final Animation<double> closed;
  final Color ground;
  final List<BoxShadow> shadows;

  @override
  _RenderFold createRenderObject(BuildContext context) =>
      _RenderFold(closed, ground, shadows);

  @override
  void updateRenderObject(BuildContext context, _RenderFold renderObject) =>
      renderObject
        ..ground = ground
        ..shadows = shadows;
}

class _FoldParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderFold extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _FoldParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _FoldParentData> {
  _RenderFold(this._closed, this._ground, this._shadows);

  final Animation<double> _closed;

  Color _ground;
  set ground(Color value) {
    if (value == _ground) return;
    _ground = value;
    markNeedsPaint();
  }

  List<BoxShadow> _shadows;
  set shadows(List<BoxShadow> value) {
    if (value == _shadows) return;
    _shadows = value;
    markNeedsPaint();
  }

  /// The height of the open card, and of the row when there is one.
  double cardHeight = 0;
  double? rowHeight;

  RenderBox get _card => firstChild!;
  RenderBox? get _row => childAfter(firstChild!);

  /// The two are not the same: a card that is a row already just stays.
  bool get _shrinks => rowHeight != null && cardHeight > rowHeight! + 1;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FoldParentData) {
      child.parentData = _FoldParentData();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _closed.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _closed.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  bool get alwaysNeedsCompositing => childCount > 1;

  @override
  void performLayout() {
    final inner = BoxConstraints(
      minWidth: constraints.minWidth,
      maxWidth: constraints.maxWidth,
    );
    _card.layout(inner, parentUsesSize: true);
    final row = _row?..layout(inner, parentUsesSize: true);
    cardHeight = _card.size.height;
    rowHeight = row?.size.height;
    final width = row == null
        ? _card.size.width
        : math.max(_card.size.width, row.size.width);
    size = constraints.constrain(
      Size(
        width,
        row == null
            ? cardHeight
            : lerpDouble(cardHeight, rowHeight, _closed.value)!,
      ),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final row = _row;
    final t = _closed.value;
    if (row == null || t <= 0) {
      context.paintChild(_card, offset);
      return;
    }
    if (t >= 1) {
      context.paintChild(row, offset);
      return;
    }
    if (!_shrinks) {
      context
        ..paintChild(_card, offset)
        ..pushOpacity(offset, (t * 255).round(), row.paintAt);
      return;
    }
    final edge = RRect.fromRectAndRadius(
      offset & size,
      const Radius.circular(AppSpacing.radiusLg),
    );
    for (final shadow in _shadows) {
      context.canvas.drawRRect(
        edge.shift(shadow.offset).inflate(shadow.spreadRadius),
        shadow.toPaint(),
      );
    }
    context.canvas.drawRRect(edge, Paint()..color = _ground);
    context.pushClipRRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      RRect.fromRectAndRadius(
        Offset.zero & size,
        const Radius.circular(AppSpacing.radiusLg),
      ),
      (context, offset) =>
          context.pushOpacity(offset, ((1 - t) * 255).round(), _card.paintAt),
    );
    context.pushOpacity(offset, (t * 255).round(), row.paintAt);
  }

  /// What you can touch is what is there: nothing on the way.
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final row = _row;
    if (row == null || _closed.value <= 0) {
      return _card.hitTest(result, position: position);
    }
    return _closed.value >= 1 && row.hitTest(result, position: position);
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) =>
      visitor(_row ?? _card);
}

extension on RenderBox {
  void paintAt(PaintingContext context, Offset offset) =>
      context.paintChild(this, offset);
}

/// The places of the folded cards, a shade off the page: under a card there
/// is nothing to see, and where the one you hold will land there is.
///
/// Behind the whole list rather than in it: a card moves aside with
/// everything that is in it, so nothing of its own stays behind. Folded, all
/// of them are as high as each other.
class _Slots extends Decoration {
  const _Slots({required this.count, required this.inset, required this.color});

  final int count;
  final EdgeInsets inset;
  final Color color;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _SlotPainter(this);

  @override
  bool operator ==(Object other) =>
      other is _Slots &&
      other.count == count &&
      other.inset == inset &&
      other.color == color;

  @override
  int get hashCode => Object.hash(count, inset, color);
}

class _SlotPainter extends BoxPainter {
  _SlotPainter(this.slots);

  final _Slots slots;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (slots.count == 0 || size == null) return;
    final height = size.height / slots.count;
    final paint = Paint()..color = slots.color;
    for (var i = 0; i < slots.count; i++) {
      final slot = slots.inset
          .deflateRect(
            Rect.fromLTWH(
              offset.dx,
              offset.dy + i * height,
              size.width,
              height,
            ),
          )
          .deflate(1);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          slot,
          const Radius.circular(AppSpacing.radiusLg),
        ),
        paint,
      );
    }
  }
}

/// The handle a card is picked up by, the same on every card that has one.
class ReorderHandle extends StatelessWidget {
  const ReorderHandle({super.key, required this.onPointerDown});

  final PointerDownEventListener onPointerDown;

  @override
  Widget build(BuildContext context) {
    final lifted = context.dependOnInheritedWidgetOfExactType<_LiftedScope>();
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Verslepen om de volgorde te wijzigen',
      child: Listener(
        onPointerDown: onPointerDown,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 40,
          height: AppSpacing.minTouch,
          child: Icon(
            Icons.drag_indicator,
            size: 22,
            color: lifted == null ? scheme.onSurfaceVariant : scheme.onSurface,
          ),
        ),
      ),
    );
  }
}

/// A card folded to its name: while the cards are put in order, and in a
/// session every exercise you are not at.
class FoldedCard extends StatelessWidget {
  const FoldedCard({
    super.key,
    required this.summary,
    required this.handle,
    this.onTap,
  });

  final ReorderSummary summary;
  final Widget handle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lifted = context.dependOnInheritedWidgetOfExactType<_LiftedScope>();
    final radius = BorderRadius.circular(AppSpacing.radiusLg);

    final card = AnimatedContainer(
      duration: AppMotion.of(context, AppMotion.fast),
      decoration: BoxDecoration(
        color: lifted == null
            ? theme.colorScheme.surface
            : AppColors.raisedOf(context),
        borderRadius: radius,
        border: lifted == null && summary.accent != null
            ? Border.all(color: summary.accent!)
            : null,
        boxShadow: [
          if (lifted == null)
            ...AppColors.cardShadowOf(context)
          else
            BoxShadow(
              color: Colors.black.withValues(
                alpha: theme.brightness == Brightness.dark ? 0.45 : 0.18,
              ),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 58),
          child: Row(
            children: [
              const SizedBox(width: AppSpacing.xs),
              handle,
              if (summary.leading case final leading?) ...[
                leading,
                const SizedBox(width: AppSpacing.sm),
              ],
              Expanded(
                child: InkWell(
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.sm,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          summary.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                            height: 1.35,
                          ),
                        ),
                        if (summary.subtitle != null)
                          Text(
                            summary.subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color:
                                  summary.subtitleColor ??
                                  theme.colorScheme.onSurfaceVariant,
                              height: 1.35,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              summary.trailing ?? const SizedBox(width: AppSpacing.md),
              const SizedBox(width: 2),
            ],
          ),
        ),
      ),
    );
    // Straight, and a hair larger than the others: it is in your hand.
    return AnimatedScale(
      scale: lifted == null ? 1 : 1.03,
      duration: AppMotion.of(context, AppMotion.fast),
      child: card,
    );
  }
}

/// A card that folds to a row and opens again, in the same time and along
/// the same curve as every other: of two that change places, one closes as
/// fast as the other opens (DECISIONS 376).
class FoldingCard extends StatefulWidget {
  const FoldingCard({
    super.key,
    required this.open,
    required this.child,
    this.holdsBelow = false,
  });

  final bool open;

  /// The full card when [open], and otherwise its row.
  final Widget child;

  /// Scrolls the list along while this one changes height, so what is below
  /// it stays where it is on the screen - as far as there is a list above.
  final bool holdsBelow;

  @override
  State<FoldingCard> createState() => _FoldingCardState();
}

class _FoldingCardState extends State<FoldingCard>
    with SingleTickerProviderStateMixin {
  late final _closed = AnimationController(
    vsync: this,
    value: widget.open ? 0 : 1,
  )..addListener(_hold);
  final _fold = GlobalKey();

  /// What it was, for as long as it is on its way.
  Widget? _was;

  /// How far closed the list has already given way for.
  double _held = 0;

  @override
  void didUpdateWidget(FoldingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.open == oldWidget.open) return;
    final to = widget.open ? 0.0 : 1.0;
    _held = _closed.value;
    // The whole list is folded, or unfolding by itself: it opens to what this
    // card is by then.
    final scope = context.getInheritedWidgetOfExactType<_FoldScope>();
    if (scope?.folded ?? false) {
      _was = null;
      _closed.value = to;
      return;
    }
    _was = oldWidget.child;
    if (AppMotion.reduced(context)) {
      // Laid out once, to know how much the list has to give way.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _was == null) return;
        _closed.value = widget.open ? 0 : 1;
        _settle();
      });
      return;
    }
    unawaited(
      _closed
          .animateTo(to, duration: kFoldTime, curve: _kFoldCurve)
          .then((_) => _settle()),
    );
  }

  void _settle() {
    if (mounted) setState(() => _was = null);
  }

  void _hold() {
    final fold = _fold.currentContext?.findRenderObject();
    if (_was == null || fold is! _RenderFold || !fold.hasSize) return;
    final row = fold.rowHeight;
    if (row == null) return;
    final by = (row - fold.cardHeight) * (_closed.value - _held);
    _held = _closed.value;
    if (!widget.holdsBelow || by == 0) return;
    final position = Scrollable.maybeOf(context)?.position;
    if (position == null) return;
    // Its end is that of the last layout, and only ever nearer by now.
    final to = math.max(position.minScrollExtent, position.pixels + by);
    if (to != position.pixels) position.jumpTo(to);
  }

  @override
  void dispose() {
    _closed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.open ? widget.child : _was;
    final row = widget.open ? _was : widget.child;
    return _Fold(
      key: _fold,
      closed: _closed,
      ground: Theme.of(context).colorScheme.surface,
      shadows: AppColors.cardShadowOf(context),
      children: [
        if (card != null)
          KeyedSubtree(key: const ValueKey('card'), child: card),
        if (row != null) KeyedSubtree(key: const ValueKey('row'), child: row),
      ],
    );
  }
}

/// Says to a card whether the whole list is folded.
class _FoldScope extends InheritedWidget {
  const _FoldScope({required this.folded, required super.child});

  final bool folded;

  @override
  bool updateShouldNotify(_FoldScope oldWidget) => false;
}

/// The card you hold: drawn lifted, and gone when the drag is over.
class _Lifted extends StatefulWidget {
  const _Lifted({required this.onGone, required this.child});

  final VoidCallback onGone;
  final Widget child;

  @override
  State<_Lifted> createState() => _LiftedState();
}

class _LiftedState extends State<_Lifted> {
  @override
  void dispose() {
    // Gone at the end of the drop, once the list has put it in its place:
    // the frame is still being built, so the unfolding waits for its end.
    final onGone = widget.onGone;
    SchedulerBinding.instance.addPostFrameCallback((_) => onGone());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _LiftedScope(
    child: Material(type: MaterialType.transparency, child: widget.child),
  );
}

class _LiftedScope extends InheritedWidget {
  const _LiftedScope({required super.child});

  @override
  bool updateShouldNotify(_LiftedScope oldWidget) => false;
}

/// A drag that only starts once the cards have folded.
///
/// Like an immediate drag, it is a drag as soon as the finger moves past the
/// slop; the list is told only when [ready] says the folded cards are laid
/// out.
class _FoldFirstDrag extends MultiDragGestureRecognizer {
  _FoldFirstDrag({
    super.debugOwner,
    required this.onAccepted,
    required this.onDrift,
    required this.onAbandoned,
  });

  /// It is a drag: fold the cards, then call [ready].
  final VoidCallback onAccepted;

  /// How far the finger is by now, while the cards still fold.
  final ValueChanged<Offset> onDrift;

  /// It was a drag, and the finger left before it could start.
  final VoidCallback onAbandoned;

  bool _ready = false;
  _FoldFirstPointer? _pointer;

  void ready() {
    _ready = true;
    _pointer?._release();
  }

  @override
  MultiDragPointerState createNewPointerState(PointerDownEvent event) =>
      _pointer = _FoldFirstPointer(
        event.position,
        event.kind,
        gestureSettings,
        this,
      );

  @override
  String get debugDescription => 'fold first drag';
}

class _FoldFirstPointer extends MultiDragPointerState {
  _FoldFirstPointer(
    super.initialPosition,
    super.kind,
    super.gestureSettings,
    this._owner,
  );

  final _FoldFirstDrag _owner;
  GestureMultiDragStartCallback? _start;
  bool _accepted = false;
  bool _started = false;

  @override
  void checkForResolutionAfterMove() {
    if (_accepted) {
      _owner.onDrift(pendingDelta!);
      return;
    }
    if (pendingDelta!.distance > computeHitSlop(kind, gestureSettings)) {
      resolve(GestureDisposition.accepted);
    }
  }

  @override
  void accepted(GestureMultiDragStartCallback starter) {
    _accepted = true;
    _start = starter;
    if (_owner._ready) {
      _release();
    } else {
      _owner.onAccepted();
      if (pendingDelta case final moved?) _owner.onDrift(moved);
    }
  }

  void _release() {
    final start = _start;
    if (start == null || _started) return;
    _start = null;
    _started = true;
    // The list said no - it found no row to lift. Folded and holding
    // nothing, the cards would stay that way.
    if (start(initialPosition) == null) _owner.onAbandoned();
  }

  @override
  void dispose() {
    final abandoned = _accepted && !_started;
    _start = null;
    if (identical(_owner._pointer, this)) _owner._pointer = null;
    super.dispose();
    if (abandoned) _owner.onAbandoned();
  }
}
