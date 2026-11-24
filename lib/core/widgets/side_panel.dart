import 'package:flutter/material.dart';

import '../theme/app_motion.dart';

/// A panel over the whole screen, the tab bar too, from the left or the
/// right edge: the coach's conversations, a schema's panel.
///
/// It slides in with [AppMotion.enter] and out a fifth sooner. With less
/// motion asked for it is simply there, and simply gone (DECISIONS 311).
/// Swiping it back, or tapping beside it, closes it.
Future<T?> showSidePanel<T>(
  BuildContext context, {
  required bool fromLeft,
  required WidgetBuilder builder,
}) {
  final still = AppMotion.reduced(context);
  return Navigator.of(context, rootNavigator: true).push<T>(
    _SidePanelRoute<T>(
      still ? Duration.zero : AppMotion.exit,
      enter: still ? Duration.zero : AppMotion.enter,
      pageBuilder: (context, _, _) => builder(context),
      transitionBuilder: (context, animation, _, child) => still
          ? child
          : SlideTransition(
              position:
                  Tween(
                    begin: Offset(fromLeft ? -1 : 1, 0),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(
                      parent: animation,
                      curve: AppMotion.enterCurve,
                      reverseCurve: AppMotion.exitCurve,
                    ),
                  ),
              child: child,
            ),
    ),
  );
}

/// A dialog route that leaves sooner than it came: [RawDialogRoute] uses
/// one duration for both.
class _SidePanelRoute<T> extends RawDialogRoute<T> {
  _SidePanelRoute(
    this._exit, {
    required Duration enter,
    required super.pageBuilder,
    required super.transitionBuilder,
  }) : super(
         barrierDismissible: true,
         barrierLabel: 'Sluiten',
         barrierColor: Colors.black54,
         transitionDuration: enter,
       );

  final Duration _exit;

  @override
  Duration get reverseTransitionDuration => _exit;
}
