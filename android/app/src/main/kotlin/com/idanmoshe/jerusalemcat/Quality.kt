package com.idanmoshe.jerusalemcat

import com.jerusalemcat.play.D3
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sqrt

/**
 * Plan step 2.6: three levels, chosen by the first seconds of a run and changed
 * only between runs. The numbers are the plan's table (all of them guesses
 * until the Xiaomi 15C is measured); nothing here touches the rules, the
 * frame meter, or which mode the app opens in (plain boxes stay the default).
 *
 * This file is pure Kotlin on purpose: the chooser and the triangle budget
 * are unit-tested on a computer, and Picture only applies what they say.
 */
enum class Quality(
    val targetFps: Int,
    /** Triangles in view, all of them: place, things and cat together. */
    val triangleBudget: Int,
    /** The sun's shadows reach this far from the camera, in metres. */
    val shadowFar: Float,
    val shadowMap: Int,
    /** The stone's second look at its picture close to the eye (plan 2.4). */
    val stoneSecondLook: Boolean,
    /**
     * Anisotropic filtering. The 15C's Mali-G52 MC2 is bandwidth-poor and the
     * roofs and ground are seen at a grazing angle, so even Low keeps 2x
     * (it is the cheapest cure for a blurred roof); 8x and up is left alone
     * until a device measurement says it is free.
     */
    val anisotropy: Float,
    // The others of plan 3.4, by level: how many people walk the footpaths,
    // how far a person is drawn (the iPhone draws 75 m), whether a person
    // near the eye gets the full body or always the light far one, what
    // share of a flock is drawn (the plan: half of the flock on Low), how
    // many kittens are seen at a time (the plan: one on Low), and their fur
    // layers (the plan: 4 to 6 for the others; the iPhone course takes 7).
    // All guesses until the Xiaomi measures them, like the rest of the table.
    val people: Int,
    val peopleReach: Float,
    val peopleFullBody: Boolean,
    val flockShare: Int, // one in this many pigeons is drawn
    val kittensSeen: Int,
    val kittenLayers: Int,
) {
    Low(30, 250_000, 24f, 1024, false, 2f, people = 10, peopleReach = 45f, peopleFullBody = false, flockShare = 2, kittensSeen = 1, kittenLayers = 4),
    Middle(60, 400_000, 36f, 1024, true, 4f, people = 20, peopleReach = 60f, peopleFullBody = true, flockShare = 1, kittensSeen = 3, kittenLayers = 6),
    High(60, Int.MAX_VALUE, 46f, 2048, true, 8f, people = 32, peopleReach = 75f, peopleFullBody = true, flockShare = 1, kittensSeen = 3, kittenLayers = 7);

    /**
     * How much of the surface to render into, for a surface of [width] by
     * [height]. Low renders at most 720 on the short side (the 15C is
     * 1600x720, so that is its full picture), and 0.8 of that when the
     * chooser has asked for the extra step down ([lowStep]). Middle and
     * High render the full surface, as the plan's table says.
     */
    fun resolutionScale(width: Int, height: Int, lowStep: Boolean): Float {
        if (this != Low || width <= 0 || height <= 0) return 1f
        val cap = min(1f, 720f / min(width, height))
        return if (lowStep) cap * 0.8f else cap
    }

    /** What is left of the budget for the place itself, once the cat, the
     *  things of 2.7 and the boxes have had their share. */
    val placeBudget: Int get() = if (triangleBudget == Int.MAX_VALUE) Int.MAX_VALUE else triangleBudget - RESERVE

    companion object {
        /** Pomegranates in sight, baskets, awnings, the cat and its cape to
         *  come, and the moving boxes: a guess, replaced by a measurement. */
        const val RESERVE = 30_000
    }
}

/**
 * Watches the drawn frames of a run and decides the next run's level.
 * One step at a time, so it cannot swing between two levels on alternate
 * runs, and only [betweenRuns] may change [level]: a run keeps the level
 * it started with, however it goes. It starts at Low, because steady
 * comes before pretty and the phone to aim at is the weak one; a phone
 * with room climbs one level a run.
 */
class QualityChooser {
    var level: Quality = Quality.Low
        private set

    /** Low at 0.8 of the picture: the last step down, when Low itself is
     *  not steady. Cleared again as soon as a run has room to spare. */
    var lowStep: Boolean = false
        private set

    private val frames = ArrayList<Double>(512) // milliseconds between drawn frames
    private var warm = 0.0 // seconds of the run already seen, loading aside

    /** A drawn frame, [dtMs] after the one before it. The first half
     *  second of a run is not counted: the place is still settling. */
    fun drawn(dtMs: Double) {
        if (dtMs <= 0.0 || dtMs > 250.0) return // a pause, not a frame
        warm += dtMs / 1000.0
        if (warm < 0.5) return
        if (frames.size < 1800) frames += dtMs // half a minute at 60 is plenty
    }

