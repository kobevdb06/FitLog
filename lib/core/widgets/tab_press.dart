import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';

/// No plane behind a tab that is pressed: it was exactly as wide as the word
/// and matched nothing else (DECISIONS 401). Only a keyboard still sees where
/// it is.
WidgetStateProperty<Color?> tabOverlay(Color onSurface) =>
    WidgetStateProperty.resolveWith(
      (states) => onSurface.withValues(
        alpha: states.contains(WidgetState.focused) ? 0.10 : 0,
      ),
    );

/// Around a row of tabs: tells the [TabWord]s in it where a finger is down.
class TabPress extends StatefulWidget implements PreferredSizeWidget {
  const TabPress({super.key, required this.child});

  final Widget child;

  /// As high as a row of tabs, for under the title of a screen.
  @override
  Size get preferredSize => const Size.fromHeight(kTextTabBarHeight + 2);

  @override
  State<TabPress> createState() => _TabPressState();
}

class _TabPressState extends State<TabPress> {
  /// Where the finger went down, on the screen; null when none is.
  final _finger = ValueNotifier<Offset?>(null);

  @override
  void dispose() {
    _finger.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (event) => _finger.value = event.position,
    // Swiping the row, or away from it, is no press.
    onPointerMove: (event) {
      final from = _finger.value;
      if (from != null && (event.position - from).distance > kTouchSlop) {
        _finger.value = null;
      }
    },
    onPointerUp: (_) => _finger.value = null,
    onPointerCancel: (_) => _finger.value = null,
    child: _Finger(finger: _finger, child: widget.child),
  );
}

class _Finger extends InheritedWidget {
  const _Finger({required this.finger, required super.child});

  final ValueNotifier<Offset?> finger;

  @override
  bool updateShouldNotify(_Finger old) => finger != old.finger;
}

/// The name of a tab. It lights up the moment it is pressed, and lets go
/// slowly, so the colour of the chosen tab takes over without a dip.
class TabWord extends StatefulWidget {
  const TabWord(this.text, {super.key, this.reach = AppSpacing.md});

  final String text;

  /// How far beside the word still counts as this tab.
  final double reach;

  @override
  State<TabWord> createState() => _TabWordState();
}

class _TabWordState extends State<TabWord> with SingleTickerProviderStateMixin {
  late final _light = AnimationController(vsync: this);
  ValueNotifier<Offset?>? _finger;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final finger = context
        .dependOnInheritedWidgetOfExactType<_Finger>()
        ?.finger;
    if (finger == _finger) return;
    _finger?.removeListener(_changed);
    _finger = finger?..addListener(_changed);
  }

  @override
  void dispose() {
    _finger?.removeListener(_changed);
    _light.dispose();
    super.dispose();
  }

  void _changed() {
    final at = _finger?.value;
    if (at == null) {
      if (_light.value > 0) {
        _light.animateBack(
          0,
          duration: AppMotion.of(context, kTabScrollDuration),
        );
      }
      return;
    }
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final x = box.globalToLocal(at).dx;
    if (x >= -widget.reach && x < box.size.width + widget.reach) {
      _light.value = 1;
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _light,
    builder: (context, _) => Text(
      widget.text,
      maxLines: 1,
      softWrap: false,
      style: TextStyle(
        color: Color.lerp(
          DefaultTextStyle.of(context).style.color,
          Theme.of(context).colorScheme.onSurface,
          _light.value,
        ),
      ),
    ),
  );
}
