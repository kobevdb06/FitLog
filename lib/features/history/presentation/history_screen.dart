import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/colour_picker.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../routing/routes.dart';
import '../../deload/presentation/deload_widgets.dart';
import '../../workout/presentation/workout_providers.dart';
import 'history_providers.dart';
import 'past_workout_screen.dart';

/// Everything you have logged: a month calendar on top, the sessions below.
/// How many sessions the history reads at a time. It read every one ever,
/// and again for every set ticked off (DECISIONS 286).
const int kHistoryPage = 50;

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
      appBar: AppBar(
        title: const Text('Geschiedenis'),
        actions: [
          IconButton(
            tooltip: _searching ? 'Zoeken sluiten' : 'Training zoeken',
            onPressed: _toggleSearch,
            icon: Icon(_searching ? Icons.search_off : Icons.search),
          ),
          IconButton(
            tooltip: 'Training toevoegen',
            onPressed: _addWorkout,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_searching)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: TextField(
                controller: _search,
                autofocus: true,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'Training, oefening of notitie',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
          Expanded(
            child: query.isEmpty
                ? _overview(history, pending, monthWorkouts, formatters)
                : _SearchResults(query: query, formatters: formatters),
          ),
        ],
      ),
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
          SectionHeader(
            _day == null ? 'Sessies' : Formatters.relativeDay(_day!),
            action: _day == null
                ? null
                : TextButton(
                    onPressed: () => setState(() => _day = null),
                    child: const Text('Alles'),
                  ),
          ),
          for (final summary
              in day == null
                  ? workouts
                  : workouts
                        .where((w) => _isOn(day, w.workout.startedAt))
                        .toList())
            _WorkoutTile(
              key: ValueKey(summary.workout.id),
              summary: summary,
              formatters: formatters,
            ),
          if (older)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Center(
                child: TextButton(
                  onPressed: () => setState(() => _shown += kHistoryPage),
                  child: const Text('Oudere sessies tonen'),
                ),
              ),
            ),
        ],
      );
    },
  );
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
            return ListView.builder(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.only(
                bottom: 32 + MediaQuery.paddingOf(context).bottom,
              ),
              itemCount: hits.length,
              itemBuilder: (context, index) => _WorkoutTile(
                key: ValueKey(hits[index].summary.workout.id),
                summary: hits[index].summary,
                formatters: formatters,
                found: hits[index].reasons.join(', '),
              ),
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

    // Volume per day, so a heavy day shows up darker than a light one, and
    // the colour of the session that ran that day, so you can tell a leg day
    // from a push day without opening anything.
    final byDay = <int, double>{};
    final colourByDay = <int, Color>{};
    for (final w in workouts) {
      final day = DateTime.fromMillisecondsSinceEpoch(w.startedAt).day;
      byDay.update(
        day,
        (v) => v + w.totalVolumeKg,
        ifAbsent: () => w.totalVolumeKg,
      );
      // Two sessions in one day and different colours: the first one wins,
      // rather than a colour that belongs to neither.
      final colour = AppColors.routineColor(w.colorIndex);
      if (colour != null) colourByDay.putIfAbsent(day, () => colour);
    }
    final maxVolume = byDay.values.isEmpty
        ? 0.0
        : byDay.values.reduce((a, b) => a > b ? a : b);

    final firstWeekday = DateTime(month.year, month.month).weekday;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final today = DateTime.now();

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        0,
      ),
      child: AppCard(
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Vorige maand',
                  onPressed: onPrevious,
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    Formatters.monthYear(month),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                IconButton(
                  tooltip: 'Volgende maand',
                  onPressed: onNext,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                for (final label in const ['M', 'D', 'W', 'D', 'V', 'Z', 'Z'])
                  Expanded(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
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
                mainAxisSpacing: 2,
                crossAxisSpacing: 2,
                mainAxisExtent: 48,
              ),
              itemBuilder: (context, index) {
                if (index < firstWeekday - 1) return const SizedBox.shrink();
                final day = index - firstWeekday + 2;
                final volume = byDay[day];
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
                final cell = Container(
                  decoration: BoxDecoration(
                    color: volume == null
                        ? Colors.transparent
                        : (colourByDay[day] ?? AppColors.accentFill).withValues(
                            alpha: maxVolume <= 0
                                ? 0.3
                                : (0.25 + 0.55 * (volume / maxVolume)).clamp(
                                    0.25,
                                    0.8,
                                  ),
                          ),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    border: isSelected
                        ? Border.all(
                            color: theme.colorScheme.onSurface,
                            width: 2,
                          )
                        : isToday
                        ? Border.all(
                            color: AppColors.accentOf(context),
                            width: 1.5,
                          )
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '$day',
                    style: theme.textTheme.bodySmall?.copyWith(
                      // White on a light tint was 1.3:1 to 3.2:1 in light
                      // mode (DECISIONS 305).
                      color: volume == null
                          ? theme.colorScheme.onSurfaceVariant
                          : theme.brightness == Brightness.light
                          ? theme.colorScheme.onSurface
                          : Colors.white,
                      fontWeight: volume == null
                          ? FontWeight.w400
                          : FontWeight.w600,
                    ),
                  ),
                );

                final said = '$day ${Formatters.monthYear(month)}';
                if (volume == null) {
                  return Semantics(label: said, child: cell);
                }
                return Semantics(
                  label: '$said, getraind',
                  button: true,
                  selected: isSelected,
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

  /// The year only when it is not this one.
  String _day(DateTime at) => at.year == DateTime.now().year
      ? Formatters.weekdayDayMonthShort(at)
      : Formatters.date(at);

  Widget _tile(BuildContext context, WidgetRef ref) {
    final workout = summary.workout;
    return ListTile(
      onTap: () => context.push(Routes.workoutDetail(workout.id)),
      title: Row(
        children: [
          Expanded(child: Text(workout.name)),
          if (workout.isDeload) ...[
            DeloadTag(light: workout.isLight),
            const SizedBox(width: 6),
          ],
          if (summary.prCount > 0)
            PrBadge(label: '${summary.prCount}', compact: true),
        ],
      ),
      leading: ColourDot(colorIndex: workout.colorIndex, size: 10),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              _day(DateTime.fromMillisecondsSinceEpoch(workout.startedAt)),
              Formatters.durationWords(workout.durationSeconds),
              Formatters.amount(workout.totalSets, 'set', 'sets'),
            ].join(', '),
          ),
          if (found.isNotEmpty)
            Text(
              found,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: AppColors.accentOf(context)),
            ),
        ],
      ),
      trailing: PopupMenuButton<String>(
        icon: const Icon(Icons.more_vert),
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
          menuItem(value: 'repeat', icon: Icons.replay, label: 'Opnieuw doen'),
          menuLine(context),
          menuItem(
            value: 'delete',
            icon: Icons.delete_outline,
            label: 'Verwijderen',
            destructive: true,
          ),
        ],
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
