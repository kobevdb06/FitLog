import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/ask_sheet.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/keypad_sheet.dart';
import '../../../core/widgets/keypad_value.dart';
import '../../../core/widgets/messages.dart';
import '../../../core/widgets/numeric_keypad.dart';

/// The pulleys worth a line of their own; the rest is typed.
const List<double> kUsualPulleys = [1, 2];

/// Beyond this a number is a slip of the finger, not a pulley.
const double kMinPulley = 0.25;
const double kMaxPulley = 10;

/// Which machine an exercise is on, under its name: `Katrol 2:1, 90 kg telt
/// als 45 kg`. A tap changes it.
class PulleyLine extends StatelessWidget {
  const PulleyLine({
    super.key,
    required this.formatters,
    required this.exampleKg,
    required this.onTap,
    this.inset = AppSpacing.lg,
  });

  /// Those of the machine: they know the pulley.
  final Formatters formatters;

  /// A weight of this exercise to explain it with, as it is counted; null
  /// while there is none.
  final double? exampleKg;
  final VoidCallback onTap;
  final double inset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final kg = exampleKg;
    final example = kg == null || kg <= 0
        ? formatters.fromDisplayWeight(90)
        : kg;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSpacing.minTouch),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: inset,
              vertical: AppSpacing.xs,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      text: Formatters.pulleyName(formatters.pulley),
                      children: [
                        TextSpan(
                          text: formatters.pulley == 1
                              ? ', gewicht telt volledig'
                              : ', ${formatters.pulleyCounts(example)}',
                          style: TextStyle(color: muted),
                        ),
                      ],
                    ),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Icon(Icons.expand_more, size: 22, color: muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Asks which machine it is. Null when nothing was chosen.
Future<double?> pickPulley(
  BuildContext context, {
  required double current,
}) async {
  final picked = await showAppSheet<double>(
    context: context,
    title: 'Welk toestel is het?',
    large: true,
    builder: (context) => _PulleyChoices(current: current),
  );
  if (picked != _kOther) return picked;
  if (!context.mounted) return null;
  return typePulley(context, current: current);
}

/// Stands for "another one", which is typed on the pad.
const double _kOther = 0;

/// Asks for a pulley that is not in the list. Null when it was closed, or
/// when the number cannot be one.
Future<double?> typePulley(
  BuildContext context, {
  required double current,
}) async {
  final typed = await showKeypadSheet(
    context: context,
    kind: KeypadFieldKind.weight,
    initialValue: kUsualPulleys.contains(current)
        ? const KeypadValue.empty()
        : KeypadValue.fromNumber(current),
    unitLabel: ': 1',
    title: 'Verhouding van de katrol',
    steps: const [0.5, 1],
  );
  final number = typed?.number;
  if (number == null) return null;
  if (number < kMinPulley || number > kMaxPulley) {
    if (context.mounted) {
      showMessage(
        context,
        MessageKind.info,
        'Kies een verhouding tussen 0,25 en 10.',
      );
    }
    return null;
  }
  return number;
}

class _PulleyChoices extends ConsumerWidget {
  const _PulleyChoices({required this.current});

  final double current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final formatters = ref.watch(formattersProvider);
    final other = !kUsualPulleys.contains(current);

    // Forty-five in the hand, whichever machine it is.
    String counts(double pulley) => formatters
        .onPulley(pulley)
        .pulleyCounts(formatters.fromDisplayWeight(45));

    Widget option(
      String title,
      String subtitle, {
      required bool selected,
      required double value,
    }) => Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected
            ? theme.colorScheme.surfaceContainerHighest
            : Colors.transparent,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).pop(value),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: theme.textTheme.titleMedium),
                        Text(subtitle, style: muted),
                      ],
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(width: AppSpacing.md),
                    const Icon(Icons.check, size: 24),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final pulley in kUsualPulleys)
                option(
                  Formatters.pulleyName(pulley),
                  counts(pulley),
                  selected: current == pulley,
                  value: pulley,
                ),
              option(
                other ? Formatters.pulleyName(current) : 'Andere verhouding',
                other ? counts(current) : 'Bijvoorbeeld 3:1 of 4:1',
                selected: other,
                value: _kOther,
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.md,
          ),
          child: Divider(height: 1),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          child: Text.rich(
            TextSpan(
              text: 'Weet je het niet?',
              style: TextStyle(
                color: theme.colorScheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
              children: const [
                TextSpan(
                  text:
                      ' Trek het handvat uit. Gaan de gewichten maar half zo '
                      'ver omhoog als je hand beweegt, dan is het 2:1.',
                  style: TextStyle(fontWeight: FontWeight.w400),
                ),
              ],
            ),
            style: muted,
          ),
        ),
      ],
    );
  }
}

/// Whether the sessions before this one were on a machine like this too.
/// False as well when there are none, or when the question was swiped away:
/// nothing from before changes without a yes.
Future<bool> askEarlierSessions(
  BuildContext context,
  WidgetRef ref, {
  required ExerciseRow exercise,
  required double pulley,
}) async {
  final times = await ref
      .read(databaseProvider)
      .workoutsDao
      .sessionsWithWeight(exercise.id, notOn: pulley);
  if (times == 0 || !context.mounted) return false;
  final did =
      'Je deed ${exercise.name} al '
      '${Formatters.amount(times, 'keer', 'keer')}';
  final yes = await ask<bool>(
    context,
    builder: (context) => AskSheet(
      title: 'Ook je vorige trainingen?',
      message: pulley == 1
          ? '$did met een katrol. Stond je toen aan een gewoon toestel, dan '
                'telt FitLog die gewichten weer volledig.'
          : '$did. Stond je toen aan een toestel met '
                '${Formatters.pulleyName(pulley).toLowerCase()}, dan telt '
                'FitLog die gewichten ook ${_counted(pulley)}.',
      answers: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Ja, alles omrekenen'),
        ),
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Nee, vanaf vandaag'),
        ),
      ],
    ),
  );
  return yes ?? false;
}

String _counted(double pulley) => switch (pulley) {
  2 => 'voor de helft',
  3 => 'voor een derde',
  4 => 'voor een kwart',
  _ => 'als ${Formatters.pulleyName(pulley).split(' ').last}',
};

/// Changes the machine of an exercise in the running session, with the
/// question about before the first time one is chosen.
Future<void> changePulley(
  BuildContext context,
  WidgetRef ref,
  WorkoutExerciseDetail detail,
) async {
  final pulley = await pickPulley(context, current: detail.pulley);
  if (pulley == null || pulley == detail.pulley || !context.mounted) return;

  final dao = ref.read(databaseProvider).workoutsDao;
  // Chosen before: this is another machine, not a correction of what was
  // typed. Never chosen and never done: the numbers so far are this stack's.
  var numbersStand = false;
  if (detail.exercise.pulley == null) {
    final before = await dao.sessionsWithWeight(
      detail.exercise.id,
      notOn: pulley,
    );
    if (!context.mounted) return;
    numbersStand =
        before == 0 ||
        await askEarlierSessions(
          context,
          ref,
          exercise: detail.exercise,
          pulley: pulley,
        );
  }
  await dao.setPulley(
    detail.workoutExercise.id,
    pulley,
    numbersStand: numbersStand,
  );
}
