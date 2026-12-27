package be.fitlog.app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.graphics.drawable.Icon
import android.os.Build

/**
 * What the two notices that call you share - your rest is over, your cardio
 * goal is reached: the channel with a sound and the one without, how long they
 * stay, and the alarm that brings them.
 *
 * Two channels, because Android fixes the sound of one when it is made: the
 * switch in FitLog did nothing once the channel stood (DECISIONS 388).
 */
object NoticeSignal {
    private const val LOUD = "fitlog_signal"
    private const val QUIET = "fitlog_signal_quiet"

    /** The one channel there was before; blocked there stays blocked here. */
    private const val OLD = "fitlog_rest_timer"

    /** Long enough to find your phone; after that it only repeats the notice
     *  that stands while you train. */
    private const val STAYS_MS = 120_000L

    fun builder(context: Context, sound: Boolean): Notification.Builder {
        channels(context)
        return Notification.Builder(context, if (sound) LOUD else QUIET)
            .setSmallIcon(R.drawable.ic_stat_fitlog)
            .setColor(WorkoutLiveNotice.ACCENT)
            .setCategory(Notification.CATEGORY_ALARM)
            .setAutoCancel(true)
            .setTimeoutAfter(STAYS_MS)
    }

    private fun channels(context: Context) {
        val manager = context.getSystemService(NotificationManager::class.java)
        if (manager.getNotificationChannel(LOUD) != null) return
        val importance =
            if (manager.getNotificationChannel(OLD)?.importance == NotificationManager.IMPORTANCE_NONE) {
                NotificationManager.IMPORTANCE_NONE
            } else {
                NotificationManager.IMPORTANCE_HIGH
            }
        val loud = NotificationChannel(LOUD, "Einde rust en cardiodoel", importance).apply {
            description = "Meldt dat je rust voorbij is of je cardiodoel gehaald."
            enableVibration(true)
        }
        val quiet = NotificationChannel(QUIET, "Einde rust en cardiodoel, zonder geluid", importance).apply {
            description = "Hetzelfde, met Geluid bij einde rust uit in FitLog."
            setSound(null, null)
            enableVibration(true)
        }
        manager.createNotificationChannel(loud)
        manager.createNotificationChannel(quiet)
        manager.deleteNotificationChannel(OLD)
    }

    fun canBeExact(context: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            context.getSystemService(AlarmManager::class.java)?.canScheduleExactAlarms() == true

    /** Wakes the phone at [at]: to the second when that is allowed (Meldingen
     *  op tijd), otherwise when Android gets round to it. */
    fun alarm(context: Context, at: Long, pending: PendingIntent) {
        val alarms = context.getSystemService(AlarmManager::class.java) ?: return
        if (canBeExact(context)) {
            alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pending)
        } else {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pending)
        }
    }

    /**
     * With a PIN on FitLog, a button asks for the phone to be unlocked
     * first: from the lock screen anyone could tick a set off or change it
     * otherwise (DECISIONS 263). Without one, a set is ticked off from the
     * lock screen, between two of them.
     */
    fun button(
        context: Context,
        label: String,
        pending: PendingIntent,
        behindPin: Boolean,
    ): Notification.Action =
        Notification.Action.Builder(
            Icon.createWithResource(context, R.drawable.ic_stat_fitlog),
            label,
            pending,
        ).apply {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                setAuthenticationRequired(behindPin)
            }
        }.build()
}
