import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/calc/muscle_groups.dart';
import '../../../core/db/database.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/kit_figure.dart';
import '../../../core/widgets/muscle_figure.dart';
import '../../../core/widgets/search_field.dart';
import 'exercise_providers.dart';

/// The tabs above the list of exercises.
enum ExerciseTab {
  all('Alle'),
  recent('Recent'),
  favourites('Favorieten'),
  own('Eigen');

  const ExerciseTab(this.label);

  final String label;
}

/// Which muscles the filter is on, read back from the filter itself, so there
/// is one place that says what is chosen.
typedef MuscleChoice = ({MuscleGroup? group, String? muscle});

MuscleChoice muscleChoiceOf(ExerciseFilter filter) {
  final muscles = filter.mainMuscles;
  if (muscles.isEmpty) return (group: null, muscle: null);
  final group = MuscleGroup.forMuscle(muscles.first);
  return (
    group: group,
    muscle: muscles.length == 1 && group.muscles.length != 1
        ? muscles.single
        : null,
  );
}

/// What the kit in the filter is called on the screen: short enough for a
/// tile.
String kitLabel(String kit) => switch (kit.toLowerCase()) {
  'ez-stang' => 'EZ-stang',
  'lichaamsgewicht' => 'Eigen gewicht',
  'weerstandsbanden' => 'Banden',
  _ => Formatters.capitalised(kit),
};

/// `1 oefening`, `14 oefeningen`.
String exerciseCount(int count) =>
    count == 1 ? '1 oefening' : '$count oefeningen';

/// The search field, and under it the muscles to tap: large with a body on
/// them, until you scroll down. Then they become one row of words, so the
/// list gets the screen (DECISIONS 392).
class ExerciseFilterBar extends ConsumerStatefulWidget {
  const ExerciseFilterBar({
    super.key,
    required this.controller,
    required this.onKit,
    required this.slivers,
    required this.scroll,
    required this.above,
    required this.typing,
  });

  final TextEditingController controller;

  /// Opens the choice of kit.
  final VoidCallback onKit;

  /// Whether the keyboard is up. Asked of the screen: inside a [Scaffold]
  /// that made room for it, nothing says so any more.
  final bool typing;

  /// What scrolls away above the search field.
  final Widget above;

  /// The list.
  final List<Widget> slivers;
  final ScrollController scroll;

  @override
  ConsumerState<ExerciseFilterBar> createState() => _ExerciseFilterBarState();
}

class _ExerciseFilterBarState extends ConsumerState<ExerciseFilterBar> {
  final _aboveKey = GlobalKey();

  /// How high the tiles are, and how much higher than the words.
  double _tileHeight = 0;
  double _pillHeight = 0;
  double _wordsHeight = 0;

  /// The group whose muscles stand in the second row. Stays while that row
  /// goes away.
  MuscleGroup? _detail;

  /// Nothing yet while another page lies over this one from the start: it is
  /// built then, but not laid out.
  double get _above => switch (_aboveKey.currentContext?.findRenderObject()) {
    final RenderBox box when box.hasSize => box.size.height,
    _ => 0,
  };

  bool get _ready =>
      widget.scroll.hasClients && widget.scroll.position.hasContentDimensions;

  double _room(double detail) =>
      _tileHeight +
      AppSpacing.sm +
      (_pillHeight + AppSpacing.sm) * detail -
      _wordsHeight;

  static bool _hasDetail(MuscleGroup? group) =>
      group != null && (group == MuscleGroup.other || group.muscles.length > 1);

  /// Where the header is just closed, with what [filter] shows in it.
  double _closedAt(ExerciseFilter filter) =>
      _above +
      (widget.typing
          ? 0
          : _room(_hasDetail(muscleChoiceOf(filter).group) ? 1 : 0));

  /// Whether only the words are left.
  bool _closed = false;

  /// Another choice makes another list, and that starts at its top; the
  /// header stays as far open as it was.
  void _toTop(ExerciseFilter? old, ExerciseFilter now) {
    final scroll = widget.scroll;
    if (old == null || !_ready) return;
    _closed = scroll.offset >= _closedAt(old) - 1;
    if (_closed) scroll.jumpTo(_closedAt(now));
    _settle();
  }