    /**
     * The run is over and the next one is being put in the picture: decide
     * from what was measured, and start measuring again. With too little
     * measured (a short run, a touch straight away) nothing changes.
     * Returns the level the next run starts with.
     */
    fun betweenRuns(): Quality {
        val p90 = percentile90()
        frames.clear()
        warm = 0.0
        if (p90 == null) return level
        when {
            // Not steady even for 30: down a level, or the 0.8 picture on Low.
            p90 > 36.0 -> if (level == Quality.Low) lowStep = true else level = Quality.values()[level.ordinal - 1]
            // Steady for 30 but not for 60: Low is its level, and if it is
            // already Low with the 0.8 picture it keeps it.
            p90 > 20.0 -> level = Quality.Low
            // Room for 120: up a level (High then asks the screen for it by
            // simply not holding back; there is no frame cap to lift here).
            p90 <= 12.5 -> {
                lowStep = false
                if (level != Quality.High) level = Quality.values()[level.ordinal + 1]
            }
            // Room for 60: Low may climb to Middle; Middle and High stay.
            p90 <= 17.5 -> {
                lowStep = false
                if (level == Quality.Low) level = Quality.Middle
            }
            // Between: what it has is what it keeps, but the 0.8 picture
            // is given back if this run was steady at 30 with it.
            else -> if (level == Quality.Low && p90 <= 33.0) lowStep = false
        }
        return level
    }

    /** The 90th percentile frame, or null with under two seconds measured.
     *  The median would hide the hitches the plan cares about (no frame
     *  above 50 ms), and the worst frame alone is one hiccup. */
    private fun percentile90(): Double? {
        if (frames.size < 60 || frames.sum() < 2000.0) return null
        val sorted = frames.sorted()
        return sorted[min(sorted.size - 1, (sorted.size * 0.9).toInt())]
    }
}

/** One piece of a place, as the budget sees it. [low] and [high] are the
 *  corners from its head in the pack. */
class BudgetPiece(
    val material: String,
    val close: Boolean,
    val triangles: Int,
    val low: D3,
    val high: D3,
    /** The piece's whole name in its pack, as `city.far.land`: the map's thinning asks for the land by it. */
    val name: String = "",
) {
    val centre: D3 = D3((low.x + high.x) / 2, (low.y + high.y) / 2, (low.z + high.z) / 2)

    /** How far the eye is from the box itself, not from its middle: the
     *  pieces are chunks tens of metres across, and their middles lie. */
    fun distanceTo(eye: D3): Double {
        val dx = max(max(low.x - eye.x, eye.x - high.x), 0.0)
        val dy = max(max(low.y - eye.y, eye.y - high.y), 0.0)
        val dz = max(max(low.z - eye.z, eye.z - high.z), 0.0)
        return sqrt(dx * dx + dy * dy + dz * dz)
    }
}

object TriangleBudget {
    /**
     * Which pieces to draw, for an eye at [eye] looking along [forward]
     * (unit length). Filament already leaves out what is outside the
     * picture; this is the coarser question of what is worth its triangles
     * at all on this level, asked again only when the eye has moved.
     *
     * The order of keeping is the plan's order of giving up, backwards:
     * the structure first (ground, walls, roofs - never the windows or
     * anything the cat stands on, which live in those pieces), then the
     * dressing, and small `plain` pieces beyond 30 m on Low not at all.
     * A piece that can cast the sun's shadow into the picture is kept as
     * a candidate even behind the camera, within the shadow's reach.
     * Measured on course 1's real pack along the way (see REPORT): Low
     * keeps about 240,000 triangles of the place's 702,036 and gives up
     * mostly `plain`, `leaf` and `metal` chunks; Middle keeps its 370,000
     * and gives up almost nothing within 25 m but `plain`.
     */
    fun select(pieces: List<BudgetPiece>, eye: D3, forward: D3, quality: Quality): BooleanArray {
        val keep = BooleanArray(pieces.size)
        if (quality == Quality.High) {
            keep.fill(true)
            return keep
        }
        val scored = ArrayList<Triple<Double, Double, Int>>(pieces.size) // score, distance, piece
        for ((i, piece) in pieces.withIndex()) {
            val distance = piece.distanceTo(eye)
            val toCentre = piece.centre - eye
            val length = sqrt(toCentre.x * toCentre.x + toCentre.y * toCentre.y + toCentre.z * toCentre.z)
            val ahead = if (length < 1e-6) 1.0 else
                (toCentre.x * forward.x + toCentre.y * forward.y + toCentre.z * forward.z) / length
            val caster = piece.close && piece.material != "ground" && distance < quality.shadowFar
            if (distance >= 15.0 && ahead <= -0.35 && !caster) continue // behind, and casts nothing here
            if (quality == Quality.Low && piece.material == "plain" && distance > 30.0 && piece.triangles < 20_000) continue
            scored += Triple(distance + penalty(piece.material), distance, i)
        }
        scored.sortBy { it.first }
        var spent = 0
        for ((_, distance, i) in scored) {
            val piece = pieces[i]
            // What the cat is standing among is never given up, budget or not.
            val standing = distance <= 6.0 && penalty(piece.material) <= 4.0
            if (standing || spent + piece.triangles <= quality.placeBudget) {
                keep[i] = true
                spent += piece.triangles
            }
        }
        return keep
    }

    /** Metres added to a piece's distance before it is weighed: how much
     *  sooner it may be given up than the structure around it. */
    fun penalty(material: String): Double = when (material) {
        "ground", "hill", "wall", "ashlar", "roof" -> 0.0
        "plaster", "tiles" -> 2.0
        "facade" -> 4.0
        "sign" -> 6.0
        "glass" -> 8.0
        "wood" -> 10.0
        "bark" -> 12.0
        "leaf" -> 14.0
        "cloth" -> 16.0
        "metal" -> 18.0
        "prop" -> 20.0
        "plain" -> 35.0
        else -> 10.0
    }
}
