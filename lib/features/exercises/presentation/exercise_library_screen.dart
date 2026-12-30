import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/util/paths.dart';
import '../../../core/widgets/tab_press.dart';
import '../../../core/widgets/app_hero.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/exercise_image.dart';
import '../../../core/widgets/step_page.dart';
import '../../../routing/routes.dart';
import 'custom_exercise_screen.dart';
import 'exercise_filter.dart';
import 'exercise_preview_sheet.dart';
import 'exercise_providers.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/widgets/appear.dart';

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
  /// [replacingId] is the exercise the choice comes in place of: the list then
  /// opens on its muscle, with what you did before on top (DECISIONS 392).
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

class _ExerciseLibraryScreenState extends ConsumerState<ExerciseLibraryScreen>
    with SingleTickerProviderStateMixin {
  final _searchController = TextEditingController();
  final _scroll = ScrollController();
  late final _tabs = TabController(
    length: ExerciseTab.values.length,
    vsync: this,
  );
  final _selected = <String>{};

  /// The exercise that is being replaced, and what you did before for the same
  /// muscle. Null while they are being looked up: the list waits for them, or
  /// it would jump away from under your thumb.
  ({ExerciseRow? old, List<ExerciseRow> done})? _replacing;

  ExerciseTab get _tab => ExerciseTab.values[_tabs.index];

  ExerciseFilterController get _filter =>
      ref.read(exerciseFilterControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    if (widget.replacingId == null) _replacing = (old: null, done: const []);
    // The filter is shared state; entering the screen always starts clean.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _filter.clear();
      _findReplacements();
    });
  }

  Future<void> _findReplacements() async {
    final id = widget.replacingId;
    if (id == null) return;
    ExerciseRow? old;
    var done = const <ExerciseRow>[];
    try {
      final dao = ref.read(databaseProvider).exercisesDao;
      old = await dao.getById(id);
      done = await dao.doneInsteadOf(
        id,
        exclude: widget.excludeIds,
        now: DateTime.now(),
      );
    } on Object {
      // A suggestion that fails must not keep you from choosing.
    }
    if (!mounted) return;
    if (old != null) _filter.setMuscles([old.primaryMuscle]);
    setState(() => _replacing = (old: old, done: done));
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scroll.dispose();
    _tabs.dispose();
    super.dispose();
  }

  void _onTab(int index) {
    final tab = ExerciseTab.values[index];
    _filter.setTab(
      favourites: tab == ExerciseTab.favourites,
      own: tab == ExerciseTab.own,
    );
    // Recent is the same list in another order, so the filter does not say.
    setState(() {});
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _create() async {
    final created = await CustomExerciseScreen.open(context);
    if (created == null || !widget.selectionMode || !mounted) return;
    if (widget.singleSelection) {
      Navigator.of(context).pop([created]);
    } else {
      setState(() => _selected.add(created));
    }
  }

  /// What the open tab shows of [list], the exercises the filter lets through.
  List<ExerciseRow> _shown(List<ExerciseRow> list, List<ExerciseRow> recent) {
    if (_tab != ExerciseTab.recent) {
      return [
        for (final e in list)
          if (!widget.excludeIds.contains(e.id)) e,
      ];
    }
    // Which exercises were used recently is read once; what they look like
    // comes from the live list, so a star set on one of them shows at once.
    final live = {for (final e in list) e.id: e};
    return [
      for (final e in recent)
        if (!widget.excludeIds.contains(e.id)) ?live[e.id],
    ];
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
    final exercises = ref.watch(filteredExercisesProvider);
    final recent = ref.watch(recentExercisesProvider).value ?? const [];
    final old = _replacing?.old;
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return Scaffold(
      appBar: AppBar(
        // The page scrolls under it in the same colour.
        scrolledUnderElevation: 0,
        title: Text(widget.title ?? 'Oefeningen'),
        actions: [
          IconButton(
            tooltip: 'Eigen oefening',
            onPressed: _create,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: Arriving(
        child: ExerciseFilterBar(
          controller: _searchController,
          scroll: _scroll,
          typing: typing,
          onKit: () => showKitSheet(
            context,
            count: (list) => _shown(list, recent).length,
          ),
          above: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (old != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    72,
                    0,
                    AppSpacing.lg,
                    AppSpacing.xs,
                  ),
                  child: Text(
                    'In plaats van ${old.name}',
                    style: TextStyle(color: muted),
                  ),
                ),
              TabPress(
                child: TabBar(
                  controller: _tabs,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  labelPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  onTap: _onTab,
                  tabs: [
                    for (final tab in ExerciseTab.values)
                      Tab(child: TabWord(tab.label)),
                  ],
                ),
              ),
            ],
          ),
          slivers: exercises.when(
            // Every letter is another query: the list stays until it answers.
            skipLoadingOnReload: true,
            loading: () => const [
              SliverFillRemaining(hasScrollBody: false, child: PageLoading()),
            ],
            error: (error, _) => [
              SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorState(
                  error: error,
                  onRetry: () => ref.invalidate(filteredExercisesProvider),
                ),
              ),
            ],
            data: (list) => _replacing == null
                ? const [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: PageLoading(),
                    ),
                  ]
                : _list(_shown(list, recent)),
          ),
        ),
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

  List<Widget> _list(List<ExerciseRow> shown) {
    if (shown.isEmpty) {
      return [SliverFillRemaining(hasScrollBody: false, child: _nothing())];
    }
    final filter = ref.watch(exerciseFilterControllerProvider);
    final images = ref.watch(exerciseImagesProvider).value;
    final paths = ref.watch(appPathsProvider).value;
    final (:old, :done) = _replacing!;

    // Only on the list it opened with: once you look for something else, you
    // want that.
    final before =
        old != null &&
            _tab == ExerciseTab.all &&
            filter.query.trim().isEmpty &&
            filter.equipment.isEmpty &&
            filter.categories.isEmpty &&
            filter.customCategories.isEmpty &&
            filter.mainMuscles.length == 1 &&
            filter.mainMuscles.contains(old.primaryMuscle)
        ? [
            for (final e in done)
              ?shown.where((live) => live.id == e.id).firstOrNull,
          ]
        : const <ExerciseRow>[];
    final top = {for (final e in before) e.id};
    final rest = [
      for (final e in shown)
        if (!top.contains(e.id)) e,
    ];

    Widget tile(ExerciseRow exercise) => _ExerciseTile(
      key: ValueKey(exercise.id),
      exercise: exercise,
      manifest: images,
      paths: paths,
      selected: _selected.contains(exercise.id),
      selectable: widget.selectionMode,
      single: widget.singleSelection,
      onTap: () => _onTapExercise(exercise),
      onPreview: () => _preview(exercise, images, paths),
    );
    Widget rows(List<ExerciseRow> exercises) => SliverList.builder(
      itemCount: exercises.length,
      itemBuilder: (context, index) => tile(exercises[index]),
    );

    return [
      if (before.isEmpty)
        SliverToBoxAdapter(child: _CountRow(count: shown.length))
      else ...[
        const SliverToBoxAdapter(child: SectionHeader('Deed je al eens')),
        rows(before),
        if (rest.isNotEmpty)
          SliverToBoxAdapter(
            child: SectionHeader('Andere voor ${old!.primaryMuscle}'),
          ),
      ],
      rows(rest),
      const SliverToBoxAdapter(child: SizedBox(height: 96)),
    ];
  }

  /// Why there is nothing, and the way out of it.
  Widget _nothing() {
    final filter = ref.watch(exerciseFilterControllerProvider);
    final query = filter.query.trim();
    final choice = muscleChoiceOf(filter);
    final muscle = switch (choice) {
      (group: _, :final String muscle) => Formatters.muscle(muscle),
      (:final group?, muscle: _) => group.label,
      _ => null,
    };
    final narrowed =
        muscle != null ||
        filter.equipment.isNotEmpty ||
        filter.categories.isNotEmpty ||
        filter.customCategories.isNotEmpty;

    if (query.isEmpty && !narrowed) {
      return switch (_tab) {
        ExerciseTab.recent => const EmptyState(
          icon: Icons.history,
          title: 'Nog niets gedaan',
          message: 'De oefeningen van je laatste trainingen komen hier.',
        ),
        ExerciseTab.favourites => const EmptyState(
          icon: Icons.star_border,
          title: 'Nog geen favorieten',
          message:
              'Tik bij Oefeningen op de ster van een oefening om ze hier '
              'te bewaren.',
        ),
        ExerciseTab.own => EmptyState(
          icon: Icons.add,
          title: 'Nog geen eigen oefeningen',
          message: 'Staat een oefening er niet bij? Maak ze zelf.',
          actionLabel: 'Eigen oefening maken',
          onAction: _create,
        ),
        ExerciseTab.all => const EmptyState(
          icon: Icons.search_off,
          title: 'Niets gevonden',
          message: 'Er zijn geen oefeningen om uit te kiezen.',
        ),
      };
    }

    // Looking for a curl among the exercises for your back: what is in the way
    // is the muscle, not the word.
    final wider = query.isNotEmpty && (narrowed || _tab != ExerciseTab.all);
    return EmptyState(
      icon: Icons.search_off,
      title: [
        query.isEmpty ? 'Niets gevonden' : 'Geen "$query"',
        if (muscle != null) 'bij $muscle',
      ].join(' '),
      message: wider
          ? 'Misschien wel bij een andere spier of met ander materiaal.'
          : 'Geen oefening past bij wat je zoekt.',
      actionLabel: wider ? 'Zoek in alle oefeningen' : 'Filters wissen',
      onAction: () {
        if (!wider) _searchController.clear();
        _tabs.index = 0;
        _filter.clear();
        if (wider) _filter.setQuery(query);
        setState(() {});
      },
    );
  }
}

/// How many exercises there are, and with which kit.
class _CountRow extends StatelessWidget {
  const _CountRow({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: AppSpacing.xl, right: AppSpacing.sm),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouch),
        child: Row(
          children: [
            Text(
              exerciseCount(count),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            const Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: ChosenKit(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExerciseTile extends ConsumerWidget {
  const _ExerciseTile({
    super.key,
    required this.exercise,
    required this.manifest,
    required this.paths,
    required this.selected,
    required this.selectable,
    required this.single,
    required this.onTap,
    required this.onPreview,
  });

  final ExerciseRow exercise;
  final ExerciseImageManifest? manifest;
  final AppPaths? paths;
  final bool selected;
  final bool selectable;

  /// Whether a tap is the whole choice: there is nothing to tick then.
  final bool single;
  final VoidCallback onTap;

  /// Opens the quick look. Only offered while picking: browsing the library,
  /// the whole page is already one tap away.
  final VoidCallback onPreview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Browsing, the star sits on every row: that is where you see the one
    // you want to find back. Picking, the row already has two controls, and
    // the tab is the way to your starred ones.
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
      leading: hasExerciseImage(exercise, manifest, paths)
          ? AppHero(tag: exerciseHeroTag(exercise.id), child: thumb)
          : thumb,
      title: Text(exercise.name),
      subtitle: Text([exercise.primaryMuscle, exercise.how.inline].join(', ')),
      trailing: selectable
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Bekijk de oefening',
                  onPressed: onPreview,
                  icon: const Icon(Icons.info_outline),
                ),
                if (!single)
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
