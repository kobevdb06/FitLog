/// Muscle groups, kit and categories the app did not come with.
///
/// The pickers used to offer only what the bundled catalogue happened to
/// contain, so a group nothing used could not be chosen at all - and one you
/// invented while making an exercise vanished again the moment that exercise
/// was archived. What you add here stays, whether or not anything uses it.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/db/enums.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/messages.dart';
import '../../../core/widgets/settings_list.dart';
import '../../exercises/presentation/exercise_providers.dart';
import '../../../core/widgets/appear.dart';

class CatalogueSettingsScreen extends ConsumerWidget {
  const CatalogueSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final muscles = ref.watch(customMusclesProvider).value ?? const [];
    final equipment = ref.watch(customEquipmentProvider).value ?? const [];
    final categories = ref.watch(customCategoriesProvider).value ?? const [];

    return Scaffold(
      appBar: AppBar(title: const Text('Eigen keuzelijsten')),
      body: SettingsList(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              0,
            ),
            child: InfoBanner(
              icon: Icons.info_outline,
              message:
                  'Wat je hier toevoegt kan je kiezen bij een eigen oefening. '
                  'Een spiergroep krijgt een eigen kleur, maar staat niet op '
                  'het lichaamsmodel en rekent met de standaard hersteltijd '
                  'van 48 uur.',
            ),
          ),
          const SectionHeader('Spiergroepen'),
          SettingsPart(
            children: muscles.isEmpty
                ? [_Leeg('Nog geen eigen spiergroepen.')]
                : null,
          ),
          SettingsPart(
            children: muscles.isEmpty
                ? null
                : [
                    MovingRows(
                      items: muscles,
                      idOf: (muscle) => muscle.name,
                      builder: (context, index, muscle) => LinedRow(
                        index: index,
                        child: ListTile(
                          leading: MuscleAvatar(muscle: muscle.name, size: 32),
                          title: Text(muscle.name),
                          trailing: IconButton(
                            tooltip: 'Verwijderen',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () =>
                                _removeMuscle(context, ref, muscle.name),
                          ),
                        ),
                      ),
                    ),
                  ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: OutlinedButton.icon(
              onPressed: () => _addMuscle(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Spiergroep toevoegen'),
            ),
          ),
          const SectionHeader('Materiaal'),
          SettingsPart(
            children: equipment.isEmpty
                ? [_Leeg('Nog geen eigen materiaal.')]
                : null,
          ),
          SettingsPart(
            children: equipment.isEmpty
                ? null
                : [
                    MovingRows(
                      items: equipment,
                      idOf: (kit) => kit.name,
                      builder: (context, index, kit) => LinedRow(
                        index: index,
                        child: ListTile(
                          leading: const Icon(Icons.fitness_center_outlined),
                          title: Text(kit.name),
                          trailing: IconButton(
                            tooltip: 'Verwijderen',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () =>
                                _removeEquipment(context, ref, kit.name),
                          ),
                        ),
                      ),
                    ),
                  ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: OutlinedButton.icon(
              onPressed: () => _addEquipment(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Materiaal toevoegen'),
            ),
          ),
          const SectionHeader('Categorieën'),
          const Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: InfoBanner(
              icon: Icons.straighten,
              message:
                  'Een categorie bepaalt wat een set van je vraagt: gewicht, '
                  'herhalingen, tijd of afstand. Een eigen categorie kiest '
                  'daarvoor een van de acht ingebouwde, en krijgt jouw naam.',
            ),
          ),
          SettingsPart(
            children: categories.isEmpty
                ? [_Leeg('Nog geen eigen categorieën.')]
                : null,
          ),
          SettingsPart(
            children: categories.isEmpty
                ? null
                : [
                    MovingRows(
                      items: categories,
                      idOf: (category) => category.name,
                      builder: (context, index, category) => LinedRow(
                        index: index,
                        child: ListTile(
                          leading: Icon(
                            exerciseCategoryIcon(
                              ExerciseCategory.fromWire(category.base),
                            ),
                          ),
                          title: Text(category.name),
                          subtitle: Text(
                            'Rekent als: '
                            '${ExerciseCategory.fromWire(category.base).label.toLowerCase()}',
                          ),
                          trailing: IconButton(
                            tooltip: 'Verwijderen',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () =>
                                _removeCategory(context, ref, category.name),
                          ),
                        ),
                      ),
                    ),
                  ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: OutlinedButton.icon(
              onPressed: () => _addCategory(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Categorie toevoegen'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _addMuscle(BuildContext context, WidgetRef ref) async {
    final name = await promptForText(
      context,
      title: 'Spiergroep toevoegen',
      hintText: 'bijvoorbeeld serratus',
    );
    if (name == null || name.trim().isEmpty) return;
    await ref.read(databaseProvider).exercisesDao.addCustomMuscle(name);
  }

  Future<void> _addEquipment(BuildContext context, WidgetRef ref) async {
    final name = await promptForText(
      context,
      title: 'Materiaal toevoegen',
      hintText: 'bijvoorbeeld ringen',
    );
    if (name == null || name.trim().isEmpty) return;
    await ref.read(databaseProvider).exercisesDao.addCustomEquipment(name);
  }

  /// Two questions, because a category is two things: what you call it, and
  /// what it counts as. The second one decides which columns a set of that
  /// exercise has, so it cannot be guessed.
  Future<void> _addCategory(BuildContext context, WidgetRef ref) async {
    final name = await promptForText(
      context,
      title: 'Categorie toevoegen',
      hintText: 'bijvoorbeeld slee',
    );
    final trimmed = name?.trim();
    if (trimmed == null || trimmed.isEmpty || !context.mounted) return;

    final base = await pickCategoryBase(context);
    if (base == null) return;

    await ref
        .read(databaseProvider)
        .exercisesDao
        .addCustomCategory(trimmed, base.wire);
  }

  Future<void> _removeCategory(
    BuildContext context,
    WidgetRef ref,
    String name,
  ) async {
    final dao = ref.read(databaseProvider).exercisesDao;
    final inUse = await dao.exercisesUsingCategory(name);
    if (!context.mounted) return;

    if (inUse > 0) {
      showMessage(
        context,
        MessageKind.info,
        '$name wordt nog door $inUse '
        '${inUse == 1 ? 'oefening' : 'oefeningen'} gebruikt',
      );
      return;
    }

    final ok = await confirm(
      context,
      title: '$name verwijderen?',
      message: 'De categorie verdwijnt uit de keuzelijsten.',
      confirmLabel: 'Verwijderen',
      destructive: true,
    );
    if (ok) await dao.removeCustomCategory(name);
  }

  /// Refused while something still uses it: an exercise pointing at a name
  /// nothing else knows is worse than a list with one entry too many.
  Future<void> _removeMuscle(
    BuildContext context,
    WidgetRef ref,
    String name,
  ) async {
    final dao = ref.read(databaseProvider).exercisesDao;
    final inUse = await dao.exercisesUsingMuscle(name);
    if (!context.mounted) return;

    if (inUse > 0) {
      showMessage(
        context,
        MessageKind.info,
        '$name wordt nog door $inUse '
        '${inUse == 1 ? 'oefening' : 'oefeningen'} gebruikt',
      );
      return;
    }

    final ok = await confirm(
      context,
      title: '$name verwijderen?',
      message: 'De spiergroep verdwijnt uit de keuzelijsten.',
      confirmLabel: 'Verwijderen',
      destructive: true,
    );
    if (ok) await dao.removeCustomMuscle(name);
  }

  Future<void> _removeEquipment(
    BuildContext context,
    WidgetRef ref,
    String name,
  ) async {
    final dao = ref.read(databaseProvider).exercisesDao;
    final inUse = await dao.exercisesUsingEquipment(name);
    if (!context.mounted) return;

    if (inUse > 0) {
      showMessage(
        context,
        MessageKind.info,
        '$name wordt nog door $inUse '
        '${inUse == 1 ? 'oefening' : 'oefeningen'} gebruikt',
      );
      return;
    }

    final ok = await confirm(
      context,
      title: '$name verwijderen?',
      message: 'Het materiaal verdwijnt uit de keuzelijsten.',
      confirmLabel: 'Verwijderen',
      destructive: true,
    );
    if (ok) await dao.removeCustomEquipment(name);
  }
}

class _Leeg extends SettingsNote {
  _Leeg(super.message);
}
