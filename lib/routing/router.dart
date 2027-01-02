import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/app/app_controller.dart';
import '../core/app/app_state.dart';
import '../core/theme/app_colors.dart';
import '../core/widgets/common.dart';
import '../features/cardio/presentation/cardio_end_screen.dart';
import '../features/cardio/presentation/cardio_result_screens.dart';
import '../features/cardio/presentation/cardio_session_screen.dart';
import '../features/cardio/presentation/cardio_setup_screen.dart';
import '../features/cardio/presentation/cardio_start_screen.dart';
import '../features/chat/presentation/chat_providers.dart';
import '../features/chat/presentation/coach_screen.dart';
import '../features/chat/presentation/coach_key_screen.dart';
import '../features/chat/presentation/coach_memory_screen.dart';
import '../features/chat/presentation/coach_settings_screen.dart';
import '../features/plans/presentation/plan_coach_parts.dart';
import '../features/plans/presentation/plan_new_screen.dart';
import '../features/prompts/presentation/coach_prompts_screen.dart';
import '../features/prompts/presentation/overview_screen.dart';
import '../features/dashboard/presentation/dashboard_screen.dart';
import '../features/exercises/presentation/custom_exercise_screen.dart';
import '../features/exercises/presentation/exercise_detail_screen.dart';
import '../features/exercises/presentation/exercise_library_screen.dart';
import '../features/history/presentation/history_screen.dart';
import '../features/history/presentation/past_workout_screen.dart';
import '../features/history/presentation/workout_detail_screen.dart';
import '../features/lock/presentation/keys_lost_screen.dart';
import '../features/lock/presentation/lock_screen.dart';
import '../features/lock/presentation/recovery_unlock_screen.dart';
import '../features/lock/presentation/start_over.dart';
import '../features/measurements/presentation/measurements_screen.dart';
import '../features/onboarding/presentation/onboarding_flow.dart';
import '../features/photos/presentation/photo_compare_screen.dart';
import '../features/photos/presentation/photos_screen.dart';
import '../features/progress/presentation/progress_screen.dart';
import '../features/health/presentation/health_connect_screen.dart';
import '../features/health/presentation/phone_sleep_screen.dart';
import '../features/health/presentation/health_overview_screen.dart';
import '../features/health/presentation/steps_week_screen.dart';
import '../features/health/presentation/heart_rate_week_screen.dart';
import '../features/morning/presentation/report_week_screen.dart';
import '../features/progress/presentation/sleep_week_screen.dart';
import '../features/progress/presentation/recovery_screen.dart';
import '../features/progress/presentation/records_screen.dart';
import '../features/routines/presentation/routine_detail_screen.dart';
import '../features/routines/presentation/routine_editor_screen.dart';
import '../features/routines/presentation/routines_screen.dart';
import '../features/settings/presentation/pulley_settings_screen.dart';
import '../features/settings/presentation/about_screen.dart';
import '../features/settings/presentation/backup_screen.dart';
import '../features/settings/presentation/catalogue_settings_screen.dart';
import '../features/settings/presentation/display_settings_screen.dart';
import '../features/settings/presentation/notification_settings_screen.dart';
import '../features/settings/presentation/nutrition_settings_screen.dart';
import '../features/settings/presentation/profile_screen.dart';
import '../features/settings/presentation/recovery_settings_screen.dart';
import '../features/settings/presentation/security_settings_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/settings/presentation/training_settings_screen.dart';
import '../features/workout/presentation/active_workout_screen.dart';
import '../features/workout/presentation/rest_timer_screen.dart';
import '../features/workout/presentation/workout_summary_screen.dart';
import '../features/deload/presentation/deload_settings_screen.dart';
import '../core/calc/nutrition.dart' show Meal, nutritionDay;
import '../core/db/database.dart' show FoodDraft;
import '../core/providers/core_providers.dart' show settingsProvider;
import '../features/news/presentation/news_screen.dart';
import '../features/news/presentation/tour_example_screen.dart';
import '../features/nutrition/presentation/add_food_screen.dart';
import '../features/nutrition/presentation/food_edit_screen.dart';
import '../features/nutrition/presentation/intake_screen.dart';
import '../features/nutrition/presentation/nutrition_screen.dart';
import '../features/nutrition/presentation/photo_estimate_screen.dart';
import '../features/supplements/domain/supplement.dart' show SupplementDraft;
import '../features/supplements/presentation/supplement_detail_screen.dart';
import '../features/supplements/presentation/supplement_edit_screen.dart';
import '../features/supplements/presentation/supplements_screen.dart';
import 'app_shell.dart';
import 'pages.dart';
import 'tab_pager.dart';
import 'routes.dart';