  /// Halfway there is neither a row of tiles nor one of words: it goes on to
  /// the nearest of the two. To the tiles when the list is too short to close.
  void _settle() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final scroll = widget.scroll;
    if (!mounted || !_ready) return;
    final position = scroll.position;
    if (position.isScrollingNotifier.value) return;
    final open = _above;
    final closed = _closedAt(ref.read(exerciseFilterControllerProvider));
    final at = position.pixels;
    if (at <= open || at >= closed) return;
    final target =
        at - open > (closed - open) / 2 && closed <= position.maxScrollExtent
        ? closed
        : open;
    final duration = AppMotion.of(context, AppMotion.move);
    if (duration == Duration.zero) {
      scroll.jumpTo(target);
    } else {
      scroll.animateTo(target, duration: duration, curve: AppMotion.moveCurve);
    }
  });

  void _choose(List<String> muscles) =>
      ref.read(exerciseFilterControllerProvider.notifier).setMuscles(muscles);

  @override
  Widget build(BuildContext context) {
    ref.listen(exerciseFilterControllerProvider, _toTop);
    ref.listen(filteredExercisesProvider, (_, _) => _settle());
    final filter = ref.watch(exerciseFilterControllerProvider);
    final present = ref.watch(muscleOptionsProvider).value ?? const <String>[];
    final choice = muscleChoiceOf(filter);
    final groups = [
      for (final group in MuscleGroup.values)
        if (group.of(present).isNotEmpty) group,
    ];

    final chosen = choice.group;
    final detailed = _hasDetail(chosen);
    if (detailed) _detail = chosen;
    final detail = _detail;

    void onGroup(MuscleGroup? group) => _choose(
      group == null || group == chosen ? const [] : group.of(present),
    );

    // As high as its letters need, for they can be large.
    final scaler = MediaQuery.textScalerOf(context);
    double row(double text, double around) =>
        (scaler.scale(text) * 1.3 + around).clamp(
          AppSpacing.minTouch,
          double.infinity,
        );
    final searchHeight = AppSpacing.md + row(16, 26) + AppSpacing.sm;
    final pillHeight = _pillHeight = row(14, 20);
    final wordsHeight = _wordsHeight = pillHeight + AppSpacing.sm;
    final tileHeight = _tileHeight = scaler.scale(14) * 1.3 + 72;

    final words = _Strip(
      height: pillHeight,
      selected: chosen == null ? 0 : groups.indexOf(chosen) + 1,
      children: [
        _Choice(
          label: 'Alles',
          selected: chosen == null,
          onTap: () => onGroup(null),
        ),
        for (final group in groups)
          _Choice(
            label: group.label,
            selected: group == chosen,
            onTap: () => onGroup(group),
          ),
      ],
    );
    Widget tiles(double open) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Strip(
          height: tileHeight,
          selected: chosen == null ? 0 : groups.indexOf(chosen) + 1,
          children: [
            _Choice(
              label: 'Alles',
              tile: true,
              selected: chosen == null,
              onTap: () => onGroup(null),
            ),
            for (final group in groups)
              _Choice(
                label: group.label,
                tile: true,
                group: group,
                selected: group == chosen,
                onTap: () => onGroup(group),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (detail != null && (detailed || open > 0))
          _Strip(
            key: ValueKey(detail),
            height: pillHeight,
            selected: choice.muscle == null
                ? 0
                : detail.of(present).indexOf(choice.muscle!),
            children: [
              for (final muscle in detail.of(present))
                _Choice(
                  label: Formatters.muscle(muscle),
                  muscle: muscle,
                  selected: muscle == choice.muscle,
                  onTap: () => _choose(
                    muscle == choice.muscle ? detail.of(present) : [muscle],
                  ),
                ),
            ],
          ),
      ],
    );
    final search = Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: SearchField(
              controller: widget.controller,
              hint: 'Zoek een oefening',
              onChanged: ref
                  .read(exerciseFilterControllerProvider.notifier)
                  .setQuery,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          _KitButton(count: _kitCount(filter), onTap: widget.onKit),
        ],
      ),
    );

    // With the keyboard up there is room for the results or for the tiles.
    final typing = widget.typing;
    final duration = AppMotion.of(context, AppMotion.move);
    return TweenAnimationBuilder(
      tween: Tween<Offset>(end: Offset(typing ? 0 : 1, detailed ? 1 : 0)),
      // Behind the words nobody sees it move, and the list would shift.
      duration: _closed ? Duration.zero : duration,
      curve: AppMotion.moveCurve,
      builder: (context, open, _) {
        return NotificationListener<ScrollEndNotification>(
          onNotification: (end) {
            if (end.depth == 0) _settle();
            return false;
          },
          child: CustomScrollView(
            controller: widget.scroll,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(
                child: KeyedSubtree(key: _aboveKey, child: widget.above),
              ),
              SliverPersistentHeader(
                pinned: true,
                delegate: _FilterHeader(
                  search: search,
                  searchHeight: searchHeight,
                  words: words,
                  wordsHeight: wordsHeight,
                  tiles: tiles(open.dy),
                  room: _room(open.dy) * open.dx,
                  open: open,
                ),
              ),
              ...widget.slivers,
            ],
          ),
        );
      },
    );
  }
}

