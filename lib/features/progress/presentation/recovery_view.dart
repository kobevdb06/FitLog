import 'package:flutter/material.dart';

import '../../../core/calc/calendar.dart';
import '../../../core/calc/recovery.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/appear.dart';

/// One muscle group's line: how far along it is, and when it is ready.
class RecoveryRow extends StatelessWidget {
  const RecoveryRow({
    super.key,
    required this.estimate,
    this.now,
    this.dayOnly = false,
    this.hoursWithinDay = false,
  });

  final RecoveryEstimate estimate;

  /// Fixed by the caller where several rows must agree on the moment.
  final DateTime? now;

  /// `Morgen` rather than `nog 22 u`: where a glance is enough.
  final bool dayOnly;

  /// With [dayOnly]: the hours after all when it is less than a day, where
  /// today is what the screen is about.
  final bool hoursWithinDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final moment = now ?? DateTime.now();
    final ready = estimate.isReadyAt(moment);
    final colour = ready
        ? AppColors.successOf(context)
        : theme.colorScheme.primary;

    final name = Text(
      Formatters.muscle(estimate.muscle),
      style: theme.textTheme.bodyMedium,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
    final bar = MovingBar(
      value: estimate.progressAt(moment),
      minHeight: 5,
      borderRadius: BorderRadius.circular(3),
      color: colour,
    );
    final when = Text(
      ready ? 'Hersteld' : _when(moment),
      textAlign: TextAlign.end,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: ready ? colour : theme.colorScheme.onSurfaceVariant,
      ),
    );

    // Three next to each other where the words are short and the letters
    // ordinary; else the bar goes under them.
    if (dayOnly && MediaQuery.textScalerOf(context).scale(1) <= 1.15) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 30),
        child: Row(
          children: [
            Expanded(flex: 9, child: name),
            const SizedBox(width: AppSpacing.sm),
            Expanded(flex: 11, child: bar),
            const SizedBox(width: AppSpacing.md),
            Expanded(flex: 8, child: when),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(child: name),
            const SizedBox(width: AppSpacing.sm),
            // May take a second line: at text 2.0 it took the whole width,
            // and the muscle's name none (DECISIONS 307).
            Expanded(child: when),
            if (estimate.provisional && !dayOnly) ...[
              const SizedBox(width: AppSpacing.xs),
              Tooltip(
                message:
                    'Nog te weinig sessies voor deze spiergroep om met je '
                    'eigen gemiddelde te vergelijken.',
                child: Icon(
                  Icons.help_outline,
                  size: 14,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        bar,
      ],
    );
  }

  String _when(DateTime now) {
    final left = estimate.remainingAt(now);
    if (!dayOnly) return Formatters.remainingWords(left);
    if (hoursWithinDay && left < const Duration(hours: 24)) {
      return Formatters.capitalised(Formatters.remainingWords(left));
    }
    final days = calendarDays(now, estimate.readyAt);
    if (days <= 0) return 'Vandaag';
    if (days == 1) return 'Morgen';
    return Formatters.capitalised(
      Formatters.weekdayName(estimate.readyAt.weekday),
    );
  }
}

/// The line that keeps the estimate honest about what it is.
class RecoveryDisclaimer extends StatelessWidget {
  const RecoveryDisclaimer({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      'Een schatting uit je eigen logboek: hoe zwaar deze sessie was ten '
      'opzichte van je gewoonte, hoe je hem beoordeelde, en hoe je spieren en '
      'je nachten waren als je dat invulde. Eten en stress wegen zwaarder mee '
      'dan de app kan zien.',
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
