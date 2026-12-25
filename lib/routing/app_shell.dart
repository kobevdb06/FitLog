import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/formatting/formatters.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_spacing.dart';
import '../core/widgets/line_icon.dart';
import '../features/cardio/domain/cardio_text.dart';
import '../features/cardio/presentation/cardio_notice.dart';
import '../features/cardio/presentation/cardio_providers.dart';
import '../features/chat/presentation/chat_providers.dart';
import '../features/workout/presentation/workout_providers.dart';
import 'routes.dart';
import 'tab_pager.dart';

/// The tab shell. A running workout gets a permanent bar above the navigation
/// bar so it is never more than one tap away.
///
/// Four tabs, or five: the coach joins them once there is an API key, and is
/// not there at all before that. [visibleBranches] is what keeps the bar, the
/// pager and the router agreeing on which number means which tab.

/// What every tab looks like on the bar, in the router's branch order.
const List<({LineIcons icon, String label})> _tabs = [
  (icon: LineIcons.home, label: 'Start'),
  (icon: LineIcons.barbell, label: 'Trainen'),
  (icon: LineIcons.trend, label: 'Voortgang'),
  (icon: LineIcons.chat, label: 'Chat'),
  (icon: LineIcons.person, label: 'Profiel'),
];

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  /// Made once. The router builds the shell again for every page that comes
  /// or goes over it, and a menu that looks the same afterwards has no
  /// business in the first frame of that page moving (DECISIONS 363).
  late final Widget _bottom = _Bottom(onTab: _goTo);

  void _goTo(int branch) => widget.shell.goBranch(
    branch,
    initialLocation: branch == widget.shell.currentIndex,
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    // The page runs on behind the bar of a running workout, which floats
    // over it; the navigation bar itself stays the end of the page
    // (DECISIONS 362).
    extendBody: true,
    // The shell is the pager: swiping between the tabs lives in TabPager.
    body: _AboveNavigation(
      // Read here: inside the scaffold it is gone.
      android: MediaQuery.paddingOf(context).bottom,
      child: _StillUnderAPage(child: widget.shell),
    ),
    bottomNavigationBar: _bottom,
  );
}

/// Holds the tabs still while a page moves over them.
///
/// A covered tab has its tickers off, and Riverpod pauses what it watches
/// along with them. The first frame in which a page sinks away used to turn
/// both on again, so everything that had changed underneath was built in the
/// middle of the movement. Now that waits until the page is gone
/// (DECISIONS 364).
///
/// The bar of a running workout is not in here: it has to be right at once.
class _StillUnderAPage extends StatefulWidget {
  const _StillUnderAPage({required this.child});

  final Widget child;

  @override
  State<_StillUnderAPage> createState() => _StillUnderAPageState();
}

class _StillUnderAPageState extends State<_StillUnderAPage> {
  Animation<double>? _over;
  bool _free = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final over = ModalRoute.of(context)?.secondaryAnimation;
    if (over == _over) return;
    _over?.removeStatusListener(_moved);
    _over = over?..addStatusListener(_moved);
    _free = over?.isDismissed ?? true;
  }

  void _moved(AnimationStatus status) {
    if (status.isDismissed == _free) return;
    setState(() => _free = status.isDismissed);
  }

  @override
  void dispose() {
    _over?.removeStatusListener(_moved);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      TickerMode(enabled: _free, child: widget.child);
}

/// The bar of a running workout, and the menu under it.
class _Bottom extends ConsumerWidget {
  const _Bottom({required this.onTab});

