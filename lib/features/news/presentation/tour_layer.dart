import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/tour_spot.dart';
import '../../../routing/open_workout.dart';
import '../../../routing/router.dart';
import 'tour_controller.dart';
import 'tour_sheets.dart';

/// Lies over every page, and shows the tour while there is one: all dark but
/// the place it is about, and a card that tells what it is (DECISIONS 406).
class TourLayer extends ConsumerStatefulWidget {
  const TourLayer({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<TourLayer> createState() => _TourLayerState();
}

class _TourLayerState extends ConsumerState<TourLayer>
    with WidgetsBindingObserver {
  final _view = GlobalKey<_TourViewState>();

  @override
  void initState() {
    super.initState();
    // Before the router's own: back stops the tour, and not the page.
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Future<bool> didPopRoute() async {
    if (!(_view.currentState?.shows ?? false)) return false;
    ref.read(tourProvider.notifier).stop();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final tour = ref.watch(tourProvider);
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (tour != null) _TourView(key: _view, tour: tour),
      ],
    );
  }
}

class _TourView extends ConsumerStatefulWidget {
  const _TourView({super.key, required this.tour});

  final TourState tour;

  @override
  ConsumerState<_TourView> createState() => _TourViewState();
}

class _TourViewState extends ConsumerState<_TourView>
    with TickerProviderStateMixin {
  static const _gap = 24.0;
  static const _edge = AppSpacing.md;

  /// The light closing in on the place, and the card coming with it.
  late final _appear = AnimationController(vsync: this);

  /// The line around what to tap, a few times.
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  final _card = GlobalKey();

  /// The page of this stop is there.
  bool _arrived = false;

  /// You are on another page, or something lies over this one: the tour
  /// keeps out of the way until you are back.
  bool _away = false;

  /// It was brought into sight, if it had to be.
  bool _scrolled = false;

  Rect? _light;
  double _radius = AppSpacing.radiusLg;
  Rect? _ring;
  double _ringRadius = AppSpacing.radiusLg;
  double _top = 0;
  Rect? _last;

  /// A page that does not come, or has no such place: then without light.
  Timer? _patience;

  bool get shows => !_away;

  @override
  void initState() {
    super.initState();
    _wait();
    WidgetsBinding.instance.addPostFrameCallback((_) => _look());
  }

  @override
  void didUpdateWidget(_TourView old) {
    super.didUpdateWidget(old);
    if (old.tour == widget.tour) return;
    _arrived = false;
    _away = false;
    _scrolled = false;
    _light = null;
    _ring = null;
    _last = null;
    _appear.value = 0;
    _pulse.reset();
    _wait();
  }

  @override
  void dispose() {
    _patience?.cancel();
    _appear.dispose();
    _pulse.dispose();
    super.dispose();
  }

  void _wait() {
    _patience?.cancel();
    _patience = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted || _arrived) return;
      if (_here) {
        _arrive();
      } else {
        // The page never came: locked, or sent on to another.
        ref.read(tourProvider.notifier).stop();
      }
    });
  }

  String get _path => Uri.parse(widget.tour.stop.route).path;

  bool get _here => openPath(ref.read(routerProvider)) == _path;

  /// Whether the page of this stop is still under the one that shows.
  bool get _under {
    bool holds(List<RouteMatchBase> matches) => matches.any(
      (match) =>
          match.matchedLocation == _path ||
          (match is ShellRouteMatch && holds(match.matches)),
    );
    return holds(
      ref.read(routerProvider).routerDelegate.currentConfiguration.matches,
    );
  }

  void _arrive() {
    _patience?.cancel();
    setState(() => _arrived = true);
    _appear.duration = AppMotion.of(context, AppMotion.move);
    unawaited(_appear.forward(from: 0));
    if (!AppMotion.reduced(context)) {
      unawaited(_pulse.repeat(reverse: true, count: 6));
    }
  }

  /// Looks where everything is, after every frame there is. It asks for no
  /// frames itself: what does not move needs none.
  void _look() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _look());

    final own = context.findRenderObject();
    if (own is! RenderBox || !own.hasSize) return;
    final stop = widget.tour.stop;
    final done =
        stop.attempt != null &&
        ref.read(tourDoneProvider(widget.tour.item.id)) != null;
    final tried = done && stop.doneSpot != null;
    final spot = TourSpot.find(tried ? stop.doneSpot! : stop.spot);

    if (_arrived) {
      final away = !_here || (spot?.covered ?? false);
      if (away != _away) setState(() => _away = away);
      if (away) {
        // Gone for good: to another tab, or behind the lock.
        if (!_here && !_under) {
          final tour = ref.read(tourProvider.notifier);
          scheduleMicrotask(tour.stop);
        }
        return;
      }
    } else if (!_here) {
      return;
    }

    Rect? place(TourSpotPlace? spot) => spot == null
        ? null
        : MatrixUtils.transformRect(
            spot.box.getTransformTo(own),
            Offset.zero & spot.box.size,
          );
    var light = place(spot);
    // A tab that is still beside the screen.
    if (light != null &&
        (light.center.dx < 0 || light.center.dx > own.size.width)) {
      light = null;
    }

    if (!_arrived) {
      if (light == null) return;
      final coming = ModalRoute.of(spot!.context)?.animation;
      final still = light == _last && (coming?.isCompleted ?? true);
      _last = light;
      if (still) {
        _arrive();
      } else {
        WidgetsBinding.instance.scheduleFrame();
      }
      return;
    }

    final ring = stop.ring == null || done || light == null
        ? null
        : TourSpot.find(stop.ring!);
    final card = _card.currentContext?.size?.height;
    if (card == null) return;
    _lay(
      size: own.size,
      card: card,
      light: light,
      radius: tried ? AppSpacing.radiusXl : spot?.radius ?? 0,
      toCard: tried && stop.toCard,
      low: stop.cardLow || tried,
      ring: place(ring),
      ringRadius: ring?.radius ?? 0,
      spot: spot,
    );
  }

  /// The card beside the light: under it, above it, or at the bottom of the
  /// screen.
  void _lay({
    required Size size,
    required double card,
    required Rect? light,
    required double radius,
    required bool toCard,
    required bool low,
    required Rect? ring,
    required double ringRadius,
    required TourSpotPlace? spot,
  }) {
    final safe = MediaQuery.paddingOf(context);
    final bottom = size.height - math.max(safe.bottom + _edge, _gap) - card;
    final highest = safe.top + _edge;
    var top = bottom;
    var lit = light;
    if (light != null) {
      final free = low ? light.bottom + _edge <= bottom : false;
      if (!free && light.bottom + _gap <= bottom && !low) {
        top = light.bottom + _gap;
      } else if (!free &&
          !toCard &&
          light.top - _gap - card >= highest &&
          light.bottom <= size.height - safe.bottom) {
        top = light.top - _gap - card;
      } else if (!free) {
        // No room beside it: brought up once, and cut off by the card.
        if (!_scrolled && !toCard && light.top > highest + 120) {
          _scrolled = true;
          unawaited(
            Scrollable.ensureVisible(
              spot!.context,
              alignment: 0.1,
              duration: AppMotion.of(context, AppMotion.move),
              curve: AppMotion.moveCurve,
            ),
          );
        }
      }
      // From edge to edge it would have no corners.
      final left = math.max(light.left, 6.0);
      final right = math.min(light.right, size.width - 6);
      final under = toCard
          ? top - _edge
          : top > light.top
          ? math.min(light.bottom, top - _edge)
          : light.bottom;
      lit = right > left && under > light.top
          ? Rect.fromLTRB(left, light.top, right, under)
          : null;
    }
    if (lit == _light &&
        ring == _ring &&
        top == _top &&
        radius == _radius &&
        ringRadius == _ringRadius) {
      return;
    }
    setState(() {
      _light = lit;
      _radius = radius;
      _ring = ring;
      _ringRadius = ringRadius;
      _top = top;
    });
  }

  @override
  Widget build(BuildContext context) {
    // What is lit changes with it.
    final item = widget.tour.item;
    final done = item.stop!.attempt == null
        ? null
        : ref.watch(tourDoneProvider(item.id));
    if (_away) return const SizedBox.shrink();
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(
          child: AnimatedBuilder(
            animation: Listenable.merge([_appear, _pulse]),
            builder: (context, _) => CustomPaint(
              size: Size.infinite,
              painter: _LightPainter(
                dim: dark ? const Color(0xBD04060A) : const Color(0x94141C2D),
                line: AppColors.accentOf(context),
                halo: AppColors.accent.withValues(alpha: dark ? 0.28 : 0.45),
                light: _light,
                radius: _radius,
                ring: _ring,
                ringRadius: _ringRadius,
                open: AppMotion.enterCurve.transform(_appear.value),
                pulse: AppMotion.moveCurve.transform(_pulse.value),
              ),
            ),
          ),
        ),
        if (_arrived)
          Positioned(
            left: _edge,
            right: _edge,
            top: _top,
            child: FadeTransition(
              opacity: CurvedAnimation(
                parent: _appear,
                curve: AppMotion.enterCurve,
              ),
              child: KeyedSubtree(
                key: _card,
                child: _TourCard(tour: widget.tour, done: done),
              ),
            ),
          ),
      ],
    );
  }
}

