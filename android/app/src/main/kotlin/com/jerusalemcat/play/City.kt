package com.jerusalemcat.play

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.float
import kotlinx.serialization.json.int
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.sqrt
import kotlin.math.tan

/**
 * The small city of the map screen: what stands where, and how it is looked
 * at. One unit is a hundred metres. tools/city.py writes City.json.
 * Ported from CityView.swift and CityMap.swift (plan step 4.4); no Android
 * in here, so the pins, the camera and the choices around them are tested
 * on a computer.
 */
class City(jsonText: String) {
    class Pin(
        val number: Int,
        val name: String,
        val hint: String,
        val find: String,
        val hard: Int,
        val at: V3,
        val path: List<V3>,
        val road: List<V3>,
    )

    val courses: List<Pin>
    val roaming: V3

    init {
        val root = Json.parseToJsonElement(jsonText).jsonObject
        courses = root.getValue("courses").jsonArray.map { element ->
            val pin = element.jsonObject
            Pin(
                number = pin.getValue("number").jsonPrimitive.int,
                name = pin.getValue("name").jsonPrimitive.content,
                hint = pin.getValue("hint").jsonPrimitive.content,
                find = pin.getValue("find").jsonPrimitive.content,
                hard = pin.getValue("hard").jsonPrimitive.int,
                at = point(pin.getValue("at").jsonArray),
                path = points(pin["path"]),
                road = points(pin["road"]),
            )
        }
        roaming = point(root.getValue("roaming").jsonArray)
    }

    fun pin(number: Int): Pin? = courses.firstOrNull { it.number == number }

    /** Where a place is: a course by its number, the free roaming is -1. */
    fun at(number: Int): V3 = if (number < 0) roaming else pin(number)?.at ?: roaming

    private fun point(values: JsonArray): V3 = V3(
        values[0].jsonPrimitive.float,
        values[1].jsonPrimitive.float,
        values[2].jsonPrimitive.float,
    )

    private fun points(value: kotlinx.serialization.json.JsonElement?): List<V3> =
        (value as? JsonArray)?.map { point(it.jsonArray) } ?: emptyList()
}

/** A camera above the city. One finger moves it, two bring it closer, and it glides to where it is sent. */
class CityCamera(at: V3, far: Float, aspect: Float) {
    var target: V3 = at; private set
    var far: Float = far; private set // where it is
    private var goal: V3 = at // and where it is going
    private var goalFar: Float
    var aspect: Float = aspect
        set(value) {
            val wasWide = field > 1
            field = value
            if ((value > 1) != wasWide) goalFar = usual
        }

    init {
        goalFar = usual
    }

    private val usual: Float get() = if (aspect > 1) 16f else 24f
    private val reach: ClosedFloatingPointRange<Float> get() = 4f..(if (aspect > 1) 28f else 46f)
    // On a wide picture the words stand on the left, so a place is looked at to the right of them.
    private val aside: Float get() = if (aspect > 1) 0.17f * 2 * half * goalFar * aspect else 0f

    val position: V3 get() = target + V3(0f, sin(PITCH), cos(PITCH)) * far
    private val half: Float get() = tan(FIELD * Math.PI.toFloat() / 360f)

    /** True while it is still gliding, so the map need not be drawn at rest. */
    val moving: Boolean
        get() = (goal - target).let { it.x * it.x + it.y * it.y + it.z * it.z } > 1e-6f ||
            kotlin.math.abs(goalFar - far) > 0.001f

    /** [part] is a movement in parts of the height of the screen: right, down. */
    fun pan(part: V2) {
        val wide = 2 * half * far
        goal = V3(
            min(max(goal.x - part.x * wide, LOW.x), HIGH.x),
            goal.y,
            min(max(goal.z - part.y * wide / sin(PITCH), LOW.y), HIGH.y),
        )
    }

    /** Closer (above 1) or farther, around a point that is [from] the middle of the screen, in parts of its height. */
    fun zoom(k: Float, from: V2 = V2.zero) {
        if (k <= 0f) return
        val to = min(max(goalFar / k, reach.start), reach.endInclusive)
        pan(from * (to / goalFar - 1f))
        goalFar = to
    }

