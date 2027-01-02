import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/appear.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/drop_line.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/tour_spot.dart';
import '../../chat/domain/workout_proposal.dart';
import '../../chat/presentation/workout_card.dart';
import 'tour_controller.dart';

/// Something the tour shows that is not on any page you can open right now:
/// it needs a workout, a key of a coach, or the home screen of the phone.
///
/// Made of fixed numbers, and nothing on it is written down (DECISIONS 406).
enum TourExample {
  coach('coach', 'Coach'),
  notice('melding', 'Melding'),
  drop('dropset', 'Training'),
  widget('widget', 'Beginscherm'),
  stall('stilstand', 'Voortgang');

  const TourExample(this.wire, this.title);

  /// Its word in the address.
  final String wire;
  final String title;

  static TourExample? fromWire(String? wire) {
    for (final example in values) {
      if (example.wire == wire) return example;
    }
    return null;
  }
}

class TourExampleScreen extends StatelessWidget {
  const TourExampleScreen({super.key, required this.example});

  /// Null for an address that names none.
  final TourExample? example;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            BarTitle(example?.title ?? 'Rondleiding'),
            Text(
              'Voorbeeld',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.md,
          // Room to bring the example up, clear of the card of the tour.
          MediaQuery.sizeOf(context).height * 0.6,
        ),
        child: switch (example) {
          TourExample.coach => const _Coach(),
          TourExample.notice => const _Notice(),
          TourExample.drop => const _Drop(),
          TourExample.widget => const _HomeWidget(),
          TourExample.stall => const _Stall(),
          null => const Loose(child: Text('Dit voorbeeld bestaat niet.')),
        },
      ),
    );
  }
}

/// A proposal of the coach, as it stands in the chat.
class _Coach extends ConsumerWidget {
  const _Coach();

