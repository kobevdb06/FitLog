/// The four tabs, side by side, so a swipe drags the next one into view.
///
/// This replaces the `IndexedStack` that `StatefulShellRoute.indexedStack`
/// puts around the branch navigators. The stack shows one branch and hides the
/// rest, which is why a swipe could only ever jump; a [PageView] lays them out
/// next to each other, so the page follows your finger and settles where you
/// let go.
///
/// Every tab is built shortly after the first one is on screen, one at a
/// time, and then kept: a tab you swipe to is already there, with what it
/// shows loaded. It used to be built while you swiped to it - the first half
/// of the swipe was an empty page, and then a spinner - once after every
/// start of the app (DECISIONS 313).
///
/// A tab you cannot see does not animate: its tickers are off until any of
/// it is in view. Kept is not the same as busy.
///
/// Coming back to a tab finds its scroll position, its open sheet and its
/// half-typed note where they were left. `tab_pager_test.dart` holds all of
/// that down.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'tab_pager.g.dart';

/// Where the pager is between the tabs, as a fraction: 1.5 is halfway from the
/// second to the third.
///
/// The navigation bar reads it so it can move with your finger instead of
/// waiting for the page to land. Kept out of the router's own state on
/// purpose: it changes on every frame of a drag, and nothing else should
/// rebuild for that.
@Riverpod(keepAlive: true)
ValueNotifier<double> tabPosition(Ref ref) {
  final position = ValueNotifier<double>(0);
  ref.onDispose(position.dispose);
  return position;
}

/// Which branch sits behind which tab.
///
/// The coach is a branch like the others, but the bar leaves it out until
/// there is an API key - so the position in the bar and the branch behind it
/// are no longer the same number. Everything that maps between them uses this
/// one list.
const int kChatBranch = 3;

List<int> visibleBranches({required bool coach}) =>
    coach ? const [0, 1, 2, 3, 4] : const [0, 1, 2, 4];

/// The wait before the pager builds one tab further ahead, from the first
/// frame on: long enough for the tab on screen to load first, short enough
/// that everything is there before you have read it.
const Duration kTabLookAheadStep = Duration(milliseconds: 250);

class TabPager extends ConsumerStatefulWidget {
  const TabPager({
    super.key,
    required this.shell,
    required this.branches,
    this.visible,
  });

  final StatefulNavigationShell shell;

  /// One navigator per branch, in the router's order.
  final List<Widget> branches;

  /// Which of them are on the bar right now, or null for all of them.
  final List<int>? visible;

  @override
  ConsumerState<TabPager> createState() => _TabPagerState();
}

class _TabPagerState extends ConsumerState<TabPager> {
  late PageController _controller = _controllerAt(widget.shell.currentIndex);

  /// How many tabs on either side of the one on screen are built. It grows
  /// by one per [kTabLookAheadStep] until it reaches every tab; a tab once
  /// built is kept from then on.
  int _ahead = 0;
  Timer? _lookingAhead;

  @override
  void initState() {
    super.initState();
    // Where the pager starts, for the tickers: a tab opened from a link is
    // not the first.
    _tell(_pageOf(widget.shell.currentIndex).toDouble());
    WidgetsBinding.instance.addPostFrameCallback((_) => _lookFurther());
  }

  /// One tab further, after a while, until all of them are built.
  void _lookFurther() {
    if (!mounted || (_lookingAhead?.isActive ?? false)) return;
    if (_ahead >= _visible.length - 1) return;
    _lookingAhead = Timer(kTabLookAheadStep, () {
      if (!mounted) return;
      setState(() => _ahead++);
      WidgetsBinding.instance.addPostFrameCallback((_) => _lookFurther());
    });
  }

  List<int> get _visible =>
      widget.visible ?? [for (var i = 0; i < widget.branches.length; i++) i];

  /// Where a branch sits on the pager. A branch that is not on the bar - the
  /// coach without a key - counts as the first tab rather than as -1.
  int _pageOf(int branch) {
    final page = _visible.indexOf(branch);
    return page < 0 ? 0 : page;
  }

  PageController _controllerAt(int branch) =>
      PageController(initialPage: _pageOf(branch))
        ..addListener(_reportPosition);