part 'router.g.dart';

final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

@Riverpod(keepAlive: true)
GoRouter router(Ref ref) {
  final refresh = ValueNotifier<AppState>(const AppLoading());
  ref.listen<AppState>(
    appControllerProvider,
    (_, next) => refresh.value = next,
    fireImmediately: true,
  );
  ref.onDispose(refresh.dispose);

  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: Routes.gate,
    refreshListenable: refresh,
    redirect: (context, state) {
      final app = ref.read(appControllerProvider);
      final location = state.matchedLocation;

      switch (app) {
        case AppLoading():
          return location == Routes.gate ? null : Routes.gate;
        case AppFailed():
          return location == Routes.failure ? null : Routes.failure;
        case AppNeedsRecovery():
          return location == Routes.keysLost ? null : Routes.keysLost;
        case AppDatabaseMissing():
          return location == Routes.databaseMissing
              ? null
              : Routes.databaseMissing;
        case AppNeedsOnboarding():
          return location.startsWith(Routes.onboarding)
              ? null
              : Routes.onboarding;
        case AppLocked():
          return location.startsWith(Routes.lock) ? null : Routes.lock;
        case AppReady():
          if (location == Routes.gate ||
              location == Routes.failure ||
              location == Routes.keysLost ||
              location == Routes.databaseMissing ||
              location.startsWith(Routes.lock) ||
              location.startsWith(Routes.onboarding)) {
            return Routes.dashboard;
          }
          // Nutrition switched off is nowhere, a link to it included
          // (DECISIONS 320). While the settings load, nothing is decided.
          if (location.startsWith(Routes.nutrition) &&
              ref.read(settingsProvider).value?.trackNutrition == false) {
            return Routes.profile;
          }
          return null;
      }
    },
    routes: [
      GoRoute(
        path: Routes.gate,
        pageBuilder: (context, state) =>
            appPage(state, const AppLoadingScreen()),
      ),
      GoRoute(
        path: Routes.failure,
        pageBuilder: (context, state) =>
            appPage(state, const StartupFailureScreen()),
      ),
      GoRoute(
        path: Routes.keysLost,
        pageBuilder: (context, state) => appPage(state, const KeysLostScreen()),
      ),
      GoRoute(
        path: Routes.databaseMissing,
        pageBuilder: (context, state) =>
            appPage(state, const DatabaseMissingScreen()),
      ),
      GoRoute(
        path: Routes.onboarding,
        pageBuilder: (context, state) => appPage(state, const OnboardingFlow()),
      ),
      GoRoute(
        path: Routes.lock,
        pageBuilder: (context, state) => appPage(state, const LockScreen()),
        routes: [
          GoRoute(
            path: 'herstel',
            parentNavigatorKey: _rootKey,
            pageBuilder: (context, state) =>
                appPage(state, const RecoveryUnlockScreen()),
          ),
        ],
      ),

      // --- Full screen, outside the tab shell ---------------------------
      GoRoute(
        path: Routes.cardioSetup,
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) =>
            appPage(state, const CardioSetupScreen()),
      ),
      GoRoute(
        path: '/cardio/toestel/:id',
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) => appPage(
          state,
          CardioMachineScreen(machineId: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/cardio/toestel/:id/aanpassen',
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) => appPage(
          state,
          CardioMachineEditScreen(machineId: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/cardio/toestel/:id/start',
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) => appPage(
          state,
          CardioStartScreen(machineId: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: Routes.cardioRunning,
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) =>
            risingPage(const CardioSessionScreen()),
      ),
      GoRoute(
        path: Routes.cardioCourse,
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) =>
            appPage(state, const CardioCourseScreen()),
      ),
      GoRoute(
        path: Routes.cardioEnd,
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) =>
            appPage(state, const CardioEndScreen()),
      ),
      GoRoute(
        path: '/cardio/sessie/:id',
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) => appPage(
          state,
          CardioDetailScreen(sessionId: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/cardio/sessie/:id/cijfers',
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) => appPage(
          state,
          CardioEndScreen(sessionId: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/cardio/sessie/:id/samenvatting',
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) => risingPage(
          CardioSummaryScreen(sessionId: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: Routes.workout,
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) =>
            risingPage(const ActiveWorkoutScreen()),
        routes: [
          GoRoute(
            path: 'rust',
            parentNavigatorKey: _rootKey,
            pageBuilder: (context, state) =>
                risingPage(const RestTimerScreen()),
          ),
          GoRoute(
            path: ':id/samenvatting',
            parentNavigatorKey: _rootKey,
            // The session it replaces came up from the bottom; the summary
            // taking its place with Android's zoom instead would be two
            // different motions in one step.
            pageBuilder: (context, state) => risingPage(
              WorkoutSummaryScreen(workoutId: state.pathParameters['id']!),
            ),
          ),
        ],
      ),
      // Where the key is entered. At the root rather than under Instellingen,
      // because the chat has a button to it and one branch cannot push a
      // route that belongs to another.
      GoRoute(
        path: Routes.settingsCoach,
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) =>
            appPage(state, const CoachSettingsScreen()),
      ),
      GoRoute(
        path: Routes.planNew,
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) => appPage(state, const PlanNewScreen()),
      ),
      GoRoute(
        path: Routes.coachMemory,
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) =>
            appPage(state, const CoachMemoryScreen()),
      ),
      GoRoute(
        path: Routes.coachPrompts,
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) =>
            appPage(state, const CoachPromptsScreen()),
        routes: [
          GoRoute(
            path: ':moment',
            parentNavigatorKey: _rootKey,
            pageBuilder: (context, state) => appPage(
              state,
              MomentPromptScreen(wire: state.pathParameters['moment']!),
            ),
          ),
        ],
      ),
      GoRoute(
        path: Routes.coachKey,
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) => appPage(
          state,
          CoachKeyScreen(
            pasteFirst: state.uri.queryParameters['stap'] == 'plakken',
          ),
        ),
      ),
      // Opened from the Start tab and from Voortgang alike, so it lives at the
      // root for the same reason as the coach's settings.
      GoRoute(
        path: Routes.muscleRecovery,
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) => appPage(state, const RecoveryScreen()),
      ),
      GoRoute(
        path: Routes.healthConnect,
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) =>
            appPage(state, const HealthConnectScreen()),
      ),
      GoRoute(
        path: Routes.phoneSleep,
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) =>
            appPage(state, const PhoneSleepScreen()),
      ),
      GoRoute(
        path: Routes.sleepWeeks,
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) =>
            appPage(state, const SleepWeekScreen()),
      ),
      GoRoute(
        path: Routes.reportWeeks,
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) =>
            appPage(state, const ReportWeekScreen()),
      ),
      GoRoute(
        path: Routes.stepsWeeks,
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) =>
            appPage(state, const StepsWeekScreen()),
      ),
      GoRoute(
        path: Routes.monthReview,
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) => _overview(state, OverviewPeriod.month),
      ),
      GoRoute(
        path: Routes.yearReview,
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) => _overview(state, OverviewPeriod.year),
      ),
      GoRoute(
        path: Routes.weekReview,
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) => _overview(state, OverviewPeriod.week),
      ),
      GoRoute(
        path: Routes.nutrition,
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) => appPage(
          state,
          NutritionScreen(
            day: int.tryParse(state.uri.queryParameters['dag'] ?? ''),
          ),
        ),
        routes: [
          GoRoute(
            path: 'toevoegen',
            parentNavigatorKey: _rootKey,
            pageBuilder: (context, state) {
              final query = state.uri.queryParameters;
              return appPage(
                state,
                AddFoodScreen(
                  day:
                      int.tryParse(query['dag'] ?? '') ??
                      nutritionDay(DateTime.now()),
                  meal: Meal.fromWire(query['maaltijd'] ?? ''),
                  tab: LogTab.fromWire(query['tab']),
                ),
              );
            },
          ),
          GoRoute(
            path: 'intake',
            parentNavigatorKey: _rootKey,
            pageBuilder: (context, state) =>
                appPage(state, const IntakeScreen()),
          ),
          GoRoute(
            path: 'instellingen',
            parentNavigatorKey: _rootKey,
            pageBuilder: (context, state) =>
                appPage(state, const NutritionSettingsScreen()),
          ),
          GoRoute(
            path: 'foto',
            parentNavigatorKey: _rootKey,
            // Without a photo there is nothing to show: back to the day.
            redirect: (context, state) =>
                state.extra is Uint8List ? null : Routes.nutrition,
            pageBuilder: (context, state) {
              final query = state.uri.queryParameters;
              return appPage(
                state,
                PhotoEstimateScreen(
                  photo: state.extra! as Uint8List,
                  day:
                      int.tryParse(query['dag'] ?? '') ??
                      nutritionDay(DateTime.now()),
                  meal: Meal.fromWire(query['maaltijd'] ?? ''),
                  scan: query['scan'] == '1',
                ),
              );
            },
          ),
          GoRoute(
            path: 'product/nieuw',
            parentNavigatorKey: _rootKey,
            pageBuilder: (context, state) => appPage(
              state,
              FoodEditScreen(
                barcode: state.uri.queryParameters['barcode'],
                name: state.uri.queryParameters['naam'],
                draft: switch (state.extra) {
                  final FoodDraft draft => draft,
                  _ => null,
                },
              ),
            ),
          ),
          GoRoute(
            path: 'product/:id',
            parentNavigatorKey: _rootKey,
            pageBuilder: (context, state) => appPage(
              state,
              FoodEditScreen(foodId: state.pathParameters['id']),
            ),
          ),
        ],
      ),
      GoRoute(
        path: Routes.supplements,
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) =>
            appPage(state, const SupplementsScreen()),
        routes: [
          GoRoute(
            path: 'nieuw',
            parentNavigatorKey: _rootKey,
            pageBuilder: (context, state) => appPage(
              state,
              SupplementEditScreen(
                draft: switch (state.extra) {
                  final SupplementDraft draft => draft,
                  _ => null,
                },
              ),
            ),
          ),
          GoRoute(
            path: ':id',
            parentNavigatorKey: _rootKey,
            pageBuilder: (context, state) => appPage(
              state,
              SupplementDetailScreen(supplementId: state.pathParameters['id']!),
            ),
            routes: [
              GoRoute(
                path: 'bewerken',
                parentNavigatorKey: _rootKey,
                pageBuilder: (context, state) => appPage(
                  state,
                  SupplementEditScreen(
                    supplementId: state.pathParameters['id'],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: Routes.exercises,
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) =>
            appPage(state, const ExerciseLibraryScreen()),
        routes: [
          GoRoute(
            path: 'nieuw',
            parentNavigatorKey: _rootKey,
            pageBuilder: (context, state) =>
                appPage(state, const CustomExerciseScreen()),
          ),
          GoRoute(
            path: ':id',
            parentNavigatorKey: _rootKey,
            pageBuilder: (context, state) => appPage(
              state,
              ExerciseDetailScreen(
                exerciseId: state.pathParameters['id']!,
                initialTab: state.uri.queryParameters['tab'] == 'grafieken'
                    ? ExerciseDetailScreen.chartsTab
                    : 0,
              ),
            ),
          ),
        ],
      ),

      GoRoute(
        path: '/training/:id',
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) => appPage(
          state,
          WorkoutDetailScreen(workoutId: state.pathParameters['id']!),
        ),
      ),

      GoRoute(
        path: Routes.notificationSettings,
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) =>
            appPage(state, const NotificationSettingsScreen()),
      ),

      GoRoute(
        path: '/rondleiding/:id',
        parentNavigatorKey: _rootKey,
        pageBuilder: (context, state) => appPage(
          state,
          TourExampleScreen(
            example: TourExample.fromWire(state.pathParameters['id']),
          ),
        ),
      ),

      // --- The four tabs -------------------------------------------------
      StatefulShellRoute(
        builder: (context, state, shell) => AppShell(shell: shell),
        // The tabs lie side by side instead of stacked, so a swipe drags the
        // next one into view rather than cutting to it.
        navigatorContainerBuilder: (context, shell, children) => Consumer(
          builder: (context, ref, child) => TabPager(
            shell: shell,
            branches: children,
            visible: visibleBranches(coach: ref.watch(coachEnabledProvider)),
          ),
        ),
        // Every tab is made when the shell is, so the pager can build it
        // before you swipe to it rather than while you do (DECISIONS 313).
        branches: [
          StatefulShellBranch(
            preload: true,
            routes: [
              GoRoute(
                path: Routes.dashboard,
                pageBuilder: (context, state) =>
                    appPage(state, const DashboardScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            preload: true,
            routes: [
              GoRoute(
                path: Routes.train,
                pageBuilder: (context, state) =>
                    appPage(state, const RoutinesScreen()),
                routes: [
                  GoRoute(
                    path: 'routine/nieuw',
                    parentNavigatorKey: _rootKey,
                    pageBuilder: (context, state) => appPage(
                      state,
                      RoutineEditorScreen(
                        folderId: state.uri.queryParameters['map'],
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'routine/:id',
                    pageBuilder: (context, state) => appPage(
                      state,
                      RoutineDetailScreen(
                        routineId: state.pathParameters['id']!,
                      ),
                    ),
                    routes: [
                      GoRoute(
                        path: 'bewerken',
                        parentNavigatorKey: _rootKey,
                        pageBuilder: (context, state) => appPage(
                          state,
                          RoutineEditorScreen(
                            routineId: state.pathParameters['id'],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            preload: true,
            routes: [
              GoRoute(
                path: Routes.progress,
                pageBuilder: (context, state) =>
                    appPage(state, const ProgressScreen()),
                routes: [
                  GoRoute(
                    path: 'geschiedenis',
                    pageBuilder: (context, state) =>
                        appPage(state, const HistoryScreen()),
                    routes: [
                      GoRoute(
                        path: 'nieuw',
                        parentNavigatorKey: _rootKey,
                        pageBuilder: (context, state) => appPage(
                          state,
                          PastWorkoutScreen(
                            routineId: state.uri.queryParameters['routine'],
                          ),
                        ),
                      ),
                      GoRoute(
                        path: ':id',
                        pageBuilder: (context, state) => appPage(
                          state,
                          WorkoutDetailScreen(
                            workoutId: state.pathParameters['id']!,
                          ),
                        ),
                        routes: [
                          GoRoute(
                            path: 'bewerken',
                            parentNavigatorKey: _rootKey,
                            pageBuilder: (context, state) => appPage(
                              state,
                              PastWorkoutScreen(
                                workoutId: state.pathParameters['id'],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'gezondheid',
                    pageBuilder: (context, state) =>
                        appPage(state, const HealthOverviewScreen()),
                    routes: [
                      GoRoute(
                        path: 'trainingen',
                        pageBuilder: (context, state) =>
                            appPage(state, const HeartRateWeekScreen()),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'metingen',
                    pageBuilder: (context, state) =>
                        appPage(state, const MeasurementsScreen()),
                  ),
                  GoRoute(
                    path: 'fotos',
                    pageBuilder: (context, state) =>
                        appPage(state, const PhotosScreen()),
                    routes: [
                      GoRoute(
                        path: 'vergelijken',
                        pageBuilder: (context, state) => appPage(
                          state,
                          PhotoCompareScreen(
                            photoIds: (state.uri.queryParameters['fotos'] ?? '')
                                .split(',')
                                .where((id) => id.isNotEmpty)
                                .toList(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'records',
                    pageBuilder: (context, state) =>
                        appPage(state, const RecordsScreen()),
                  ),
                ],
              ),
            ],
          ),
          // The coach. The bar leaves this tab out until there is a key, and
          // the screen says so for anyone who lands here anyway.
          StatefulShellBranch(
            preload: true,
            routes: [
              GoRoute(
                path: Routes.chat,
                pageBuilder: (context, state) => appPage(
                  state,
                  Consumer(
                    builder: (context, ref, child) =>
                        ref.watch(coachEnabledProvider)
                        ? const CoachScreen(plans: PlanCoachParts())
                        : const CoachDisabledScreen(),
                  ),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            preload: true,
            routes: [
              GoRoute(
                path: Routes.profile,
                pageBuilder: (context, state) =>
                    appPage(state, const ProfileScreen()),
                routes: [
                  GoRoute(
                    path: 'instellingen',
                    pageBuilder: (context, state) =>
                        appPage(state, const SettingsScreen()),
                    routes: [
                      GoRoute(
                        path: 'catalogus',
                        pageBuilder: (context, state) =>
                            appPage(state, const CatalogueSettingsScreen()),
                      ),
                      GoRoute(
                        path: 'training',
                        pageBuilder: (context, state) =>
                            appPage(state, const TrainingSettingsScreen()),
                        routes: [
                          GoRoute(
                            path: 'deload',
                            pageBuilder: (context, state) =>
                                appPage(state, const DeloadSettingsScreen()),
                          ),
                          GoRoute(
                            path: 'katrollen',
                            pageBuilder: (context, state) =>
                                appPage(state, const PulleySettingsScreen()),
                          ),
                        ],
                      ),
                      GoRoute(
                        path: 'meldingen',
                        pageBuilder: (context, state) =>
                            appPage(state, const NotificationSettingsScreen()),
                      ),
                      GoRoute(
                        path: 'herstel',
                        pageBuilder: (context, state) =>
                            appPage(state, const RecoverySettingsScreen()),
                      ),
                      GoRoute(
                        path: 'voeding',
                        pageBuilder: (context, state) =>
                            appPage(state, const NutritionSettingsScreen()),
                      ),
                      GoRoute(
                        path: 'weergave',
                        pageBuilder: (context, state) =>
                            appPage(state, const DisplaySettingsScreen()),
                      ),
                      GoRoute(
                        path: 'beveiliging',
                        pageBuilder: (context, state) =>
                            appPage(state, const SecuritySettingsScreen()),
                      ),
                      GoRoute(
                        path: 'backup',
                        pageBuilder: (context, state) =>
                            appPage(state, const BackupScreen()),
                      ),
                      GoRoute(
                        path: 'over',
                        pageBuilder: (context, state) =>
                            appPage(state, const AboutScreen()),
                      ),
                      GoRoute(
                        path: 'nieuw',
                        pageBuilder: (context, state) =>
                            appPage(state, const NewsScreen()),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

/// Shown when the app cannot open the database at all.
class StartupFailureScreen extends ConsumerWidget {
  const StartupFailureScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final message = state is AppFailed
        ? state.message
        : 'Er ging iets mis bij het opstarten.';
    final canRetry = state is AppFailed ? state.canRetry : true;

    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 48),
              const SizedBox(height: 16),
              Text(
                'FitLog kan niet starten',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center),
              if (canRetry) ...[
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () =>
                      ref.read(appControllerProvider.notifier).initialise(),
                  child: const Text('Opnieuw proberen'),
                ),
              ],
              // A database the key does not open never opens, however often
              // you ask. Without a way out the app is stuck on this screen for
              // good, and reinstalling is the only escape - which is worse,
              // because it takes everything with it either way.
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => confirmStartOver(context, ref),
                child: Text(
                  'Opnieuw beginnen',
                  style: TextStyle(color: AppColors.dangerOf(context)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Overzicht on [period], on the day the address names.
Page<void> _overview(GoRouterState state, OverviewPeriod period) => appPage(
  state,
  OverviewScreen(
    period: period,
    initial: _day(state.uri.queryParameters['start']),
  ),
);

/// `2026-9-28` back into a date, or null for anything else.
DateTime? _day(String? value) {
  final parts = value?.split('-');
  if (parts == null || parts.length != 3) return null;
  final numbers = parts.map(int.tryParse).toList();
  if (numbers.contains(null)) return null;
  return DateTime(numbers[0]!, numbers[1]!, numbers[2]!);
}
