package be.fitlog.app

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.TextureRegistry
import java.lang.ref.SoftReference

/**
 * The 3D figure on the page of an exercise (DECISIONS 393): Flutter asks for
 * one, gets a texture to show, and says when it has to move. Each has its own
 * [FigureRenderer].
 */
class ExerciseFigures(context: Context, engine: FlutterEngine) : MethodChannel.MethodCallHandler {

    private class Figure(val texture: TextureRegistry.SurfaceProducer, val renderer: FigureRenderer)

    private val assets = context.applicationContext.assets
    private val textures = engine.renderer
    private val channel = MethodChannel(engine.dartExecutor.binaryMessenger, "be.fitlog.app/figure")
    private val main = Handler(Looper.getMainLooper())
    private val figures = HashMap<Long, Figure>()

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "create" -> create(call, result)
            "set" -> {
                figures[id(call)]?.renderer?.let { renderer ->
                    renderer.show(call.argument<String>("theme")!!)
                    renderer.play(call.argument<Boolean>("playing")!!)
                }
                result.success(null)
            }
            "dispose" -> {
                remove(id(call))
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    /** Everything goes with the engine. */
    fun close() {
        channel.setMethodCallHandler(null)
        figures.keys.toList().forEach(::remove)
    }

    private fun id(call: MethodCall) = call.argument<Number>("id")!!.toLong()

    /** Answers once the first picture is there, or with what went wrong. */
    private fun create(call: MethodCall, result: MethodChannel.Result) {
        val width = call.argument<Int>("width")!!
        val height = call.argument<Int>("height")!!
        val movement = call.argument<String>("movement")!!
        val texture = textures.createSurfaceProducer()
        texture.setSize(width, height)
        val id = texture.id()
        var answered = false

        val renderer = FigureRenderer(
            files = { files(::read) },
            movement = { read("$movement.move") },
            theme = call.argument<String>("theme")!!,
            width = width,
            height = height,
            onReady = {
                main.post {
                    if (!answered) {
                        answered = true
                        result.success(id)
                    }
                }
            },
            onFailed = { error ->
                Log.w("FitLog", "figure: $movement", error)
                main.post {
                    remove(id)
                    if (answered) {
                        channel.invokeMethod("failed", mapOf("id" to id))
                    } else {
                        answered = true
                        result.error("figure", error.toString(), null)
                    }
                }
            },
        )
        figures[id] = Figure(texture, renderer)
        // Android takes the surface back while FitLog is in the background,
        // and gives another one after.
        texture.setCallback(object : TextureRegistry.SurfaceProducer.Callback {
            override fun onSurfaceAvailable() = renderer.attach(texture.surface)
            override fun onSurfaceCleanup() = renderer.detach()
        })
        renderer.attach(texture.surface)
    }

    private fun remove(id: Long) {
        val figure = figures.remove(id) ?: return
        // The texture only goes once nothing draws into it any more.
        figure.renderer.stop { main.post { figure.texture.release() } }
    }

    private fun read(name: String): ByteArray {
        val path = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset("assets/figure/$name")
        return assets.open(path).use { it.readBytes() }
    }

    private companion object {
        /** Kept as long as there is room, so the next exercise opens sooner. */
        private var kept = SoftReference<FigureFiles>(null)

        @Synchronized
        fun files(read: (String) -> ByteArray): FigureFiles =
            kept.get() ?: FigureFiles(read).also { kept = SoftReference(it) }
    }
}
