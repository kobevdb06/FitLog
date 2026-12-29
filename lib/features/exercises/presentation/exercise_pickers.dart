import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/muscle_groups.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/choice_tiles.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/kit_figure.dart';
import 'exercise_providers.dart';

/// Adds one of your own and gives back its name, or null when you backed out.
typedef AddOwn = Future<String?> Function(BuildContext context);

/// The muscles as they stand on the tiles: the way you look for an exercise,
/// your own at the end.
List<String> _inOrder(List<String> muscles) => [
  for (final group in MuscleGroup.values)
    for (final muscle in group.of(muscles))
      if (muscles.contains(muscle)) muscle,
];

/// Which muscle an exercise works hardest: one tap, and the sheet closes.
Future<String?> pickMuscle(
  BuildContext context, {
  required String? current,
  required List<String> muscles,
  String title = 'Welke spier werkt het hardst?',
  AddOwn? onAddNew,
}) => showAppSheet<String>(
  context: context,
  title: title,
  large: true,
  note: const Text('Tik er één aan.'),
  builder: (context) => TileGrid([
    for (final muscle in _inOrder(muscles))
      ChoiceTile(
        muscle: muscle,
        label: Formatters.muscle(muscle),
        selected: muscle == current,
        onTap: () => Navigator.of(context).pop(muscle),
      ),
    if (onAddNew != null)
      AddTile(
        label: 'Nieuwe spier',
        onTap: () async {
          final added = await onAddNew(context);
          if (added != null && context.mounted) {
            Navigator.of(context).pop(added);
          }
        },
      ),
  ]),
);

/// Which muscles work along with [main]. Null when you backed out.
Future<Set<String>?> pickMusclesAlong(
  BuildContext context, {
  required String? main,
  required Set<String> current,
  required List<String> muscles,
  required AddOwn onAddNew,
}) async {
  final chosen = ValueNotifier({...current}..remove(main));
  final all = [...muscles];
  void toggle(String muscle) {
    final next = {...chosen.value};
    if (!next.remove(muscle)) next.add(muscle);
    chosen.value = next;
  }

  return showAppSheet<Set<String>>(
    context: context,
    title: 'Welke werken mee?',
    large: true,
    note: const Text('Meer dan één mag. Niets kiezen mag ook.'),
    builder: (context) => ValueListenableBuilder(
      valueListenable: chosen,
      builder: (context, value, _) => TileGrid([
        for (final muscle in _inOrder(all))
          ChoiceTile(
            muscle: muscle,
            label: muscle == main ? 'Hoofdspier' : Formatters.muscle(muscle),
            selected: value.contains(muscle),
            onTap: muscle == main ? null : () => toggle(muscle),
          ),
        AddTile(
          label: 'Nieuwe spier',
          onTap: () async {
            final added = await onAddNew(context);
            if (added == null || added == main || !context.mounted) return;
            if (!all.contains(added)) all.add(added);
            chosen.value = {...chosen.value, added};
          },
        ),
      ]),
    ),
    footer: (context) => ValueListenableBuilder(
      valueListenable: chosen,
      builder: (context, value, _) => _Done(
        label: switch (value.length) {
          0 => 'Klaar',
          1 => 'Klaar met 1 spier',
          final count => 'Klaar met $count spieren',
        },
        onClear: value.isEmpty ? null : () => chosen.value = {},
        clearable: true,
        onDone: () => Navigator.of(context).pop(value),
      ),
    ),
  );
}

/// With what an exercise is done, and what a set of it asks for: the same
/// tiles as the filter, and one question instead of two (DECISIONS 397).
Future<ExerciseHow?> pickHow(
  BuildContext context, {
  required ExerciseHow? current,
}) {
  final chosen = ValueNotifier<({String? kit, CategoryChoice? kind})>((
    kit: current?.kit,
    kind: current?.kind,
  ));
  final before = chosen.value;
  // Nothing changed is nothing changed: how it was before may be a pair the
  // tiles would not make themselves.
  ExerciseHow? how() => current != null && chosen.value == before
      ? current
      : chosen.value.kit == null && chosen.value.kind == null
      ? null
      : ExerciseHow.chosen(kit: chosen.value.kit, kind: chosen.value.kind);

  return showAppSheet<ExerciseHow>(
    context: context,
    title: 'Hoe doe je ze?',
    large: true,
    note: ValueListenableBuilder(
      valueListenable: chosen,
      builder: (context, _, _) => Text(switch (how()) {
        final how? =>
          'Per set vul je '
              '${exerciseCategoryDescription(how.category.base).toLowerCase()} '
              'in.',
        null => 'Kies waarmee je ze doet.',
      }),
    ),
    builder: (context) => _HowTiles(chosen: chosen),
    footer: (context) => ValueListenableBuilder(
      valueListenable: chosen,
      builder: (context, _, _) {
        final picked = how();
        return _Done(
          label: 'Klaar',
          onDone: picked == null
              ? null
              : () => Navigator.of(context).pop(picked),
        );
      },
    ),
  );
}

