import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/util/paths.dart';
import '../../../core/widgets/app_hero.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/exercise_image.dart';
import '../../../core/widgets/step_page.dart';
import '../../../routing/routes.dart';
import 'custom_exercise_screen.dart';
import 'exercise_preview_sheet.dart';
import 'exercise_providers.dart';
import '../../../core/formatting/formatters.dart';

/// The exercise catalogue.
///
/// The same screen browses the library and picks exercises for a routine or a
/// running workout; [selectionMode] only changes what a tap does.
class ExerciseLibraryScreen extends ConsumerStatefulWidget {
  const ExerciseLibraryScreen({
    super.key,
    this.selectionMode = false,
    this.excludeIds = const {},
    this.singleSelection = false,
    this.replacingId,
    this.title,
  });

  /// Opens the catalogue as a picker and returns the chosen ids.
  ///
  /// [replacingId] is the exercise the choice comes in place of: what trains
  /// the same muscle then stands on top (DECISIONS 344).
  static Future<List<String>?> pick(
    BuildContext context, {
    Set<String> excludeIds = const {},
    bool single = false,
    String? replacingId,
    String? title,
  }) {
    return Navigator.of(context).push<List<String>>(
      MaterialPageRoute(
        builder: (context) => ExerciseLibraryScreen(
          selectionMode: true,
          excludeIds: excludeIds,
          singleSelection: single,
          replacingId: replacingId,
          title: title,
        ),
      ),
    );
  }

  final bool selectionMode;
  final Set<String> excludeIds;
  final bool singleSelection;
  final String? replacingId;
  final String? title;

  @override
  ConsumerState<ExerciseLibraryScreen> createState() =>
      _ExerciseLibraryScreenState();
}

class _ExerciseLibraryScreenState extends ConsumerState<ExerciseLibraryScreen> {
  final _searchController = TextEditingController();
  final _selected = <String>{};
  bool _showFilters = false;

  /// What can stand in for the exercise being replaced. Null while it is
  /// being looked up: the list waits for it, or it would jump away from under
  /// your thumb.
  List<ExerciseRow>? _alternatives;

