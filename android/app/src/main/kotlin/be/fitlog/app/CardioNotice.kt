package be.fitlog.app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

/**
 * The notification that stands while a cardio session runs, laid out like the
 * one of a workout: the time, a bar to the goal, Pauze and Stop - and a signal
 * when the goal is reached (DECISIONS 388).
 *
 * What it shows comes from Dart (`cardioNoticePayload`), and rides along in
 * its alarms: the bar and the signal go on when Android closed FitLog.
 */
object CardioNotice {
    /** The plugin used the same id; posting here replaces what it put up. */
    private const val NOTIFICATION_ID = 1005
    private const val GOAL_NOTIFICATION_ID = 1006

    const val ACTION_TOGGLE = "be.fitlog.app.cardio.TOGGLE"
    const val ACTION_GOAL = "be.fitlog.app.cardio.GOAL"
    const val ACTION_BAR = "be.fitlog.app.cardio.BAR"
    const val EXTRA_NOTICE = "notice"

    /** The bar moves this often, and only while the screen is on. */
    private const val BAR_EVERY_MS = 60_000L
    private const val BAR_PARTS = 1000

    /** Dart's side, while the app runs; null once the engine is gone. */
    @Volatile
    var dart: MethodChannel? = null

    fun show(context: Context, json: String) {
        val notice = JSONObject(json)
        val goalAt = notice.time("goalAt")
        if (goalAt == null || goalAt > System.currentTimeMillis()) {
            // Paused, or a goal further away than it was: not reached.
            manager(context).cancel(GOAL_NOTIFICATION_ID)
        }
        val goal = pending(context, ACTION_GOAL, json)
        if (goalAt != null && goalAt > System.currentTimeMillis()) {
            NoticeSignal.alarm(context, goalAt, goal)
        } else {
            alarms(context)?.cancel(goal)
        }
        post(context, json)
    }

    fun cancel(context: Context) {
        for (action in listOf(ACTION_GOAL, ACTION_BAR)) {
            PendingIntent.getBroadcast(
                context,
                0,
                Intent(context, WorkoutActionReceiver::class.java).setAction(action),
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
            )?.let { alarms(context)?.cancel(it) }
        }
        manager(context).cancel(NOTIFICATION_ID)
        manager(context).cancel(GOAL_NOTIFICATION_ID)
    }

    /** The goal is reached: FitLog says it itself while you look at it. */
    fun goal(context: Context, json: String) {
        post(context, json)
        val side = dart
        if (FitLogActivity.inSight && side != null) {
            side.invokeMethod("goal", null)
            return
        }
        val notice = JSONObject(json)
        manager(context).notify(
            GOAL_NOTIFICATION_ID,
            NoticeSignal.builder(context, notice.optBoolean("sound", true))
                .setContentTitle("Doel gehaald")
                .setContentText(notice.getString("goal"))
                .setContentIntent(open(context))
                .addAction(stop(context, notice))
                .build(),
        )
    }

    /** The app is gone, and Pauze has nothing to write to. */
    fun closed(context: Context) {
        manager(context).notify(
            NOTIFICATION_ID,
            WorkoutLiveNotice.base(context)
                .setContentTitle("FitLog is gesloten")
                .setContentText("Tik om je cardio verder te zetten.")
                .setShowWhen(false)
                .setUsesChronometer(false)
                .setContentIntent(open(context))
                .build(),
        )
    }

    fun post(context: Context, json: String) {
        val notice = JSONObject(json)
        val now = System.currentTimeMillis()
        val since = notice.time("since")
        val goalAt = notice.time("goalAt")
        val reached = goalAt != null && goalAt <= now

        val builder = WorkoutLiveNotice.base(context)
            .setContentTitle(notice.getString("title"))
            .setContentText(notice.getString(if (reached) "reached" else "body"))
            .setContentIntent(open(context))
        if (since == null) {
            builder.setShowWhen(false).setUsesChronometer(false)
        } else {
            builder.setWhen(since)
        }

        // Between two looks the bar has to move by itself. Without exact
        // alarms Android would let it stand still for ten minutes: no bar then
        // rather than a wrong one.
        val moves = since != null && goalAt != null && !reached
        val exact = NoticeSignal.canBeExact(context)
        val part = if (notice.isNull("part")) null else notice.getDouble("part")
        if (part != null && (!moves || exact)) {
            val done = when {
                reached -> 1.0
                goalAt == null -> part
                else -> {
                    val at = notice.getLong("at")
                    val went = (now - at).toDouble() / (goalAt - at).coerceAtLeast(1)
                    part + (1 - part) * went.coerceIn(0.0, 1.0)
                }
            }
            bar(context, builder, (done * BAR_PARTS).toInt())
        }

        val behindPin = notice.optBoolean("behindPin")
        builder.addAction(
            NoticeSignal.button(
                context,
                if (since == null) "Verder" else "Pauze",
                PendingIntent.getBroadcast(
                    context,
                    0,
                    Intent(context, WorkoutActionReceiver::class.java)
                        .setAction(ACTION_TOGGLE)
                        .putExtra(WorkoutLiveNotice.EXTRA_SET_ID, notice.getString("id")),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
                behindPin,
            ),
        )
        builder.addAction(stop(context, notice))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA) {
            builder.extras.putBoolean("android.requestPromotedOngoing", true)
        }

        val next = pending(context, ACTION_BAR, json)
        if (moves && part != null && exact) {
            // Not a wake-up: with the screen off nobody sees the bar.
            alarms(context)?.setExact(
                AlarmManager.RTC,
                minOf(now + BAR_EVERY_MS, goalAt!!),
                next,
            )
        } else {
            alarms(context)?.cancel(next)
        }
        manager(context).notify(NOTIFICATION_ID, builder.build())
    }

    private fun bar(context: Context, builder: Notification.Builder, done: Int) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA) {
            builder.setStyle(
                Notification.ProgressStyle()
                    .addProgressSegment(
                        Notification.ProgressStyle.Segment(BAR_PARTS).setColor(WorkoutLiveNotice.ACCENT),
                    )
                    .setProgress(done)
                    .setProgressTrackerIcon(
                        Icon.createWithResource(context, R.drawable.ic_progress_tracker),
                    ),
            )
        } else {
            builder.setProgress(BAR_PARTS, done, false)
        }
    }

    /** Stop asks for the numbers on the machine, so it opens the app. */
    private fun stop(context: Context, notice: JSONObject) = NoticeSignal.button(
        context,
        "Stop",
        HomeWidgets.open(context, HomeWidgets.CODE_CARDIO_STOP, "cardio-stop"),
        notice.optBoolean("behindPin"),
    )

    private fun open(context: Context) =
        HomeWidgets.open(context, HomeWidgets.CODE_CARDIO, "cardio")

    private fun pending(context: Context, action: String, json: String) =
        PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, WorkoutActionReceiver::class.java)
                .setAction(action)
                .putExtra(EXTRA_NOTICE, json),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    private fun JSONObject.time(name: String): Long? = if (isNull(name)) null else getLong(name)

    private fun alarms(context: Context) = context.getSystemService(AlarmManager::class.java)

    private fun manager(context: Context) =
        context.getSystemService(NotificationManager::class.java)
}
