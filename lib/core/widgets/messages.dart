import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';

/// What a message is about: the sign at its start, and how long it stays
/// (DECISIONS 358).
enum MessageKind {
  /// Something is gone.
  removed(Icons.delete_outline, Colors.transparent, _text, 5),

  /// Something worked.
  done(Icons.check, _green, _onGreen, 3),

  /// Good to know.
  info(Icons.info_outline, Color(0xFF475063), _text, 5),

  /// Something did not work.
  failed(Icons.priority_high, Color(0xFFD93036), Colors.white, 6),

  /// A personal record.
  record(Icons.emoji_events_outlined, _green, _onGreen, 5);

  const MessageKind(this.icon, this.ground, this.ink, this.seconds);

  final IconData icon;
  final Color ground;
  final Color ink;
  final int seconds;
}

// Dark in both modes, like the rest bar: the one thing that floats.
const _text = Color(0xFFF1F3F7);
const _quiet = Color(0xFFC3CAD6);
const _action = Color(0xFFA9C4FF);
const _green = Color(0xFF5BC98C);
const _onGreen = Color(0xFF10141C);

/// How long you can put something back.
const Duration kUndoTime = Duration(seconds: 5);

/// A short message at the bottom of the screen, above whatever bar is there.
///
/// With [retry] the message stays until you use it or swipe it away, or
/// until you leave the page it was about.
void showMessage(
  BuildContext context,
  MessageKind kind,
  String text, {
  String? detail,
  VoidCallback? retry,
}) {
  final shown = _show(
    ScaffoldMessenger.of(context),
    kind,
    text,
    detail: detail,
    actionLabel: retry == null ? null : 'Opnieuw',
    onAction: retry == null
        ? null
        : () {
            if (context.mounted) retry();
          },
    stays: retry != null,
  );
  if (retry == null) return;
  var closed = false;
  unawaited(shown.closed.then((_) => closed = true));
  unawaited(
    ModalRoute.of(context)?.popped.then((_) {
      if (!closed) shown.close();
    }),
  );
}

/// Says what just happened and offers to put it back, for as long as the
/// ring around the sign runs.
///
/// Takes the messenger, not a context: the row or the sheet it is called
/// from is often gone by then. [onlyFor] is for what is final after that
/// time; anything else stays for a screen reader, which needs longer.
void showUndo(
  ScaffoldMessengerState messenger,
  String text, {
  required VoidCallback onUndo,
  MessageKind kind = MessageKind.removed,
  Duration? onlyFor,
}) {
  if (!messenger.mounted) return;
  _show(
    messenger,
    kind,
    text,
    actionLabel: 'Zet terug',
    onAction: onUndo,
    runsOut: onlyFor ?? kUndoTime,
    stays:
        onlyFor == null &&
        (MediaQuery.maybeAccessibleNavigationOf(messenger.context) ?? false),
  );
}

ScaffoldFeatureController<SnackBar, SnackBarClosedReason> _show(
  ScaffoldMessengerState messenger,
  MessageKind kind,
  String text, {
  String? detail,
  String? actionLabel,
  VoidCallback? onAction,
  Duration? runsOut,
  bool stays = false,
}) {
  // A long sentence takes longer to read.
  final reading = Duration(
    milliseconds: math.max(
      kind.seconds * 1000,
      (text.length + (detail?.length ?? 0)) * 70,
    ),
  );
  final light = Theme.of(messenger.context).brightness == Brightness.light;
  messenger.hideCurrentSnackBar();
  return messenger.showSnackBar(
    _LeavingSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        dismissDirection: DismissDirection.horizontal,
        margin: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md,
        ),
        padding: EdgeInsets.zero,
        elevation: 6,
        backgroundColor: light
            ? const Color(0xFF1B2130)
            : const Color(0xFF303A4B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        duration: runsOut ?? reading,
        persist: stays,
        content: MessageBar(
          kind: kind,
          text: text,
          detail: detail,
          actionLabel: actionLabel,
          onAction: onAction == null
              ? null
              : () {
                  messenger.hideCurrentSnackBar();
                  onAction();
                },
          ring: runsOut == null || stays
              ? null
              : (since: DateTime.now(), time: runsOut),
        ),
      ),
    ),
  );
}

/// A bar that goes away as calmly as it comes.
///
/// Flutter's own keeps its full height on the way out and fades within a
/// fifth of the time, some fifty milliseconds: it looked simply gone. Here
/// it sinks and fades for as long as it took to come in.
class _LeavingSnackBar extends SnackBar {
  _LeavingSnackBar(this.bar, {super.key, super.animation})
    : super(
        content: bar.content,
        behavior: bar.behavior,
        margin: bar.margin,
        duration: bar.duration,
        persist: bar.persist,
      );

  final SnackBar bar;

  @override
  SnackBar withAnimation(Animation<double> newAnimation, {Key? fallbackKey}) =>
      _LeavingSnackBar(bar, key: key ?? fallbackKey, animation: newAnimation);