    fun go(to: V3) {
        goal = to - V3(aside, 0f, 0f)
    }

    /** [held]: a finger is on it, so it follows at once. */
    fun update(dt: Float, held: Boolean) {
        val k = 1 - exp(-dt * if (held) 26f else 4.5f)
        target += (goal - target) * k
        far += (goalFar - far) * k
    }

    /** Where a point of the city is on the screen: 0...1 from the left and from the top, or null behind. */
    fun seen(p: V3): V2? {
        val d = p - position
        val ahead = V3(0f, -sin(PITCH), -cos(PITCH))
        val up = V3(0f, cos(PITCH), -sin(PITCH))
        val deep = d.x * ahead.x + d.y * ahead.y + d.z * ahead.z
        if (deep <= 0.1f) return null
        return V2(
            0.5f + d.x / (deep * half * aspect) / 2,
            0.5f - (d.x * up.x + d.y * up.y + d.z * up.z) / (deep * half) / 2,
        )
    }

    companion object {
        const val FIELD = 40f
        const val PITCH = 0.92f
        private val LOW = V2(-52f, -13f)
        private val HIGH = V2(31f, 47f)
    }
}

/**
 * Which places the map offers, and in what order, as Game.swift has it.
 * A place is ready when this app can open it: on Android today every
 * course opens in plain boxes (its course file is in the app, and the
 * boxes are tested on all twelve), the four places of [Places.real] also
 * in their real shapes behind volume up, and the free roaming (-1) is not
 * built yet (4.10), so its pin says still being built and does not open.
 */
object Places {
    const val ROAMING = -1

    /** The courses this app carries, by number. */
    val built: Set<Int> = (0..11).toSet()

    /**
     * The places carried in their real shapes too, in the plan's order:
     * 1, then 7, 5, 2. Their meshes, things, sheets and maps are copied
     * from ios/Data by the build (copyPlace/copyPictures); every other
     * course is boxes only until its place joins this set with its files.
     */
    val real: Set<Int> = setOf(1, 7, 5, 2)

    /** A real place's sheet of signs and cloths, as World.swift names it. */
    fun sheet(number: Int): String = "Places/$number"

    /** A real place's painted ground map: Nahlaot's is the shared one. */
    fun map(number: Int): String = if (number == 1) "ground_map" else "Places/${number}map"

    fun ready(number: Int, built: Set<Int> = Places.built): Boolean = number in built

    /** Where to go next: the first place on the way that is built and that the cat has not come home from. */
    fun next(save: Save, built: Set<Int> = Places.built): Int {
        val ready = Save.order.filter { it in built }
        return ready.firstOrNull { save.places[it]?.time == null } ?: ready.firstOrNull() ?: 1
    }

    /** The number on a pin: its place in the order of a visit, from 1. The roaming has none. */
    fun orderOf(number: Int): Int? = Save.order.indexOf(number).takeIf { it >= 0 }?.plus(1)

    /** Along the order of a visit, and the free roaming at its end, wrapping round. */
    fun step(chosen: Int, by: Int): Int {
        val all = Save.order + ROAMING
        val at = all.indexOf(chosen).takeIf { it >= 0 } ?: 0
        return all[(at + by + all.size) % all.size]
    }

    /** A pin is drawn while it is near the picture, as MapScreen.swift leaves out the rest. */
    fun onScreen(at: V2?): Boolean =
        at != null && kotlin.math.abs(at.x - 0.5f) < 0.7f && kotlin.math.abs(at.y - 0.5f) < 0.6f
}

/**
 * What can be chosen on a screen, in the order of its buttons, as
 * Game.Choice and Game.choices have it (plan step 4.9: the same buttons
 * in the same order). A press of a button and of a key both end here.
 */
enum class MenuChoice { resume, again, stick, swipe, tilt, map, onward }

enum class Screen { loading, map, playing, paused, out, result, failed }

