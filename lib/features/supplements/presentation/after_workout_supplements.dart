import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/calc/schedule.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../domain/supplement.dart';
import 'supplement_providers.dart';
import 'supplements_screen.dart';

/// On the summary of a workout of today: the supplements you take after
/// one, to tick off where you already are (DECISIONS 315). Nothing when
/// there are none, or the workout is of another day.
class AfterWorkoutSupplements extends ConsumerWidget {
  const AfterWorkoutSupplements({super.key, required this.startedAt});

  /// When the workout started, which says which training day it was.
  final DateTime startedAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(currentDayProvider);
    if (trainingDay(startedAt) != today) return const SizedBox.shrink();
    final groups = ref.watch(todayDosesProvider).value ?? const [];
    final after = groups.where((g) => g.afterWorkout).firstOrNull;
    if (after == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(
          'Na je workout',
          padding: EdgeInsets.only(top: AppSpacing.xl, bottom: AppSpacing.sm),
        ),
        DoseGroupCard(group: after, showTitle: false),
      ],
    );
  }
}

/// Whether [groups] has doses after a workout: for a test, and for a place
/// that wants to know before it makes room.
bool hasAfterWorkout(List<DoseGroup> groups) =>
    groups.any((g) => g.afterWorkout);
