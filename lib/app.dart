import 'dart:async';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/app/app_controller.dart';
import 'core/app/app_state.dart';
import 'core/db/enums.dart';
import 'core/providers/core_providers.dart';
import 'core/theme/app_theme.dart';
import 'core/util/home_widgets.dart';
import 'core/util/notification_service.dart';
import 'core/widgets/field_focus.dart';
import 'features/backup/data/auto_backup.dart';
import 'features/backup/presentation/backup_providers.dart';
import 'features/cardio/presentation/cardio_notice.dart';
import 'features/chat/presentation/coach_session.dart';
import 'features/dashboard/presentation/today_providers.dart';
import 'features/health/presentation/health_providers.dart';
import 'features/health/presentation/phone_sleep_providers.dart';
import 'features/health/presentation/nutrition_health_providers.dart';
import 'features/morning/data/morning_alarm.dart';
import 'features/morning/presentation/morning_providers.dart';
import 'features/news/presentation/tour_controller.dart';
import 'features/news/presentation/tour_layer.dart';
import 'features/nutrition/presentation/day_plan_providers.dart';
import 'features/prompts/data/prompt_alarm.dart';
import 'features/prompts/presentation/prompt_notify.dart';
import 'features/prompts/presentation/prompt_providers.dart';
import 'features/readiness/presentation/check_providers.dart';
import 'features/review/data/week_alarm.dart';
import 'features/review/presentation/review_providers.dart';
import 'features/routines/domain/quick_start.dart';
import 'features/routines/presentation/quick_start_providers.dart';
import 'features/supplements/presentation/supplement_providers.dart';
import 'features/workout/presentation/rest_timer_bar.dart';
import 'features/workout/presentation/workout_live_update.dart';
import 'features/workout/presentation/workout_providers.dart';
import 'routing/open_workout.dart';
import 'routing/router.dart';
import 'routing/routes.dart';

/// The root widget. Also owns the lifecycle observer that drives auto-lock.
class FitLogApp extends ConsumerStatefulWidget {
  const FitLogApp({super.key});

  @override
  ConsumerState<FitLogApp> createState() => _FitLogAppState();
}

