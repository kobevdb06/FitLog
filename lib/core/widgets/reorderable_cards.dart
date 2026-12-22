import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme/app_colors.dart';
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
/// to the very end, and whatever you picked up landed last. Folded, the row
/// you hold stays under your finger, the others close up around it, and the
/// whole order fits on the screen. Letting go unfolds them again, with the
/// card you moved where you let go of it.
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

class _ReorderableCardsState extends State<ReorderableCards> {
  final _scroll = ScrollController();
  final _list = GlobalKey<SliverReorderableListState>();

  /// One per item, to find where it is on screen. They also carry a card
  /// into the lifted copy and back, so nothing in it starts over.
  final _boxes = <Key, GlobalKey>{};

  /// The order on screen while the owner catches up with a move: a session
  /// writes it to the database first, and for a frame or two the old order
  /// would come back.
  List<Key>? _moved;

  bool _folded = false;
  Key? _held;

  /// Room above the folded cards that keeps the one you hold where it was.
  double _spacer = 0;

  /// Room below them, so folding never pulls the list back.
  double _tail = 0;

  @override
  void dispose() {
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

  double? _topOf(Key key) {
    final box = _boxes[key]?.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero).dy;
  }

  void _press(int index, Key key, PointerDownEvent event) {
    final list = _list.currentState;
    if (list == null || _folded) return;
    late final _FoldFirstDrag recognizer;
    recognizer = _FoldFirstDrag(
      debugOwner: this,
      onAccepted: () => _fold(key, recognizer),
      onAbandoned: () => _unfold(keepInPlace: false),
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
  }

  /// Folds the cards, then puts the one you hold back under your finger
  /// before the drag starts: the list takes the size of what you hold at
  /// that moment, and it has to be the folded size.
  void _fold(Key key, _FoldFirstDrag recognizer) {
    if (!_scroll.hasClients) {
      recognizer.ready();
      return;
    }
    final before = _topOf(key);
    final position = _scroll.position;
    setState(() {
      _folded = true;
      _held = key;
      _spacer = 0;
      _tail = position.pixels + position.viewportDimension;
    });

    SchedulerBinding.instance.addPostFrameCallback(
      (_) => _settle(key, before, recognizer),
    );
  }

  /// Puts the folded row you hold where the card was under your finger,
  /// then lets the drag start.
  ///
  /// Folded, a long session is a short list, and the row of a card far down
  /// lies far above where the list was scrolled - not laid out at all. Then
  /// the screen showed nothing but empty room, and the drag, given a row
  /// that did not exist, never started: the cards stayed folded, and none
  /// could be picked up again. So when the row is not there, the list goes
  /// to its top first, where the whole folded order is laid out.
  void _settle(
    Key key,
    double? before,
    _FoldFirstDrag recognizer, {
    bool fromTop = false,
  }) {
    if (!mounted || !_folded || !_scroll.hasClients) return;
    final position = _scroll.position;
    final after = _topOf(key);
    if (after == null && !fromTop) {
      position.jumpTo(position.minScrollExtent);
      SchedulerBinding.instance.addPostFrameCallback(
        (_) => _settle(key, before, recognizer, fromTop: true),
      );
      return;
    }

    // Scrolled to [pixels] with [spacer] above the cards, the row is at
    // after + spacer - (pixels - now) on screen: where it was, [before],
    // takes pixels - spacer = now + after - before. As little room above as
    // that leaves, and as little below as it takes to scroll there.
    final now = position.pixels;
    final want = before == null || after == null ? now : now + after - before;
    final pixels = math.max(position.minScrollExtent, want);
    final spacer = pixels - want;
    final content =
        position.maxScrollExtent +
        position.viewportDimension -
        _tail -
        _spacer +
        spacer;
    final tail = math.max(0.0, pixels + position.viewportDimension - content);
    // First to where the row belongs, while there is still room below to
    // be there; only then the room above and below as it should be. The
    // other way round, the list stood past its end for a frame and lost
    // track of where it was.
    position.jumpTo(pixels);
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_folded || !_scroll.hasClients) return;
      setState(() {
        _spacer = spacer;
        _tail = tail;
      });
      // The drag takes the row where it is laid out: a frame later.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) recognizer.ready();
      });
    });
  }

  void _unfold({required bool keepInPlace}) {
    if (!mounted || !_folded) return;
    final key = _held;
    final dropped = key == null || !keepInPlace ? null : _topOf(key);
    setState(() {
      _folded = false;
      _held = null;
      _spacer = 0;
      _tail = 0;
    });
    if (key != null && dropped != null) _keepAt(key, dropped);
  }

  /// Scrolls the unfolded list so the card you moved is where you let go of
  /// it. The cards it passes may not have been laid out yet; a few frames
  /// find it.
  void _keepAt(Key key, double top, [int attempt = 0]) {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _folded || !_scroll.hasClients) return;
      final position = _scroll.position;
      double clamp(double offset) =>
          offset.clamp(position.minScrollExtent, position.maxScrollExtent);

      final now = _topOf(key);
      if (now != null) {
        final target = clamp(position.pixels + now - top);
        if ((target - position.pixels).abs() < 1) return;
        position.jumpTo(target);
        if (attempt < 4) _keepAt(key, top, attempt + 1);
        return;
      }
      if (attempt >= 8) return;
      // Not laid out: off the screen. A screen at a time toward it.
      final shown = [for (final i in _order()) widget.keyOf(i)];
      final index = shown.indexOf(key);
      final laidOut = [
        for (var i = 0; i < shown.length; i++)
          if (_topOf(shown[i]) != null) i,
      ];
      final below = laidOut.isEmpty || index > laidOut.last;
      final step = position.viewportDimension * (below ? 1 : -1);
      final target = clamp(position.pixels + step);
      if ((target - position.pixels).abs() < 1) return;
      position.jumpTo(target);
      _keepAt(key, top, attempt + 1);
    });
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
    if (!_folded) _boxes.removeWhere((key, _) => !keys.contains(key));

    return CustomScrollView(
      controller: _scroll,
      slivers: [
        if (widget.header != null) SliverToBoxAdapter(child: widget.header),
        if (_spacer > 0) SliverToBoxAdapter(child: SizedBox(height: _spacer)),
        DecoratedSliver(
          decoration: _Slots(
            count: _folded ? order.length : 0,
            inset: widget.itemPadding,
            color: AppColors.slotOf(context),
          ),
          sliver: SliverReorderableList(
            key: _list,
            itemCount: order.length,
            onReorderItem: _moveItem,
            proxyDecorator: (child, index, animation) =>
                _Lifted(onGone: () => _unfold(keepInPlace: true), child: child),
            itemBuilder: (context, index) {
              final source = order[index];
              final key = keys[index];
              final handle = ReorderHandle(
                onPointerDown: (event) => _press(index, key, event),
              );
              return KeyedSubtree(
                key: key,
                child: KeyedSubtree(
                  key: _boxFor(key),
                  child: Padding(
                    padding: widget.itemPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_folded)
                          FoldedCard(
                            summary: widget.summaryOf(source),
                            handle: handle,
                          ),
                        // Kept while folded, out of sight: what is half typed
                        // in a card is still there when it unfolds.
                        Visibility(
                          key: const ValueKey('card'),
                          visible: !_folded,
                          maintainState: true,
                          child: widget.cardBuilder(context, source, handle),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (widget.footer != null) SliverToBoxAdapter(child: widget.footer),
        if (_tail > 0) SliverToBoxAdapter(child: SizedBox(height: _tail)),
      ],
    );
  }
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

    final card = DecoratedBox(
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
    return lifted == null ? card : Transform.scale(scale: 1.03, child: card);
  }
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
    required this.onAbandoned,
  });

  /// It is a drag: fold the cards, then call [ready].
  final VoidCallback onAccepted;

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
    if (_accepted) return;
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