  @override
  void initState() {
    super.initState();
    // The filter is shared state; entering the screen always starts clean.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(exerciseFilterControllerProvider.notifier).clear();
    });
    _findAlternatives();
  }

  Future<void> _findAlternatives() async {
    final id = widget.replacingId;
    if (id == null) {
      _alternatives = const [];
      return;
    }
    List<ExerciseRow> found;
    try {
      found = await ref
          .read(databaseProvider)
          .exercisesDao
          .alternativesFor(id, exclude: widget.excludeIds, now: DateTime.now());
    } on Object {
      // A suggestion that fails must not keep you from choosing.
      found = const [];
    }
    if (mounted) setState(() => _alternatives = found);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// A quick look without leaving the picker.
  void _preview(
    ExerciseRow exercise,
    ExerciseImageManifest? manifest,
    AppPaths? paths,
  ) {
    showExercisePreview(
      context,
      exercise: exercise,
      manifest: manifest,
      paths: paths,
    );
  }

  void _onTapExercise(ExerciseRow exercise) {
    if (!widget.selectionMode) {
      context.push(Routes.exerciseDetail(exercise.id));
      return;
    }
    if (widget.singleSelection) {
      Navigator.of(context).pop([exercise.id]);
      return;
    }
    setState(() {
      _selected.contains(exercise.id)
          ? _selected.remove(exercise.id)
          : _selected.add(exercise.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(exerciseFilterControllerProvider);
    final exercises = ref.watch(filteredExercisesProvider);
    final recent = ref.watch(recentExercisesProvider).value ?? const [];
    final images = ref.watch(exerciseImagesProvider).value;
    final paths = ref.watch(appPathsProvider).value;
    final alternatives = _alternatives;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title ?? 'Oefeningen'),
        actions: [
          IconButton(
            tooltip: 'Filters',
            onPressed: () => setState(() => _showFilters = !_showFilters),
            icon: Badge(
              isLabelVisible:
                  filter.muscles.isNotEmpty ||
                  filter.equipment.isNotEmpty ||
                  filter.categories.isNotEmpty ||
                  filter.customOnly ||
                  filter.favouritesOnly,
              child: const Icon(Icons.tune),
            ),
          ),
          IconButton(
            tooltip: 'Eigen oefening',
            onPressed: () async {
              final created = await CustomExerciseScreen.open(context);
              if (created != null && widget.selectionMode && mounted) {
                if (widget.singleSelection) {
                  if (context.mounted) Navigator.of(context).pop([created]);
                } else {
                  setState(() => _selected.add(created));
                }
              }
            },
            icon: const Icon(Icons.add),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(_showFilters ? 168 : 60),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Zoek een oefening',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: filter.query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Zoekterm wissen',
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _searchController.clear();
                              ref
                                  .read(
                                    exerciseFilterControllerProvider.notifier,
                                  )
                                  .setQuery('');
                            },
                          ),
                  ),
                  onChanged: ref
                      .read(exerciseFilterControllerProvider.notifier)
                      .setQuery,
                ),
                if (_showFilters) ...[
                  const SizedBox(height: AppSpacing.sm),
                  const _FilterChips(),
                ],
              ],
            ),
          ),
        ),
      ),
      body: exercises.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ErrorState(
          error: error,
          onRetry: () => ref.invalidate(filteredExercisesProvider),
        ),
        data: (list) {
          if (alternatives == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final visible = list
              .where((e) => !widget.excludeIds.contains(e.id))
              .toList();
          // Which exercises were used recently is read once; what they look
          // like comes from the live list, so a star set on one of them
          // shows at once and not only after leaving the screen. Without a
          // filter that list holds every exercise.
          final live = {for (final e in list) e.id: e};
          final sameMuscle = filter.isEmpty
              ? alternatives
              : const <ExerciseRow>[];
          final above = {
            ...widget.excludeIds,
            for (final e in sameMuscle) e.id,
          };
          final recentRows = [
            if (filter.isEmpty)
              for (final e in recent)
                if (!above.contains(e.id)) live[e.id] ?? e,
          ];

          if (visible.isEmpty && recentRows.isEmpty) {
            return EmptyState(
              icon: Icons.search_off,
              title: 'Niets gevonden',
              message: 'Geen oefening past bij deze zoekopdracht of filters.',
              actionLabel: 'Filters wissen',
              onAction: () {
                _searchController.clear();
                ref.read(exerciseFilterControllerProvider.notifier).clear();
              },
            );
          }

          return ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              for (final (title, rows) in [
                ('Zelfde spier', sameMuscle),
                ('Recent gebruikt', recentRows),
              ])
                if (rows.isNotEmpty) ...[
                  SectionHeader(title),
                  for (final exercise in rows)
                    _ExerciseTile(
                      exercise: exercise,
                      manifest: images,
                      paths: paths,
                      selected: _selected.contains(exercise.id),
                      selectable: widget.selectionMode,
                      onTap: () => _onTapExercise(exercise),
                      onPreview: () => _preview(exercise, images, paths),
                    ),
                ],
              if (sameMuscle.isNotEmpty || recentRows.isNotEmpty)
                const SectionHeader('Alle oefeningen'),
              for (final exercise in visible)
                _ExerciseTile(
                  exercise: exercise,
                  manifest: images,
                  paths: paths,
                  selected: _selected.contains(exercise.id),
                  selectable: widget.selectionMode,
                  onTap: () => _onTapExercise(exercise),
                  onPreview: () => _preview(exercise, images, paths),
                  // Here only: in a block above it can stand a second
                  // time, and two heroes the same on a screen is an error.
                  hero: true,
                ),
            ],
          );
        },
      ),
      bottomNavigationBar: widget.selectionMode && _selected.isNotEmpty
          ? BottomButtons(
              children: [
                FilledButton(
                  onPressed: () =>
                      Navigator.of(context).pop(_selected.toList()),
                  child: Text('${_selected.length} toevoegen'),
                ),
              ],
            )
          : null,
    );
  }
}

class _FilterChips extends ConsumerWidget {
  const _FilterChips();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(exerciseFilterControllerProvider);
    final notifier = ref.read(exerciseFilterControllerProvider.notifier);
    final muscles = ref.watch(muscleOptionsProvider).value ?? const [];
    final equipment = ref.watch(equipmentOptionsProvider).value ?? const [];
    // Shown once there is a star to filter on - and kept while the filter is
    // on, so unstarring the last one never strands you in an empty list with
    // no way back out.
    final showFavourites =
        (ref.watch(hasFavouriteExercisesProvider).value ?? false) ||
        filter.favouritesOnly;
    final ownCategories = [
      for (final choice in ref.watch(categoryOptionsProvider).value ?? const [])
        if (choice.isOwn) choice,
    ];

