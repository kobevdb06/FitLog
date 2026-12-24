/// What the Start tab offers, and the pieces it is assembled from.
library;

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/schedule.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/util/home_widgets.dart';
import '../../exercises/presentation/exercise_providers.dart';
import '../../history/presentation/history_providers.dart';
import '../../plans/presentation/plan_providers.dart';
import '../../routines/presentation/routine_providers.dart';
import '../../deload/presentation/deload_providers.dart';
import '../../supplements/presentation/supplement_providers.dart';
import '../../workout/presentation/workout_providers.dart';
import '../data/today_widget_sync.dart';
import '../domain/today_plan.dart';

part 'today_providers.g.dart';

/// The week you are in, seven days from Monday: where you trained and what
/// is still planned. A day that starts at four, like everywhere else.
class StartDay {
  const StartDay({
    required this.date,
    required this.isToday,
    this.workouts = const [],
    this.planned = const [],
  });

  final DateTime date;
  final bool isToday;

  /// Finished on this day, the first one first.
  final List<WorkoutRow> workouts;

  /// Planned on this day and still to come.
  final List<RoutineRow> planned;

  bool get trained => workouts.isNotEmpty;
}

@riverpod
List<StartDay> startWeek(Ref ref) {
  final today = ref.watch(currentDayProvider);
  final monday = DateTime(
    today.year,
    today.month,
    today.day - (today.weekday - DateTime.monday),
  );
  final workouts = ref.watch(weekWorkoutsProvider(monday)).value ?? const [];
  final planned = {
    for (final routine
        in ref.watch(scheduledRoutinesProvider).value ?? const <RoutineRow>[])
      routine.id: routine,
    for (final session
        in ref.watch(planTodayProvider)?.sessions ?? const <RoutineRow>[])
      session.id: session,
  };
  return [
    for (var i = 0; i < DateTime.daysPerWeek; i++)
      () {
        final date = DateTime(monday.year, monday.month, monday.day + i);
        return StartDay(
          date: date,
          isToday: date == today,
          workouts: [
            for (final workout in workouts)
              if (trainingDay(
                    DateTime.fromMillisecondsSinceEpoch(workout.startedAt),
                  ) ==
                  date)
                workout,
          ],
          planned: [
            if (!date.isBefore(today))
              for (final routine in planned.values)
                if (WeekdaySet(routine.scheduledDays).has(date.weekday))
                  routine,
          ],
        );
      }(),
  ];
}

/// The finished workouts of the seven training days from [monday].
@riverpod
Stream<List<WorkoutRow>> weekWorkouts(Ref ref, DateTime monday) => ref
    .watch(databaseProvider)
    .workoutsDao
    .watchWorkoutsBetween(
      DateTime(monday.year, monday.month, monday.day, kDayStartHour),
      DateTime(monday.year, monday.month, monday.day + 7, kDayStartHour),
    );

/// The exercise a session is about, and how it went lately: the line on
/// Start under what today is.
class TodayLift {
  const TodayLift({
    required this.exercise,
    required this.points,
    required this.lastBestKg,
  });

  final ExerciseRow exercise;

  /// Your estimated maximum, one point a session. At least two.
  final List<ChartPoint> points;

  /// The heaviest set of the last session.
  final double? lastBestKg;
}

/// How many sessions the line on Start goes back.
const int kTodayLiftSessions = 13;

/// The first exercise of the routine that has a line to show. Read again
/// after every workout.
@riverpod
Future<TodayLift?> todayLift(Ref ref, String routineId) async {
  ref.watch(finishedWorkoutDatesProvider);
  final detail = await ref.watch(routineDetailProvider(routineId).future);
  if (detail == null) return null;
  final dao = ref.watch(databaseProvider).workoutsDao;
  for (final planned in detail.exercises) {
    final category = ExerciseCategory.fromWire(planned.exercise.category);
    if (!category.hasWeight || !category.hasReps) continue;
    final sessions = await dao.exerciseSessions(
      planned.exercise.id,
      limit: kTodayLiftSessions,
    );
    final points = buildExerciseSeries(
      sessions: sessions,
      metric: ExerciseMetric.oneRm,
      range: ChartRange.all,
    );
    if (points.length < 2) continue;
    return TodayLift(
      exercise: planned.exercise,
      points: points,
      lastBestKg: buildExerciseSeries(
        sessions: sessions,
        metric: ExerciseMetric.bestSet,
        range: ChartRange.all,
      ).lastOrNull?.value,
    );
  }
  return null;
}

