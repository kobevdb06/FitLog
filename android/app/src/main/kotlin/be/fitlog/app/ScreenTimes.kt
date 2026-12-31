package be.fitlog.app

import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * When the screen of this phone went on and off, for the night FitLog fills
 * in by itself (DECISIONS 405).
 *
 * Android keeps this list itself for a few days; nothing of FitLog runs in
 * the night. The same list says which apps were open. Those lines are passed
 * over here, in the loop that reads them: they never reach the app, and
 * nothing of them is stored.
 */
object ScreenTimes {
    private val main = Handler(Looper.getMainLooper())

    fun attach(activity: FitLogActivity, messenger: BinaryMessenger) {
        MethodChannel(messenger, "be.fitlog.app/screen").setMethodCallHandler { call, result ->
            onCall(activity, call, result)
        }
    }

    private fun onCall(activity: FitLogActivity, call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            // The screen itself is in the list since Android 9.
            "supported" -> result.success(Build.VERSION.SDK_INT >= Build.VERSION_CODES.P)
            "access" -> result.success(hasAccess(activity))
            "askAccess" -> {
                val app = Uri.fromParts("package", activity.packageName, null)
                // FitLog's own line where the phone knows that page, the
                // whole list otherwise.
                result.success(
                    open(activity, Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS, app)) ||
                        open(activity, Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)),
                )
            }
            "appInfo" -> result.success(
                open(
                    activity,
                    Intent(
                        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.fromParts("package", activity.packageName, null),
                    ),
                ),
            )
            "times" -> {
                val from = call.argument<Number>("from")!!.toLong()
                val to = call.argument<Number>("to")!!.toLong()
                val context = activity.applicationContext
                // Days of events: off the main thread, answering on it.
                Thread {
                    try {
                        val times = read(context, from, to)
                        main.post { result.success(times) }
                    } catch (error: Exception) {
                        main.post { result.error("times", error.message, null) }
                    }
                }.start()
            }
            else -> result.notImplemented()
        }
    }

    private fun open(activity: FitLogActivity, intent: Intent): Boolean =
        try {
            activity.startActivity(intent)
            true
        } catch (error: ActivityNotFoundException) {
            false
        }

    private fun hasAccess(context: Context): Boolean {
        val ops = context.getSystemService(AppOpsManager::class.java) ?: return false
        @Suppress("DEPRECATION")
        val mode = ops.checkOpNoThrow(
            AppOpsManager.OPSTR_GET_USAGE_STATS,
            Process.myUid(),
            context.packageName,
        )
        return mode == AppOpsManager.MODE_ALLOWED
    }

    /**
     * The moments the screen changed, oldest first: the time itself when it
     * went on, the time as a negative number when it went off.
     */
    private fun read(context: Context, from: Long, to: Long): LongArray {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) return LongArray(0)
        val usage = context.getSystemService(UsageStatsManager::class.java)
            ?: return LongArray(0)
        // Null while the phone was not unlocked since it started.
        val events = usage.queryEvents(from, to) ?: return LongArray(0)
        val found = ArrayList<Long>()
        val event = UsageEvents.Event()
        while (events.getNextEvent(event)) {
            when (event.eventType) {
                UsageEvents.Event.SCREEN_INTERACTIVE -> found += event.timeStamp
                UsageEvents.Event.SCREEN_NON_INTERACTIVE,
                // Switched off, or empty: a dark screen as well.
                UsageEvents.Event.DEVICE_SHUTDOWN,
                -> found += -event.timeStamp
            }
        }
        return found.toLongArray()
    }
}
