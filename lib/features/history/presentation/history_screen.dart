import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/calendar.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/colour_picker.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/search_field.dart';
import '../../../core/widgets/week_navigator.dart';
import '../../../routing/routes.dart';
import '../../deload/presentation/deload_widgets.dart';
import '../../workout/presentation/workout_providers.dart';
import 'history_providers.dart';
import 'past_workout_screen.dart';

/// How many sessions the history reads at a time. It read every one ever,
/// and again for every set ticked off (DECISIONS 286).
const int kHistoryPage = 50;

/// Everything you have logged: a month calendar on top, the sessions below,
/// a card per week.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  /// How many sessions the list holds now.
  int _shown = kHistoryPage;

  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  /// The day the calendar is filtered to, or null for the whole history.
  DateTime? _day;

  final _search = TextEditingController();
  bool _searching = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _toggleSearch() => setState(() {
    _searching = !_searching;
    _search.clear();
  });

  void _goToMonth(DateTime month) {
    setState(() {
      _month = month;
      // A day in a month you are no longer looking at would filter the list to
      // something the calendar cannot show you.
      _day = null;
    });
  }

  /// A session you forgot to log, from a routine or from nothing.
  Future<void> _addWorkout() async {
    final routines = await ref
        .read(databaseProvider)
        .routinesDao
        .routinesToLog();
    if (!mounted) return;
    final from = await pickRoutineToLog(context, routines);
    if (from == null || !mounted) return;
    await context.push(Routes.workoutAdd(routineId: from.routineId));
  }

  bool _isOn(DateTime day, int millis) {
    final at = DateTime.fromMillisecondsSinceEpoch(millis);
    return at.year == day.year && at.month == day.month && at.day == day.day;
  }

  @override
  Widget build(BuildContext context) {
    // A page at a time, one more to know whether there are older ones; a
    // day picked in the calendar reads all of it (DECISIONS 286).
    final history = ref.watch(
      workoutHistoryProvider(limit: _day == null ? _shown + 1 : null),
    );
    final pending = ref.watch(pendingWorkoutDeletionsProvider);
    final monthWorkouts =
        ref.watch(workoutsInMonthProvider(_month.year, _month.month)).value ??
        const [];
    final formatters = ref.watch(formattersProvider);
    final query = _searching ? _search.text.trim() : '';

    final scaffold = Scaffold(
      appBar: _searching
          ? AppBar(
              leading: IconButton(
                tooltip: 'Zoeken sluiten',
                onPressed: _toggleSearch,
                icon: const BackButtonIcon(),
              ),
              titleSpacing: 0,
              title: Padding(
                padding: const EdgeInsets.only(right: AppSpacing.md),
                child: SearchField(
                  controller: _search,
                  autofocus: true,
                  hint: 'Training, oefening of notitie',
                  onChanged: (_) => setState(() {}),
                ),
              ),
            )
          : AppBar(
              title: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Geschiedenis'),
              ),
              actions: [
                IconButton(
                  tooltip: 'Training zoeken',
                  onPressed: _toggleSearch,
                  icon: const Icon(Icons.search),
                ),
                IconButton(
                  tooltip: 'Training toevoegen',
                  onPressed: _addWorkout,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
      body: query.isEmpty
          ? _overview(history, pending, monthWorkouts, formatters)
          : _SearchResults(query: query, formatters: formatters),
    );

    return PopScope(
      // Back closes the search first, and brings the calendar back.
      canPop: !_searching,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _toggleSearch();
      },
      child: scaffold,
    );
  }

  /// The calendar with the sessions under it.
  Widget _overview(
    AsyncValue<List<WorkoutSummary>> history,
    Set<String> pending,
    List<WorkoutRow> monthWorkouts,
    Formatters formatters,
  ) => history.when(
    loading: () => const Center(child: CircularProgressIndicator()),
    error: (error, _) => ErrorState(
      error: error,
      onRetry: () => ref.invalidate(workoutHistoryProvider),
    ),
    data: (all) {
      // A workout inside its undo window is hidden, not gone.
      final older = _day == null && all.length > _shown;
      final workouts = all
          .take(_day == null ? _shown : all.length)
          .where((w) => !pending.contains(w.workout.id))
          .toList();

      if (workouts.isEmpty) {
        return EmptyState(
          icon: Icons.history,
          title: 'Nog geen workouts',
          message:
              'Zodra je een sessie afrondt, verschijnt ze hier. Een '
              'eerdere voeg je toe met de + bovenaan.',
          actionLabel: 'Naar routines',
          onAction: () => context.go(Routes.train),
        );
      }

      final day = _day;

      return ListView(
        // Clear of the system's bar at the bottom: a list given its own
        // padding no longer adds it (DECISIONS 293).
        padding: EdgeInsets.only(
          bottom: 32 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          _MonthCalendar(
            month: _month,
            workouts: monthWorkouts,
            selected: _day,
            onSelect: (day) => setState(
              () => _day =
                  _day != null && _isOn(_day!, day.millisecondsSinceEpoch)
                  ? null
                  : day,
            ),
            onPrevious: () =>
                _goToMonth(DateTime(_month.year, _month.month - 1)),
            onNext: () => _goToMonth(DateTime(_month.year, _month.month + 1)),
          ),
          if (day != null)
            ..._group(
              Formatters.relativeDay(day),
              [
                for (final w in workouts)
                  if (_isOn(day, w.workout.startedAt)) w,
              ],
              formatters,
              action: TextButton(
                onPressed: () => setState(() => _day = null),
                child: const Text('Alles'),
              ),
            )
          else
            for (final (start, week) in _perWeek(workouts))
              ..._group(
                _weekName(start),
                week,
                formatters,
                // The oldest week of a page may go on below it.
                counted: !older || week.last != workouts.last,
              ),
          if (older)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.md,
                0,
              ),
              child: OutlinedButton(
                onPressed: () => setState(() => _shown += kHistoryPage),
                child: const Text('Oudere trainingen tonen'),
              ),
            ),
        ],
      );
    },
  );

  /// The sessions, newest first, a list per week.
  List<(DateTime, List<WorkoutSummary>)> _perWeek(List<WorkoutSummary> all) {
    final weeks = <(DateTime, List<WorkoutSummary>)>[];
    for (final summary in all) {
      final start = weekStartOf(
        DateTime.fromMillisecondsSinceEpoch(summary.workout.startedAt),
      );
      if (weeks.isEmpty || weeks.last.$1 != start) weeks.add((start, []));
      weeks.last.$2.add(summary);
    }
    return weeks;
  }

  String _weekName(DateTime start) =>
      switch (calendarDays(start, weekStartOf(DateTime.now())) ~/ 7) {
        0 => 'Deze week',
        1 => 'Vorige week',
        _ => weekWords(start),
      };

  /// A heading and the card with its sessions.
  List<Widget> _group(
    String title,
    List<WorkoutSummary> sessions,
    Formatters formatters, {
    Widget? action,
    bool counted = true,
  }) => [
    SectionHeader(
      title,
      note: action != null || !counted
          ? null
          : Formatters.amount(sessions.length, 'training', 'trainingen'),
      action: action,
    ),
    if (sessions.isNotEmpty)
      CardRows(
        children: [
          for (final summary in sessions)
            _WorkoutTile(
              key: ValueKey(summary.workout.id),
              summary: summary,
              formatters: formatters,
            ),
        ],
      ),
  ];
}