/// Every routine that is planned on at least one weekday.
@riverpod
Stream<List<RoutineRow>> scheduledRoutines(Ref ref) =>
    ref.watch(databaseProvider).routinesDao.watchScheduledRoutines();

/// The starred routines, the ones you actually do most often first.
@riverpod
Stream<List<RoutineRow>> favouriteRoutines(Ref ref) => ref
    .watch(databaseProvider)
    .routinesDao
    .watchFavouritesByUse(limit: kHomeFavourites);

/// The schema being followed, while it is between its first and its last
/// week: what the top of the ladder offers.
@riverpod
PlanToday? planToday(Ref ref) {
  ref.watch(currentDayProvider);
  final plan = ref.watch(runningPlanProvider).value;
  if (plan == null) return null;
  final now = DateTime.now();
  final week = plan.weekAt(now);
  if (week < 1 || plan.isOverAt(now)) return null;
  final sessions = ref.watch(planSessionsProvider(plan.id)).value;
  final standing = ref.watch(planThisWeekProvider(plan.id)).value;
  if (sessions == null || standing == null) return null;
  return PlanToday(
    name: plan.name,
    week: week,
    weeks: plan.weeks ?? plan.planWeeks.length,
    sessions: sessions,
    done: standing.done,
  );
}

/// Whether everything the top of Start is drawn from has answered once. Until
/// then the page stays empty: an app that just opened said for a moment that
/// you have no routines (DECISIONS 378).
@riverpod
bool startReady(Ref ref) {
  bool there(AsyncValue<Object?> value) => value.hasValue || value.hasError;

  final plan = ref.watch(runningPlanProvider);
  final today = ref.watch(currentDayProvider);
  final monday = DateTime(
    today.year,
    today.month,
    today.day - (today.weekday - DateTime.monday),
  );
  return [
    there(ref.watch(settingsProvider)),
    there(ref.watch(userProfileProvider)),
    there(ref.watch(activeWorkoutProvider)),
    there(ref.watch(scheduledRoutinesProvider)),
    there(ref.watch(favouriteRoutinesProvider)),
    there(ref.watch(suggestedRoutineProvider)),
    there(ref.watch(weekWorkoutsProvider(monday))),
    there(ref.watch(currentDeloadProvider)),
    there(ref.watch(supplementsProvider)),
    there(plan),
    if (plan.value case final running?) ...[
      there(ref.watch(planSessionsProvider(running.id))),
      there(ref.watch(planThisWeekProvider(running.id))),
    ],
  ].every((there) => there);
}

/// The three of them read as one answer.
///
/// A part that is still loading counts as empty, so the ladder falls through
/// to the rung below; the page waits for [startReady] before it shows any.
@riverpod
TodayPlan todayPlan(Ref ref) {
  ref.watch(currentDayProvider);
  return buildTodayPlan(
    scheduled: ref.watch(scheduledRoutinesProvider).value ?? const [],
    favourites: ref.watch(favouriteRoutinesProvider).value ?? const [],
    suggested: ref.watch(suggestedRoutineProvider).value,
    now: DateTime.now(),
    schema: ref.watch(planTodayProvider),
  );
}

/// The training widget on the home screen, kept in step with the logbook for
/// as long as it is open (DECISIONS 377).
@Riverpod(keepAlive: true)
TodayWidgetSync todayWidgetSync(Ref ref) {
  final sync = TodayWidgetSync(
    db: ref.watch(databaseProvider),
    sink: const HomeWidgets(),
    hasPin: () async => !await wordsInNotifications(ref),
  )..start();
  ref.listen(currentDayProvider, (_, _) => sync.soon());
  ref.onDispose(sync.stop);
  return sync;
}