class _FilterHeader extends SliverPersistentHeaderDelegate {
  const _FilterHeader({
    required this.search,
    required this.searchHeight,
    required this.words,
    required this.wordsHeight,
    required this.tiles,
    required this.room,
    required this.open,
  });

  final Widget search;
  final double searchHeight;
  final Widget words;
  final double wordsHeight;
  final Widget tiles;

  /// How much higher the tiles are than the words.
  final double room;

  /// Whether there are tiles at all, and whether there is a second row of
  /// them: 0 to 1 each.
  final Offset open;

  @override
  double get minExtent => searchHeight + wordsHeight;

  @override
  double get maxExtent => minExtent + room;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) {
    final theme = Theme.of(context);
    final scrolled = room <= 0 ? 1.0 : (shrink / room).clamp(0.0, 1.0);
    final small = 1 - (1 - scrolled) * open.dx;
    final wordsShown = ((small - 0.55) / 0.45).clamp(0.0, 1.0);
    final tilesShown = (1 - small / 0.75).clamp(0.0, 1.0);

    // Only one of the two is there to tap or to hear.
    Widget part(double shown, bool active, Widget child) => shown == 0
        ? const SizedBox.shrink()
        : ExcludeSemantics(
            excluding: !active,
            child: IgnorePointer(
              ignoring: !active,
              child: Opacity(opacity: shown, child: child),
            ),
          );

    final asWords = wordsShown >= tilesShown;
    return ClipRect(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          border: Border(
            bottom: BorderSide(
              color: scrolled == 1 && overlaps
                  ? theme.colorScheme.outlineVariant
                  : Colors.transparent,
            ),
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: searchHeight - shrink.clamp(0.0, room),
              left: 0,
              right: 0,
              child: part(tilesShown, !asWords, tiles),
            ),
            Positioned(
              top: searchHeight,
              left: 0,
              right: 0,
              child: part(wordsShown, asWords, words),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: searchHeight,
              child: ColoredBox(
                color: theme.scaffoldBackgroundColor,
                child: search,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_FilterHeader old) => true;
}

/// A row to swipe through, that shows what is chosen in it.
class _Strip extends StatefulWidget {
  const _Strip({
    super.key,
    required this.height,
    required this.selected,
    required this.children,
  });

  final double height;
  final int selected;
  final List<Widget> children;

  @override
  State<_Strip> createState() => _StripState();
}

class _StripState extends State<_Strip> {
  final _controller = ScrollController();
  final _selected = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.selected > 0) _show(animate: false);
  }

  @override
  void didUpdateWidget(_Strip old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) _show(animate: true);
  }

  void _show({required bool animate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = _selected.currentContext?.findRenderObject();
      if (!mounted || box == null || !_controller.hasClients) return;
      // This row only: the page itself must not move along.
      _controller.position.ensureVisible(
        box,
        alignment: 0.5,
        duration: animate
            ? AppMotion.of(context, AppMotion.move)
            : Duration.zero,
        curve: AppMotion.moveCurve,
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: widget.height,
    child: SingleChildScrollView(
      controller: _controller,
      scrollDirection: Axis.horizontal,
      // The shadow of a tile falls outside the row.
      clipBehavior: Clip.none,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, child) in widget.children.indexed) ...[
            if (i > 0) const SizedBox(width: AppSpacing.sm),
            KeyedSubtree(
              key: i == widget.selected ? _selected : null,
              child: child,
            ),
          ],
        ],
      ),
    ),
  );
}

