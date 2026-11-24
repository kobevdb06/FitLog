import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/calc/routine_time.dart';
import '../../../core/calc/schedule.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../routing/routes.dart';
import '../../chat/presentation/chat_providers.dart';
import '../../dashboard/domain/today_plan.dart';
import '../../dashboard/presentation/today_providers.dart';
import '../../share/presentation/import_routine_screen.dart';
import '../../share/presentation/scan_routine_screen.dart';
import '../../workout/presentation/workout_providers.dart';
import '../../deload/presentation/deload_banner.dart';
import '../../deload/presentation/deload_start_sheet.dart';
import '../../plans/presentation/plan_providers.dart';
import '../../plans/presentation/plans_view.dart';
import 'coach_folder.dart';
import 'favourite_star.dart';
import 'routine_providers.dart';
import 'routine_start.dart';

/// Whether [summary] is what someone typing [query] is after: by its name,
/// the folder it is in, or a muscle it trains.
bool routineMatches(
  RoutineSummary summary,
  String query, {
  String? folderName,
}) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  return summary.routine.name.toLowerCase().contains(q) ||
      (folderName?.toLowerCase().contains(q) ?? false) ||
      summary.muscles.any((m) => m.toLowerCase().contains(q));
}

/// The Trainen tab: what is planned today, the two ways in, and every
/// routine, in folders - or, switched at the top right, the schema's.
class RoutinesScreen extends ConsumerStatefulWidget {
  const RoutinesScreen({super.key});

  @override
  ConsumerState<RoutinesScreen> createState() => _RoutinesScreenState();
}

class _RoutinesScreenState extends ConsumerState<RoutinesScreen> {
  final _search = TextEditingController();
  var _searching = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _toggleSearch() => setState(() {
    _searching = !_searching;
    _search.clear();
  });