object Menus {
    fun steerings(tiltIsThere: Boolean): List<MenuChoice> =
        if (tiltIsThere) listOf(MenuChoice.stick, MenuChoice.swipe, MenuChoice.tilt)
        else listOf(MenuChoice.stick, MenuChoice.swipe)

    fun choices(screen: Screen, tiltIsThere: Boolean): List<MenuChoice> {
        val ways = steerings(tiltIsThere)
        return when (screen) {
            Screen.paused -> listOf(MenuChoice.resume, MenuChoice.again) + ways + MenuChoice.map
            Screen.out -> listOf(MenuChoice.again) + ways + MenuChoice.map
            Screen.result -> listOf(MenuChoice.onward, MenuChoice.again)
            else -> emptyList()
        }
    }

    fun steeringOf(choice: MenuChoice): Save.Steering? = when (choice) {
        MenuChoice.stick -> Save.Steering.stick
        MenuChoice.swipe -> Save.Steering.swipe
        MenuChoice.tilt -> Save.Steering.tilt
        else -> null
    }
}

/** What the result screen shows, worked out once when the cat comes home. */
class Result(
    val kittens: Int, // one bit for each of the three, as Score keeps them
    val lanterns: Int,
    val lanternsInAll: Int,
    val poms: Int,
    val time: Double,
    val golden: Boolean,
    val first: Boolean,
    val best: Boolean,
) {
    /** Whether the time is a new record worth naming: the best, and not the first. */
    val newRecord: Boolean get() = best && !first

    companion object {
        fun of(score: Score, first: Boolean, best: Boolean): Result = Result(
            kittens = score.kittens,
            lanterns = score.lanterns,
            lanternsInAll = score.lanternsInAll,
            poms = score.poms,
            time = score.home ?: 0.0,
            golden = score.golden,
            first = first,
            best = best,
        )

        /** Minutes and seconds, as clock() in GameView.swift. */
        fun clock(time: Double): String {
            val whole = max(0, time.toInt())
            return "%d:%02d".format(whole / 60, whole % 60)
        }
    }
}

/** The loading screen's paw prints: one after the other is lit, as LoadingScreen.swift has it. */
object Loading {
    const val PRINTS = 9

    fun lit(progress: Double, print: Int): Boolean =
        progress.coerceIn(0.0, 1.0) * PRINTS > print + 0.3

    fun litCount(progress: Double): Int = (0 until PRINTS).count { lit(progress, it) }
}

/**
 * Thinning the small city on the low level (plan step 4.4): the whole
 * city is about 0.6 million triangles, too many there. The land is kept
 * first - without it the houses stand on the sky - then the pieces
 * nearest the eye, until the budget is spent. A piece that does not fit
 * is left out whole; a nearer smaller one may still fit after it.
 * Pure, so the choice is tested without a phone; Picture applies it.
 */
object CityThinning {
    class Piece(val name: String, val triangles: Int, val centre: V3) {
        val land: Boolean get() = name.endsWith(".land")
    }

    /** The budget of a level for the city alone, in triangles. Guesses, as 2.6's are. */
    fun budget(low: Boolean, middle: Boolean): Int = when {
        low -> 300_000
        middle -> 450_000
        else -> Int.MAX_VALUE
    }

    fun select(pieces: List<Piece>, eye: V3, budget: Int): BooleanArray {
        val keep = BooleanArray(pieces.size)
        if (budget == Int.MAX_VALUE) {
            keep.fill(true)
            return keep
        }
        fun distance(piece: Piece): Float {
            val d = piece.centre - eye
            return sqrt(d.x * d.x + d.y * d.y + d.z * d.z)
        }
        val order = pieces.indices.sortedWith(
            compareByDescending<Int> { pieces[it].land }.thenBy { distance(pieces[it]) },
        )
        var spent = 0
        for (i in order) {
            val piece = pieces[i]
            // The land is kept even if it alone is over the budget: a map
            // with no ground is not a thinner map, it is a broken one.
            if (piece.land || spent + piece.triangles <= budget) {
                keep[i] = true
                spent += piece.triangles
            }
        }
        return keep
    }
}