  /// Told which of the router's branches was tapped.
  final ValueChanged<int> onTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visible = visibleBranches(coach: ref.watch(coachEnabledProvider));

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _ActiveWorkoutBar(),
        Divider(
          height: _lineHeight,
          color: Theme.of(context).colorScheme.outline,
        ),
        // The bar follows the pager rather than the router, so dragging a
        // tab into view moves the highlight with you instead of leaving it
        // behind until the page lands. Halfway across is where it goes over,
        // and pull back before that and it never moved. Tapping is unchanged:
        // the position jumps, and the bar plays its own short animation.
        ValueListenableBuilder<double>(
          valueListenable: ref.watch(tabPositionProvider),
          builder: (context, position, _) => _OneLineLabels(
            labels: [for (final branch in visible) _tabs[branch].label],
            child: NavigationBar(
              selectedIndex: position.round().clamp(0, visible.length - 1),
              onDestinationSelected: (index) => onTab(visible[index]),
              destinations: [
                for (final branch in visible)
                  NavigationDestination(
                    icon: LineIcon(_tabs[branch].icon),
                    label: _tabs[branch].label,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The line above the navigation bar.
const double _lineHeight = 1;

/// The page, ending where the navigation bar begins.
///
/// The scaffold lets it run on under everything at the bottom, and says how
/// high that is. What is left of it without the navigation bar is the bar of
/// a running workout: the page is told of that as bottom padding, the way it
/// is told of the bar Android draws, so its last row can scroll clear of it.
class _AboveNavigation extends StatelessWidget {
  const _AboveNavigation({required this.android, required this.child});

  /// How high the bar is that Android draws at the bottom. The navigation
  /// bar adds it to its own height.
  final double android;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final below = media.padding.bottom;
    final navigation = math.min(
      below,
      (NavigationBarTheme.of(context).height ?? 80) + _lineHeight + android,
    );
    return Padding(
      padding: EdgeInsets.only(bottom: navigation),
      child: MediaQuery(
        data: media.copyWith(
          padding: media.padding.copyWith(bottom: below - navigation),
        ),
        child: child,
      ),
    );
  }
}

/// The names under the tabs on one line each: as large as the text size
/// asks, but never so large that one breaks. With large text on a narrow
/// phone, "Voortgang" read "Voortga" with "ng" on a line below it.
class _OneLineLabels extends StatelessWidget {
  const _OneLineLabels({required this.labels, required this.child});

  final List<String> labels;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // The bold one, which is the widest a name gets.
    final style =
        theme.navigationBarTheme.labelTextStyle?.resolve({
          WidgetState.selected,
        }) ??
        theme.textTheme.labelMedium;
    final room =
        MediaQuery.sizeOf(context).width / labels.length - 2 * AppSpacing.xs;
    var widest = 0.0;
    for (final label in labels) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    if (widest <= 0 || room <= 0) return child;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: math.min(
        MediaQuery.textScalerOf(context).scale(1),
        room / widest,
      ),
      child: child,
    );
  }
}

class _ActiveWorkoutBar extends ConsumerStatefulWidget {
  const _ActiveWorkoutBar();

  @override
  ConsumerState<_ActiveWorkoutBar> createState() => _ActiveWorkoutBarState();
}

class _ActiveWorkoutBarState extends ConsumerState<_ActiveWorkoutBar> {
  Timer? _ticker;

  /// Whether the bar is on screen, which is not the same as whether a session
  /// is running.
  ///
  /// Starting one pushes its own screen up over the shell, and the bar used to
  /// appear underneath at that very moment - you saw it flash into the strip
  /// the rising page had not covered yet. It now waits for that page to be up,
  /// by which time nobody can see it arrive.
  ///
  /// Ending one is the other way round: the bar goes at once, before the page
  /// sinks away, so the strip it uncovers never shows a bar for a session that
  /// is over.
  bool _showing = false;

  /// The last state we reacted to, so a session cancelled during the wait
  /// cancels the arrival with it.
  bool _running = false;

  /// Whether the stream has produced anything yet. The first value it gives is
  /// simply what was already true - a session you opened the app on - and
  /// there is no arrival to wait for.
  bool _known = false;

  Timer? _reveal;

  /// The room a bar that just went still takes up. Giving it back lays out
  /// every tab again, all five of them, and that used to land in the first
  /// frames of the page sinking away. Nobody sees the room, so it goes once
  /// that page is gone (DECISIONS 363).
  double _room = 0;

  /// For the same reason the bar arrives well after the session's page has
  /// landed, and not in the frame in which it builds its exercises.
  static const _afterTheSlide = Duration(milliseconds: 500);

  /// The bar's clock ticks only while a workout shows in it: it ticked
  /// every second all day (DECISIONS 293).
  void _tickWhile(bool shown) {
    if (shown == (_ticker != null)) return;
    _ticker?.cancel();
    _ticker = shown
        ? Timer.periodic(const Duration(seconds: 1), (_) {
            if (mounted) setState(() {});
          })
        : null;
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _reveal?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(activeWorkoutProvider);
    final cardios = ref.watch(runningCardioProvider);
    ref.watch(cardioNoticeProvider);
    final workout = async.value;
    // One of the two at most: they do not run together (DECISIONS 384).
    final cardio = workout == null ? cardios.value : null;

    // Opening the app on a session already in progress shows the bar straight
    // away: there is no arrival to hide behind.
    if (!_known && async.hasValue && cardios.hasValue) {
      _known = true;
      _running = workout != null || cardio != null;
      _showing = _running;
    }

    void follow() {
      final workout = ref.read(activeWorkoutProvider);
      final cardio = ref.read(runningCardioProvider);
      if (!workout.hasValue || !cardio.hasValue) return;
      final running = workout.value != null || cardio.value != null;
      if (_known && running == _running) return;

      _reveal?.cancel();
      _reveal = null;
      final wasKnown = _known;
      _known = true;
      _running = running;

      // Only a session that starts while you are watching has a screen rising
      // over the shell to hide the arrival behind.
      if (!running) {
        final box = _showing ? context.findRenderObject() : null;
        setState(() {
          _showing = false;
          if (box is RenderBox && box.hasSize) _room = box.size.height;
        });
        _reveal = Timer(_afterTheSlide, () {
          if (mounted) setState(() => _room = 0);
        });
        return;
      }
      if (!wasKnown) {
        setState(() => _showing = true);
        return;
      }
      _reveal = Timer(_afterTheSlide, () {
        if (!mounted) return;
        setState(() {
          _showing = true;
          _room = 0;
        });
      });
    }

    ref
      ..listen(activeWorkoutProvider, (_, _) => follow())
      ..listen(runningCardioProvider, (_, _) => follow());

    final running = workout != null || cardio != null;
    _tickWhile(running && _showing);
    if (!running || !_showing) return SizedBox(height: _room);

    final now = DateTime.now();
    final (:name, :words, :elapsed) = switch ((workout, cardio)) {
      (final workout?, _) => (
        name: workout.workout.name,
        words: switch (workout.totalSets - workout.skippedSets) {
          // What you skipped is no longer to do.
          > 0 && final sets => '${workout.doneSets} van $sets sets',
          _ => '',
        },
        elapsed: now
            .difference(
              DateTime.fromMillisecondsSinceEpoch(workout.workout.startedAt),
            )
            .inSeconds,
      ),
      (_, final cardio?) => (
        name: cardio.machine.name,
        words: cardioLeft(cardio, now),
        elapsed: cardio.elapsedAt(now).inSeconds,
      ),
      _ => (name: '', words: '', elapsed: 0),
    };

    final theme = Theme.of(context);
    // Dark in both modes: it floats over the page as the one thing that is
    // going on.
    final ground = theme.brightness == Brightness.dark
        ? AppColors.darkSurfaceHigh
        : AppColors.lightOnSurface;
    const text = AppColors.darkOnSurface;
    const muted = Color(0xFFB8C0CD);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Material(
        color: ground,
        borderRadius: BorderRadius.circular(26),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(
            workout != null ? Routes.workout : Routes.cardioRunning,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  const _Dot(),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: text,
                            height: 1.25,
                          ),
                        ),
                        // Left out when it does not fit, rather than cut off
                        // halfway a number.
                        if (words.isNotEmpty)
                          _WhenItFits(
                            words,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: muted,
                              height: 1.25,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    Formatters.duration(elapsed),
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: text,
                      fontSize: 20,
                      letterSpacing: 0,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  const Icon(Icons.keyboard_arrow_up, color: muted, size: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The dot with a glow that says something is going on. It does not blink.
class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) => Container(
    width: 20,
    height: 20,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: AppColors.accent.withValues(alpha: 0.22),
    ),
    child: Container(
      width: 10,
      height: 10,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.accent,
      ),
    ),
  );
}

/// One line of text, or nothing when it is wider than the room there is.
class _WhenItFits extends StatelessWidget {
  const _WhenItFits(this.text, {this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final fits = painter.width <= box.maxWidth;
      painter.dispose();
      return fits ? Text(text, style: style, maxLines: 1) : const SizedBox();
    },
  );
}