  @override
  Widget build(BuildContext context) {
    final folders = visibleFolders(
      ref.watch(routineFoldersProvider).value ?? const [],
      coach: ref.watch(coachEnabledProvider),
    );
    final routines = ref.watch(routineSummariesProvider);
    final query = _searching ? _search.text.trim() : '';
    final shelf = ref.watch(trainShelfChoiceProvider);

    final workouts = shelf == TrainShelf.workouts;
    final running = ref.watch(runningPlanProvider);

    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: Stack(
          children: [
            AppBar(
              // Clear of the switch in the middle, also with large text on a
              // narrow phone: then the title gets a little smaller rather
              // than running into it.
              title: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth:
                      MediaQuery.sizeOf(context).width / 2 -
                      _ShelfTabs.width / 2 -
                      AppSpacing.lg -
                      AppSpacing.sm,
                ),
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text('Trainen'),
                ),
              ),
              // Search and the menu are about your own routines.
              actions: workouts
                  ? _workoutActions()
                  : const [PlanShelfActions()],
            ),
            // Exactly in the middle of the screen, whatever stands left and
            // right of it.
            Positioned.fill(
              child: SafeArea(
                bottom: false,
                child: Center(
                  child: _ShelfTabs(
                    shelf: shelf,
                    onPick: (picked) {
                      if (_searching) _toggleSearch();
                      ref.read(trainShelfChoiceProvider.notifier).show(picked);
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      body: AnimatedSwitcher(
        duration: AppMotion.of(context, AppMotion.enter),
        reverseDuration: AppMotion.of(context, AppMotion.exit),
        switchInCurve: AppMotion.enterCurve,
        switchOutCurve: AppMotion.exitCurve,
        // Each half comes from its own side, as the line above it moves:
        // Workouts from the left, Schema's from the right.
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween(
              begin: Offset(
                child.key == const ValueKey(TrainShelf.plans) ? 0.12 : -0.12,
                0,
              ),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
        child: workouts
            ? KeyedSubtree(
                key: const ValueKey(TrainShelf.workouts),
                child: _workouts(context, routines, folders, query),
              )
            : const KeyedSubtree(
                key: ValueKey(TrainShelf.plans),
                child: PlansView(),
              ),
      ),
      floatingActionButton: workouts
          ? FloatingActionButton.extended(
              onPressed: () => context.push(Routes.routineNew),
              icon: const Icon(Icons.add),
              label: const Text('Routine'),
            )
          // While a schema is followed, a new one is under ⋮: a button
          // floating over this week's sessions was in the way of the last.
          // Nor while that is not known yet: it would come and go again.
          : !running.hasValue || running.value != null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => context.push(Routes.planNew),
              icon: const Icon(Icons.add),
              label: const Text('Schema'),
            ),
    );
  }

  List<Widget> _workoutActions() => [
    IconButton(
      tooltip: _searching ? 'Zoeken sluiten' : 'Routine zoeken',
      onPressed: _toggleSearch,
      icon: Icon(_searching ? Icons.search_off : Icons.search),
    ),
    PopupMenuButton<_Menu>(
      tooltip: 'Meer',
      onSelected: (item) => switch (item) {
        _Menu.folder => _newFolder(),
        _Menu.scan => scanAndImportRoutine(context, ref),
        _Menu.deload => showDeloadStartSheet(context, source: 'user'),
      },
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: _Menu.folder,
          child: ListTile(
            leading: Icon(Icons.create_new_folder_outlined),
            title: Text('Nieuwe map'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        PopupMenuItem(
          value: _Menu.scan,
          child: ListTile(
            leading: Icon(Icons.qr_code_scanner),
            title: Text('Routine scannen'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        PopupMenuItem(
          value: _Menu.deload,
          child: ListTile(
            leading: Icon(Icons.battery_charging_full),
            title: Text('Deload'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ],
    ),
  ];

  Widget _workouts(
    BuildContext context,
    AsyncValue<List<RoutineSummary>> routines,
    List<RoutineFolderRow> folders,
    String query,
  ) => routines.when(
    loading: () => const Center(child: CircularProgressIndicator()),
    error: (error, _) => ErrorState(
      error: error,
      onRetry: () => ref.invalidate(routineSummariesProvider),
    ),
    data: (list) {
      if (list.isEmpty && folders.isEmpty) {
        return EmptyState(
          icon: Icons.fitness_center,
          title: 'Nog geen routines',
          message:
              'Maak een routine met je vaste oefeningen, of begin meteen '
              'met een lege workout.',
          actionLabel: 'Routine maken',
          onAction: () => context.push(Routes.routineNew),
        );
      }

      // A folder whose name you typed shows all of it; any other only
      // what matches. Folders with nothing to show are left out while
      // searching, and kept otherwise: an empty folder is still yours.
      final sections = [
        for (final folder in folders)
          (
            folder: folder,
            routines: [
              for (final r in list)
                if (r.routine.folderId == folder.id &&
                    routineMatches(r, query, folderName: folder.name))
                  r,
            ],
          ),
      ];
      final loose = [
        for (final r in list)
          if (r.routine.folderId == null && routineMatches(r, query)) r,
      ];
      final shown = query.isEmpty
          ? sections
          : sections.where((s) => s.routines.isNotEmpty).toList();

      return ListView(
        padding: const EdgeInsets.only(bottom: 120),
        children: [
          if (_searching)
            Padding(
              // Room below of its own: the first thing under it can be a
              // card, with no folder header in between.
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: TextField(
                controller: _search,
                autofocus: true,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'Zoek op naam, map of spiergroep',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (_) => setState(() {}),
              ),
            )
          else
            _StartActions(summaries: list),
          for (final section in shown)
            _FolderSection(
              folder: section.folder,
              routines: section.routines,
              searching: query.isNotEmpty,
            ),
          if (loose.isNotEmpty) ...[
            if (shown.isNotEmpty) const SectionHeader('Losse routines'),
            for (final routine in loose) _RoutineTile(summary: routine),
          ],
          if (query.isNotEmpty && shown.isEmpty && loose.isEmpty)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Text(
                'Geen routine gevonden voor "$query".',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      );
    },
  );

  Future<void> _newFolder() async {
    final name = await promptForText(
      context,
      title: 'Nieuwe map',
      hintText: 'bijvoorbeeld Push Pull Legs',
    );
    if (name == null || name.trim().isEmpty) return;
    await ref.read(routineActionsProvider).createFolder(name);
  }
}

enum _Menu { folder, scan, deload }

/// The top of the tab: what is going on or planned, and the two ways in that
/// are not a routine.
class _StartActions extends ConsumerWidget {
  const _StartActions({required this.summaries});

  final List<RoutineSummary> summaries;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activeWorkoutProvider).value;
    final plan = ref.watch(todayPlanProvider);
    final open = plan.kind == TodayPlanKind.scheduled
        ? [
            for (final planned in plan.routines)
              if (!planned.doneToday) planned.routine,
          ]
        : const <RoutineRow>[];
    final lead = open.isEmpty
        ? null
        : summaries.firstWhereOrNull((s) => s.routine.id == open.first.id);
    final minutes = lead == null
        ? 0
        : estimatedRoutineMinutes(
            lead.timing,
            defaultRestSeconds:
                ref.watch(settingsProvider).value?.defaultRestSeconds ?? 90,
          );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const DeloadBanner(margin: EdgeInsets.only(bottom: AppSpacing.sm)),
          // A session that is running comes before any plan: there can only
          // be one, and it is the one you were in the middle of.
          if (active != null)
            _TopCard(
              label: 'Workout loopt',
              title: active.workout.name,
              action: 'Ga verder',
              icon: Icons.play_arrow,
              onPressed: () => context.push(Routes.workout),
            )
          else if (lead != null)
            _TopCard(
              label: 'Vandaag gepland',
              title: lead.routine.name,
              detail: [
                if (lead.muscles.isNotEmpty) routineMuscles(lead.muscles),
                if (minutes > 0) '±$minutes min',
              ].join(' · '),
              after: open.length > 1
                  ? 'Ook gepland: ${open.skip(1).map((r) => r.name).join(', ')}'
                  : null,
              color: AppColors.routineColor(lead.routine.colorIndex),
              action: 'Start',
              icon: Icons.play_arrow,
              onTap: () => context.push(Routes.routineDetail(lead.routine.id)),
              onPressed: lead.exerciseCount == 0
                  ? null
                  : () =>
                        startSession(context, ref, routineId: lead.routine.id),
            ),
          if (active != null || lead != null)
            const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => startSession(context, ref),
                  icon: const Icon(Icons.add),
                  label: const Text('Lege training'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => context.push(Routes.exercises),
                  icon: const Icon(Icons.menu_book_outlined),
                  label: const Text('Oefeningen'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The one card above the routines: a session to go back to, or the routine
/// your schedule has on today.
class _TopCard extends StatelessWidget {
  const _TopCard({
    required this.label,
    required this.title,
    required this.action,
    required this.icon,
    required this.onPressed,
    this.detail = '',
    this.after,
    this.color,
    this.onTap,
  });

  final String label;
  final String title;
  final String detail;
  final String? after;
  final Color? color;
  final String action;
  final IconData icon;
  final VoidCallback? onPressed;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = color ?? theme.colorScheme.primary;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return AppCard(
      onTap: onTap,
      borderColor: accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label.toUpperCase(),
            style: theme.textTheme.labelMedium?.copyWith(
              color: accent,
              letterSpacing: 0.8,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(title, style: theme.textTheme.titleMedium),
          if (detail.isNotEmpty) Text(detail, style: muted),
          if (after != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(after!, style: muted),
            ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            onPressed: onPressed,
            icon: Icon(icon),
            label: Text(action),
          ),
        ],
      ),
    );
  }
}

/// A folder: a header that folds it shut, and its routines below.
class _FolderSection extends ConsumerWidget {
  const _FolderSection({
    required this.folder,
    required this.routines,
    this.searching = false,
  });

  final RoutineFolderRow folder;
  final List<RoutineSummary> routines;

  /// What you are looking for is shown, folded shut or not.
  final bool searching;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final open = searching || !folder.isCollapsed;
    final muted = theme.colorScheme.onSurfaceVariant;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.md),
          child: Semantics(
            button: !searching,
            expanded: open,
            label: open ? 'Map dichtklappen' : 'Map openklappen',
            child: InkWell(
              onTap: searching
                  ? null
                  : () => ref
                        .read(routineActionsProvider)
                        .setFolderCollapsed(folder.id, open),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.xs,
                  AppSpacing.sm,
                  AppSpacing.xs,
                ),
                child: Row(
                  children: [
                    Icon(
                      open ? Icons.expand_more : Icons.chevron_right,
                      size: 20,
                      color: searching ? Colors.transparent : muted,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    // The coach's folder looks like the coach everywhere
                    // else; what it means is under its menu.
                    if (folder.isCoach) ...[
                      Icon(
                        Icons.smart_toy_outlined,
                        size: 18,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                    ],
                    // The name gives way to a long one, the count stays
                    // next to it, and the menu keeps the right edge.
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              folder.name.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: muted,
                                letterSpacing: 0.8,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            '${routines.length}',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: muted,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Map bewerken',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _editFolder(context, ref),
                      icon: const Icon(Icons.more_horiz, size: 20),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (open && routines.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Text(
              folder.isCoach
                  ? 'Nog leeg. Vraag de coach om een routine, of zet er een '
                        'van jou in.'
                  : 'Deze map is nog leeg.',
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
          ),
        if (open)
          for (final routine in routines) _RoutineTile(summary: routine),
      ],
    );
  }

  Future<void> _editFolder(BuildContext context, WidgetRef ref) async {
    final actions = ref.read(routineActionsProvider);
    await showAppSheet<void>(
      context: context,
      title: folder.name,
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (folder.isCoach)
            ListTile(
              leading: const Icon(Icons.smart_toy_outlined),
              title: const Text('De map van de coach'),
              subtitle: const Text(
                'De coach mag de routines in deze map aanpassen. Wat hij '
                'verandert, zet je terug via Vorige versies in het menu van '
                'de routine.',
              ),
            ),
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: const Text('Naam wijzigen'),
            onTap: () async {
              Navigator.of(sheetContext).pop();
              final name = await promptForText(
                context,
                title: 'Map hernoemen',
                initialValue: folder.name,
              );
              if (name != null && name.trim().isNotEmpty) {
                await actions.renameFolder(folder.id, name);
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: const Text('Map verwijderen'),
            subtitle: Text(
              folder.isCoach
                  ? 'De routines erin blijven bestaan en komen op het '
                        'hoofdniveau, waar de coach er niet meer aan kan.'
                  : 'De routines erin blijven bestaan en komen op het '
                        'hoofdniveau.',
            ),
            onTap: () async {
              Navigator.of(sheetContext).pop();
              final ok = await confirm(
                context,
                title: 'Map verwijderen?',
                message:
                    'De routines in deze map verdwijnen niet; ze komen op het '
                    'hoofdniveau te staan.',
                confirmLabel: 'Verwijderen',
                destructive: true,
              );
              if (ok) await actions.deleteFolder(folder.id);
            },
          ),
        ],
      ),
    );
  }
}

/// `Borst · Schouders · Triceps`: what a routine trains, at most three.
String routineMuscles(List<String> muscles) => [
  for (final m in muscles.take(3))
    m.isEmpty ? m : m[0].toUpperCase() + m.substring(1),
].join(' · ');

/// One routine: its colour down the side, what it trains, how long it
/// takes, and a button that starts it without opening it first.
class _RoutineTile extends ConsumerWidget {
  const _RoutineTile({required this.summary});

  final RoutineSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final routine = summary.routine;
    final last = routine.lastPerformedAt;
    final days = WeekdaySet(routine.scheduledDays);
    final rest = ref.watch(settingsProvider).value?.defaultRestSeconds ?? 90;
    final minutes = estimatedRoutineMinutes(
      summary.timing,
      defaultRestSeconds: rest,
    );
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Material(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(Routes.routineDetail(routine.id)),
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: theme.colorScheme.outline),
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The colour you gave it, as a stripe rather than a dot:
                  // the one thing that tells two routines apart at a glance.
                  Container(
                    width: 5,
                    color:
                        AppColors.routineColor(routine.colorIndex) ??
                        theme.colorScheme.outline,
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.md,
                        0,
                        AppSpacing.md,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(routine.name, style: theme.textTheme.titleSmall),
                          if (summary.muscles.isNotEmpty)
                            Text(
                              routineMuscles(summary.muscles),
                              style: muted,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          Text(
                            [
                              // First, because the days are what tells two
                              // routines of the same muscles apart.
                              if (days.isNotEmpty)
                                [
                                  for (final day in days.weekdays)
                                    Formatters.weekdayShort(day),
                                ].join(' '),
                              Formatters.amount(
                                summary.exerciseCount,
                                'oefening',
                                'oefeningen',
                              ),
                              if (minutes > 0) '±$minutes min',
                              if (last != null)
                                Formatters.relativeDay(
                                  DateTime.fromMillisecondsSinceEpoch(last),
                                ).toLowerCase()
                              else
                                'nog niet gedaan',
                            ].join(' · '),
                            style: muted,
                          ),
                        ],
                      ),
                    ),
                  ),
                  FavouriteStar(routine: routine),
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: Center(
                      child: IconButton.filledTonal(
                        tooltip: '${routine.name} starten',
                        onPressed: summary.exerciseCount == 0
                            ? null
                            : () => startSession(
                                context,
                                ref,
                                routineId: routine.id,
                              ),
                        icon: const Icon(Icons.play_arrow),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Scans a friend's code and, if it is a routine, offers to add it.
///
/// Two screens rather than one: the camera closes the moment it has read
/// something, and what happens next is a decision, not a scan.
Future<void> scanAndImportRoutine(BuildContext context, WidgetRef ref) async {
  final routine = await ScanRoutineScreen.open(context);
  if (routine == null || !context.mounted) return;

  final added = await ImportRoutineScreen.open(context, routine);
  if (added == null || !context.mounted) return;

  showSnack(context, 'Routine "${routine.name}" toegevoegd');
  context.push(Routes.routineDetail(added));
}

/// Workouts or Schema's: two icons in the middle of the bar, with a line
/// under the one that shows, which slides to the other. Not a swipe:
/// sideways already goes from one tab to the next.
class _ShelfTabs extends StatelessWidget {
  const _ShelfTabs({required this.shelf, required this.onPick});

  final TrainShelf shelf;
  final ValueChanged<TrainShelf> onPick;

  static const double _width = 52;

  /// Both icons: what the title keeps clear of.
  static const double width = 2 * _width;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    Widget tab(TrainShelf value, IconData icon, String label) {
      final selected = shelf == value;
      return SizedBox(
        width: _width,
        child: Center(
          child: TweenAnimationBuilder<Color?>(
            duration: AppMotion.of(context, AppMotion.move),
            tween: ColorTween(
              end: selected ? scheme.primary : scheme.onSurfaceVariant,
            ),
            builder: (context, color, _) => IconButton(
              tooltip: label,
              isSelected: selected,
              color: color,
              onPressed: () => onPick(value),
              icon: Icon(icon),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: kToolbarHeight,
      child: Stack(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              tab(TrainShelf.workouts, Icons.fitness_center, 'Workouts'),
              tab(TrainShelf.plans, Icons.calendar_month_outlined, "Schema's"),
            ],
          ),
          Positioned.fill(
            child: IgnorePointer(
              // It moves from one icon to the other: in and out
              // (DECISIONS 311).
              child: AnimatedAlign(
                duration: AppMotion.of(context, AppMotion.move),
                curve: AppMotion.moveCurve,
                alignment: shelf == TrainShelf.workouts
                    ? Alignment.bottomLeft
                    : Alignment.bottomRight,
                // As high as the line itself: a box the height of the bar
                // put it through the middle of the icon.
                child: SizedBox(
                  width: _width,
                  height: 3,
                  child: Center(
                    child: Container(
                      width: 28,
                      height: 3,
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