/// What was found, newest first, in the place of the calendar.
class _SearchResults extends ConsumerWidget {
  const _SearchResults({required this.query, required this.formatters});

  final String query;
  final Formatters formatters;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(pendingWorkoutDeletionsProvider);
    return ref
        .watch(historySearchProvider(query))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => ErrorState(
            error: error,
            onRetry: () {
              ref.invalidate(workoutHistoryProvider);
              ref.invalidate(loggedExerciseTextsProvider);
            },
          ),
          data: (found) {
            final hits = [
              for (final hit in found)
                if (!pending.contains(hit.summary.workout.id)) hit,
            ];
            if (hits.isEmpty) {
              return SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Center(
                  child: Text(
                    'Niets gevonden voor "$query".',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              );
            }
            final theme = Theme.of(context);
            // Built as you scroll: a common word finds hundreds of them.
            return CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverToBoxAdapter(
                  child: SectionHeader(
                    'Gevonden',
                    note: Formatters.amount(
                      hits.length,
                      'training',
                      'trainingen',
                    ),
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.xl,
                      AppSpacing.md,
                      AppSpacing.xl,
                      AppSpacing.sm,
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    0,
                    AppSpacing.md,
                    AppSpacing.xxl + MediaQuery.paddingOf(context).bottom,
                  ),
                  sliver: DecoratedSliver(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                      boxShadow: AppColors.cardShadowOf(context),
                    ),
                    sliver: SliverList.separated(
                      itemCount: hits.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) => Material(
                        type: MaterialType.transparency,
                        child: _WorkoutTile(
                          key: ValueKey(hits[index].summary.workout.id),
                          summary: hits[index].summary,
                          formatters: formatters,
                          found: hits[index].reasons.join(', '),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
  }
}

class _MonthCalendar extends StatelessWidget {
  const _MonthCalendar({
    required this.month,
    required this.workouts,
    required this.selected,
    required this.onSelect,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime month;
  final List<WorkoutRow> workouts;

  /// The day the list below is filtered to, or null for all of it.
  final DateTime? selected;

  final ValueChanged<DateTime> onSelect;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // The colour of the session that ran that day, so you can tell a leg day
    // from a push day without opening anything.
    final trained = <int>{};
    final colourByDay = <int, Color>{};
    for (final w in workouts) {
      final day = DateTime.fromMillisecondsSinceEpoch(w.startedAt).day;
      trained.add(day);
      // Two sessions in one day and different colours: the first one wins,
      // rather than a colour that belongs to neither.
      final colour = AppColors.routineColor(w.colorIndex);
      if (colour != null) colourByDay.putIfAbsent(day, () => colour);
    }

    final firstWeekday = DateTime(month.year, month.month).weekday;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final today = DateTime.now();

    return Column(
      children: [
        PeriodHeader(
          title: Formatters.monthYear(month),
          previous: 'Vorige maand',
          next: 'Volgende maand',
          onPrevious: onPrevious,
          onNext: onNext,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Column(
            children: [
              Row(
                children: [
                  for (var day = 1; day <= 7; day++)
                    Expanded(
                      child: Text(
                        Formatters.weekdayShort(day),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: firstWeekday - 1 + daysInMonth,
                // Days 48 high: square they were 41 on a narrow phone, under
                // what a finger needs (DECISIONS 292).
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisExtent: 48,
                ),
                itemBuilder: (context, index) {
                  if (index < firstWeekday - 1) return const SizedBox.shrink();
                  final day = index - firstWeekday + 2;
                  final done = trained.contains(day);
                  final isToday =
                      today.year == month.year &&
                      today.month == month.month &&
                      today.day == day;
                  final isSelected =
                      selected != null &&
                      selected!.year == month.year &&
                      selected!.month == month.month &&
                      selected!.day == day;

                  // Only a day that has something to show responds. A tap that
                  // empties the list below is worse than a tap that does
                  // nothing.
                  final cell = Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: done
                              ? AppColors.dayTintOf(
                                  context,
                                  colourByDay[day] ?? AppColors.accentFill,
                                )
                              : null,
                          border: isSelected
                              ? Border.all(
                                  color: theme.colorScheme.onSurface,
                                  width: 2,
                                )
                              : null,
                        ),
                        // As large as it is set, but never wider than its day.
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.xs),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '$day',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: done
                                    ? theme.colorScheme.onSurface
                                    : theme.colorScheme.onSurfaceVariant,
                                fontWeight: done
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (isToday)
                        Positioned(
                          bottom: 0,
                          child: Container(
                            width: 16,
                            height: 3,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.onSurface,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                    ],
                  );

                  final said =
                      '$day ${Formatters.monthYear(month)}'
                      '${isToday ? ', vandaag' : ''}';
                  if (!done) {
                    return Semantics(
                      label: said,
                      excludeSemantics: true,
                      child: cell,
                    );
                  }
                  return Semantics(
                    label: '$said, getraind',
                    button: true,
                    selected: isSelected,
                    excludeSemantics: true,
                    onTap: () =>
                        onSelect(DateTime(month.year, month.month, day)),
                    child: GestureDetector(
                      onTap: () =>
                          onSelect(DateTime(month.year, month.month, day)),
                      behavior: HitTestBehavior.opaque,
                      child: cell,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _WorkoutTile extends ConsumerWidget {
  const _WorkoutTile({
    super.key,
    required this.summary,
    required this.formatters,
    this.found = '',
  });

  final WorkoutSummary summary;
  final Formatters formatters;

  /// Which exercise or note a search found in it.
  final String found;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Dismissible(
      key: ValueKey('dismiss-${summary.workout.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppSpacing.lg),
        color: AppColors.danger.withValues(alpha: 0.20),
        child: Icon(Icons.delete_outline, color: AppColors.dangerOf(context)),
      ),
      confirmDismiss: (_) => confirmWorkoutDeletion(context),
      onDismissed: (_) => deleteWorkoutWithUndo(context, ref, summary.workout),
      child: _tile(context, ref),
    );
  }

  /// `Vandaag`, `Dinsdag` in the week that runs, `Za 12 dec` before that.
  String _day(DateTime at) {
    final now = DateTime.now();
    if (calendarDays(at, now) == 0) return 'Vandaag';
    if (!at.isBefore(weekStartOf(now)) && at.isBefore(now)) {
      return Formatters.capitalised(Formatters.weekday(at));
    }
    return Formatters.dayInList(at);
  }

  Widget _tile(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final workout = summary.workout;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return InkWell(
      onTap: () => context.push(Routes.workoutDetail(workout.id)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          0,
          AppSpacing.sm,
        ),
        child: Row(
          children: [
            ColourDot(colorIndex: workout.colorIndex, size: 10),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: AppSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(workout.name, style: theme.textTheme.bodyLarge),
                      if (workout.isDeload) DeloadTag(light: workout.isLight),
                    ],
                  ),
                  Text(
                    [
                      for (final part in [
                        _day(
                          DateTime.fromMillisecondsSinceEpoch(
                            workout.startedAt,
                          ),
                        ),
                        Formatters.durationWords(workout.durationSeconds),
                        Formatters.amount(workout.totalSets, 'set', 'sets'),
                      ])
                        Formatters.unbroken(part),
                    ].join(', '),
                    style: muted,
                  ),
                  if (found.isNotEmpty)
                    Text(
                      found,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.accentOf(context),
                      ),
                    ),
                ],
              ),
            ),
            if (summary.prCount > 0) ...[
              const SizedBox(width: AppSpacing.sm),
              Text(
                Formatters.amount(summary.prCount, 'record', 'records'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.successOf(context),
                ),
              ),
            ],
            PopupMenuButton<String>(
              icon: Icon(
                Icons.more_vert,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              onSelected: (value) async {
                if (value == 'repeat') {
                  await repeatWorkout(context, ref, workout.id);
                  return;
                }
                if (value != 'delete') return;
                if (!await confirmWorkoutDeletion(context)) return;
                if (context.mounted) {
                  deleteWorkoutWithUndo(context, ref, workout);
                }
              },
              // The same menu as on the workout itself, icons and all.
              itemBuilder: (context) => [
                menuItem(
                  value: 'repeat',
                  icon: Icons.replay,
                  label: 'Opnieuw doen',
                ),
                menuLine(context),
                menuItem(
                  value: 'delete',
                  icon: Icons.delete_outline,
                  label: 'Verwijderen',
                  destructive: true,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Starts the same session again and opens it.
///
/// Refuses while another workout is running rather than quietly starting a
/// second one: the app has exactly one running session by design.
Future<void> repeatWorkout(
  BuildContext context,
  WidgetRef ref,
  String workoutId,
) async {
  try {
    await ref.read(workoutControllerProvider).repeat(workoutId);
    if (!context.mounted) return;
    context.push(Routes.workout);
  } on StateError {
    if (!context.mounted) return;
    showSnack(
      context,
      'Er loopt al een workout. Rond die eerst af.',
      isError: true,
    );
  }
}

Future<bool> confirmWorkoutDeletion(BuildContext context) => confirm(
  context,
  title: 'Workout verwijderen?',
  message:
      'De sessie verdwijnt uit je geschiedenis en je records worden opnieuw '
      'berekend. Je kunt dit nog vijf seconden ongedaan maken.',
  confirmLabel: 'Verwijderen',
  destructive: true,
);

/// Hides the workout, tells the user, and only really deletes it once the undo
/// window has passed.
void deleteWorkoutWithUndo(
  BuildContext context,
  WidgetRef ref,
  WorkoutRow workout,
) {
  final notifier = ref.read(pendingWorkoutDeletionsProvider.notifier);
  notifier.schedule(workout.id);

  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('"${workout.name}" verwijderd'),
        duration: PendingWorkoutDeletions.grace,
        action: SnackBarAction(
          label: 'Ongedaan maken',
          onPressed: () => notifier.undo(workout.id),
        ),
      ),
    );
}
