import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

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
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: filled,
        borderRadius: BorderRadius.circular(10),
        border: filled == null
            ? Border.all(color: AppColors.edgeOf(context), width: 2)
            : null,
      ),
      child: filled == null
          ? null
          : Icon(
              skipped ? Icons.close : Icons.check,
              size: 21,
              color: AppColors.onSuccessOf(context),
            ),
    );
  }
}
