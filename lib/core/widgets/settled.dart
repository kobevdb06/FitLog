import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/app_motion.dart';

/// Keeps what is on screen until what you asked for is there.
///
/// Another period, week, month or day is another query, and until it
/// answered there was nothing to show: the page emptied, collapsed and came
/// back a moment later, which is a flicker (DECISIONS 367). Here the old
/// choice stays up to the moment the new one can take its place in one go.
///
/// The control itself - the pill, the title over the week - follows your
/// finger and does not wait: keep that outside, on the choice.
class Settled<K> extends ConsumerStatefulWidget {
  const Settled({
    super.key,
    required this.wanted,
    required this.needs,
    required this.builder,
  });

  /// What was chosen.
  final K wanted;

  /// Everything [wanted] is drawn from, watched with the ref given. An error
  /// counts as an answer: it is shown rather than waited out.
  final List<AsyncValue<Object?>> Function(WidgetRef ref, K wanted) needs;

  /// Draws the choice whose numbers are there. The first time that is
  /// [wanted] itself, loading or not.
  final Widget Function(BuildContext context, WidgetRef ref, K shown) builder;

  @override
  ConsumerState<Settled<K>> createState() => _SettledState<K>();
}

class _SettledState<K> extends ConsumerState<Settled<K>> {
  late K _shown = widget.wanted;

  @override
  Widget build(BuildContext context) {
    final answered = widget
        .needs(ref, widget.wanted)
        .every((value) => value.hasValue || value.hasError);
    if (answered) _shown = widget.wanted;
    return widget.builder(context, ref, _shown);
  }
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
