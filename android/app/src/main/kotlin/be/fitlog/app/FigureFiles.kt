package be.fitlog.app

import org.json.JSONArray
import org.json.JSONObject
import java.nio.ByteBuffer
import java.nio.ByteOrder

/**
 * What the figure is made of, as `docs/ontwerp/ronde19/bron/app_uit.js` wrote
 * it into assets/figure: the body with its bones, everything it can hold or lie
 * on, the colours and the shaders. The same for every movement.
 */
class FigureFiles(read: (String) -> ByteArray) {
    private val info = JSONObject(String(read("figure.json"), Charsets.UTF_8))
    private val shaders = JSONObject(String(read("shaders.json"), Charsets.UTF_8))
    private val themes = info.getJSONObject("themes")

    val body = read("figure.bin")
    val equipment = read("equipment.bin")

    /** Bytes per point of the body, and how many points and corners there are. */
    val stride = info.getInt("stride")
    val vertices = info.getInt("vertices")
    val indices = info.getInt("indices")
    val equipmentVertices = info.getInt("equipmentVertices")

    /** Where the corners of each piece of equipment start, and how many. */
    private val shapes = info.getJSONObject("shapes")

    /** The bone each bone hangs from (-1 for the pelvis), and parents first. */
    val parent = info.getJSONArray("parent").ints()
    val order = info.getJSONArray("order").ints()

    /** How many muscles the figure can light up. */
    val muscles = info.getJSONArray("muscles").length()

    /** Where each bone starts when the figure stands still. */
    val rest = info.getJSONArray("rest").rows()

    fun shape(name: String): IntArray = shapes.getJSONArray(name).ints()

    fun shader(name: String): String = shaders.getString(name)

    fun theme(name: String): JSONObject = themes.getJSONObject(name)
}

/**
 * One exercise: a row of poses from the top of the movement to the bottom. A
 * bone only has its turn there; where it is follows from the skeleton, which hangs
 * from the pelvis.
 */
class FigureMovement(bytes: ByteArray, bones: Int) {
    private val headerLength = ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN).getInt(0)
    private val header = JSONObject(String(bytes, 4, headerLength, Charsets.UTF_8))
    private val camera = header.getJSONObject("camera")

    val steps = header.getInt("steps")

    /**
     * How hard each muscle works, 0 to 1. The list stops after the last one that
     * matters: a muscle the figure got later is only in the files that light it.
     */
    val muscles = header.getJSONArray("muscles").floats()
    val floor = header.getJSONArray("floor").floats()
    val pelvis = header.getJSONArray("pelvis").rows()
    val things = header.getJSONArray("things").let { list ->
        List(list.length()) { Thing(list.getJSONObject(it)) }
    }

    val yaw = Math.toRadians(camera.getDouble("yaw")).toFloat()
    val pitch = Math.toRadians(camera.getDouble("pitch")).toFloat()
    val fieldOfView = Math.toRadians(camera.getDouble("fov")).toFloat()
    val distance = camera.getDouble("dist").toFloat()
    val lookAt = camera.getJSONArray("at").floats()

    /** Four numbers per bone per step, the way they are read back below. */
    val turns = FloatArray(steps * bones * 4).also { out ->
        val numbers = ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN)
        numbers.position(4 + headerLength)
        for (bone in 0 until bones) for (part in 0 until 4) for (step in 0 until steps) {
            out[(step * bones + bone) * 4 + part] = numbers.getShort() / 32000f
        }
    }

    /**
     * Down, a moment there, up again, a moment at the top. One number means it
     * goes round, like walking: the last step is the first one again.
     */
    private val seconds = header.getJSONArray("seconds").floats()
    private val loop = seconds.sum()

    /** How far down the movement is at [time]: 0 is the top, 1 the bottom. */
    fun depthAt(time: Float): Float {
        var left = time % loop
        if (seconds.size == 1) return left / loop
        if (left < seconds[0]) return ease(left / seconds[0])
        left -= seconds[0]
        if (left < seconds[1]) return 1f
        left -= seconds[1]
        return if (left < seconds[2]) 1 - ease(left / seconds[2]) else 0f
    }

    /** Starts and stops without a jolt. */
    private fun ease(x: Float) = x * x * x * (x * (x * 6 - 15) + 10)
}

/**
 * Something the figure holds or lies on. For each step where it is (three
 * numbers), how it is turned (four) and how long it is: a cable stretches.
 * What stands still has only one.
 */
class Thing(json: JSONObject) {
    val shape: String = json.getString("shape")
    val places = json.getJSONArray("at").rows()
}

private fun JSONArray.floats() = FloatArray(length()) { getDouble(it).toFloat() }
private fun JSONArray.ints() = IntArray(length()) { getInt(it) }
private fun JSONArray.rows() = Array(length()) { getJSONArray(it).floats() }
