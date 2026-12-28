import 'package:flutter/material.dart';

import '../../../core/db/database.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import 'exercise_providers.dart';

/// The muscles an exercise works, under its picture: the one that does the
/// work first and bold. The dots have the two blues of the 3D figure, so
/// what lights up there is what stands here (DECISIONS 393).
class MuscleChips extends StatelessWidget {
  const MuscleChips({super.key, required this.exercise});

  final ExerciseRow exercise;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.sm,
    children: [
      _Chip(muscle: exercise.primaryMuscle, main: true),
      for (final muscle in decodeSecondaryMuscles(exercise.secondaryMuscles))
        _Chip(muscle: muscle, main: false),
    ],
  );
}

class _Chip extends StatelessWidget {
  const _Chip({required this.muscle, required this.main});

  final String muscle;
  final bool main;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = Formatters.muscle(muscle);
    return Semantics(
      // One muscle at a time, with what the bold letters and the brighter dot
      // say.
      container: true,
      label: main ? '$name, hoofdspier' : name,
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 36),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: main
                    ? AppColors.accentOf(context)
                    : AppColors.helpingMuscleOf(context),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(
                name,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: main ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