    // As high as the chips are at this text size: at 1,4 a row of 40 cut
    // them off (DECISIONS 294).
    final scale = MediaQuery.textScalerOf(context);
    return SizedBox(
      height: scale.scale(104),
      child: ListView(
        children: [
          SizedBox(
            height: scale.scale(40),
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                if (showFavourites) ...[
                  FilterChip(
                    avatar: const Icon(Icons.star, size: 18),
                    label: const Text('Favoriet'),
                    selected: filter.favouritesOnly,
                    onSelected: notifier.setFavouritesOnly,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
                FilterChip(
                  label: const Text('Eigen'),
                  selected: filter.customOnly,
                  onSelected: notifier.setCustomOnly,
                ),
                const SizedBox(width: AppSpacing.sm),
                for (final category in ExerciseCategory.values) ...[
                  FilterChip(
                    label: Text(category.label),
                    selected: filter.categories.contains(category.wire),
                    onSelected: (_) => notifier.toggleCategory(category.wire),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
                // Your own categories after the eight, and filtering on one
                // asks for that name rather than for what it counts as.
                for (final own in ownCategories) ...[
                  FilterChip(
                    label: Text(own.name!),
                    selected: filter.customCategories.contains(own.name),
                    onSelected: (_) => notifier.toggleCustomCategory(own.name!),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: scale.scale(40),
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final muscle in muscles) ...[
                  FilterChip(
                    label: Text(Formatters.muscle(muscle)),
                    selected: filter.muscles.contains(muscle),
                    onSelected: (_) => notifier.toggleMuscle(muscle),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
                for (final item in equipment) ...[
                  FilterChip(
                    label: Text(item),
                    selected: filter.equipment.contains(item),
                    onSelected: (_) => notifier.toggleEquipment(item),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ExerciseTile extends ConsumerWidget {
  const _ExerciseTile({
    required this.exercise,
    required this.manifest,
    required this.paths,
    required this.selected,
    required this.selectable,
    required this.onTap,
    required this.onPreview,
    this.hero = false,
  });

  final ExerciseRow exercise;
  final ExerciseImageManifest? manifest;
  final AppPaths? paths;

  /// Whether its picture flies to the exercise's page.
  final bool hero;
  final bool selected;
  final bool selectable;
  final VoidCallback onTap;

  /// Opens the quick look. Only offered while picking: browsing the library,
  /// the whole page is already one tap away.
  final VoidCallback onPreview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Browsing, the star sits on every row: that is where you see the one
    // you want to find back. Picking, the row already has two controls, and
    // the filter chip is the way to your starred ones.
    final star = IconButton(
      tooltip: exercise.isFavourite
          ? 'Uit je favorieten halen'
          : 'Als favoriet bewaren',
      onPressed: () => ref
          .read(exerciseEditorProvider)
          .setFavourite(exercise.id, favourite: !exercise.isFavourite),
      icon: Icon(
        exercise.isFavourite ? Icons.star : Icons.star_border,
        color: exercise.isFavourite ? Colors.amber : null,
      ),
    );

    final thumb = ExerciseThumb(
      exercise: exercise,
      manifest: manifest,
      paths: paths,
    );
    return ListTile(
      onTap: onTap,
      leading: hero && hasExerciseImage(exercise, manifest, paths)
          ? AppHero(tag: exerciseHeroTag(exercise.id), child: thumb)
          : thumb,
      title: Text(exercise.name),
      subtitle: Text(
        [
          exercise.primaryMuscle,
          exercise.equipment ?? exercise.categoryLabel,
        ].join(', '),
      ),
      trailing: selectable
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Bekijk de oefening',
                  onPressed: onPreview,
                  icon: const Icon(Icons.info_outline),
                ),
                Icon(
                  selected ? Icons.check_circle : Icons.circle_outlined,
                  color: selected
                      ? Theme.of(context).colorScheme.primary
                      : null,
                ),
              ],
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                star,
                if (exercise.isCustom)
                  const Chip(
                    label: Text('Eigen'),
                    visualDensity: VisualDensity.compact,
                  )
                else
                  const Icon(Icons.chevron_right),
              ],
            ),
    );
  }
}
