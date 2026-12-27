package be.fitlog.app

import android.app.PendingIntent
import android.content.Context
import android.content.Intent

/** What FitLog's widgets on the home screen share: how a tap opens the app. */
object HomeWidgets {
    /** On the intent that opens FitLog from a widget: where to. */
    const val EXTRA_OPEN = "be.fitlog.app.OPEN"

    /**
     * Opens FitLog, and on to [target] when there is one. Extras do not tell
     * two pending intents apart, so every place to tap has its own [code].
     */
    fun open(context: Context, code: Int, target: String?): PendingIntent =
        PendingIntent.getActivity(
            context,
            code,
            Intent(context, FitLogActivity::class.java)
                .putExtra(EXTRA_OPEN, target)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

    const val CODE_SUPPLEMENTS = 0
    const val CODE_TODAY = 1
    const val CODE_TODAY_BUTTON = 2

    // Notifications open the app the same way.
    const val CODE_REST = 10
    const val CODE_CARDIO = 11
    const val CODE_CARDIO_STOP = 12
}