/// One thing to filter on: a tile with a body and its name under it, a pill
/// with a body in front, or only a word.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
    this.tile = false,
    this.group,
    this.muscle,
  }) : kit = null;

  /// On a sheet, which is as light as a tile on the page: so a step lighter,
  /// and flat.
  const _Choice.kit(
    String this.kit, {
    required this.label,
    required this.selected,
    required this.onTap,
  }) : tile = true,
       group = null,
       muscle = null;

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool tile;
  final MuscleGroup? group;
  final String? muscle;
  final String? kit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ground = selected
        ? scheme.onSurface
        : kit == null
        ? scheme.surface
        : scheme.surfaceContainerHighest;
    final ink = selected ? theme.scaffoldBackgroundColor : scheme.onSurface;
    final radius = BorderRadius.circular(tile ? AppSpacing.radiusLg : 100);
    final name = Text(
      label,
      maxLines: 1,
      softWrap: false,
      // Only what you named yourself can be too long for a tile.
      overflow: kit == null ? null : TextOverflow.ellipsis,
      style: theme.textTheme.labelLarge?.copyWith(
        fontSize: 14,
        height: 1.3,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
    );

    final Widget child;
    if (tile) {
      child = ConstrainedBox(
        constraints: BoxConstraints(minWidth: group == null ? 64 : 88),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (kit != null)
                KitFigure(kit!, ground: ground, inverted: selected)
              else if (group == null || group == MuscleGroup.other)
                SizedBox(
                  height: 50,
                  child: Icon(
                    group == null
                        ? Icons.grid_view_rounded
                        : Icons.more_horiz_rounded,
                    size: 26,
                    color: ink,
                  ),
                )
              else
                MuscleFigure.group(
                  group!,
                  size: const Size(74, 50),
                  ground: ground,
                  inverted: selected,
                ),
              name,
            ],
          ),
        ),
      );
    } else {
      final pictured = MuscleFigure.knows(muscle);
      child = Padding(
        padding: EdgeInsets.only(left: pictured ? 8 : 16, right: 16),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (pictured) ...[
              MuscleFigure.muscle(
                muscle!,
                size: const Size(46, 34),
                ground: ground,
                inverted: selected,
              ),
              const SizedBox(width: 6),
            ],
            name,
          ],
        ),
      );
    }

    return Semantics(
      button: true,
      selected: selected,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: kit == null ? AppColors.cardShadowOf(context) : null,
        ),
        child: Material(
          color: ground,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(onTap: onTap, child: child),
        ),
      ),
    );
  }
}

int _kitCount(ExerciseFilter filter) =>
    filter.equipment.length +
    filter.categories.length +
    filter.customCategories.length;

class _KitButton extends StatelessWidget {
  const _KitButton({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Badge(
      isLabelVisible: count > 0,
      label: Text('$count'),
      backgroundColor: AppColors.accentFill,
      textColor: Colors.white,
      child: IconButton(
        tooltip: 'Materiaal kiezen',
        onPressed: onTap,
        style: IconButton.styleFrom(
          backgroundColor: theme.brightness == Brightness.dark
              ? theme.colorScheme.surface
              : theme.colorScheme.surfaceContainerHighest,
          fixedSize: const Size.square(AppSpacing.minTouch),
        ),
        icon: const Icon(Icons.tune, size: 22),
      ),
    );
  }
}

/// What of the kit is chosen, each with a cross to take it off again.
class ChosenKit extends ConsumerWidget {
  const ChosenKit({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(exerciseFilterControllerProvider);
    final notifier = ref.read(exerciseFilterControllerProvider.notifier);
    final theme = Theme.of(context);
    Widget chip(String label, VoidCallback onTap) => Tooltip(
      message: '$label weghalen',
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: theme.colorScheme.onSurface,
          minimumSize: const Size(0, AppSpacing.minTouch),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: Text(label)),
            const SizedBox(width: 6),
            const Icon(Icons.close, size: 16),
          ],
        ),
      ),
    );
    return Wrap(
      alignment: WrapAlignment.end,
      children: [
        for (final kit in filter.equipment)
          chip(kitLabel(kit), () => notifier.toggleEquipment(kit)),
        for (final wire in filter.categories)
          chip(
            _kindLabel(ExerciseCategory.fromWire(wire)),
            () => notifier.toggleCategory(wire),
          ),
        for (final own in filter.customCategories)
          chip(own, () => notifier.toggleCustomCategory(own)),
      ],
    );
  }
}

