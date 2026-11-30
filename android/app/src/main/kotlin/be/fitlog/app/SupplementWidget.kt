package be.fitlog.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.Calendar

/**
 * Today's supplements on the home screen (DECISIONS 319): how many of
 * today's doses are taken, the next hour, and a button to take it.
 *
 * It shows counts and hours, never a name: the home screen is outside the
 * PIN. And it never opens the logbook, which is encrypted and shut while
 * FitLog is locked. The app hands it a plan - today and the week ahead -
 * each time it plans the reminders; the widget draws from that alone.
 */
class SupplementWidget : AppWidgetProvider() {

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) manager.updateAppWidget(id, views(context))
    }

    companion object {
        private const val PREFS = "fitlog_supplement_widget"
        private const val PLAN = "plan"
        const val ACTION_TAKEN = "be.fitlog.app.SUPPLEMENT_TAKEN"
        const val EXTRA_DAY = "day"
        const val EXTRA_MINUTE = "minute"

        /** On the intent that opens FitLog from the widget: where to. */
        const val EXTRA_OPEN = "be.fitlog.app.OPEN"

        /** The hour a training day turns, as in the app. */
        private const val DAY_START_HOUR = 4

        fun store(context: Context, plan: String) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit().putString(PLAN, plan).apply()
            refresh(context)
        }

        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, SupplementWidget::class.java))
            for (id in ids) manager.updateAppWidget(id, views(context))
        }

        private fun plan(context: Context): JSONObject? =
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .getString(PLAN, null)
                ?.let { runCatching { JSONObject(it) }.getOrNull() }

        /** The training day now, yyyymmdd: before four it is still yesterday. */
        private fun today(): Int {
            val now = Calendar.getInstance()
            if (now.get(Calendar.HOUR_OF_DAY) < DAY_START_HOUR) now.add(Calendar.DAY_OF_MONTH, -1)
            return now.get(Calendar.YEAR) * 10000 +
                (now.get(Calendar.MONTH) + 1) * 100 +
                now.get(Calendar.DAY_OF_MONTH)
        }

        private fun clock(minute: Int): String =
            "%02d:%02d".format((minute / 60) % 24, minute % 60)

        private fun openApp(context: Context): PendingIntent =
            PendingIntent.getActivity(
                context,
                0,
                Intent(context, FitLogActivity::class.java)
                    .putExtra(EXTRA_OPEN, "supplements")
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )

        private fun views(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.supplement_widget)
            val open = openApp(context)
            views.setOnClickPendingIntent(R.id.supplement_widget_root, open)
            views.setViewVisibility(R.id.supplement_widget_action, View.GONE)

            val plan = plan(context)
            if (plan == null) {
                views.setTextViewText(R.id.supplement_widget_count, "–")
                views.setTextViewText(R.id.supplement_widget_next, "Open FitLog")
                return views
            }
            if (plan.optBoolean("empty")) {
                views.setTextViewText(R.id.supplement_widget_count, "Nog geen")
                views.setTextViewText(R.id.supplement_widget_next, "Voeg ze toe in FitLog")
                return views
            }
            val day = today()
            val today = plan.optJSONObject("days")?.optJSONObject(day.toString())
            if (today == null) {
                // A plan older than a week: FitLog has not been opened since.
                views.setTextViewText(R.id.supplement_widget_count, "–")
                views.setTextViewText(R.id.supplement_widget_next, "Open FitLog om bij te werken")
                return views
            }
            val total = today.optInt("total")
            val taken = today.optInt("taken")
            if (total == 0) {
                views.setTextViewText(R.id.supplement_widget_count, "Vandaag")
                views.setTextViewText(R.id.supplement_widget_next, "niets te nemen")
                return views
            }
            views.setTextViewText(R.id.supplement_widget_count, "$taken van $total")

            val slots = today.optJSONArray("slots") ?: JSONArray()
            var next: Int? = null
            for (i in 0 until slots.length()) {
                val slot = slots.optJSONObject(i) ?: continue
                if (slot.optInt("open") > 0) {
                    next = slot.optInt("minute")
                    break
                }
            }
            if (next == null) {
                views.setTextViewText(
                    R.id.supplement_widget_next,
                    if (taken >= total) "Alles genomen" else "Na je workout nog",
                )
                return views
            }
            views.setTextViewText(R.id.supplement_widget_next, "Volgende ${clock(next)}")
            views.setViewVisibility(R.id.supplement_widget_action, View.VISIBLE)
            if (plan.optBoolean("pin")) {
                // With a PIN, nobody ticks off without it: the button opens
                // FitLog, as Genomen in a reminder does.
                views.setTextViewText(R.id.supplement_widget_action, "Afvinken in FitLog")
                views.setOnClickPendingIntent(R.id.supplement_widget_action, open)
            } else {
                views.setTextViewText(R.id.supplement_widget_action, "${clock(next)} genomen")
                views.setOnClickPendingIntent(
                    R.id.supplement_widget_action,
                    PendingIntent.getBroadcast(
                        context,
                        day * 10 + 1,
                        Intent(context, SupplementWidgetActionReceiver::class.java)
                            .setAction(ACTION_TAKEN)
                            .putExtra(EXTRA_DAY, day)
                            .putExtra(EXTRA_MINUTE, next),
                        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                    ),
                )
            }
            return views
        }

        /**
         * The doses of [minute] on [day] taken now: noted where a tick from a
         * reminder goes, for FitLog to write in when it opens, and drawn at
         * once.
         */
        fun taken(context: Context, day: Int, minute: Int) {
            val file = File(context.getDir("flutter", Context.MODE_PRIVATE), "supplement-ticks.json")
            val ticks = runCatching { JSONArray(file.readText()) }.getOrElse { JSONArray() }
            ticks.put(
                JSONObject()
                    .put("day", day)
                    .put("minute", minute)
                    .put("at", System.currentTimeMillis()),
            )
            file.writeText(ticks.toString())

            val plan = plan(context) ?: return
            val today = plan.optJSONObject("days")?.optJSONObject(day.toString()) ?: return
            val slots = today.optJSONArray("slots") ?: return
            for (i in 0 until slots.length()) {
                val slot = slots.optJSONObject(i) ?: continue
                if (slot.optInt("minute") != minute) continue
                today.put("taken", today.optInt("taken") + slot.optInt("open"))
                slot.put("open", 0)
            }
            store(context, plan.toString())
        }
    }
}

/** "… genomen" on the widget: FitLog's own button, no other app's. */
class SupplementWidgetActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != SupplementWidget.ACTION_TAKEN) return
        val day = intent.getIntExtra(SupplementWidget.EXTRA_DAY, 0)
        val minute = intent.getIntExtra(SupplementWidget.EXTRA_MINUTE, -1)
        if (day == 0 || minute < 0) return
        SupplementWidget.taken(context.applicationContext, day, minute)
    }
}
