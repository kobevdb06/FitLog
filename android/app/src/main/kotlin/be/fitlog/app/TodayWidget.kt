package be.fitlog.app

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.res.Configuration
import android.graphics.Typeface
import android.os.Bundle
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/**
 * Today's training on the home screen (DECISIONS 377): what is on, a button
 * that starts it, and while a workout runs, the way back to it.
 *
 * It never opens the logbook, which is encrypted and shut while FitLog is
 * locked. The app hands it the words for today and the week ahead; here they
 * are only laid out. With a PIN on FitLog there is no name among them.
 */
class TodayWidget : AppWidgetProvider() {

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) manager.updateAppWidget(id, views(context, manager, id))
    }

    /** Made larger or smaller: another layout, or more exercises on it. */
    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        options: Bundle,
    ) = manager.updateAppWidget(id, views(context, manager, id))

    companion object {
        private const val PREFS = "fitlog_today_widget"
        private const val PLAN = "plan"

        /** The hour a training day turns, as in the app. */
        private const val DAY_START_HOUR = 4

        /**
         * Narrower than this, the button goes under the words. Grows with the
         * text: large letters need the room beside the button sooner.
         */
        private const val WIDE_DP = 230f

        /** The size of the grey line, which says how far the text is enlarged. */
        private const val SUB_SP = 14f

        /** The padding around it, as in the layouts. */
        private const val PADDING_DP = 32
        private const val SMALL_PADDING_DP = 28

        private const val SMALL_TITLE_SP = 22f

        fun store(context: Context, plan: String?) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().apply {
                if (plan == null) remove(PLAN) else putString(PLAN, plan)
            }.apply()
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, TodayWidget::class.java))
            for (id in ids) manager.updateAppWidget(id, views(context, manager, id))
        }

        /** The training day now, yyyymmdd: before four it is still yesterday. */
        private fun today(): String {
            val now = Calendar.getInstance()
            if (now.get(Calendar.HOUR_OF_DAY) < DAY_START_HOUR) now.add(Calendar.DAY_OF_MONTH, -1)
            return (
                now.get(Calendar.YEAR) * 10000 +
                    (now.get(Calendar.MONTH) + 1) * 100 +
                    now.get(Calendar.DAY_OF_MONTH)
                ).toString()
        }

        /** What to show: the workout that runs, else today. */
        private fun words(context: Context): JSONObject {
            val plan = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .getString(PLAN, null)
                ?.let { runCatching { JSONObject(it) }.getOrNull() }
            return plan?.optJSONObject("running")
                ?: plan?.optJSONObject("days")?.optJSONObject(today())
                // Never filled, or a plan older than a week.
                ?: JSONObject()
                    .put("title", "FitLog")
                    .put("sub", "Open de app om bij te werken")
                    .put("small", "Open de app")
                    .put("button", JSONObject().put("label", "Open").put("quiet", true))
        }

        private fun views(context: Context, manager: AppWidgetManager, id: Int): RemoteViews {
            val options = manager.getAppWidgetOptions(id)
            val upright = context.resources.configuration.orientation !=
                Configuration.ORIENTATION_LANDSCAPE
            // A launcher gives the size held upright as min wide, max high.
            val width = options.getInt(
                if (upright) {
                    AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH
                } else {
                    AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH
                },
            ).takeIf { it > 0 } ?: 300
            val height = options.getInt(
                if (upright) {
                    AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT
                } else {
                    AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT
                },
            ).takeIf { it > 0 } ?: 150
            val words = words(context)
            val wide = width >= WIDE_DP * sp(context, SUB_SP) / SUB_SP
            val views = RemoteViews(
                context.packageName,
                if (wide) R.layout.today_widget_wide else R.layout.today_widget_small,
            )
            views.setOnClickPendingIntent(
                R.id.today_widget_root,
                HomeWidgets.open(context, HomeWidgets.CODE_TODAY, null),
            )
            views.setTextViewText(R.id.today_widget_title, words.optString("title"))
            views.setTextViewText(
                R.id.today_widget_sub,
                words.optString(if (wide) "sub" else "small"),
            )
            button(context, views, words.optJSONObject("button"))
            if (wide) {
                wide(context, views, words, width - PADDING_DP, height - PADDING_DP)
            } else {
                small(context, views, words, width - SMALL_PADDING_DP, height - SMALL_PADDING_DP)
            }
            return views
        }

        private fun button(context: Context, views: RemoteViews, button: JSONObject?) {
            val quiet = button?.optBoolean("quiet") == true
            show(views, R.id.today_widget_button, button != null && !quiet)
            show(views, R.id.today_widget_quiet, button != null && quiet)
            if (button == null) return
            val target = button.optString("open").takeIf { it.isNotEmpty() }
            val label = button.optString("label")
            val tap = HomeWidgets.open(context, HomeWidgets.CODE_TODAY_BUTTON, target)
            if (quiet) {
                views.setTextViewText(R.id.today_widget_quiet, label)
                views.setOnClickPendingIntent(R.id.today_widget_quiet, tap)
            } else {
                views.setTextViewText(R.id.today_widget_label, label)
                views.setOnClickPendingIntent(R.id.today_widget_button, tap)
                show(views, R.id.today_widget_play, target?.startsWith("start:") == true)
            }
        }

        /** The button always has its place; a line that does not fit goes. */
        private fun small(
            context: Context,
            views: RemoteViews,
            words: JSONObject,
            width: Int,
            height: Int,
        ) {
            val title = words.optString("title")
            val sub = words.optString("small")
            val line = words.optString("smallLine")
            show(views, R.id.today_widget_line, line.isNotEmpty())
            views.setTextViewText(R.id.today_widget_line, line)

            // Smaller when the longest word would be broken in two.
            val longest = title.split(' ').maxOf { textWidth(context, it, SMALL_TITLE_SP, true) }
            val size = (SMALL_TITLE_SP * width * 0.93f / longest).coerceIn(14f, SMALL_TITLE_SP)
            views.setTextViewTextSize(R.id.today_widget_title, TypedValue.COMPLEX_UNIT_SP, size)

            val below = when {
                words.has("button") -> 48f + 6f
                line.isNotEmpty() -> sp(context, 14f) * LINE
                else -> 0f
            }
            val titleLines = if (textWidth(context, title, size, true) > width) 2 else 1
            val subLines = if (textWidth(context, sub, 14f, false) > width) 2 else 1
            val needed = titleLines * sp(context, size) * LINE + 3 +
                subLines * sp(context, 14f) * LINE
            show(views, R.id.today_widget_sub, needed + below <= height)
        }

        /** The line under it, as far as there is room for it. */
        private fun wide(
            context: Context,
            views: RemoteViews,
            words: JSONObject,
            width: Int,
            height: Int,
        ) {
            show(views, R.id.today_widget_check, words.optBoolean("done"))
            // Said shorter where it does not fit beside the tick or the button.
            val room = width - beside(context, words)
            fun fit(id: Int, long: String, short: String, size: Float, bold: Boolean) {
                val shorter = words.optString(short)
                if (shorter.isNotEmpty() &&
                    textWidth(context, words.optString(long), size, bold) > room
                ) {
                    views.setTextViewText(id, shorter)
                }
            }
            fit(R.id.today_widget_title, "title", "shortTitle", 24f, true)
            fit(R.id.today_widget_sub, "sub", "small", 14f, false)
            val progress = words.optJSONArray("progress")
            show(views, R.id.today_widget_progress, progress != null)
            if (progress != null) {
                views.setProgressBar(
                    R.id.today_widget_progress,
                    progress.optInt(1),
                    progress.optInt(0),
                    false,
                )
            }

            // The name and the line under it, or the button beside them; and
            // between that and the last line, the rule or the bar.
            val top = maxOf(48f, sp(context, 24f + 14f) * LINE + 3)
            val line = sp(context, LINE_SP) * LINE
            val lines = ((height - top - 21) / line).toInt().coerceIn(0, 2)
            val text = when {
                lines == 0 -> ""
                words.has("names") -> names(
                    context,
                    words.getJSONArray("names"),
                    words.optInt("amount"),
                    width,
                    lines,
                )
                else -> words.optString("line")
            }
            show(views, R.id.today_widget_rule, text.isNotEmpty() && progress == null)
            show(views, R.id.today_widget_line, text.isNotEmpty())
            views.setTextViewText(R.id.today_widget_line, text)
            views.setInt(R.id.today_widget_line, "setMaxLines", maxOf(lines, 1))
        }

        /** [text] on one line, in dp. */
        private fun textWidth(context: Context, text: String, size: Float, bold: Boolean): Float {
            val metrics = context.resources.displayMetrics
            val paint = TextPaint().apply {
                if (bold) typeface = Typeface.DEFAULT_BOLD
                textSize = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_SP, size, metrics)
            }
            return paint.measureText(text) / metrics.density
        }

        /** What the tick or the button takes beside the title, in dp, as in the layout. */
        private fun beside(context: Context, words: JSONObject): Float {
            if (words.optBoolean("done")) return 12f + 44f
            val button = words.optJSONObject("button") ?: return 12f
            val play = if (button.optString("open").startsWith("start:")) 13f + 10f else 0f
            return 12f + 40f + play + textWidth(context, button.optString("label"), 16f, true)
        }

        private const val LINE_SP = 15f

        /** How high a line of text is, next to its size. */
        private const val LINE = 1.3f

        /** [value] sp in dp, with the text size set on the phone. */
        private fun sp(context: Context, value: Float): Float {
            val metrics = context.resources.displayMetrics
            return TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_SP, value, metrics) /
                metrics.density
        }

        /**
         * `Bench Press, Shoulder Press en nog 3`: as many by name as fit in
         * [lines] of [width] dp, so none is cut off halfway.
         */
        private fun names(
            context: Context,
            names: JSONArray,
            amount: Int,
            width: Int,
            lines: Int,
        ): String {
            val metrics = context.resources.displayMetrics
            val paint = TextPaint().apply {
                textSize = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_SP, LINE_SP, metrics)
            }
            for (shown in names.length() downTo 1) {
                val text = sentence(List(shown) { names.getString(it) }, amount - shown)
                val layout = StaticLayout.Builder.obtain(
                    text, 0, text.length, paint, (width * metrics.density).toInt(),
                )
                    .setBreakStrategy(Layout.BREAK_STRATEGY_HIGH_QUALITY)
                    .build()
                if (layout.lineCount <= lines) return text
            }
            return sentence(listOf(names.getString(0)), amount - 1)
        }

        private fun sentence(names: List<String>, more: Int): String = when {
            more > 0 -> "${names.joinToString(", ")} en\u00A0nog\u00A0$more"
            names.size == 1 -> names.single()
            else -> "${names.dropLast(1).joinToString(", ")} en ${names.last()}"
        }

        private fun show(views: RemoteViews, id: Int, visible: Boolean) =
            views.setViewVisibility(id, if (visible) View.VISIBLE else View.GONE)
    }
}
