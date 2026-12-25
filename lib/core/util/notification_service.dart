import 'dart:io';
import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import 'supplement_ticks.dart';

/// Local notifications: the nudge when a rest is over, the standing one that
/// shows where you are while a workout runs, and the morning report.
///
/// Nothing here talks to a server; `flutter_local_notifications` schedules on
/// the device itself.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  /// A fixed id: there is only ever one rest timer.
  static const int restTimerNotificationId = 1001;

  /// And only ever one running workout.
  static const int workoutNotificationId = 1002;

  /// And one morning report: a new one replaces the one before.
  static const int morningNotificationId = 1003;

  /// What a tap on the morning report carries.
  static const String morningPayload = 'morning';

  /// And one weekly review.
  static const int weekNotificationId = 1004;

  /// And one running cardio session: never at the same time as a workout, but
  /// the workout's own is drawn elsewhere.
  static const int cardioNotificationId = 1005;
  static const String cardioPayload = 'cardio';

  /// A tap on the weekly review carries `week:` and the Monday of its week,
  /// `2026-9-28`, so it opens that week even when tapped on the Monday after.
  static const String weekPayloadPrefix = 'week:';

  /// The geplande prompts that come with a notification: one id each, so a
  /// month does not replace a nudge, and one for "it waits for the unlock".
  static const int promptLockedNotificationId = 1010;
  static int promptNotificationId(int moment) => 1011 + moment;

  /// A tap on one opens the conversation it is in (`thread:` and its id) or
  /// the month or year it is about (`month:` and `2026-10`, `year:` and
  /// `2026`).
  static const String threadPayloadPrefix = 'thread:';
  static const String monthPayloadPrefix = 'month:';
  static const String yearPayloadPrefix = 'year:';

  /// Supplement reminders: `supplements:<yyyymmdd>:<minute>:<pin>`, with the
  /// title and the text after it on lines of their own, so "Over 30 min" can
  /// show it again from a button without the database.
  static const String supplementPayloadPrefix = 'supplements:';

  /// A supplement reminder per training day and hour: 16 days around, so
  /// two days two weeks apart never share one (DECISIONS 315).
  static const int supplementIdBase = 100000;
  static int supplementNotificationId(DateTime day, int minute) =>
      supplementIdBase +
      (DateTime.utc(
                day.year,
                day.month,
                day.day,
              ).difference(DateTime.utc(2000)).inDays %
              16) *
          1440 +
      minute;
  static bool isSupplementReminder(int id) =>
      id >= supplementIdBase && id < supplementIdBase + 16 * 1440;

  /// One per supplement that is nearly gone.
  static const int supplementStockIdBase = 130000;

  /// The reminder to log what you ate: one per training day, eight days
  /// around, so a day and the same weekday next week never share one
  /// (DECISIONS 333).
  static const int nutritionIdBase = 140000;
  static int nutritionNotificationId(DateTime day) =>
      nutritionIdBase +
      DateTime.utc(
            day.year,
            day.month,
            day.day,
          ).difference(DateTime.utc(2000)).inDays %
          8;
  static bool isNutritionReminder(int id) =>
      id >= nutritionIdBase && id < nutritionIdBase + 8;
  static const String nutritionPayload = 'nutrition';

  static const String takenAction = 'supplement_taken';
  static const String laterAction = 'supplement_later';

  static const _channelId = 'fitlog_rest_timer';
  static const _workoutChannelId = 'fitlog_workout';
  static const _morningChannelId = 'fitlog_morning';
  static const _weekChannelId = 'fitlog_week';
  static const _promptChannelId = 'fitlog_prompts';
  static const _supplementChannelId = 'fitlog_supplements';
  static const _nutritionChannelId = 'fitlog_nutrition';

  /// Called with the payload of a notification the user tapped while the
  /// app was running. The app sets it; the service only passes it on.
  void Function(String payload)? onTapped;

  /// Called when "Genomen" was tapped in a supplement reminder while the app
  /// runs: the tick is noted, and the app writes it into the logbook.
  void Function()? onSupplementTicked;

  bool _initialised = false;
  bool _timezoneReady = false;
  bool _permissionAsked = false;

  Future<void> initialise() async {
    if (_initialised) return;
    _initialised = true;

    try {
      tz.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation(await _localTimezoneName()));
      _timezoneReady = true;
    } on Object catch (error) {
      // A missing zone must never stop the app from starting; the timer then
      // simply falls back to the in-app countdown.
      debugPrint('FitLog: tijdzone niet ingesteld ($error)');
    }

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) async {
        if (await handleSupplementAction(response)) {
          if (response.actionId == takenAction) onSupplementTicked?.call();
          return;
        }
        final payload = response.payload;
        if (payload != null) onTapped?.call(payload);
      },
      onDidReceiveBackgroundNotificationResponse: supplementActionInBackground,
    );
  }

  /// "Genomen" or "Over 30 min" in a supplement reminder; false for any
  /// other tap.
  Future<bool> handleSupplementAction(NotificationResponse response) async {
    final payload = response.payload;
    if (payload == null || !payload.startsWith(supplementPayloadPrefix)) {
      return false;
    }
    final lines = payload.split('\n');
    final parts = lines.first
        .substring(supplementPayloadPrefix.length)
        .split(':');
    final day = parts.isNotEmpty ? int.tryParse(parts[0]) : null;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) : null;
    switch (response.actionId) {
      case takenAction:
        if (day == null || minute == null) return true;
        await (await PendingSupplementTicks.resolve()).add(
          SupplementTick(day: day, minute: minute, at: DateTime.now()),
        );
        return true;
      case laterAction:
        if (lines.length < 3 || response.id == null) return true;
        await scheduleSupplementReminder(
          id: response.id!,
          at: DateTime.now().add(const Duration(minutes: 30)),
          title: lines[1],
          body: lines.sublist(2).join('\n'),
          payload: payload,
          opensApp: parts.length > 2 && parts[2] == '1',
        );
        return true;
      default:
        return false;
    }
  }

  /// The notification that started the app, with the button tapped in it.
  Future<NotificationResponse?> launchResponse() async {
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp != true) return null;
      return details?.notificationResponse;
    } on Object {
      return null;
    }
  }

  /// The payload of the notification that started the app, if one did.
  Future<String?> launchPayload() async {
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp != true) return null;
      return details?.notificationResponse?.payload;
    } on Object {
      return null;
    }
  }

  /// The IANA name of the device's zone.
  ///
  /// `DateTime.timeZoneName` gives an abbreviation on some platforms, so this
  /// falls back to a fixed offset lookup and finally to UTC.
  Future<String> _localTimezoneName() async {
    final offset = DateTime.now().timeZoneOffset;
    if (offset == const Duration(hours: 1) ||
        offset == const Duration(hours: 2)) {
      return 'Europe/Brussels';
    }
    return 'UTC';
  }

  /// Asks for permission the first time in this run, and not again.
  ///
  /// Android 13 and later post nothing at all without it, and a permission
  /// that is declared in the manifest but never requested is simply refused -
  /// silently, which is exactly how the rest timer came to have a
  /// notification nobody ever saw.
  ///
  /// Asked when a workout starts rather than at launch: that is the moment it
  /// is obvious what it is for.
  Future<bool> ensurePermission() async {
    if (_permissionAsked) return true;
    _permissionAsked = true;
    try {
      return await requestPermissions();
    } on Object catch (error) {
      debugPrint('FitLog: toestemming voor meldingen niet gevraagd ($error)');
      return false;
    }
  }

  /// Whether the user has actually allowed notifications.
  Future<bool> get isAllowed async {
    if (!Platform.isAndroid) return true;
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.areNotificationsEnabled() ?? false;
    } on Object {
      return false;
    }
  }

  /// Whether a notification can be planned to the second: on Android 12 and
  /// later only once the user allowed it. Elsewhere there is nothing to allow.
  Future<bool> canTimeExactly() async {
    if (!Platform.isAndroid) return true;
    try {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.canScheduleExactNotifications() ??
          false;
    } on Object {
      return false;
    }
  }

  /// Opens the system page where the user allows notifications on the
  /// second, for the rest timer.
  Future<void> askToTimeExactly() async {
    if (!Platform.isAndroid) return;
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestExactAlarmsPermission();
    } on Object catch (error) {
      debugPrint('FitLog: exacte meldingen niet gevraagd ($error)');
    }
  }

  /// Asks for the runtime permissions the rest timer needs. Safe to call more
  /// than once; the platform only prompts the first time.
  Future<bool> requestPermissions() async {
    if (Platform.isAndroid) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      // Not exact alarms: asking for those opens a system page, which at the
      // start of every workout is a door slammed in your face. The rest timer
      // asks for them in its own place, Meldingen.
      return await android?.requestNotificationsPermission() ?? false;
    }
    if (Platform.isIOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      return await ios?.requestPermissions(
            alert: true,
            badge: false,
            sound: true,
          ) ??
          false;
    }
    return false;
  }

  NotificationDetails get _restDetails => const NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      'Rusttimer',
      channelDescription: 'Meldt wanneer je rustpauze voorbij is.',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.alarm,
      playSound: true,
      enableVibration: true,
      ongoing: false,
      autoCancel: true,
    ),
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentSound: true,
      interruptionLevel: InterruptionLevel.timeSensitive,
    ),
  );

  /// Shows, or updates, the notification that stands while a workout runs.
  ///
  /// Silent and low importance: it is a place to look, not an interruption -
  /// the rest timer already has the job of getting your attention.
  ///
  /// While resting, Android renders the countdown itself from [restEndsAt];
  /// otherwise it counts the workout up from [startedAt]. Either way the app
  /// does not have to wake up to redraw a number, which is what lets the time
  /// keep moving with the screen off.
  ///
  /// On Android 14 and later a standing notification can still be swiped away
  /// - Google made that deliberate - so this is posted again on every change.
  Future<void> showWorkout({
    required String title,
    required String body,
    required DateTime startedAt,
    DateTime? restEndsAt,
  }) async {
    final resting = restEndsAt != null && restEndsAt.isAfter(DateTime.now());

    try {
      await _plugin.show(
        id: workoutNotificationId,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _workoutChannelId,
            'Lopende workout',
            channelDescription:
                'Blijft staan zolang je workout bezig is, met je oefening, '
                'je set en je resterende rust.',
            importance: Importance.low,
            priority: Priority.low,
            category: AndroidNotificationCategory.workout,
            playSound: false,
            enableVibration: false,
            silent: true,
            onlyAlertOnce: true,
            ongoing: true,
            autoCancel: false,
            showWhen: true,
            when: (resting ? restEndsAt : startedAt).millisecondsSinceEpoch,
            usesChronometer: true,
            chronometerCountDown: resting,
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: false,
            presentSound: false,
            presentBanner: false,
          ),
        ),
      );
    } on Object catch (error) {
      // A workout must never fail to start because a notification would not
      // go up.
      debugPrint('FitLog: workoutmelding niet getoond ($error)');
    }
  }

  /// Shows, or updates, the notification of a running cardio session. The time
  /// counts from [since], or stands still when that is null.
  Future<void> showCardio({
    required String title,
    required String body,
    required DateTime? since,
  }) async {
    try {
      await _plugin.show(
        id: cardioNotificationId,
        title: title,
        body: body,
        payload: cardioPayload,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _workoutChannelId,
            'Lopende workout',
            channelDescription:
                'Blijft staan zolang je workout bezig is, met je oefening, '
                'je set en je resterende rust.',
            importance: Importance.low,
            priority: Priority.low,
            category: AndroidNotificationCategory.workout,
            playSound: false,
            enableVibration: false,
            silent: true,
            onlyAlertOnce: true,
            ongoing: true,
            autoCancel: false,
            showWhen: since != null,
            when: since?.millisecondsSinceEpoch,
            usesChronometer: since != null,
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: false,
            presentSound: false,
            presentBanner: false,
          ),
        ),
      );
    } on Object catch (error) {
      debugPrint('FitLog: cardiomelding niet getoond ($error)');
    }
  }

  Future<void> cancelCardio() async {
    try {
      await _plugin.cancel(id: cardioNotificationId);
    } on Object catch (_) {
      // Nothing showing.
    }
  }

  /// Shows this morning's report, or replaces the one already there.
  ///
  /// Private on a locked screen: what it says is how you slept, and Android
  /// then shows only that FitLog has a notification, unless you allowed
  /// more.
  Future<void> showMorningReport({
    required String title,
    required String body,
  }) async {
    try {
      await _plugin.show(
        id: morningNotificationId,
        title: title,
        body: body,
        payload: morningPayload,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _morningChannelId,
            'Ochtendrapport',
            channelDescription:
                'Je slaapscore en wat er nog herstelt, elke ochtend op het '
                'uur dat je koos.',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            category: AndroidNotificationCategory.status,
            styleInformation: BigTextStyleInformation(body),
            visibility: NotificationVisibility.private,
            autoCancel: true,
          ),
          iOS: const DarwinNotificationDetails(presentAlert: true),
        ),
      );
    } on Object catch (error) {
      debugPrint('FitLog: ochtendrapport niet getoond ($error)');
    }
  }

  /// Shows the weekly review of the week from [start], or replaces the one
  /// already there. Private on a locked screen, like the morning report.
  Future<void> showWeekReview({
    required String title,
    required String body,
    required DateTime start,
  }) async {
    try {
      await _plugin.show(
        id: weekNotificationId,
        title: title,
        body: body,
        payload: '$weekPayloadPrefix${start.year}-${start.month}-${start.day}',
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _weekChannelId,
            'Weekoverzicht',
            channelDescription:
                'Je week op een rij, elke zondag om acht uur \'s avonds.',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            category: AndroidNotificationCategory.status,
            styleInformation: BigTextStyleInformation(body),
            visibility: NotificationVisibility.private,
            autoCancel: true,
          ),
          iOS: const DarwinNotificationDetails(presentAlert: true),
        ),
      );
    } on Object catch (error) {
      debugPrint('FitLog: weekoverzicht niet getoond ($error)');
    }
  }

  /// Shows what the coach said at a geplande prompt. Private on a locked
  /// screen, like the morning report: it is about your training.
  Future<void> showCoachMoment({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        payload: payload,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _promptChannelId,
            'Geplande prompts',
            channelDescription:
                'Wat de coach schrijft op een moment dat je instelde: na een '
                'tijd zonder training, op jouw dag en uur, en je maand.',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            category: AndroidNotificationCategory.status,
            styleInformation: BigTextStyleInformation(body),
            visibility: NotificationVisibility.private,
            autoCancel: true,
          ),
          iOS: const DarwinNotificationDetails(presentAlert: true),
        ),
      );
    } on Object catch (error) {
      debugPrint('FitLog: geplande prompt niet getoond ($error)');
    }
  }

  /// Plans a supplement reminder for [at]: the doses of one hour, with
  /// "Genomen" and "Over 30 min". [opensApp] with a PIN: "Genomen" then
  /// opens FitLog, which asks for it first.
  Future<void> scheduleSupplementReminder({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required String payload,
    required bool opensApp,
  }) async {
    if (!_timezoneReady) return;
    if (!at.isAfter(DateTime.now())) return;
    try {
      await _plugin.zonedSchedule(
        id: id,
        scheduledDate: tz.TZDateTime.from(at, tz.local),
        title: title,
        body: body,
        payload: payload,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _supplementChannelId,
            'Supplementen',
            channelDescription:
                'Herinnert je aan je supplementen, op het uur dat je koos.',
            importance: Importance.high,
            priority: Priority.high,
            category: AndroidNotificationCategory.reminder,
            styleInformation: BigTextStyleInformation(body),
            visibility: NotificationVisibility.private,
            autoCancel: true,
            actions: [
              AndroidNotificationAction(
                takenAction,
                'Genomen',
                showsUserInterface: opensApp,
              ),
              const AndroidNotificationAction(laterAction, 'Over 30 min'),
            ],
          ),
          iOS: const DarwinNotificationDetails(presentAlert: true),
        ),
        androidScheduleMode: await canTimeExactly()
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } on Object catch (error) {
      debugPrint('FitLog: supplementmelding niet gepland ($error)');
    }
  }

  /// Takes back every supplement reminder still to come, and those in the
  /// shade that [settled] says are no longer needed.
  Future<void> cancelSupplementReminders({
    bool Function(int id)? settled,
  }) async {
    try {
      for (final request in await _plugin.pendingNotificationRequests()) {
        if (isSupplementReminder(request.id)) {
          await _plugin.cancel(id: request.id);
        }
      }
      if (!Platform.isAndroid || settled == null) return;
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      for (final shown in await android?.getActiveNotifications() ?? const []) {
        final id = shown.id;
        if (id != null && isSupplementReminder(id) && settled(id)) {
          await _plugin.cancel(id: id);
        }
      }
    } on Object catch (error) {
      debugPrint('FitLog: supplementmeldingen niet ingetrokken ($error)');
    }
  }

  /// Plans the reminder to log what you ate at [at] (DECISIONS 333).
  Future<void> scheduleNutritionReminder({
    required int id,
    required DateTime at,
  }) async {
    if (!_timezoneReady) return;
    if (!at.isAfter(DateTime.now())) return;
    try {
      await _plugin.zonedSchedule(
        id: id,
        scheduledDate: tz.TZDateTime.from(at, tz.local),
        title: 'Voeding',
        body: 'Nog niets ingevuld vandaag.',
        payload: nutritionPayload,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _nutritionChannelId,
            'Voeding',
            channelDescription:
                'Herinnert je eraan te loggen wat je at, als je die dag nog '
                'niets invulde.',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            category: AndroidNotificationCategory.reminder,
            visibility: NotificationVisibility.private,
            autoCancel: true,
          ),
          iOS: DarwinNotificationDetails(presentAlert: true),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } on Object catch (error) {
      debugPrint('FitLog: voedingsmelding niet gepland ($error)');
    }
  }

  /// Whether the reminder to log can be seen: notifications allowed, and
  /// its own channel not turned off in Android (DECISIONS 333). A channel
  /// that does not exist yet is not blocked.
  Future<bool> get nutritionAllowed async {
    if (!await isAllowed) return false;
    if (!Platform.isAndroid) return true;
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final channels = await android?.getNotificationChannels() ?? const [];
      for (final channel in channels) {
        if (channel.id == _nutritionChannelId) {
          return channel.importance != Importance.none;
        }
      }
      return true;
    } on Object {
      return true;
    }
  }

  /// Takes back every nutrition reminder still to come, and the one in the
  /// shade when [shown] says so.
  Future<void> cancelNutritionReminders({bool shown = false}) async {
    try {
      for (final request in await _plugin.pendingNotificationRequests()) {
        if (isNutritionReminder(request.id)) {
          await _plugin.cancel(id: request.id);
        }
      }
      if (!shown || !Platform.isAndroid) return;
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      for (final active
          in await android?.getActiveNotifications() ?? const []) {
        final id = active.id;
        if (id != null && isNutritionReminder(id)) {
          await _plugin.cancel(id: id);
        }
      }
    } on Object catch (error) {
      debugPrint('FitLog: voedingsmeldingen niet ingetrokken ($error)');
    }
  }

  /// Says once that a supplement is nearly gone.
  Future<void> showSupplementLowStock({
    required int id,
    required String title,
    required String body,
  }) async {
    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        payload: supplementPayloadPrefix,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _supplementChannelId,
            'Supplementen',
            channelDescription:
                'Herinnert je aan je supplementen, op het uur dat je koos.',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            category: AndroidNotificationCategory.reminder,
            visibility: NotificationVisibility.private,
            autoCancel: true,
          ),
          iOS: const DarwinNotificationDetails(presentAlert: true),
        ),
      );
    } on Object catch (error) {
      debugPrint('FitLog: bijna-op-melding niet getoond ($error)');
    }
  }

  /// Whether the notification with [id] is in the shade right now.
  Future<bool> isShowing(int id) async {
    if (!Platform.isAndroid) return false;
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final active = await android?.getActiveNotifications() ?? const [];
      return active.any((n) => n.id == id);
    } on Object {
      return false;
    }
  }

  /// Whether the weekly review is in the notification shade right now.
  Future<bool> get weekReviewShowing async {
    if (!Platform.isAndroid) return false;
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final active = await android?.getActiveNotifications() ?? const [];
      return active.any((n) => n.id == weekNotificationId);
    } on Object {
      return false;
    }
  }

  /// Whether a morning report is in the notification shade right now - the
  /// one that says it waits for an unlock, most likely.
  Future<bool> get morningReportShowing async {
    if (!Platform.isAndroid) return false;
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final active = await android?.getActiveNotifications() ?? const [];
      return active.any((n) => n.id == morningNotificationId);
    } on Object {
      return false;
    }
  }

  Future<void> cancelWorkout() async {
    try {
      await _plugin.cancel(id: workoutNotificationId);
    } on Object catch (_) {
      // Nothing showing.
    }
  }

  /// Schedules the "rest is over" notification for [endsAt].
  ///
  /// The countdown itself is derived from the stored end timestamp, so this is
  /// only the nudge for when the app is not on screen.
  Future<void> scheduleRestFinished({
    required DateTime endsAt,
    required String exerciseName,
    bool withSound = true,
  }) async {
    await cancelRestFinished();
    if (!_timezoneReady) return;
    if (!endsAt.isAfter(DateTime.now())) return;

    try {
      await _plugin.zonedSchedule(
        id: restTimerNotificationId,
        scheduledDate: tz.TZDateTime.from(endsAt, tz.local),
        title: 'Rust voorbij',
        body: 'Tijd voor je volgende set: $exerciseName',
        notificationDetails: withSound
            ? _restDetails
            : const NotificationDetails(
                android: AndroidNotificationDetails(
                  _channelId,
                  'Rusttimer',
                  channelDescription: 'Meldt wanneer je rustpauze voorbij is.',
                  importance: Importance.high,
                  priority: Priority.high,
                  playSound: false,
                  enableVibration: true,
                ),
                iOS: DarwinNotificationDetails(presentSound: false),
              ),
        // On the second when the user allowed it; otherwise Android picks
        // the moment, close to it. Asking for exact without the permission
        // throws, and then nothing would come at all.
        androidScheduleMode: await canTimeExactly()
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } on Object catch (error) {
      // The in-app timer still works.
      debugPrint('FitLog: rusttimermelding niet gepland ($error)');
    }
  }

  Future<void> cancelRestFinished() async {
    try {
      await _plugin.cancel(id: restTimerNotificationId);
    } on Object catch (_) {
      // Nothing scheduled.
    }
  }
}

/// A button in a supplement reminder, tapped while FitLog is not running:
/// an isolate of its own, without the database (DECISIONS 315).
@pragma('vm:entry-point')
Future<void> supplementActionInBackground(NotificationResponse response) async {
  DartPluginRegistrant.ensureInitialized();
  await NotificationService.instance.initialise();
  await NotificationService.instance.handleSupplementAction(response);
}
