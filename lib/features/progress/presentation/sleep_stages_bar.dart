import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/rows.dart';

/// `1 u 22`, or `48 min` under an hour.
String stageLength(int minutes) {
  if (minutes < 60) return '$minutes min';
  final rest = minutes % 60;
  return rest == 0 ? '${minutes ~/ 60} u' : '${minutes ~/ 60} u $rest';
}

/// What a stretch of a night was. One blue in three strengths, the deepest
/// sleep the brightest: they are parts of one night, not four subjects.
enum SleepStage {
  deep('Diep'),
  rem('REM'),
  light('Licht'),

  /// Lying awake, or minutes the watch did not place.
  other('Wakker of niet ingedeeld');

  const SleepStage(this.label);

  final String label;

  Color colorOf(BuildContext context) => switch (this) {
    deep => AppColors.accentOf(context),
    rem => Color.lerp(
      AppColors.accentOf(context),
      AppColors.pastBarOf(context),
      0.6,
    )!,
    light => AppColors.pastBarOf(context),
    other => AppColors.trackOf(context),
  };
}

/// How long each stage of a night was, in the order they are drawn.
///
/// What the stages leave over is there as such when it is more than a
/// little: otherwise a night of three stages that add up to six of its eight
/// hours would look like a full night of sleep.
List<(SleepStage, int)> sleepStages({
  required Duration length,
  int? light,
  int? rem,
  int? deep,
}) {
  final rest = length.inMinutes - (light ?? 0) - (rem ?? 0) - (deep ?? 0);
  if (rest == length.inMinutes) return const [];
  return [
    if ((deep ?? 0) > 0) (SleepStage.deep, deep!),
    if ((rem ?? 0) > 0) (SleepStage.rem, rem!),
    if ((light ?? 0) > 0) (SleepStage.light, light!),
    if (rest > 15) (SleepStage.other, rest),
  ];
}

/// `Diep 1 u 20, REM 1 u 40, licht 4 u`.
String stagesInWords(List<(SleepStage, int)> parts) => [
  for (final (i, (stage, minutes)) in parts.indexed)
    '${i == 0 || stage == SleepStage.rem ? stage.label : stage.label.toLowerCase()} '
        '${stageLength(minutes)}',
].join(', ');

/// The stages of one night as a bar, each as wide as it lasted. What each
/// colour is, is said once for all of them by [SleepStagesLegend].
class SleepStagesBar extends StatelessWidget {
  const SleepStagesBar({super.key, required this.parts});

  final List<(SleepStage, int)> parts;

  @override
  Widget build(BuildContext context) {
    if (parts.isEmpty) return const SizedBox.shrink();
    return Semantics(
      label: stagesInWords(parts),
      excludeSemantics: true,
      child: SizedBox(
        height: 8,
        child: Row(
          // An empty box takes the least height it is allowed, and a row
          // allows down to none: every stage was 0 high.
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, (stage, minutes)) in parts.indexed) ...[
              if (i > 0) const SizedBox(width: 2),
              Expanded(
                flex: minutes,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: stage.colorOf(context),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// What the colours of the bars under it are.
class SleepStagesLegend extends StatelessWidget {
  const SleepStagesLegend({super.key, required this.stages});

  final Set<SleepStage> stages;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kPageInset),
      child: Wrap(
        spacing: AppSpacing.lg,
        runSpacing: AppSpacing.xs,
        children: [
          for (final stage in SleepStage.values)
            if (stages.contains(stage))
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: stage.colorOf(context),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Text(
                      stage.label,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
        ],
      ),
    );
  }
}
