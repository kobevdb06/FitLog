package be.fitlog.app

import android.opengl.EGL14
import android.opengl.EGLConfig
import android.opengl.EGLContext
import android.opengl.EGLDisplay
import android.opengl.EGLExt
import android.opengl.EGLSurface
import android.opengl.GLES30.*
import android.os.Handler
import android.os.HandlerThread
import android.view.Choreographer
import android.view.Surface
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin
import kotlin.math.sqrt
import kotlin.math.tan
import org.json.JSONObject

/**
 * Draws the figure doing one movement, with OpenGL ES 3 on a thread of its
 * own, into a surface Flutter shows (DECISIONS 393).
 *
 * It draws at most [FPS] pictures a second and none at all while it does not
 * [play]. What goes wrong - a phone without OpenGL ES 3, a shader it does not
 * take - goes to [onFailed], and the page shows the photos.
 */
class FigureRenderer(
    private val files: () -> FigureFiles,
    private val movement: () -> ByteArray,
    private var theme: String,
    private val width: Int,
    private val height: Int,
    private val onReady: () -> Unit,
    private val onFailed: (Throwable) -> Unit,
) : Choreographer.FrameCallback {

    private val thread = HandlerThread("figure").apply { start() }
    private val handler = Handler(thread.looper)

    private lateinit var figure: FigureFiles
    private lateinit var move: FigureMovement

    // What the drawing library holds. All of it is made and used on [thread].
    private var display: EGLDisplay = EGL14.EGL_NO_DISPLAY
    private var context: EGLContext = EGL14.EGL_NO_CONTEXT
    private var target: EGLSurface = EGL14.EGL_NO_SURFACE
    private lateinit var config: EGLConfig
    private var bodyProgram = 0
    private var floorProgram = 0
    private var shadowProgram = 0
    private var bodyShape = 0
    private var equipmentShape = 0
    private var floorShape = 0
    private var shadowBuffer = 0
    private var shadowTexture = 0
    private val places = HashMap<Pair<Int, String>, Int>()

    private var ready = false
    private var failed = false
    private var playing = false
    private var scheduled = false
    private var time = 0f
    private var lastFrame = 0L

    // The pose of this moment: per bone its turn, the same as a dual
    // quaternion's second half, and where it is.
    private val turns = FloatArray(MAX_BONES * 4)
    private val moves = FloatArray(MAX_BONES * 4)
    private val positions = FloatArray(MAX_BONES * 3)

    /** Where each [Thing] of the movement is now, in the numbers it has. */
    private lateinit var things: Array<FloatArray>
    private lateinit var ranges: List<IntArray>

    // ---- from any thread

    /** Draws into [surface] from now on. */
    fun attach(surface: Surface) = work {
        dropTarget()
        if (context == EGL14.EGL_NO_CONTEXT) {
            figure = files()
            move = FigureMovement(movement(), figure.parent.size)
            things = Array(move.things.size) { FloatArray(8) }
            ranges = move.things.map { figure.shape(it.shape) }
            openDisplay()
            useSurface(surface)
            load()
        } else {
            useSurface(surface)
        }
        draw()
        if (!ready) {
            ready = true
            onReady()
        }
        schedule()
    }

    /** Lets go of the surface before Android takes it: waits until it did. */
    fun detach() {
        val done = CountDownLatch(1)
        if (handler.post {
                dropTarget()
                done.countDown()
            }
        ) {
            done.await(500, TimeUnit.MILLISECONDS)
        }
    }

    fun play(on: Boolean) = work {
        if (on == playing) return@work
        playing = on
        lastFrame = 0
        schedule()
    }

    fun show(theme: String) = work {
        if (theme == this.theme) return@work
        this.theme = theme
        draw()
    }

    /** Puts everything away, and then calls [done]. */
    fun stop(done: () -> Unit) {
        handler.post {
            playing = false
            dropTarget()
            if (context != EGL14.EGL_NO_CONTEXT) {
                // What was made in it goes with it.
                EGL14.eglDestroyContext(display, context)
                context = EGL14.EGL_NO_CONTEXT
            }
            EGL14.eglReleaseThread()
            done()
        }
        thread.quitSafely()
    }

    private fun work(job: () -> Unit) {
        handler.post { guarded(job) }
    }

    private fun guarded(job: () -> Unit) {
        if (failed) return
        try {
            job()
        } catch (error: Exception) {
            failed = true
            playing = false
            onFailed(error)
        }
    }

    // ---- the clock

    private fun schedule() {
        if (!playing || scheduled || target == EGL14.EGL_NO_SURFACE) return
        scheduled = true
        Choreographer.getInstance().postFrameCallback(this)
    }

    override fun doFrame(now: Long) {
        scheduled = false
        if (!playing || target == EGL14.EGL_NO_SURFACE) return
        schedule()
        // A screen shows 60 to 120 pictures a second: pass over the ones that
        // are not needed, with some room, since they never come exactly even.
        if (lastFrame != 0L && now - lastFrame < 1_000_000_000L / FPS - 2_500_000L) return
        if (lastFrame != 0L) time += min(0.1f, (now - lastFrame) / 1e9f)
        lastFrame = now
        guarded(::draw)
    }

    // ---- setting up

    private fun openDisplay() {
        display = EGL14.eglGetDisplay(EGL14.EGL_DEFAULT_DISPLAY)
        val version = IntArray(2)
        check(EGL14.eglInitialize(display, version, 0, version, 1)) { "no display" }
        config = checkNotNull(chooseConfig(samples = 4) ?: chooseConfig(samples = 0)) { "no config" }
        context = EGL14.eglCreateContext(
            display,
            config,
            EGL14.EGL_NO_CONTEXT,
            intArrayOf(EGL14.EGL_CONTEXT_CLIENT_VERSION, 3, EGL14.EGL_NONE),
            0,
        )
        check(context != EGL14.EGL_NO_CONTEXT) { "no OpenGL ES 3" }
    }

    /** Four samples a pixel make the edges smooth, where the phone can. */
    private fun chooseConfig(samples: Int): EGLConfig? {
        val wanted = intArrayOf(
            EGL14.EGL_RED_SIZE, 8,
            EGL14.EGL_GREEN_SIZE, 8,
            EGL14.EGL_BLUE_SIZE, 8,
            EGL14.EGL_ALPHA_SIZE, 8,
            EGL14.EGL_DEPTH_SIZE, 24,
            EGL14.EGL_SAMPLE_BUFFERS, if (samples > 0) 1 else 0,
            EGL14.EGL_SAMPLES, samples,
            EGL14.EGL_RENDERABLE_TYPE, EGLExt.EGL_OPENGL_ES3_BIT_KHR,
            EGL14.EGL_SURFACE_TYPE, EGL14.EGL_WINDOW_BIT,
            EGL14.EGL_NONE,
        )
        val found = arrayOfNulls<EGLConfig>(1)
        val count = IntArray(1)
        EGL14.eglChooseConfig(display, wanted, 0, found, 0, 1, count, 0)
        return if (count[0] > 0) found[0] else null
    }

    private fun useSurface(surface: Surface) {
        target = EGL14.eglCreateWindowSurface(display, config, surface, intArrayOf(EGL14.EGL_NONE), 0)
        check(EGL14.eglMakeCurrent(display, target, target, context)) {
            "surface ${EGL14.eglGetError()}"
        }
    }

    private fun dropTarget() {
        if (target == EGL14.EGL_NO_SURFACE) return
        EGL14.eglMakeCurrent(
            display,
            EGL14.EGL_NO_SURFACE,
            EGL14.EGL_NO_SURFACE,
            EGL14.EGL_NO_CONTEXT,
        )
        EGL14.eglDestroySurface(display, target)
        target = EGL14.EGL_NO_SURFACE
    }

    private fun load() {
        bodyProgram = program("VS", "FS")
        floorProgram = program("FV", "FF")
        shadowProgram = program("DV", "DF")

        val stride = figure.stride
        val split = figure.vertices * stride
        bodyShape = shape {
            upload(GL_ARRAY_BUFFER, direct(figure.body, 0, split))
            numbers(0, 3, GL_SHORT, false, stride, 0) // where it is
            numbers(1, 3, GL_BYTE, true, stride, 8) // which way it faces
            whole(2, 4, stride, 12) // the bones it follows
            numbers(3, 4, GL_UNSIGNED_BYTE, true, stride, 16) // and how much
            whole(4, 2, stride, 20) // the muscles it is on
            numbers(5, 2, GL_UNSIGNED_BYTE, true, stride, 22) // and how much
            numbers(6, 1, GL_UNSIGNED_BYTE, true, stride, 24) // how deep in a fold
            whole(7, 1, stride, 25) // what it is made of
            upload(GL_ELEMENT_ARRAY_BUFFER, direct(figure.body, split))
        }

        // Position, direction and material, all as floats; the shader wants
        // the material as a whole number.
        val points = figure.equipmentVertices
        val source = ByteBuffer.wrap(figure.equipment).order(ByteOrder.LITTLE_ENDIAN)
        val materials = ByteArray(points) {
            source.getFloat(it * EQUIPMENT_STRIDE + 24).toInt().toByte()
        }
        val equipmentSplit = points * EQUIPMENT_STRIDE
        equipmentShape = shape {
            upload(GL_ARRAY_BUFFER, direct(figure.equipment, 0, equipmentSplit))
            numbers(0, 3, GL_FLOAT, false, EQUIPMENT_STRIDE, 0)
            numbers(1, 3, GL_FLOAT, false, EQUIPMENT_STRIDE, 12)
            upload(GL_ARRAY_BUFFER, direct(materials))
            whole(7, 1, 1, 0)
            upload(GL_ELEMENT_ARRAY_BUFFER, direct(figure.equipment, equipmentSplit))
        }

        floorShape = shape {
            val corners = ByteBuffer.allocateDirect(32).order(ByteOrder.nativeOrder())
            for (x in floatArrayOf(-1f, -1f, 1f, -1f, -1f, 1f, 1f, 1f)) corners.putFloat(x)
            corners.position(0)
            upload(GL_ARRAY_BUFFER, corners)
            numbers(0, 2, GL_FLOAT, false, 0, 0)
        }
        makeShadowMap()
    }

    /** The scene as the light sees it: what is behind something is in shadow. */
    private fun makeShadowMap() {
        shadowTexture = made { glGenTextures(1, it, 0) }
        glBindTexture(GL_TEXTURE_2D, shadowTexture)
        glTexStorage2D(GL_TEXTURE_2D, 1, GL_DEPTH_COMPONENT24, SHADOW, SHADOW)
        for ((name, value) in listOf(
            GL_TEXTURE_COMPARE_MODE to GL_COMPARE_REF_TO_TEXTURE,
            GL_TEXTURE_MIN_FILTER to GL_LINEAR,
            GL_TEXTURE_MAG_FILTER to GL_LINEAR,
            GL_TEXTURE_WRAP_S to GL_CLAMP_TO_EDGE,
            GL_TEXTURE_WRAP_T to GL_CLAMP_TO_EDGE,
        )) glTexParameteri(GL_TEXTURE_2D, name, value)
        shadowBuffer = made { glGenFramebuffers(1, it, 0) }
        glBindFramebuffer(GL_FRAMEBUFFER, shadowBuffer)
        glFramebufferTexture2D(GL_FRAMEBUFFER, GL_DEPTH_ATTACHMENT, GL_TEXTURE_2D, shadowTexture, 0)
        check(glCheckFramebufferStatus(GL_FRAMEBUFFER) == GL_FRAMEBUFFER_COMPLETE) { "no shadow map" }
        glBindFramebuffer(GL_FRAMEBUFFER, 0)
    }

    private fun program(vertex: String, fragment: String): Int {
        val program = glCreateProgram()
        val status = IntArray(1)
        for ((type, name) in listOf(GL_VERTEX_SHADER to vertex, GL_FRAGMENT_SHADER to fragment)) {
            val shader = glCreateShader(type)
            glShaderSource(shader, figure.shader(name))
            glCompileShader(shader)
            glGetShaderiv(shader, GL_COMPILE_STATUS, status, 0)
            check(status[0] != 0) { "$name: ${glGetShaderInfoLog(shader)}" }
            glAttachShader(program, shader)
            glDeleteShader(shader)
        }
        glLinkProgram(program)
        glGetProgramiv(program, GL_LINK_STATUS, status, 0)
        check(status[0] != 0) { "$vertex: ${glGetProgramInfoLog(program)}" }
        return program
    }

    private fun made(make: (IntArray) -> Unit): Int = IntArray(1).also(make)[0]

    private fun shape(fill: () -> Unit): Int {
        val shape = made { glGenVertexArrays(1, it, 0) }
        glBindVertexArray(shape)
        fill()
        glBindVertexArray(0)
        return shape
    }

    private fun direct(bytes: ByteArray, from: Int = 0, to: Int = bytes.size): ByteBuffer =
        ByteBuffer.allocateDirect(to - from).order(ByteOrder.nativeOrder()).apply {
            put(bytes, from, to - from)
            position(0)
        }

    private fun upload(kind: Int, data: ByteBuffer) {
        glBindBuffer(kind, made { glGenBuffers(1, it, 0) })
        glBufferData(kind, data.capacity(), data, GL_STATIC_DRAW)
    }

    private fun numbers(place: Int, count: Int, type: Int, scaled: Boolean, stride: Int, offset: Int) {
        glEnableVertexAttribArray(place)
        glVertexAttribPointer(place, count, type, scaled, stride, offset)
    }

    private fun whole(place: Int, count: Int, stride: Int, offset: Int) {
        glEnableVertexAttribArray(place)
        glVertexAttribIPointer(place, count, GL_UNSIGNED_BYTE, stride, offset)
    }

    // ---- the pose

    /** Sets the bones and the equipment for [depth]. */
    private fun pose(depth: Float) {
        val bones = figure.parent.size
        val at = depth * (move.steps - 1)
        val step = min(move.steps - 2, at.toInt())
        val part = at - step
        val from = step * bones * 4
        val to = from + bones * 4
        for (bone in 0 until bones) {
            var length = 0f
            for (c in 0 until 4) {
                val value = mix(move.turns[from + bone * 4 + c], move.turns[to + bone * 4 + c], part)
                turns[bone * 4 + c] = value
                length += value * value
            }
            length = sqrt(length)
            for (c in 0 until 4) turns[bone * 4 + c] /= length
        }
        val pelvis = FloatArray(3) { mix(move.pelvis[step][it], move.pelvis[step + 1][it], part) }
        move.things.forEachIndexed { i, thing ->
            val last = thing.places.size - 1
            val here = thing.places[min(step, last)]
            val next = thing.places[min(step + 1, last)]
            val place = things[i]
            for (c in place.indices) place[c] = mix(here[c], next[c], part)
            var length = 0f
            for (c in 3..6) length += place[c] * place[c]
            length = sqrt(length)
            for (c in 3..6) place[c] /= length
        }

        for (bone in figure.order) {
            val parent = figure.parent[bone]
            val rest = figure.rest[bone]
            if (parent < 0) {
                for (c in 0 until 3) positions[bone * 3 + c] = pelvis[c]
            } else {
                val arm = turned(parent, FloatArray(3) { rest[it] - figure.rest[parent][it] })
                for (c in 0 until 3) positions[bone * 3 + c] = positions[parent * 3 + c] + arm[c]
            }
            val start = turned(bone, rest)
            val x = (positions[bone * 3] - start[0]) / 2
            val y = (positions[bone * 3 + 1] - start[1]) / 2
            val z = (positions[bone * 3 + 2] - start[2]) / 2
            val qx = turns[bone * 4]
            val qy = turns[bone * 4 + 1]
            val qz = turns[bone * 4 + 2]
            val qw = turns[bone * 4 + 3]
            moves[bone * 4] = x * qw + y * qz - z * qy
            moves[bone * 4 + 1] = -x * qz + y * qw + z * qx
            moves[bone * 4 + 2] = x * qy - y * qx + z * qw
            moves[bone * 4 + 3] = -x * qx - y * qy - z * qz
        }
    }

    private fun turned(bone: Int, v: FloatArray): FloatArray {
        val axis = floatArrayOf(turns[bone * 4], turns[bone * 4 + 1], turns[bone * 4 + 2])
        val w = turns[bone * 4 + 3]
        val once = cross(axis, v)
        for (i in 0 until 3) once[i] *= 2f
        val twice = cross(axis, once)
        return FloatArray(3) { v[it] + once[it] * w + twice[it] }
    }

    // ---- the picture

    private fun draw() {
        if (target == EGL14.EGL_NO_SURFACE) return
        val colours = figure.theme(theme)
        pose(move.depthAt(time))

        val direction = floatArrayOf(
            -sin(move.yaw) * cos(move.pitch),
            -sin(move.pitch),
            -cos(move.yaw) * cos(move.pitch),
        )
        val eye = FloatArray(3) { move.lookAt[it] - direction[it] * move.distance }
        val (right, view) = look(eye, direction)
        // A box narrower than 4:3 shows as much from left to right.
        val zoom = 1 / (tan(move.fieldOfView / 2) * max(1f, 1.333f * height / width))
        val camera = times(
            floatArrayOf(
                zoom * height / width, 0f, 0f, 0f,
                0f, zoom, 0f, 0f,
                0f, 0f, -13f / 11, -1f,
                0f, 0f, -24f / 11, 0f,
            ),
            view,
        )
        val sun = floatArrayOf(LIGHT[0] * 3, .7f + LIGHT[1] * 3, .1f + LIGHT[2] * 3)
        val light = times(
            floatArrayOf(
                1 / 1.42f, 0f, 0f, 0f,
                0f, 1 / 1.42f, 0f, 0f,
                0f, 0f, -2 / 5.4f, 0f,
                0f, 0f, -1.11f, 1f,
            ),
            look(sun, floatArrayOf(-LIGHT[0], -LIGHT[1], -LIGHT[2])).second,
        )

        glEnable(GL_DEPTH_TEST)
        glBindFramebuffer(GL_FRAMEBUFFER, shadowBuffer)
        glViewport(0, 0, SHADOW, SHADOW)
        glClear(GL_DEPTH_BUFFER_BIT)
        glUseProgram(shadowProgram)
        glUniformMatrix4fv(place(shadowProgram, "uL"), 1, false, light, 0)
        shapes(shadowProgram)

        glBindFramebuffer(GL_FRAMEBUFFER, 0)
        glViewport(0, 0, width, height)
        val background = colours.getString("bg")
        val (red, green, blue) = List(3) { channelOf(background, it) }
        glClearColor(red, green, blue, 1f)
        glClear(GL_COLOR_BUFFER_BIT or GL_DEPTH_BUFFER_BIT)
        glActiveTexture(GL_TEXTURE0)
        glBindTexture(GL_TEXTURE_2D, shadowTexture)

        start(floorProgram, camera, light)
        colour(floorProgram, "cBg", background)
        colour(floorProgram, "cDisc", colours.getString("disc"))
        glUniform3fv(place(floorProgram, "uVl"), 1, move.floor, 0)
        glUniform1f(place(floorProgram, "fSha"), number(colours, "sha"))
        glBindVertexArray(floorShape)
        glDrawArrays(GL_TRIANGLE_STRIP, 0, 4)

        start(bodyProgram, camera, light)
        val materials = FloatArray(MATERIALS.size * 3)
        MATERIALS.forEachIndexed { i, name ->
            linear(colours.getString(name)).copyInto(materials, i * 3)
        }
        glUniform3fv(place(bodyProgram, "uC[0]"), MATERIALS.size, materials, 0)
        colour(bodyProgram, "uMus", colours.getString("muscle"))
        glUniform3fv(place(bodyProgram, "uEye"), 1, eye, 0)
        glUniform3fv(place(bodyProgram, "uRt"), 1, right, 0)
        for ((name, key) in LIGHTS) glUniform1f(place(bodyProgram, name), number(colours, key))
        glUniform1fv(place(bodyProgram, "uAct[0]"), figure.muscles, move.muscles.copyOf(figure.muscles), 0)
        shapes(bodyProgram)

        val error = glGetError()
        check(error == GL_NO_ERROR) { "drawing $error" }
        if (!EGL14.eglSwapBuffers(display, target)) swapFailed(EGL14.eglGetError())
    }

    /** The surface can just be gone; Android then gives a new one. */
    private fun swapFailed(error: Int) {
        check(error == EGL14.EGL_BAD_SURFACE || error == EGL14.EGL_BAD_NATIVE_WINDOW) {
            "showing $error"
        }
        dropTarget()
    }

    private fun start(program: Int, camera: FloatArray, light: FloatArray) {
        glUseProgram(program)
        glUniformMatrix4fv(place(program, "uV"), 1, false, camera, 0)
        glUniformMatrix4fv(place(program, "uL"), 1, false, light, 0)
        glUniform1i(place(program, "uS"), 0)
        glUniform3fv(place(program, "uKey"), 1, LIGHT, 0)
    }

    /** The figure, and everything it holds or lies on. */
    private fun shapes(program: Int) {
        glUniform4fv(place(program, "uQ[0]"), MAX_BONES, turns, 0)
        glUniform4fv(place(program, "uD[0]"), MAX_BONES, moves, 0)
        glUniform1i(place(program, "uKind"), 0)
        glBindVertexArray(bodyShape)
        glDrawElements(GL_TRIANGLES, figure.indices, GL_UNSIGNED_SHORT, 0)

        glUniform1i(place(program, "uKind"), 1)
        glVertexAttrib1f(6, 1f)
        glVertexAttribI4ui(2, 0, 0, 0, 0)
        glVertexAttribI4ui(4, 0, 0, 0, 0)
        glBindVertexArray(equipmentShape)
        for (i in things.indices) {
            val at = things[i]
            val (from, count) = ranges[i]
            glUniform4f(place(program, "uPlace"), at[0], at[1], at[2], at[7])
            glUniform4f(place(program, "uTurn"), at[3], at[4], at[5], at[6])
            glDrawElements(GL_TRIANGLES, count, GL_UNSIGNED_SHORT, from * 2)
        }
    }

    private fun place(program: Int, name: String) =
        places.getOrPut(program to name) { glGetUniformLocation(program, name) }

    private fun colour(program: Int, name: String, hex: String) =
        glUniform3fv(place(program, name), 1, linear(hex), 0)

    private fun number(colours: JSONObject, key: String) = colours.getDouble(key).toFloat()

    /** Red, green or blue out of `#1A202B`, 0 to 1. */
    private fun channelOf(hex: String, i: Int) = hex.substring(1 + i * 2, 3 + i * 2).toInt(16) / 255f

    /** The same, the way light adds up. */
    private fun linear(hex: String) = FloatArray(3) { channelOf(hex, it).pow(2.2f) }

    // ---- arithmetic

    private fun mix(a: Float, b: Float, part: Float) = a * (1 - part) + b * part

    private fun cross(a: FloatArray, b: FloatArray) = floatArrayOf(
        a[1] * b[2] - a[2] * b[1],
        a[2] * b[0] - a[0] * b[2],
        a[0] * b[1] - a[1] * b[0],
    )

    private fun dot(a: FloatArray, b: FloatArray) = a[0] * b[0] + a[1] * b[1] + a[2] * b[2]

    /** Looking from [eye] along [d]: what is to the right, and the matrix. */
    private fun look(eye: FloatArray, d: FloatArray): Pair<FloatArray, FloatArray> {
        val right = unit(cross(d, floatArrayOf(0f, 1f, 0f)))
        val up = cross(right, d)
        return right to floatArrayOf(
            right[0], up[0], -d[0], 0f,
            right[1], up[1], -d[1], 0f,
            right[2], up[2], -d[2], 0f,
            -dot(right, eye), -dot(up, eye), dot(d, eye), 1f,
        )
    }

    private fun times(a: FloatArray, b: FloatArray) = FloatArray(16) { i ->
        var sum = 0f
        for (k in 0 until 4) sum += a[k * 4 + i % 4] * b[i / 4 * 4 + k]
        sum
    }

    private companion object {
        /** Smooth enough for a slow movement, and easy on the battery. */
        const val FPS = 30

        /** The width of the shadow map. */
        const val SHADOW = 2048

        /** As many as the shaders have room for. */
        const val MAX_BONES = 60
        const val EQUIPMENT_STRIDE = 28

        /** In the order the points of the figure and the equipment count them. */
        val MATERIALS = listOf("skin", "cloth", "shoe", "sole", "steel", "plate", "pad", "hair")
        val LIGHTS = listOf(
            "fKey" to "key",
            "fSky" to "sky",
            "fRim" to "rim",
            "fGlow" to "glow",
            "fMu" to "mu",
        )

        /** Where the light comes from: high, from the front and the side. */
        val LIGHT = unit(floatArrayOf(.42f, .80f, .48f))

        fun unit(v: FloatArray): FloatArray {
            val length = sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])
            return FloatArray(3) { v[it] / length }
        }
    }
}