class _FitLogAppState extends ConsumerState<FitLogApp>
    with WidgetsBindingObserver {
  /// Where the morning alarm finds the running app, so the app makes the
  /// report itself instead of a second isolate opening the same database.
  final ReceivePort _morningPort = ReceivePort();

  /// The same for the Sunday evening's weekly review.
  final ReceivePort _weekPort = ReceivePort();

  /// And for the geplande prompts that come with a notification.
  final ReceivePort _promptsPort = ReceivePort();

  /// A conversation a notification asked for, waiting for the unlock.
  String? _pendingThread;

  /// A route a notification asked for, waiting for the app to be unlocked.
  String? _pendingRoute;

  /// What the training widget asked for, waiting the same way.
  WidgetTarget? _pendingWidget;

  /// The weekly backup, waiting for the app to settle after an unlock.
  Timer? _autoBackup;

  /// Turns the training day at four in the morning, for an app left open
  /// overnight (DECISIONS 282).
  Timer? _dayTurn;

  @override
  void initState() {
    super.initState();
    _router = ref.read(routerProvider);
    _router.routerDelegate.addListener(_readNotifications);
    _scheduleDayTurn();
    WidgetsBinding.instance.addObserver(this);

    IsolateNameServer.removePortNameMapping(kMorningPortName);
    IsolateNameServer.registerPortWithName(
      _morningPort.sendPort,
      kMorningPortName,
    );
    _morningPort.listen((message) {
      if (message is! SendPort) return;
      message.send(true);
      unawaited(ref.read(morningControllerProvider.notifier).onAlarm());
    });
    IsolateNameServer.removePortNameMapping(kWeekPortName);
    IsolateNameServer.registerPortWithName(_weekPort.sendPort, kWeekPortName);
    _weekPort.listen((message) {
      if (message is! SendPort) return;
      message.send(true);
      unawaited(ref.read(weekNotifyProvider).onAlarm());
    });
    IsolateNameServer.removePortNameMapping(kPromptsPortName);
    IsolateNameServer.registerPortWithName(
      _promptsPort.sendPort,
      kPromptsPortName,
    );
    _promptsPort.listen((message) {
      if (message is! SendPort) return;
      message.send(true);
      unawaited(ref.read(promptNotifyProvider).onAlarm());
    });

    // A tap on the morning report opens Herstel - now if the app is open,
    // after the unlock otherwise.
    NotificationService.instance.onTapped = _openFromNotification;
    // "Genomen" in a supplement reminder while the app runs: noted, and
    // written in now if the logbook is open, after the unlock otherwise.
    NotificationService.instance.onSupplementTicked = _syncSupplements;
    // Opened from a widget on the home screen: what it asked for, now or
    // after the unlock (DECISIONS 319, 377).
    HomeWidgets.listen(_openFromWidget);
    unawaited(
      HomeWidgets.launchTarget().then((target) {
        if (target != null && mounted) _openFromWidget(target);
      }),
    );
    unawaited(
      NotificationService.instance.launchResponse().then((response) async {
        if (response == null) return;
        // With a PIN, "Genomen" opens the app: the tick waits for the unlock.
        if (await NotificationService.instance.handleSupplementAction(
          response,
        )) {
          return;
        }
        final payload = response.payload;
        if (payload != null) _openFromNotification(payload);
      }),
    );
    // Android may have launched us straight from a home-screen shortcut. The
    // tap arrives before the database is open, sometimes before the lock
    // screen is answered, so it is only noted here and acted on later.
    unawaited(
      ref
          .read(quickStartServiceProvider)
          .listen(
            (routineId) =>
                ref.read(pendingQuickStartProvider.notifier).request(routineId),
          ),
    );
  }

  @override
  void dispose() {
    _autoBackup?.cancel();
    _dayTurn?.cancel();
    _router.routerDelegate.removeListener(_readNotifications);
    WidgetsBinding.instance.removeObserver(this);
    IsolateNameServer.removePortNameMapping(kMorningPortName);
    _morningPort.close();
    IsolateNameServer.removePortNameMapping(kWeekPortName);
    _weekPort.close();
    IsolateNameServer.removePortNameMapping(kPromptsPortName);
    _promptsPort.close();
    NotificationService.instance.onTapped = null;
    NotificationService.instance.onSupplementTicked = null;
    super.dispose();
  }

  void _scheduleDayTurn() {
    _dayTurn?.cancel();
    final now = DateTime.now();
    _dayTurn = Timer(
      nextDayTurn(now).difference(now) + const Duration(seconds: 1),
      _turnDay,
    );
  }

  void _turnDay() {
    if (!mounted) return;
    ref.read(currentDayProvider.notifier).refresh();
    _scheduleDayTurn();
    _syncSupplements();
    _syncNutrition();
  }

  /// The doses ticked in a reminder into the logbook, and the reminders
  /// planned again - only while the logbook is open (DECISIONS 315).
  void _syncSupplements() {
    if (!mounted || ref.read(appControllerProvider) is! AppReady) return;
    final reminders = ref.read(supplementRemindersProvider);
    unawaited(
      reminders
          .applyPending()
          .then((_) => reminders.sync())
          .catchError(
            (Object error) =>
                debugPrint('FitLog: supplementen niet bijgewerkt ($error)'),
          ),
    );
  }

  /// The reminder to log planned anew - only while the logbook is open
  /// (DECISIONS 333).
  void _syncNutrition() {
    if (!mounted || ref.read(appControllerProvider) is! AppReady) return;
    unawaited(
      ref
          .read(nutritionRemindersProvider)
          .sync()
          .catchError(
            (Object error) =>
                debugPrint('FitLog: voedingsmelding niet bijgewerkt ($error)'),
          ),
    );
  }

  late final GoRouter _router;
  String? _readAt;

  /// Whether alarms went to the second when they were last set.
  bool? _exact;

  /// Meldingen op tijd may have been switched in Android's settings: the
  /// alarms that stand were set the old way.
  Future<void> _syncExact() async {
    final exact = await NotificationService.instance.canTimeExactly();
    final before = _exact;
    _exact = exact;
    if (before == null || before == exact) return;
    if (!mounted || ref.read(appControllerProvider) is! AppReady) return;
    unawaited(ref.read(morningControllerProvider.notifier).syncAlarm());
    unawaited(ref.read(weekNotifyProvider).syncAlarm());
    _syncPrompts();
  }

  /// The page you look at now says what its notification said: that one goes.
  void _readNotifications() {
    final path = openPath(_router);
    if (path == _readAt) return;
    _readAt = path;
    // The news after an update waits for Start (DECISIONS 406).
    if (path == Routes.dashboard) {
      unawaited(ref.read(tourProvider.notifier).maybeStart());
    }
    final id = switch (path) {
      Routes.muscleRecovery => NotificationService.morningNotificationId,
      Routes.weekReview => NotificationService.weekNotificationId,
      Routes.monthReview => NotificationService.promptNotificationId(
        CoachMoment.month.index,
      ),
      Routes.yearReview => NotificationService.promptNotificationId(
        CoachMoment.year.index,
      ),
      _ => null,
    };
    if (id != null) unawaited(NotificationService.instance.dismiss(id));
  }

  void _syncPrompts() {
    if (!mounted || ref.read(appControllerProvider) is! AppReady) return;
    unawaited(ref.read(promptNotifyProvider).syncAlarm());
  }

  void _openFromNotification(String payload) {
    if (payload == NotificationService.morningPayload) {
      _pendingRoute = Routes.muscleRecovery;
    } else if (payload.startsWith(NotificationService.weekPayloadPrefix)) {
      // The week it was about, also when tapped on the Monday after.
      _pendingRoute =
          '${Routes.weekReview}?start='
          '${payload.substring(NotificationService.weekPayloadPrefix.length)}';
    } else if (payload.startsWith(NotificationService.monthPayloadPrefix)) {
      final month = payload.substring(
        NotificationService.monthPayloadPrefix.length,
      );
      _pendingRoute = '${Routes.monthReview}?start=$month-1';
    } else if (payload.startsWith(NotificationService.yearPayloadPrefix)) {
      final year = int.tryParse(
        payload.substring(NotificationService.yearPayloadPrefix.length),
      );
      _pendingRoute = year == null
          ? Routes.yearReview
          : Routes.yearReviewOf(year);
    } else if (payload == NotificationService.cardioPayload) {
      _pendingRoute = Routes.cardioRunning;
    } else if (payload == NotificationService.nutritionPayload) {
      _pendingRoute = Routes.nutrition;
    } else if (payload.startsWith(
      NotificationService.supplementPayloadPrefix,
    )) {
      _pendingRoute = Routes.supplements;
    } else if (payload.startsWith(NotificationService.threadPayloadPrefix)) {
      // The conversation the coach put its answer in.
      _pendingThread = payload.substring(
        NotificationService.threadPayloadPrefix.length,
      );
    } else {
      return;
    }
    _openPendingRoute();
  }

  void _openFromWidget(WidgetTarget target) {
    switch (target) {
      case OpenSupplements():
        _openFromNotification(NotificationService.supplementPayloadPrefix);
      case StartRoutine(:final routineId):
        // The way of a home-screen shortcut: it waits for the unlock, and a
        // workout that already runs is opened instead.
        ref.read(pendingQuickStartProvider.notifier).request(routineId);
      case OpenCardio():
        _openFromNotification(NotificationService.cardioPayload);
      case ResumeWorkout() || OpenTrain() || StopCardio():
        _pendingWidget = target;
        _openPendingRoute();
    }
  }

  Future<void> _resumeWorkout() async {
    final running = await ref
        .read(databaseProvider)
        .workoutsDao
        .getActiveWorkoutRow();
    // Finished since the widget was drawn: FitLog is open, and that is it.
    if (running == null || !mounted) return;
    await openWorkoutFromOutside(ref.read(routerProvider));
  }

  /// Stop in the notification: paused until it is saved, as in FitLog itself.
  Future<void> _stopCardio() async {
    final dao = ref.read(databaseProvider).cardioDao;
    final running = await dao.runningRow();
    if (running == null) return;
    await dao.pause(running.id);
    if (mounted) openCardioEnd(ref.read(routerProvider));
  }

  void _openPendingRoute() {
    if (ref.read(appControllerProvider) is! AppReady) return;
    if (_pendingWidget case final target?) {
      _pendingWidget = null;
      if (target is ResumeWorkout) {
        unawaited(_resumeWorkout());
      } else if (target is StopCardio) {
        unawaited(_stopCardio());
      } else {
        // Not over a page that is open: it may be a routine half filled in.
        final router = ref.read(routerProvider);
        if (!router.canPop()) router.go(Routes.train);
      }
    }
    if (_pendingThread case final thread?) {
      _pendingThread = null;
      ref.read(coachSessionControllerProvider.notifier).show(thread);
      ref.read(routerProvider).go(Routes.chat);
    }
    final route = _pendingRoute;
    if (route == null) return;
    _pendingRoute = null;
    openFromNotification(ref.read(routerProvider), route);
  }

  /// Right after the database opens: the alarm where the setting says, this
  /// morning's report if a PIN or a switched-off phone kept it from being
  /// made, and the screen a notification asked for.
  ///
  /// After the frame, so the database provider has been told the app is
  /// open before anything reads it (DECISIONS 161).
  void _afterUnlock() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final morning = ref.read(morningControllerProvider.notifier);
      unawaited(morning.syncAlarm().then((_) => morning.catchUp()));
      final week = ref.read(weekNotifyProvider);
      unawaited(week.syncAlarm().then((_) => week.catchUp()));
      final prompts = ref.read(promptNotifyProvider);
      unawaited(prompts.syncAlarm().then((_) => prompts.catchUp()));
      _syncSupplements();
      _syncNutrition();
      unawaited(_syncExact());
      _openPendingRoute();
      unawaited(ref.read(tourProvider.notifier).opened());
      _scheduleAutoBackup();
    });
  }

  /// The weekly backup into the folder you picked, if one is due - a little
  /// after opening, because it packs the database and every photo, and the
  /// first moments after unlocking are yours. A failure is not shown here:
  /// the backup screen says when the folder is gone, and the reminder on the
  /// Start tab keeps counting.
  void _scheduleAutoBackup() {
    _autoBackup?.cancel();
    _autoBackup = Timer(kAutoBackupDelay, () {
      if (!mounted || ref.read(appControllerProvider) is! AppReady) return;
      unawaited(
        ref
            .read(autoBackupProvider)
            .runIfDue()
            .then(
              (outcome) => debugPrint('FitLog auto backup: ${outcome.name}'),
              onError: (Object error) =>
                  debugPrint('FitLog auto backup failed: $error'),
            ),
      );
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = ref.read(appControllerProvider.notifier);
    switch (state) {
      case AppLifecycleState.paused:
        controller.onPaused();
        // Out of sight: the end of a rest is the notification's to say.
        unawaited(ref.read(restTimerProvider.notifier).background());
        ref.read(coachSessionControllerProvider.notifier).left(DateTime.now());
      case AppLifecycleState.resumed:
        controller.onResumed();
        // A new day since you left: today's card and this week's numbers.
        _turnDay();
        unawaited(_syncExact());
        // Something may have come for the page that is still open.
        _readAt = null;
        _readNotifications();
        // In sight again: the app says when a rest is over (DECISIONS 285).
        unawaited(ref.read(restTimerProvider.notifier).foreground());
        // Away for a while: the coach starts afresh.
        unawaited(
          ref
              .read(coachSessionControllerProvider.notifier)
              .back(DateTime.now()),
        );
        // Back in the app: whatever the watch handed Health Connect since.
        // Does nothing while locked or when Health Connect is not connected.
        // The access to the screen times may have changed as well: Android's
        // own page is where you come back from.
        ref.invalidate(screenAccessProvider);
        unawaited(_bringInNights());
        if (ref.read(appControllerProvider) is AppReady) {
          unawaited(ref.read(nutritionHealthSyncProvider).sync());
        }
        // And the check before a session as it stands now, not as it stood
        // when you left.
        ref.invalidate(checkBodyTodayProvider);
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        break;
    }
  }

  /// Last night: from the watch first, and what it does not have from the
  /// screen of this phone (DECISIONS 405).
  Future<void> _bringInNights() async {
    final phone = ref.read(phoneSleepProvider.notifier);
    await ref.read(healthSyncProvider.notifier).sync();
    await phone.fill();
  }

  /// True while a shortcut is being acted on, so a rebuild in the middle does
  /// not start the same routine twice.
  bool _startingFromShortcut = false;

  /// Publishes the home-screen shortcuts whenever the favourites change.
  void _syncQuickStart() {
    final routines = ref.watch(quickStartRoutinesProvider).value;
    if (routines == null) return;
    unawaited(
      ref.read(quickStartServiceProvider).publish(quickStartItems(routines)),
    );
  }

  /// Acts on a shortcut once there is something to act with.
  ///
  /// Waits for the database to be open and the app unlocked; until then the
  /// request simply sits there. A session that is already running is never
  /// thrown away for it - you are taken to that one instead, which is almost
  /// certainly what you meant by tapping a workout shortcut.
  void _handleQuickStart() {
    final pending = ref.watch(pendingQuickStartProvider);
    if (pending == null || _startingFromShortcut) return;
    if (ref.watch(appControllerProvider) is! AppReady) return;

    _startingFromShortcut = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final routineId = ref.read(pendingQuickStartProvider.notifier).take();
        if (routineId == null) return;

        final db = ref.read(databaseProvider);
        // Starred, then deleted, then tapped: nothing to start, and silently
        // doing nothing is better than an error about a shortcut.
        if (await db.routinesDao.getRoutine(routineId) == null) return;

        // Cardio goes on: that first (DECISIONS 384).
        if (await db.cardioDao.runningRow() != null) {
          ref.read(routerProvider).push(Routes.cardioRunning);
          return;
        }
        if (await db.workoutsDao.getActiveWorkoutRow() == null) {
          await ref.read(workoutControllerProvider).startFromRoutine(routineId);
        }
        await openWorkoutFromOutside(ref.read(routerProvider));
      } finally {
        _startingFromShortcut = false;
      }
    });
  }

  /// The theme the settings last asked for, so it outlasts a lock.
  ThemeMode _themeMode = ThemeMode.dark;

  /// Whether text may grow past 1.4, kept the same way.
  bool _largeText = false;

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    // The first moment the database is open - right after unlocking - is
    // when last night's sleep should come in.
    ref.listen(appControllerProvider, (previous, next) {
      if (next is AppReady && previous is! AppReady) {
        unawaited(_bringInNights());
        unawaited(ref.read(nutritionHealthSyncProvider).sync());
        _afterUnlock();
      }
      // Everything erased: no name of a training stays on the home screen.
      if (next is AppNeedsOnboarding && previous is! AppNeedsOnboarding) {
        unawaited(const HomeWidgets().push(null));
      }
    });

    // Nothing here may watch the database before it is open. Watched any
    // earlier, the database provider settles on "not open yet" and is still
    // saying so when the import above asks for it, in the same instant the app
    // opens - an unhandled exception on every cold start.
    final open = ref.watch(appControllerProvider) is AppReady;
    if (open) {
      ref.listen(nutritionHealthQueueProvider, (previous, next) {
        final queued = next.value;
        if (queued == null || queued.isEmpty) return;
        final before = previous?.value?.toSet();
        if (queued.any((work) => before?.contains(work) != true)) {
          ref.read(nutritionHealthSyncProvider).schedule();
        }
      });
      // Listened to, not read: a provider nobody listens to is paused, and
      // with it the listeners that let it follow the workout while the app
      // is out of sight. Here and not in the tabs: those are paused as well
      // once a page lies over them.
      ref.listen(workoutLiveUpdateProvider, (_, _) {});
      ref.listen(cardioNoticeProvider, (_, _) {});
      ref.listen(todayWidgetSyncProvider, (_, _) {});
      // A setting, the day, or today's first or last entry changed: the
      // reminder to log is planned anew (DECISIONS 333).
      ref.listen(nutritionReminderKeyProvider, (previous, next) {
        if (previous != null && previous != next) _syncNutrition();
      });
      // Trained, or a coach to ask at last: when the nudge comes is counted
      // anew (DECISIONS 387).
      ref.listen(
        lastFinishedWorkoutProvider.select((w) => w.value?.id),
        (_, _) => _syncPrompts(),
      );
      ref.listen(
        settingsProvider.select((s) => s.value?.anthropicApiKey != null),
        (_, _) => _syncPrompts(),
      );
      _syncQuickStart();
    }
    _handleQuickStart();

    // Dark is the default; the setting can override it once the database is
    // open. Before that we stay dark, and after an auto-lock the lock screen
    // keeps the theme you chose.
    final wire = open ? ref.watch(settingsProvider).value?.themeMode : null;
    if (wire != null) {
      _themeMode = switch (wire) {
        'light' => ThemeMode.light,
        'system' => ThemeMode.system,
        _ => ThemeMode.dark,
      };
    }
    final large = open ? ref.watch(settingsProvider).value?.largeText : null;
    if (large != null) _largeText = large;

    return MaterialApp.router(
      title: 'FitLog',
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: _themeMode,
      locale: const Locale('nl'),
      supportedLocales: const [Locale('nl'), Locale('nl', 'BE')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => RestSignal(
        child: appBuilder(
          context,
          TourLayer(child: child!),
          largeText: _largeText,
        ),
      ),
    );
  }
}

/// How large text gets: what the layouts are made for, and with
/// *Grotere tekst toestaan* what Android asks, up to twice the size
/// (DECISIONS 307).
const double kTextScaleLimit = 1.4;
const double kLargeTextScaleLimit = 2.0;

/// What every screen of the app sits in, between the app and its pages.
///
/// The text follows Android's size, but no further than the layouts were
/// made for - unless [largeText] allows more.
Widget appBuilder(
  BuildContext context,
  Widget? child, {
  bool largeText = false,
}) {
  final scale = MediaQuery.textScalerOf(context).clamp(
    minScaleFactor: 0.9,
    maxScaleFactor: largeText ? kLargeTextScaleLimit : kTextScaleLimit,
  );
  return ReleaseFieldFocus(
    child: MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: scale),
      child: child!,
    ),
  );
}

/// Exposed so the settings screen can label the theme options.
String themeModeLabel(String wire) => switch (wire) {
  'light' => 'Licht',
  'system' => 'Systeem',
  _ => 'Donker',
};

/// Kept next to the theme helper: both are pure label lookups the settings
/// screens use.
String weightUnitLabel(WeightUnit unit) => unit.label;