  @override
  State<SnackBar> createState() => _LeavingSnackBarState();
}

class _LeavingSnackBarState extends State<SnackBar> {
  late _Arrival _arrival;

  /// 1 while it stands there, to 0 when it is gone.
  late Animation<double> _left;

  @override
  void initState() {
    super.initState();
    _follow();
  }

  @override
  void didUpdateWidget(SnackBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animation != oldWidget.animation) _follow();
  }

  void _follow() {
    _arrival = _Arrival(widget.animation!);
    _left = _arrival.left;
  }

  @override
  Widget build(BuildContext context) => ClipRect(
    // At its own lower edge, so it sinks behind what is under it.
    child: FadeTransition(
      opacity: _left,
      child: SlideTransition(
        position: _left.drive(
          Tween(begin: const Offset(0, 0.6), end: Offset.zero),
        ),
        child: (widget as _LeavingSnackBar).bar.withAnimation(_arrival),
      ),
    ),
  );
}

/// The way in of a bar, which stays where it got to once the bar leaves.
class _Arrival extends Animation<double> with AnimationWithParentMixin<double> {
  _Arrival(this.parent);

  @override
  final Animation<double> parent;

  double _reached = 1;

  bool get _leaving =>
      parent.status == AnimationStatus.reverse ||
      parent.status == AnimationStatus.dismissed;

  @override
  AnimationStatus get status =>
      _leaving ? AnimationStatus.completed : parent.status;

  @override
  double get value {
    // Before its first frame it is at rest at 0: not yet on its way out.
    if (!_leaving) return _reached = parent.value;
    return _reached;
  }

  late final Animation<double> left = _Left(this);
}

/// What is left of a bar on its way out.
class _Left extends Animation<double> with AnimationWithParentMixin<double> {
  _Left(this._arrival);

  final _Arrival _arrival;

  @override
  Animation<double> get parent => _arrival.parent;

  @override
  double get value {
    if (!_arrival._leaving) return 1;
    final from = _arrival._reached;
    if (from <= 0) return 0;
    return AppMotion.moveCurve.transform((parent.value / from).clamp(0, 1));
  }
}

/// What is in the bar: the sign, the words, and the button next to them.
class MessageBar extends StatelessWidget {
  const MessageBar({
    super.key,
    required this.kind,
    required this.text,
    this.detail,
    this.actionLabel,
    this.onAction,
    this.ring,
  });

  final MessageKind kind;
  final String text;
  final String? detail;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// When it was shown and how long it runs: another page draws the bar anew,
  /// and the ring goes on from where it was.
  final ({DateTime since, Duration time})? ring;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final ring = this.ring;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          10,
          AppSpacing.xs,
          onAction == null ? 18 : AppSpacing.xs,
          AppSpacing.xs,
        ),
        child: Row(
          children: [
            SizedBox.square(
              dimension: 36,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: kind.ground,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(kind.icon, size: 19, color: kind.ink),
                  ),
                  if (ring != null) _Ring(since: ring.since, time: ring.time),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      text,
                      style: theme.bodyMedium?.copyWith(
                        color: _text,
                        fontWeight: FontWeight.w500,
                        height: 1.35,
                      ),
                    ),
                    if (detail case final detail?)
                      Text(
                        detail,
                        style: theme.bodySmall?.copyWith(
                          color: _quiet,
                          height: 1.35,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (onAction != null)
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(
                  foregroundColor: _action,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                child: Text(actionLabel!),
              ),
          ],
        ),
      ),
    );
  }
}

/// Runs out while you can still put something back.
class _Ring extends StatefulWidget {
  const _Ring({required this.since, required this.time});

  final DateTime since;
  final Duration time;

  @override
  State<_Ring> createState() => _RingState();
}

class _RingState extends State<_Ring> with SingleTickerProviderStateMixin {
  late final _left = AnimationController(vsync: this, value: 1);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Whole and still when Android asks for less motion: the bar leaving is
    // what says the time is over.
    if (AppMotion.reduced(context)) {
      _left.value = 1;
      return;
    }
    final gone = DateTime.now().difference(widget.since);
    final left = widget.time - gone;
    if (left <= Duration.zero) {
      _left.value = 0;
      return;
    }
    _left.value = left.inMilliseconds / widget.time.inMilliseconds;
    unawaited(_left.animateTo(0, duration: left));
  }

  @override
  void dispose() {
    _left.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ExcludeSemantics(child: CustomPaint(painter: _RingPainter(_left)));
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.left) : super(repaint: left);

  final Animation<double> left;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final circle = (Offset.zero & size).deflate(2);
    canvas.drawOval(circle, line..color = const Color(0xFF56627A));
    if (left.value <= 0) return;
    canvas.drawArc(
      circle,
      -math.pi / 2,
      2 * math.pi * left.value,
      false,
      line..color = const Color(0xFF8DB0FF),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.left != left;
}
