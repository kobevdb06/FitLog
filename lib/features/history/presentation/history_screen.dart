import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/calendar.dart';
import '../../../core/calc/schedule.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/colour_picker.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/messages.dart';
import '../../../core/widgets/month_calendar.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/search_field.dart';
import '../../../core/widgets/settled.dart';
import '../../../core/widgets/week_navigator.dart';
import '../../../routing/routes.dart';
import '../../deload/presentation/deload_widgets.dart';
import '../../workout/presentation/workout_providers.dart';
import '../../cardio/domain/cardio_text.dart';
import '../../cardio/presentation/cardio_icons.dart';
import '../../cardio/presentation/cardio_providers.dart';
import 'history_providers.dart';
import 'past_workout_screen.dart';
import '../../../core/widgets/appear.dart';
import '../../../core/theme/app_motion.dart';

/// How many sessions the history reads at a time. It read every one ever,
/// and again for every set ticked off (DECISIONS 286).
const int kHistoryPage = 50;

/// A row of the list: a workout, or a session on a machine.
typedef _Entry = ({int at, WorkoutSummary? workout, CardioDetail? cardio});

/// Everything you have logged: a month calendar on top, the sessions below,
/// a card per week.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

/// The training day of a session begun at [millis]: half past midnight is
/// still the evening before, as on Start (DECISIONS 368).
DateTime _dayOf(int millis) =>
    trainingDay(DateTime.fromMillisecondsSinceEpoch(millis));

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  /// How many sessions the list holds now.
  int _shown = kHistoryPage;

  late DateTime _month = () {
    final today = trainingDay(DateTime.now());
    return DateTime(today.year, today.month);
  }();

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

  /// Whether a session begun at [millis] belongs to training day [day].
  bool _isOn(DateTime day, int millis) => _dayOf(millis) == day;

  /// The days trained on, each in the colour of the session, so you can tell
  /// a leg day from a push day without opening anything. Two sessions in one
  /// day: the first with a colour wins, rather than one that belongs to
  /// neither.
  Map<int, Color?> _trained(
    List<WorkoutRow> workouts,
    List<CardioDetail> cardio,
  ) {
    final marks = <int, Color?>{
      for (final s in cardio)
        if (_dayOf(s.row.startedAt) case final day
            when day.year == _month.year && day.month == _month.month)
          day.day: null,
    };
    for (final w in workouts) {
      final day = _dayOf(w.startedAt).day;
      marks[day] ??= AppColors.routineColor(w.colorIndex);
    }
    return marks;
  }

  @override
  Widget build(BuildContext context) {
    final pending = ref.watch(pendingWorkoutDeletionsProvider);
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
          ? Settled<({int count, DateTime? day})>(
              wanted: (count: _shown, day: _day),
              needs: (ref, asked) => [ref.watch(_history(asked))],
              builder: (context, ref, asked) => _overview(
                ref.watch(_history(asked)),
                pending,
                formatters,
                shown: asked.count,
                day: asked.day,
              ),
            )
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

  /// A page at a time, one more to know whether there are older ones; a day
  /// picked in the calendar reads all of it (DECISIONS 286).
  WorkoutHistoryProvider _history(({int count, DateTime? day}) asked) =>
      workoutHistoryProvider(limit: asked.day == null ? asked.count + 1 : null);

  /// The calendar with the sessions under it: [shown] of them, or those of
  /// [day].
  Widget _overview(
    AsyncValue<List<WorkoutSummary>> history,
    Set<String> pending,
    Formatters formatters, {
    required int shown,
    required DateTime? day,
  }) => Arriving(
    child: history.when(
      loading: () => const PageLoading(),
      error: (error, _) => ErrorState(
        error: error,
        onRetry: () => ref.invalidate(workoutHistoryProvider),
      ),
      data: (all) {
        // A workout inside its undo window is hidden, not gone.
        final older = day == null && all.length > shown;
        final workouts = all
            .take(day == null ? shown : all.length)
            .where((w) => !pending.contains(w.workout.id))
            .toList();

        final cardio = ref.watch(finishedCardioProvider).value ?? const [];
        final entries = <_Entry>[
          for (final w in workouts)
            (at: w.workout.startedAt, workout: w, cardio: null),
          for (final s in cardio)
            // Older than the page goes, it waits for the next one.
            if (!older || s.row.startedAt >= workouts.last.workout.startedAt)
              (at: s.row.startedAt, workout: null, cardio: s),
        ]..sort((a, b) => b.at.compareTo(a.at));

        if (entries.isEmpty) {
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

        return ListView(
          // Clear of the system's bar at the bottom: a list given its own
          // padding no longer adds it (DECISIONS 293).
          padding: EdgeInsets.only(
            bottom: 32 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            SmoothHeight(
              child: Settled<DateTime>(
                wanted: _month,
                needs: (ref, month) => [
                  ref.watch(workoutsInMonthProvider(month.year, month.month)),
                ],
                builder: (context, ref, month) => MonthCalendar(
                  month: month,
                  today: trainingDay(DateTime.now()),
                  marks: _trained(
                    ref
                            .watch(
                              workoutsInMonthProvider(month.year, month.month),
                            )
                            .value ??
                        const [],
                    cardio,
                  ),
                  markLabel: 'getraind',
                  selected: _day,
                  onSelect: (day) =>
                      setState(() => _day = _day == day ? null : day),
                  onPrevious: () =>
                      _goToMonth(DateTime(_month.year, _month.month - 1)),
                  onNext: () =>
                      _goToMonth(DateTime(_month.year, _month.month + 1)),
                ),
              ),
            ),
            if (day != null)
              ..._group(
                Formatters.relativeDay(day, now: trainingDay(DateTime.now())),
                [
                  for (final e in entries)
                    if (_isOn(day, e.at)) e,
                ],
                formatters,
                action: TextButton(
                  onPressed: () => setState(() => _day = null),
                  child: const Text('Alles'),
                ),
              )
            else
              for (final (start, week) in _perWeek(entries))
                ..._group(
                  _weekName(start),
                  week,
                  formatters,
                  // The oldest week of a page may go on below it.
                  counted: !older || week.last != entries.last,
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
    ),
  );

  /// The sessions, newest first, a list per week.
  List<(DateTime, List<_Entry>)> _perWeek(List<_Entry> all) {
    final weeks = <(DateTime, List<_Entry>)>[];
    for (final summary in all) {
      final start = weekStartOf(_dayOf(summary.at));
      if (weeks.isEmpty || weeks.last.$1 != start) weeks.add((start, []));
      weeks.last.$2.add(summary);
    }
    return weeks;
  }

  String _weekName(DateTime start) =>
      switch (calendarDays(start, weekStartOf(trainingDay(DateTime.now()))) ~/
      7) {
        0 => 'Deze week',
        1 => 'Vorige week',
        _ => weekWords(start),
      };

  /// A heading and the card with its sessions.
  List<Widget> _group(
    String title,
    List<_Entry> sessions,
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
          for (final entry in sessions)
            if (entry.workout case final summary?)
              _WorkoutTile(
                key: ValueKey(summary.workout.id),
                summary: summary,
                formatters: formatters,
              )
            else
              _CardioTile(
                key: ValueKey(entry.cardio!.id),
                session: entry.cardio!,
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
    return Arriving(
      child: ref
          .watch(historySearchProvider(query))
          .when(
            loading: () => const PageLoading(),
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
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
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
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusLg,
                        ),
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
          ),
    );
  }
}

/// `Vandaag`, `Dinsdag` in the week that runs, `Za 12 dec` before that.
String _dayWords(DateTime at) {
  final now = trainingDay(DateTime.now());
  if (calendarDays(at, now) == 0) return 'Vandaag';
  if (!at.isBefore(weekStartOf(now)) && at.isBefore(now)) {
    return Formatters.capitalised(Formatters.weekday(at));
  }
  return Formatters.dayInList(at);
}

/// A session on a machine: what you do with it is on its own page.
class _CardioTile extends StatelessWidget {
  const _CardioTile({super.key, required this.session});

  final CardioDetail session;

  @override
  Widget build(BuildContext context) => LooseRow(
    inset: AppSpacing.lg,
    // As wide as the dot of a workout, so the names stand under each other.
    leading: SizedBox(
      width: 10,
      height: 20,
      child: OverflowBox(
        maxWidth: 20,
        maxHeight: 20,
        child: MachineIcon(session.machine.kind, size: 20),
      ),
    ),
    title: session.machine.name,
    subtitle: [
      _dayWords(_dayOf(session.row.startedAt)),
      cardioInShort(session),
    ].join(', '),
    onTap: () => context.push(Routes.cardioDetail(session.id)),
  );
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
                        _dayWords(_dayOf(workout.startedAt)),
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
              popUpAnimationStyle: AppMotion.popup,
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
    showMessage(
      context,
      MessageKind.info,
      'Er loopt al een sessie. Rond die eerst af.',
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

  showUndo(
    ScaffoldMessenger.of(context),
    '${workout.name} verwijderd',
    onUndo: () => notifier.undo(workout.id),
    onlyFor: PendingWorkoutDeletions.grace,
  );
}