  void _reportPosition() {
    final page = _controller.page;
    if (page != null) _tell(page);
  }

  void _tell(double page) {
    final position = ref.read(tabPositionProvider);

    // A jump that comes from didUpdateWidget happens inside somebody else's
    // build, and the navigation bar listens to this. Telling it now would ask
    // it to rebuild while the frame it is part of is still being built, which
    // Flutter refuses. One frame later it is an ordinary change.
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) position.value = page;
      });
      return;
    }
    position.value = page;
  }

  @override
  void didUpdateWidget(TabPager oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The coach came or went - its key is read only after the app has
    // started - and the same page number now means another tab: Profiel was
    // the fourth and the coach is now. Scrolling the old pager to the fifth
    // page stopped at the four it had, and from then on the pager, the bar
    // and the router each said something else, and no tab answered. A new
    // pager starts where the current tab is now; the branches keep their
    // place, which go_router holds and not the pager.
    if (!listEquals(oldWidget.visible, widget.visible)) {
      final old = _controller;
      _controller = _controllerAt(widget.shell.currentIndex);
      _tell(_pageOf(widget.shell.currentIndex).toDouble());
      // Still attached to the pager that is on its way out.
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      // The coach's tab came: it is built too.
      _lookFurther();
      return;
    }

    // The tab can also change from the navigation bar, or from a link that
    // lands in another branch. Swiping already moved the page itself, so this
    // only has to catch up when something else did the moving.
    final page = _pageOf(widget.shell.currentIndex);
    if (!_controller.hasClients) return;
    if ((_controller.page ?? _controller.initialPage.toDouble()).round() ==
        page) {
      return;
    }
    _controller.jumpToPage(page);
  }

  @override
  void dispose() {
    _lookingAhead?.cancel();
    _controller.removeListener(_reportPosition);
    _controller.dispose();
    super.dispose();
  }

  /// Whether the tab shows its own first page. On a page under it - a
  /// workout from the history, an exercise from the library - a swipe
  /// moved to the next tab with that page left open, and fought a row you
  /// swipe away (DECISIONS 294).
  bool get _atTabRoot {
    final branch = widget.shell.route.branches[widget.shell.currentIndex];
    final root = branch.defaultRoute?.path;
    if (root == null) return true;
    final here = GoRouter.of(context).state.uri.path;
    return here == root;
  }

  @override
  Widget build(BuildContext context) {
    final position = ref.read(tabPositionProvider);
    return PageView(
      // A new controller is a new pager, not the old one told to move.
      key: ObjectKey(_controller),
      controller: _controller,
      // The tabs beside the one on screen, built before they are needed.
      // Flutter has the two go together: a pager that builds ahead also lets
      // a screen reader move on to the next tab.
      allowImplicitScrolling: _ahead > 0,
      scrollCacheExtent: ScrollCacheExtent.viewport(_ahead.toDouble()),
      physics: _atTabRoot ? null : const NeverScrollableScrollPhysics(),
      // Where you let go is where you meant to be; the router is told after
      // the page has settled rather than during the drag, so a swipe you pull
      // back does not leave a trail of branch switches behind it.
      onPageChanged: (page) {
        final branch = _visible[page];
        if (branch == widget.shell.currentIndex) return;
        widget.shell.goBranch(branch);
      },
      children: [
        for (final (page, branch) in _visible.indexed)
          _InSight(
            key: ValueKey(branch),
            page: page,
            position: position,
            // A node of its own: every tab has a navigator, and the barrier in
            // one hides what was painted before it from a screen reader -
            // which was every other tab.
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              child: widget.branches[branch],
            ),
          ),
      ],
    );
  }
}

/// A tab's tickers run while any of it is on screen, and are off otherwise.
///
/// All of them are built and kept, and a spinner or a chart drawing itself
/// on a tab you are not looking at would cost frames for nothing.
class _InSight extends StatelessWidget {
  const _InSight({
    super.key,
    required this.page,
    required this.position,
    required this.child,
  });

  final int page;
  final ValueListenable<double> position;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
    valueListenable: position,
    builder: (context, at, child) =>
        TickerMode(enabled: (at - page).abs() < 1, child: child!),
    child: child,
  );
}
