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
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/kit_figure.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/messages.dart';
import '../../exercises/presentation/exercise_pickers.dart';
import '../../exercises/presentation/exercise_providers.dart';

class CatalogueSettingsScreen extends ConsumerWidget {
  const CatalogueSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final muscles = ref.watch(customMusclesProvider).value ?? const [];
    final equipment = ref.watch(customEquipmentProvider).value ?? const [];
    final categories = ref.watch(customCategoriesProvider).value ?? const [];

    final muted = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    Widget words(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.md,
        AppSpacing.xl,
        0,
      ),
      child: Text(text, style: muted),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Eigen keuzelijsten')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
        children: [
          words(
            'Mist er iets als je zelf een oefening maakt? Voeg het hier toe, '
            'dan staat het tussen de tegels.',
          ),
          const SectionHeader('Spieren'),
          _Own(
            rows: [
              for (final muscle in muscles)
                _OwnRow(
                  key: ValueKey(muscle.name),
                  name: muscle.name,
                  more: 'Hersteltijd 48 uur',
                  onRemove: () => _removeMuscle(context, ref, muscle.name),
                ),
            ],
            add: 'Nieuwe spier',
            onAdd: () => addOwnMuscle(context, ref),
          ),
          const SectionHeader('Materiaal en soort'),
          _Own(
            rows: [
              for (final kit in equipment)
                _OwnRow(
                  key: ValueKey('materiaal ${kit.name}'),
                  name: kit.name,
                  kit: kit.name,
                  onRemove: () => _removeEquipment(context, ref, kit.name),
                ),
              for (final kind in categories)
                _OwnRow(
                  key: ValueKey('soort ${kind.name}'),
                  name: kind.name,
                  more: ExerciseCategory.fromWire(kind.base).label,
                  kit: kind.base,
                  onRemove: () => _removeCategory(context, ref, kind.name),
                ),
            ],
            add: 'Nieuw materiaal of soort',
            onAdd: () => addOwnKind(context, ref),
          ),
          words(
            'Een eigen spier staat niet op het lichaam. Bij materiaal kies je '
            'wat je per set invult.',
          ),
        ],
      ),
    );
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

/// What you added yourself, in one card with the way to add one more.
class _Own extends StatelessWidget {
  const _Own({required this.rows, required this.add, required this.onAdd});

  final List<_OwnRow> rows;
  final String add;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => CardRows(
    children: [
      ...rows,
      LooseRow(
        leading: Icon(Icons.add, color: AppColors.accentOf(context)),
        title: add,
        titleStyle: Theme.of(context).textTheme.labelLarge
            ?.copyWith(color: AppColors.accentOf(context)),
        inset: kCardInset,
        onTap: onAdd,
      ),
    ],
  );
}

class _OwnRow extends StatelessWidget {
  const _OwnRow({
    super.key,
    required this.name,
    this.more,
    this.kit,
    required this.onRemove,
  });

  final String name;
  final String? more;

  /// What its picture is of; null for a muscle, which has letters.
  final String? kit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ground = theme.colorScheme.surfaceContainerHighest;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
      ),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Container(
              width: 68,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: ground,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              ),
              child: kit == null
                  ? Text(
                      Formatters.capitalised(
                        name.characters.take(2).toString(),
                      ),
                      textScaler: TextScaler.noScaling,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: 18,
                        color: AppColors.accentOf(context),
                      ),
                    )
                  : KitFigure.knows(kit)
                  ? SizedBox(
                      width: 60,
                      child: FittedBox(child: KitFigure(kit!, ground: ground)),
                    )
                  : Icon(
                      Icons.fitness_center_outlined,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  Formatters.capitalised(name),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (more case final more?)
                  Text(
                    more,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: '$name verwijderen',
            icon: const Icon(Icons.delete_outline),
            color: theme.colorScheme.onSurfaceVariant,
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}