/// The kinds that say more than which kit you use.
final _kinds = [
  for (final category in ExerciseCategory.values)
    if (!kitOfCategory.containsKey(category)) category,
];

String _kindLabel(ExerciseCategory category) =>
    category == ExerciseCategory.duration ? 'Op tijd' : category.label;

/// The kit everyone has, in the order you meet it; the rest by name after it.
const _firstKit = [
  'halterstang',
  'dumbbells',
  'kabel',
  'machine',
  'lichaamsgewicht',
];

/// Which kit you want to train with. The list behind it follows at once;
/// [count] says how many it holds.
Future<void> showKitSheet(
  BuildContext context, {
  required int Function(List<ExerciseRow>) count,
}) => showAppSheet<void>(
  context: context,
  title: 'Waarmee train je?',
  large: true,
  builder: (context) => const _KitSheet(),
  footer: (context) => _KitButtons(count: count),
);

class _KitSheet extends ConsumerWidget {
  const _KitSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(exerciseFilterControllerProvider);
    final notifier = ref.read(exerciseFilterControllerProvider.notifier);
    final names = ref.watch(equipmentOptionsProvider).value ?? const [];
    final rest = [
      for (final name in names)
        if (!_firstKit.contains(name.toLowerCase()) &&
            name.toLowerCase() != 'overig')
          name,
    ];
    final kit = [
      for (final first in _firstKit)
        names.firstWhere(
          (name) => name.toLowerCase() == first,
          orElse: () => first,
        ),
      ...rest,
      for (final name in names)
        if (name.toLowerCase() == 'overig') name,
    ];
    final own = [
      for (final choice in ref.watch(categoryOptionsProvider).value ?? const [])
        if (choice.isOwn) choice.name!,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _Tiles([
          for (final name in kit)
            _Choice.kit(
              name.toLowerCase(),
              label: kitLabel(name),
              selected: filter.equipment.contains(name),
              onTap: () => notifier.toggleEquipment(name),
            ),
        ]),
        const SectionHeader('Soort'),
        _Tiles([
          for (final kind in _kinds)
            _Choice.kit(
              kind.wire,
              label: _kindLabel(kind),
              selected: filter.categories.contains(kind.wire),
              onTap: () => notifier.toggleCategory(kind.wire),
            ),
          for (final name in own)
            _Choice.kit(
              'overig',
              label: name,
              selected: filter.customCategories.contains(name),
              onTap: () => notifier.toggleCustomCategory(name),
            ),
        ]),
      ],
    );
  }
}

/// Tiles of one size, three next to each other, or two when the letters are
/// large.
class _Tiles extends StatelessWidget {
  const _Tiles(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final text = MediaQuery.textScalerOf(context).scale(14);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: LayoutBuilder(
        builder: (context, constraints) {
          double width(int columns) =>
              (constraints.maxWidth - AppSpacing.sm * (columns - 1)) / columns;
          // The longest name is about six and a half times as wide as a
          // letter is high.
          final columns = width(3) >= text * 6.5 + 12 ? 3 : 2;
          return Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final child in children)
                SizedBox(
                  // A hair less, or rounding puts the last one on a new line.
                  width: width(columns) - 0.01,
                  height: text * 1.3 + 72,
                  child: child,
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Under the tiles, and always in sight: how many exercises there are now.
class _KitButtons extends ConsumerWidget {
  const _KitButtons({required this.count});

  final int Function(List<ExerciseRow>) count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = _kitCount(ref.watch(exerciseFilterControllerProvider));
    final notifier = ref.read(exerciseFilterControllerProvider.notifier);
    final found = count(ref.watch(filteredExercisesProvider).value ?? const []);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        0,
      ),
      child: Row(
        children: [
          TextButton(
            onPressed: chosen == 0 ? null : notifier.clearKit,
            child: const Text('Wissen'),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: FilledButton(
              // Room for large letters on one line.
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                found == 0 ? 'Geen oefeningen' : 'Toon ${exerciseCount(found)}',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