/// A name, and what it counts as: that second answer decides what a set will
/// ask, so it cannot be guessed.
Future<CategoryChoice?> addOwnKind(BuildContext context, WidgetRef ref) async {
  final name = await promptForText(
    context,
    title: 'Hoe noem je het?',
    hintText: 'bijvoorbeeld slee',
  );
  final trimmed = name?.trim();
  if (trimmed == null || trimmed.isEmpty || !context.mounted) return null;
  final base = await pickCategoryBase(context);
  if (base == null) return null;
  await ref
      .read(databaseProvider)
      .exercisesDao
      .addCustomCategory(trimmed, base.wire);
  return CategoryChoice(base, trimmed);
}

/// Adds a muscle of your own.
Future<String?> addOwnMuscle(BuildContext context, WidgetRef ref) async {
  final name = await promptForText(
    context,
    title: 'Nieuwe spier',
    hintText: 'bijvoorbeeld serratus',
  );
  final trimmed = name?.trim().toLowerCase();
  if (trimmed == null || trimmed.isEmpty) return null;
  await ref.read(databaseProvider).exercisesDao.addCustomMuscle(trimmed);
  return trimmed;
}

class _HowTiles extends ConsumerWidget {
  const _HowTiles({required this.chosen});

  final ValueNotifier<({String? kit, CategoryChoice? kind})> chosen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = ref.watch(equipmentOptionsProvider).value ?? const [];
    final own = [
      for (final choice in ref.watch(categoryOptionsProvider).value ?? const [])
        if (choice.isOwn) choice,
    ];
    return ValueListenableBuilder(
      valueListenable: chosen,
      builder: (context, value, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          TileGrid([
            for (final name in kitInOrder(names))
              ChoiceTile(
                kit: name.toLowerCase(),
                label: kitLabel(name),
                selected: name.toLowerCase() == value.kit?.toLowerCase(),
                onTap: () => chosen.value = (
                  kit: name.toLowerCase() == value.kit?.toLowerCase()
                      ? null
                      : name,
                  kind: value.kind,
                ),
              ),
          ]),
          const SectionHeader('Soort', note: 'mag leeg'),
          TileGrid([
            for (final choice in [
              for (final kind in exerciseKinds) CategoryChoice(kind),
              ...own,
              // Just made here: not in the list yet, but chosen.
              if (value.kind case final kind?
                  when kind.isOwn && !own.contains(kind))
                kind,
            ])
              ChoiceTile(
                kit: choice.isOwn ? 'overig' : choice.base.wire,
                label: choice.label,
                selected: choice == value.kind,
                onTap: () => chosen.value = (
                  kit: value.kit,
                  kind: choice == value.kind ? null : choice,
                ),
              ),
          ]),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () async {
                  final added = await addOwnKind(context, ref);
                  if (added == null) return;
                  chosen.value = (kit: chosen.value.kit, kind: added);
                },
                icon: const Icon(Icons.add, size: 20),
                label: const Text('Zelf iets toevoegen'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The picture that goes with [how]: its kit, or else its kind.
String howPicture(ExerciseHow how) => switch (how) {
  ExerciseHow(kit: final kit?) when KitFigure.knows(kit.toLowerCase()) =>
    kit.toLowerCase(),
  ExerciseHow(kind: CategoryChoice(isOwn: false, :final base)) => base.wire,
  _ => 'overig',
};

/// The button under the tiles, always in sight.
class _Done extends StatelessWidget {
  const _Done({
    required this.label,
    required this.onDone,
    this.clearable = false,
    this.onClear,
  });

  final String label;
  final VoidCallback? onDone;
  final bool clearable;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.md,
      AppSpacing.md,
      AppSpacing.md,
      0,
    ),
    child: Row(
      children: [
        if (clearable) ...[
          TextButton(onPressed: onClear, child: const Text('Wissen')),
          const SizedBox(width: AppSpacing.sm),
        ],
        Expanded(
          child: FilledButton(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            ),
            onPressed: onDone,
            child: Text(label, textAlign: TextAlign.center),
          ),
        ),
      ],
    ),
  );
}
