import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_motion.dart';

/// The box of a set, a supplement, anything you tick off. Green tick: done.
/// Red cross: left out on purpose. Empty: not yet.
///
/// Only the box: what makes it a button, and how large that is, is up to the
/// place it stands.
class TickBox extends StatelessWidget {
  const TickBox({super.key, required this.done, this.skipped = false});

  final bool done;
  final bool skipped;

  @override
  Widget build(BuildContext context) {
    final filled = done
        ? AppColors.successOf(context)
        : skipped
        ? AppColors.dangerOf(context)
        : null;
    return AnimatedContainer(
      duration: AppMotion.of(context, AppMotion.fast),
      curve: AppMotion.enterCurve,
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        // Clear rather than nothing: the colour fades in and out by itself.
        color: filled ?? AppColors.edgeOf(context).withValues(alpha: 0),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: filled ?? AppColors.edgeOf(context),
          width: 2,
        ),
      ),
      child: AnimatedSwitcher(
        duration: AppMotion.of(context, AppMotion.fast),
        switchInCurve: AppMotion.enterCurve,
        switchOutCurve: AppMotion.exitCurve,
        child: filled == null
            ? const SizedBox.shrink()
            : OverflowBox(
                key: ValueKey(skipped),
                maxWidth: 32,
                maxHeight: 32,
                child: Icon(
                  skipped ? Icons.close : Icons.check,
                  size: 21,
                  color: AppColors.onSuccessOf(context),
                ),
              ),
      ),
    );
  }
}
