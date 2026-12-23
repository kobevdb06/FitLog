import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/settings_list.dart';
import '../../exercises/presentation/exercise_providers.dart';
import '../../exercises/presentation/pulley.dart';

/// Pulleys: what a new exercise starts with, where the choice stands while
/// training, and what each of yours is set to (DECISIONS 372).
class PulleySettingsScreen extends ConsumerWidget {
  const PulleySettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value;
    if (settings == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final formatters = ref.watch(formattersProvider);
    final exercises = ref.watch(exercisesWithPulleyProvider).value ?? const [];

    Future<void> update(AppSettingsTableCompanion changes) =>
        ref.read(databaseProvider).settingsDao.updateSettings(changes);

    final standard = settings.defaultPulley;
    final example = formatters
        .onPulley(2)
        .weight(formatters.fromDisplayWeight(45));

    return Scaffold(
      appBar: AppBar(title: const Text('Katrollen')),
      body: SettingsList(
        children: [
          SettingsNote(
            'Sommige kabels trekken via een katrol. Dan voelt $example op het '
            'toestel als ${formatters.weight(formatters.fromDisplayWeight(45))}.',
          ),
          const SectionHeader('Nieuwe oefening'),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: ChoiceBar<double?>(
              // Null is the one you type.
              values: const [...kUsualPulleys, null],
              selected: kUsualPulleys.contains(standard) ? standard : null,
              label: (pulley) => switch (pulley) {
                1 => Formatters.pulleyName(1),
                final usual? => Formatters.pulleyName(usual).split(' ').last,
                null when kUsualPulleys.contains(standard) => 'Andere',
                null => Formatters.pulleyName(standard).split(' ').last,
              },
              onChanged: (pulley) async {
                final chosen =
                    pulley ?? await typePulley(context, current: standard);
                if (chosen == null) return;
                await update(
                  AppSettingsTableCompanion(defaultPulley: Value(chosen)),
                );
              },
            ),
          ),
          SwitchListTile(
            title: const Text('Bij kabels'),
            subtitle: const Text('Toon de keuze onder de naam'),
            value: settings.pulleyOnCables,
            onChanged: (value) =>
                update(AppSettingsTableCompanion(pulleyOnCables: Value(value))),
          ),
          SwitchListTile(
            title: const Text('Bij machines'),
            subtitle: const Text('Met een gewichtenblok'),
            value: settings.pulleyOnMachines,
            onChanged: (value) => update(
              AppSettingsTableCompanion(pulleyOnMachines: Value(value)),
            ),
          ),
          if (exercises.isNotEmpty) const SectionHeader('Jouw oefeningen'),
          for (final exercise in exercises)
            ListTile(
              title: Text(exercise.name),
              subtitle: Text(Formatters.pulleyName(exercise.usualPulley)),
              trailing: const RowArrow(),
              onTap: () => _change(context, ref, exercise),
            ),
        ],
      ),
    );
  }

  Future<void> _change(
    BuildContext context,
    WidgetRef ref,
    ExerciseRow exercise,
  ) async {
    final pulley = await pickPulley(context, current: exercise.usualPulley);
    if (pulley == null || pulley == exercise.usualPulley || !context.mounted) {
      return;
    }
    final dao = ref.read(databaseProvider).workoutsDao;
    final before = await dao.sessionsWithWeight(exercise.id, notOn: pulley);
    if (!context.mounted) return;
    // Never done: the weights in its routines are what a stack said.
    final numbersStand =
        before == 0 ||
        await askEarlierSessions(
          context,
          ref,
          exercise: exercise,
          pulley: pulley,
        );
    await dao.setUsualPulley(exercise.id, pulley, numbersStand: numbersStand);
  }
}