  static const _sets = ProposedWorkoutExercise(
    exerciseId: 'voorbeeld',
    workoutExerciseId: 'voorbeeld',
    name: 'Bench Press',
    sets: [
      ProposedWorkoutSet(
        setId: 'voorbeeld-2',
        label: 'Set 2',
        numbers: SetNumbers(weightKg: 82.5),
        before: SetNumbers(weightKg: 80, reps: 8),
      ),
      ProposedWorkoutSet(
        setId: 'voorbeeld-3',
        label: 'Set 3',
        numbers: SetNumbers(weightKg: 82.5),
        before: SetNumbers(weightKg: 80, reps: 8),
      ),
    ],
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final done = ref.watch(tourExampleDoneProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
                bottomLeft: Radius.circular(20),
                bottomRight: Radius.circular(6),
              ),
            ),
            child: Text('Mag ik zwaarder?', style: theme.textTheme.bodyMedium),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Text(
            'Ja. Kijk even na of dit klopt.',
            style: theme.textTheme.bodyMedium,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        TourSpot(
          id: 'voorbeeld-voorstel',
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const CardLabel('Voorstel: je training'),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Vorige keer haalde je alle sets.',
                  style: theme.textTheme.bodyMedium,
                ),
                ProposedExercise(
                  exercise: _sets,
                  formatters: ref.watch(formattersProvider),
                ),
                const SizedBox(height: AppSpacing.md),
                Swap(
                  shown: done,
                  child: done
                      ? const _Applied('Toegepast')
                      : TourSpot(
                          id: 'voorbeeld-toepassen',
                          radius: 26,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(
                                double.infinity,
                                AppSpacing.mainButton,
                              ),
                            ),
                            onPressed: ref
                                .read(tourExampleDoneProvider.notifier)
                                .tapped,
                            child: const Text('Toepassen'),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Applied extends StatelessWidget {
  const _Applied(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(Icons.check_circle, size: 18, color: AppColors.successOf(context)),
      const SizedBox(width: AppSpacing.xs),
      Expanded(child: Text(text)),
    ],
  );
}

/// The notification at the end of a rest.
class _Notice extends StatelessWidget {
  const _Notice();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TourSpot(
      id: 'voorbeeld-melding',
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.fitness_center,
                  size: 18,
                  color: AppColors.accentOf(context),
                ),
                const SizedBox(width: AppSpacing.sm),
                const Expanded(child: CardLabel('FitLog, nu')),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text('Rust voorbij', style: theme.textTheme.titleMedium),
            Text(
              'Bench Press, set 3: 80 kg × 8',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Klaar',
              style: theme.textTheme.titleSmall?.copyWith(
                color: AppColors.accentOf(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Three sets and a drop, as they stand in a workout.
class _Drop extends ConsumerWidget {
  const _Drop();

  static const double _number = 64;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final done = ref.watch(tourExampleDoneProvider);
    final units = ref.watch(formattersProvider);
    final row = MediaQuery.textScalerOf(context).scale(15) + 41;

    Widget set(
      String label,
      double weight,
      int reps, {
      bool drop = false,
      Widget? mark,
    }) => SizedBox(
      height: row,
      child: Row(
        children: [
          SizedBox(
            width: _number,
            child: Row(
              children: [
                if (drop) ...[
                  SizedBox(
                    width: 24,
                    height: row,
                    child: DropLine(first: true, rowHeight: row, stem: 14),
                  ),
                  const SizedBox(width: 4),
                ] else
                  const SizedBox(width: 8),
                Text(label, style: theme.textTheme.titleMedium),
              ],
            ),
          ),
          Expanded(
            child: Text(
              units.setSummary(weightKg: weight, reps: reps),
              style: theme.textTheme.bodyLarge,
            ),
          ),
          SizedBox(width: AppSpacing.minTouch, child: mark),
        ],
      ),
    );

    final ticked = Icon(
      Icons.check_circle,
      size: 28,
      color: AppColors.successOf(context),
    );
    return TourSpot(
      id: 'voorbeeld-dropset',
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Bench Press', style: theme.textTheme.titleMedium),
            set('1', 80, 8, mark: ticked),
            set('2', 80, 8, mark: ticked),
            set(
              '3',
              80,
              7,
              mark: TourSpot(
                id: 'voorbeeld-vink',
                radius: 24,
                child: IconButton(
                  tooltip: 'Set 3 afvinken',
                  onPressed: done
                      ? null
                      : ref.read(tourExampleDoneProvider.notifier).tapped,
                  icon: done
                      ? ticked
                      : Icon(
                          Icons.circle_outlined,
                          size: 28,
                          color: AppColors.edgeOf(context),
                        ),
                ),
              ),
            ),
            set('D', 62.5, 10, drop: true, mark: done ? ticked : null),
          ],
        ),
      ),
    );
  }
}

/// The widget of the training of today.
class _HomeWidget extends StatelessWidget {
  const _HomeWidget();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TourSpot(
      id: 'voorbeeld-widget',
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Push', style: theme.textTheme.headlineSmall),
                      const CardLabel('Vandaag, 5 oefeningen'),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                // A picture of the button: it is on the home screen.
                ExcludeSemantics(
                  child: Container(
                    constraints: const BoxConstraints(
                      minHeight: AppSpacing.minTouch,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    decoration: ShapeDecoration(
                      color: theme.colorScheme.onSurface,
                      shape: const StadiumBorder(),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.play_arrow_rounded,
                          size: 20,
                          color: theme.scaffoldBackgroundColor,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          'Start',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.scaffoldBackgroundColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: AppSpacing.xl),
            Text(
              'Bench Press, Shoulder Press, Dips',
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

/// What Voortgang offers for an exercise that stands still.
class _Stall extends ConsumerWidget {
  const _Stall();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final units = ref.watch(formattersProvider);
    return TourSpot(
      id: 'voorbeeld-stilstand',
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.trending_flat, size: 22),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Bench Press staat stil',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            const CardLabel('Voorstel'),
            const SizedBox(height: AppSpacing.xs),
            Text('Even lichter', style: theme.textTheme.titleMedium),
            Text(
              'Begin op ${units.setSummary(weightKg: 72.5, reps: 8)} en bouw '
              'weer op.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            // A picture of the button: there is nothing to put ready here.
            ExcludeSemantics(
              child: IgnorePointer(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(
                      double.infinity,
                      AppSpacing.mainButton,
                    ),
                  ),
                  onPressed: () {},
                  child: const Text('Volgende keer doen'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