/// The dark over the page, with the light cut out of it. In the light a tap
/// reaches the page; anywhere else it stops here.
class _LightPainter extends CustomPainter {
  const _LightPainter({
    required this.dim,
    required this.line,
    required this.halo,
    required this.light,
    required this.radius,
    required this.ring,
    required this.ringRadius,
    required this.open,
    required this.pulse,
  });

  final Color dim;
  final Color line;
  final Color halo;
  final Rect? light;
  final double radius;
  final Rect? ring;
  final double ringRadius;

  /// From 0 to 1: how far the light closed in.
  final double open;
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    final ground = Paint()..color = dim;
    final light = this.light;
    if (light == null || open == 0) {
      canvas.drawRect(all, ground);
      return;
    }
    final wide = (1 - open) * 48;
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(all)
        ..addRRect(
          RRect.fromRectAndRadius(
            light.inflate(wide),
            Radius.circular(radius + wide),
          ),
        ),
      ground,
    );
    final ring = this.ring;
    if (ring == null) return;
    void around(double from, double width, Color colour) => canvas.drawRRect(
      RRect.fromRectAndRadius(
        ring.inflate(wide + from + width / 2),
        Radius.circular(ringRadius + wide + from + width / 2),
      ),
      Paint()
        ..color = colour.withValues(alpha: colour.a * open)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
    around(3, 6 + pulse * 5, halo);
    around(0, 3, line);
  }

  @override
  bool hitTest(Offset position) => !(light?.contains(position) ?? false);

  @override
  bool shouldRepaint(_LightPainter old) =>
      old.light != light ||
      old.radius != radius ||
      old.ring != ring ||
      old.ringRadius != ringRadius ||
      old.open != open ||
      old.pulse != pulse ||
      old.dim != dim ||
      old.line != line;
}

