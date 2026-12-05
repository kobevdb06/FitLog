/// What the Start tab offers, and the pieces it is assembled from.
library;

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../nutrition/presentation/nutrition_providers.dart';
import '../../../core/app/app_controller.dart';
import '../../../core/db/database.dart';
import '../../../core/providers/core_providers.dart';
import '../../chat/presentation/chat_providers.dart';
import '../../health/presentation/health_providers.dart';
import '../../plans/presentation/plan_providers.dart';
import '../../progress/presentation/progress_providers.dart';
import '../../progress/presentation/recovery_providers.dart';
import '../../routines/presentation/routine_providers.dart';
import '../domain/home_layout.dart';
import '../domain/today_plan.dart';

part 'today_providers.g.dart';

/// Where every block on the Start tab is, and how big. Until you arranged
/// it: steps only with a watch, the coach only with a key.
@riverpod
HomeLayout homeLayout(Ref ref) => parseHomeLayout(
  ref.watch(settingsProvider).value?.homeLayout,
  health: ref.watch(healthConnectEnabledProvider),
  coach: ref.watch(coachEnabledProvider),
);

/// Someone asked, from somewhere else in the app, to arrange the Start tab.
///
/// Arranging happens on the Start tab itself now, so Instellingen cannot show
/// it - it can only send you there. The tab is already built and sitting in
/// the pager, so it hears this and switches itself on.
@Riverpod(keepAlive: true)
class HomeArrangeRequest extends _$HomeArrangeRequest {
  @override
  bool build() => false;

  void ask() => state = true;

  void taken() => state = false;
}

/// Whether a block has anything to say right now.
///
/// A block with nothing in it draws nothing, and a slot on the grid for
/// nothing is a hole between two cards. The grid asks this before it makes
/// room and the block asks it before it draws, so the rule stays in one place.
@riverpod
bool homeBlockFilled(Ref ref, HomeBlock block) => switch (block) {
  HomeBlock.favourites =>
    (ref.watch(favouriteRoutinesProvider).value ?? const []).isNotEmpty &&
        // With no schedule, "Vandaag" already falls through to your
        // favourites, and the same three routines twice is not a layout
        // anybody chose.
        !(ref.watch(homeLayoutProvider).shows(HomeBlock.today) &&
            ref.watch(todayPlanProvider).kind == TodayPlanKind.favourites),
  HomeBlock.records =>
    (ref.watch(latestRecordsProvider()).value ?? const []).isNotEmpty,
  HomeBlock.recovery =>
    (ref.watch(recoveryEstimatesProvider).value ?? const []).isNotEmpty,
  // No key, no coach: the block is not a place to advertise one.
  HomeBlock.coach => ref.watch(coachEnabledProvider),
  // Nothing to count without a watch.
  HomeBlock.steps => ref.watch(healthConnectEnabledProvider),
  // Off is nowhere: the block keeps its place, and draws nothing.
  HomeBlock.nutrition => ref.watch(nutritionEnabledProvider),
  // Without any it invites you to add one.
  HomeBlock.today ||
  HomeBlock.week ||
  HomeBlock.volume ||
  HomeBlock.supplements => true,
};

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

/// The three of them read as one answer.
///
/// Each part arrives on its own and the card should not blink through three
/// states while they do, so a part that is still loading counts as empty and
/// the ladder simply falls through to the rung below until it lands.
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
