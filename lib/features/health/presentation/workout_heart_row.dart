import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/database.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/rows.dart';
import '../../../routing/routes.dart';

/// One session with the heart rate a watch measured during it, opening that
/// session on a tap.
class WorkoutHeartRow extends StatelessWidget {
  const WorkoutHeartRow({super.key, required this.workout});

  final WorkoutRow workout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final average = workout.avgHeartRate;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final when = Formatters.longDayInList(
      DateTime.fromMillisecondsSinceEpoch(workout.startedAt),
    );
    final length = Formatters.durationWords(workout.durationSeconds);
    return LooseRow(
      title: workout.name,
      subtitle: average == null
          ? '$when, geen hartslag gemeten'
          : '$when, $length',
      inset: kCardInset,
      // The colour the session was done in, as in Geschiedenis.
      leading: Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color:
              AppColors.routineColor(workout.colorIndex) ??
              theme.colorScheme.outline,
          shape: BoxShape.circle,
        ),
      ),
      trailing: average == null
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('$average', style: rowValueStyle(context)),
                Text('tot ${workout.maxHeartRate ?? average}', style: muted),
              ],
            ),
      onTap: () => context.push(Routes.workoutDetail(workout.id)),
    );
  }
}
