package be.fitlog.app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent

/**
 * "Rust voorbij", with the set that comes next and Klaar to tick it off
 * (DECISIONS 388).
 *
 * Its words ride along in the alarm, so it says the same when Android closed
 * FitLog meanwhile.
 */
object RestOverNotice {
    /** The plugin used the same id; a new one replaces what it put up. */
    private const val NOTIFICATION_ID = 1001

    const val ACTION = "be.fitlog.app.workout.REST_DONE"
    private const val EXTRA_TEXT = "text"
    private const val EXTRA_SOUND = "sound"
    private const val EXTRA_BEHIND_PIN = "behindPin"

    private class Planned(val endsAt: Long, val exercise: String, val sound: Boolean)

    private var planned: Planned? = null

    fun schedule(context: Context, endsAt: Long, exercise: String, sound: Boolean) {
        manager(context).cancel(NOTIFICATION_ID)
        planned = Planned(endsAt, exercise, sound)
        // The next set as the standing notice has it; when a tick just began
        // this rest, that comes a moment later, through [follow].
        follow(context, WorkoutLiveNotice.latest)
    }

    /** The standing notice changed: the words of the one to come with it. */
    fun follow(context: Context, notice: Map<*, *>?) {
        val plan = planned ?: return
        if (plan.endsAt <= System.currentTimeMillis()) return
        val set = notice?.get("set") as? Map<*, *>
        val intent = intent(context).putExtra(EXTRA_SOUND, plan.sound)
        if (set == null) {
            intent.putExtra(EXTRA_TEXT, plan.exercise)
        } else {
            intent
                .putExtra(EXTRA_TEXT, WorkoutLiveNotice.line(set["exercise"], set["label"], set["values"]))
                .putExtra(EXTRA_BEHIND_PIN, notice["behindPin"] == true)
            if (set["outside"] == true) {
                intent.putExtra(WorkoutLiveNotice.EXTRA_SET_ID, set["id"] as String)
            }
        }
        NoticeSignal.alarm(
            context,
            plan.endsAt,
            PendingIntent.getBroadcast(
                context,
                5,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            ),
        )
    }

    /** No rest to come any more, and nothing left of the one that was. */
    fun cancel(context: Context) {
        planned = null
        PendingIntent.getBroadcast(
            context,
            5,
            intent(context),
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        )?.let { context.getSystemService(AlarmManager::class.java)?.cancel(it) }
        manager(context).cancel(NOTIFICATION_ID)
    }

    /** The rest is over: what [intent] carried, on screen. */
    fun show(context: Context, intent: Intent) {
        planned = null
        val text = intent.getStringExtra(EXTRA_TEXT) ?: return
        val builder = NoticeSignal.builder(context, intent.getBooleanExtra(EXTRA_SOUND, true))
            .setContentTitle("Rust voorbij")
            .setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text))
            .setContentIntent(HomeWidgets.open(context, HomeWidgets.CODE_REST, "resume"))
        intent.getStringExtra(WorkoutLiveNotice.EXTRA_SET_ID)?.let { setId ->
            builder.addAction(
                NoticeSignal.button(
                    context,
                    "Klaar",
                    WorkoutLiveNotice.tickIntent(context, 6, setId),
                    intent.getBooleanExtra(EXTRA_BEHIND_PIN, false),
                ),
            )
        }
        manager(context).notify(NOTIFICATION_ID, builder.build())
    }

    private fun intent(context: Context) =
        Intent(context, WorkoutActionReceiver::class.java).setAction(ACTION)

    private fun manager(context: Context) =
        context.getSystemService(NotificationManager::class.java)
}
