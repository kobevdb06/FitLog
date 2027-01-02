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
import '../../../core/widgets/tab_press.dart';
import '../../../core/widgets/colour_picker.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/messages.dart';
import '../../../core/widgets/line_icon.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/search_field.dart';
import '../../../routing/routes.dart';
import '../../cardio/presentation/cardio_view.dart';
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
import 'routine_providers.dart';
import 'routine_start.dart';
import '../../../core/widgets/appear.dart';
import '../../../core/widgets/tour_spot.dart';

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
/// routine, in folders - or, with the two words under the title, the
/// schema's.
class RoutinesScreen extends ConsumerStatefulWidget {
  const RoutinesScreen({super.key});

  @override
  ConsumerState<RoutinesScreen> createState() => _RoutinesScreenState();
}

class _RoutinesScreenState extends ConsumerState<RoutinesScreen> {
  final _search = TextEditingController();
  var _searching = false;

  /// The part that showed before this one.
  TrainShelf _from = TrainShelf.workouts;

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
      appBar: TabHeader(
        title: 'Trainen',
        // Search and the menu are about your own routines.
        actions: shelf == TrainShelf.cardio
            ? const [CardioShelfActions()]
            : workouts
            ? _workoutActions()
            : [
                // While a schema is followed, a new one is under ⋮. Nor
                // while that is not known yet: it would come and go again.
                if (running.hasValue && running.value == null)
                  IconButton(
                    tooltip: 'Nieuw schema',
                    onPressed: () => context.push(Routes.planNew),
                    icon: const Icon(Icons.add),
                  ),
                const PlanShelfActions(),
              ],
        bottom: _ShelfTabs(
          shelf: shelf,
          onPick: (picked) {
            if (_searching) _toggleSearch();
            _from = shelf;
            ref.read(trainShelfChoiceProvider.notifier).show(picked);
          },
        ),
      ),
      body: AnimatedSwitcher(
        duration: AppMotion.of(context, AppMotion.enter),
        reverseDuration: AppMotion.of(context, AppMotion.exit),
        switchInCurve: AppMotion.enterCurve,
        switchOutCurve: AppMotion.exitCurve,
        // Each part comes from its own side, as the line above it moves:
        // Workouts from the left, cardio from the right, and Schema's from
        // the side it is on of the one that showed.
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween(
              begin: Offset(switch ((child.key as ValueKey?)?.value) {
                TrainShelf.workouts => -0.12,
                TrainShelf.cardio => 0.12,
                _ =>
                  _from == TrainShelf.cardio || shelf == TrainShelf.cardio
                      ? -0.12
                      : 0.12,
              }, 0),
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
            : shelf == TrainShelf.cardio
            ? const KeyedSubtree(
                key: ValueKey(TrainShelf.cardio),
                child: CardioView(),
              )
            : const KeyedSubtree(
                key: ValueKey(TrainShelf.plans),
                child: PlansView(),
              ),
      ),
    );
  }

  List<Widget> _workoutActions() => [
    IconButton(
      tooltip: _searching ? 'Zoeken sluiten' : 'Routine zoeken',
      onPressed: _toggleSearch,
      icon: Icon(_searching ? Icons.search_off : Icons.search),
    ),
    IconButton(
      tooltip: 'Nieuwe routine',
      onPressed: () => context.push(Routes.routineNew),
      icon: const Icon(Icons.add),
    ),
    PopupMenuButton<_Menu>(
      popUpAnimationStyle: AppMotion.popup,
      tooltip: 'Meer',
      onSelected: (item) => switch (item) {
        _Menu.folder => _newFolder(),
        _Menu.scan => scanAndImportRoutine(context, ref),
        _Menu.deload => showDeloadStartSheet(context, source: 'user'),
      },
      itemBuilder: (context) => [
        menuItem(
          value: _Menu.folder,
          icon: Icons.create_new_folder_outlined,
          label: 'Nieuwe map',
        ),
        menuItem(
          value: _Menu.scan,
          icon: Icons.qr_code_scanner,
          label: 'Routine scannen',
        ),
        menuItem(
          value: _Menu.deload,
          icon: Icons.battery_charging_full,
          label: 'Deload',
        ),
      ],
    ),
  ];

  Widget _workouts(
    BuildContext context,
    AsyncValue<List<RoutineSummary>> routines,
    List<RoutineFolderRow> folders,
    String query,
  ) => Arriving(
    child: routines.when(
      loading: () => const PageLoading(),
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
          padding: EdgeInsets.only(
            bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            if (_searching)
              Padding(
                // Room below of its own: the first thing under it can be a
                // card, with no folder header in between.
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: SearchField(
                  controller: _search,
                  autofocus: true,
                  hint: 'Naam, map of spiergroep',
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
              if (shown.isNotEmpty)
                const SectionHeader(
                  'Losse routines',
                  padding: EdgeInsets.fromLTRB(
                    kPageInset,
                    AppSpacing.xl,
                    kPageInset,
                    0,
                  ),
                )
              else if (!_searching)
                const SizedBox(height: AppSpacing.lg),
              RowList(
                children: [
                  for (final routine in loose)
                    _RoutineTile(summary: routine, matching: query.isNotEmpty),
                ],
              ),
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
    ),
  );

  Future<void> _newFolder() async {
    final name = await promptForText(
      context,
      title: 'Nieuwe map',
      label: 'Naam',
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

    final rows = RowList(
      lineAbove: active != null || lead != null,
      children: [
        LooseRow(
          leading: Icon(
            Icons.add,
            size: 22,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          title: 'Lege training starten',
          trailing: const RowArrow(),
          onTap: () => startSession(context, ref),
        ),
        LooseRow(
          leading: const _RowIcon(LineIcons.barbell),
          title: 'Alle oefeningen',
          trailing: const RowArrow(),
          onTap: () => context.push(Routes.exercises),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const DeloadBanner(
          margin: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            0,
          ),
        ),
        // A session that is running comes before any plan: there can only
        // be one, and it is the one you were in the middle of.
        Reveal(
          child: active == null && lead == null
              ? null
              : Swap(
                  shown: active != null,
                  child: active != null
                      ? _Lead(
                          label: 'Workout loopt',
                          title: active.workout.name,
                          action: 'Ga verder',
                          onPressed: () => context.push(Routes.workout),
                        )
                      : _Lead(
                          label: 'Vandaag gepland',
                          title: lead!.routine.name,
                          detail: [
                            Formatters.amount(
                              lead.exerciseCount,
                              'oefening',
                              'oefeningen',
                            ),
                            if (minutes > 0) '±$minutes min',
                          ].join(', '),
                          after: open.length > 1
                              ? 'Ook gepland: ${open.skip(1).map((r) => r.name).join(', ')}'
                              : null,
                          action: 'Start',
                          onTap: () => context.push(
                            Routes.routineDetail(lead.routine.id),
                          ),
                          onPressed: lead.exerciseCount == 0
                              ? null
                              : () => startSession(
                                  context,
                                  ref,
                                  routineId: lead.routine.id,
                                ),
                        ),
                ),
        ),
        rows,
      ],
    );
  }
}

class _RowIcon extends StatelessWidget {
  const _RowIcon(this.icon);

  final LineIcons icon;

  @override
  Widget build(BuildContext context) => LineIcon(
    icon,
    size: 22,
    color: Theme.of(context).colorScheme.onSurfaceVariant,
  );
}

/// What stands above the routines: a session to go back to, or the routine
/// your schedule has on today. The one large button of the page.
class _Lead extends StatelessWidget {
  const _Lead({
    required this.label,
    required this.title,
    required this.action,
    required this.onPressed,
    this.detail = '',
    this.after,
    this.onTap,
  });

  final String label;
  final String title;
  final String detail;
  final String? after;
  final String action;
  final VoidCallback? onPressed;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: muted),
        const SizedBox(height: 2),
        PageTitle(title),
        if (detail.isNotEmpty) Text(detail, style: muted),
        if (after case final after?) Text(after, style: muted),
      ],
    );

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          kPageInset,
          AppSpacing.lg,
          kPageInset,
          AppSpacing.lg,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final button = FilledButton.icon(
              onPressed: onPressed,
              icon: const Icon(Icons.play_arrow),
              label: Text(action),
            );
            // The name keeps room for a word: with large letters or a long
            // one the button goes under it.
            final beside =
                title.length <= 14 &&
                constraints.maxWidth >
                    MediaQuery.textScalerOf(context).scale(240);
            if (!beside) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  words,
                  const SizedBox(height: AppSpacing.md),
                  button,
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: words),
                const SizedBox(width: AppSpacing.md),
                button,
              ],
            );
          },
        ),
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
                  kPageInset,
                  AppSpacing.xs,
                  AppSpacing.md,
                  AppSpacing.xs,
                ),
                child: Row(
                  children: [
                    // The coach's folder looks like the coach everywhere
                    // else; what it means is under its menu.
                    if (folder.isCoach) ...[
                      Icon(
                        Icons.chat_bubble_outline,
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
                              folder.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontSize: 18,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          // Folded shut, the count is what is left to see.
                          if (!open)
                            Text(
                              '${routines.length}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: muted,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          if (!searching)
                            Icon(
                              open ? Icons.expand_less : Icons.expand_more,
                              size: 20,
                              color: muted,
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Map bewerken',
                      onPressed: () => _editFolder(context, ref),
                      icon: Icon(Icons.more_horiz, size: 22, color: muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Reveal(
          child: open && routines.isEmpty
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(
                    kPageInset,
                    0,
                    kPageInset,
                    AppSpacing.sm,
                  ),
                  child: Text(
                    folder.isCoach
                        ? 'Nog leeg. Vraag de coach om een routine, of zet er een '
                              'van jou in.'
                        : 'Deze map is nog leeg.',
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
                )
              : null,
        ),
        Reveal(
          child: open && routines.isNotEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: AppCard(
                    padding: EdgeInsets.zero,
                    child: RowList(
                      inset: 0,
                      children: [
                        for (final routine in routines)
                          _RoutineTile(
                            summary: routine,
                            inset: AppSpacing.lg,
                            matching: searching,
                          ),
                      ],
                    ),
                  ),
                )
              : null,
        ),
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
              leading: const Icon(Icons.chat_bubble_outline),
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
                label: 'Naam',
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

/// `Borst, schouders, triceps`: what a routine trains, at most three.
String routineMuscles(List<String> muscles) =>
    Formatters.capitalised(muscles.take(3).join(', ').toLowerCase());

/// When a routine is on: its days, today said as today, or without days when
/// it was last done. [now] is the training day it is.
String routineWhen(RoutineRow routine, DateTime now) {
  final days = WeekdaySet(routine.scheduledDays);
  if (days.isEmpty) {
    final last = routine.lastPerformedAt;
    if (last == null) return 'Nog niet gedaan';
    final at = DateTime.fromMillisecondsSinceEpoch(last);
    return Formatters.capitalised(
      Formatters.relativeDay(trainingDay(at), now: now),
    );
  }
  if (days.has(now.weekday)) return 'Vandaag';
  final names = days.weekdays;
  return Formatters.capitalised(
    names.length == 1
        ? Formatters.weekdayName(names.single)
        : names.map(Formatters.weekdayShort).join(' '),
  );
}

/// One routine: its colour, when it is on, how much is in it, and a button
/// that starts it without opening it first.
class _RoutineTile extends ConsumerWidget {
  const _RoutineTile({
    required this.summary,
    this.inset = kPageInset,
    this.matching = false,
  });

  final RoutineSummary summary;
  final double inset;

  /// Found by a search, which looks at the muscles too: so they are said.
  final bool matching;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final routine = summary.routine;
    final colour = AppColors.routineColor(routine.colorIndex);

    return Row(
      children: [
        Expanded(
          child: LooseRow(
            inset: inset,
            leading: colour == null
                ? null
                : ColourDot(colorIndex: routine.colorIndex, size: 10),
            title: routine.name,
            subtitle: [
              if (matching && summary.muscles.isNotEmpty)
                routineMuscles(summary.muscles)
              else
                routineWhen(routine, ref.watch(currentDayProvider)),
              Formatters.amount(
                summary.exerciseCount,
                'oefening',
                'oefeningen',
              ),
            ].join(', '),
            // Which ones are on the home screen; turning it on or off is on
            // the page of the routine.
            trailing: routine.isFavourite
                ? Icon(
                    Icons.star,
                    size: 18,
                    color: AppColors.recordOf(context),
                    semanticLabel: 'Favoriet',
                  )
                : null,
            onTap: () => context.push(Routes.routineDetail(routine.id)),
          ),
        ),
        IconButton(
          tooltip: '${routine.name} starten',
          onPressed: summary.exerciseCount == 0
              ? null
              : () => startSession(context, ref, routineId: routine.id),
          icon: const Icon(Icons.play_arrow),
          color: theme.colorScheme.onSurfaceVariant,
        ),
        SizedBox(width: inset - AppSpacing.md),
      ],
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

  showMessage(
    context,
    MessageKind.done,
    'Routine "${routine.name}" toegevoegd',
  );
  context.push(Routes.routineDetail(added));
}

/// Workouts, Schema's or Cardio: three words under the title, with a line under the
/// one that shows. Not a swipe: sideways already goes from one tab to the
/// next.
class _ShelfTabs extends StatelessWidget implements PreferredSizeWidget {
  const _ShelfTabs({required this.shelf, required this.onPick});

  final TrainShelf shelf;
  final ValueChanged<TrainShelf> onPick;

  /// Between two words; half of it belongs to each.
  static const double _gap = AppSpacing.xl;

  @override
  Size get preferredSize => const Size.fromHeight(AppSpacing.minTouch);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colours = theme.colorScheme;

    Widget tab(TrainShelf value, String label) {
      final selected = shelf == value;
      return Semantics(
        inMutuallyExclusiveGroup: true,
        selected: selected,
        button: true,
        child: InkWell(
          onTap: () => onPick(value),
          overlayColor: tabOverlay(colours.onSurface),
          splashFactory: NoSplash.splashFactory,
          // Beside the word counts too; the line stays as wide as the word.
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: _gap / 2),
            child: AnimatedContainer(
              duration: AppMotion.of(context, AppMotion.move),
              height: AppSpacing.minTouch,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    width: 2,
                    color: selected ? colours.onSurface : Colors.transparent,
                  ),
                ),
              ),
              child: DefaultTextStyle.merge(
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected
                      ? colours.onSurface
                      : colours.onSurfaceVariant,
                ),
                child: TabWord(label, reach: _gap / 2),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: kPageInset - _gap / 2),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colours.outline)),
      ),
      child: TabPress(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.bottomStart,
          child: Row(
            children: [
              tab(TrainShelf.workouts, 'Workouts'),
              tab(TrainShelf.plans, "Schema's"),
              TourSpot(
                id: 'trainen-cardio',
                radius: AppSpacing.md,
                child: tab(TrainShelf.cardio, 'Cardio'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