/// Where you are in the tour, what this is, and what you can try.
class _TourCard extends ConsumerWidget {
  const _TourCard({required this.tour, required this.done});

  final TourState tour;
  final String? done;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final stop = tour.stop;
    final attempt = stop.attempt;
    final full = attempt == null || done != null;
    final height = MediaQuery.sizeOf(context).height;

    Widget line(Widget mark, String text, Color colour) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          mark,
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(
                height: 1.35,
                fontWeight: FontWeight.w600,
                color: colour,
              ),
            ),
          ),
        ],
      ),
    );

    return Semantics(
      container: true,
      explicitChildNodes: true,
      scopesRoute: true,
      namesRoute: true,
      label: 'Rondleiding',
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
          boxShadow: const [
            BoxShadow(
              color: Color(0x66000000),
              offset: Offset(0, 12),
              blurRadius: 40,
            ),
          ],
        ),
        child: Material(
          color: theme.brightness == Brightness.dark
              ? const Color(0xFF232B39)
              : Colors.white,
          borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: height * 0.6),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (tour.stops.length > 1) ...[
                    TourBars(step: tour.at + 1, of: tour.stops.length),
                    const SizedBox(height: 14),
                  ],
                  // The largest letters Android has: then the words scroll.
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Semantics(
                            header: true,
                            liveRegion: true,
                            child: Text(
                              stop.title ?? tour.item.title,
                              textScaler: MediaQuery.textScalerOf(context)
                                  .clamp(maxScaleFactor: 1.25),
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontSize: 20,
                                height: 1.2,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.4,
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            stop.text,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          if (done case final done?)
                            Semantics(
                              liveRegion: true,
                              child: line(
                                Icon(
                                  Icons.check,
                                  size: 20,
                                  color: AppColors.successOf(context),
                                ),
                                done,
                                AppColors.successOf(context),
                              ),
                            )
                          else if (attempt != null)
                            line(
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: AppColors.accentOf(context),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              attempt,
                              AppColors.accentOf(context),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  // Under each other where the letters leave no room.
                  Wrap(
                    alignment: tour.isLast
                        ? WrapAlignment.end
                        : WrapAlignment.spaceBetween,
                    children: [
                      if (!tour.isLast)
                        TextButton(
                          onPressed: ref.read(tourProvider.notifier).stop,
                          style: TextButton.styleFrom(
                            minimumSize: const Size(0, AppSpacing.minTouch),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                            ),
                            foregroundColor: scheme.onSurfaceVariant,
                          ),
                          child: const Text('Stoppen'),
                        ),
                      FilledButton(
                        onPressed: () =>
                            unawaited(ref.read(tourProvider.notifier).next()),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, AppSpacing.minTouch),
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          backgroundColor: full
                              ? scheme.onSurface
                              : AppColors.trackOf(context),
                          foregroundColor: full
                              ? theme.scaffoldBackgroundColor
                              : scheme.onSurface,
                        ),
                        child: Text(tour.isLast ? 'Klaar' : 'Volgende'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
