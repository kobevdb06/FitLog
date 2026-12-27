package be.fitlog.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel

/**
 * The buttons of the notices that need no screen - Klaar, Pauze - and the
 * alarms behind them: the end of a rest, a cardio goal.
 *
 * A set is written by Dart, in the app that is running - FitLog does not lock
 * during a workout, so its logbook is open. The receiver keeps the process
 * awake (goAsync) until Dart answers, or gives up after a few seconds rather
 * than hold Android up.
 */
class WorkoutActionReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val app = context.applicationContext
        when (intent.action) {
            WorkoutLiveNotice.ACTION_REST_OVER ->
                WorkoutLiveNotice.restOver(app, intent.getLongExtra(WorkoutLiveNotice.EXTRA_REST_ENDS_AT, 0))
            RestOverNotice.ACTION -> RestOverNotice.show(app, intent)
            CardioNotice.ACTION_GOAL -> intent.getStringExtra(CardioNotice.EXTRA_NOTICE)?.let { CardioNotice.goal(app, it) }
            CardioNotice.ACTION_BAR -> intent.getStringExtra(CardioNotice.EXTRA_NOTICE)?.let { CardioNotice.post(app, it) }
            CardioNotice.ACTION_TOGGLE -> toggleCardio(app, intent.getStringExtra(WorkoutLiveNotice.EXTRA_SET_ID))
            WorkoutLiveNotice.ACTION_TICK -> tick(app, intent.getStringExtra(WorkoutLiveNotice.EXTRA_SET_ID))
        }
    }

    private fun tick(context: Context, setId: String?) {
        if (setId == null) return
        // Tapped in Rust voorbij: that is dealt with.
        RestOverNotice.cancel(context)
        val dart = WorkoutLiveNotice.dart
        if (dart == null) {
            WorkoutLiveNotice.closed(context)
            return
        }
        WorkoutLiveNotice.confirm(context, setId)

        ask(dart, "tick", mapOf("setId" to setId)) { answer ->
            if ((answer as? Map<*, *>)?.get("ticked") != true) WorkoutLiveNotice.release(context)
        }
    }

    private fun toggleCardio(context: Context, id: String?) {
        if (id == null) return
        val dart = CardioNotice.dart
        if (dart == null) {
            CardioNotice.closed(context)
            return
        }
        // Dart posts the notice again, paused or going on.
        ask(dart, "toggle", mapOf("id" to id)) {}
    }

    /** Keeps the process awake until Dart answers; null when it did not. */
    private fun ask(
        dart: MethodChannel,
        method: String,
        arguments: Map<String, Any>,
        then: (Any?) -> Unit,
    ) {
        val pending = goAsync()
        var done = false
        fun finish(answer: Any?) {
            if (done) return
            done = true
            then(answer)
            pending.finish()
        }
        Handler(Looper.getMainLooper()).postDelayed({ finish(null) }, 8000)
        dart.invokeMethod(
            method,
            arguments,
            object : MethodChannel.Result {
                override fun success(result: Any?) = finish(result)
                override fun error(code: String, message: String?, details: Any?) = finish(null)
                override fun notImplemented() = finish(null)
            },
        )
    }
}
