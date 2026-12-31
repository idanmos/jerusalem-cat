package com.idanmoshe.jerusalemcat

import com.jerusalemcat.play.Course
import com.jerusalemcat.play.D3
import com.jerusalemcat.play.Rope
import com.jerusalemcat.play.hypot3
import kotlin.math.atan2
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

/**
 * Plan step 2.7: what stands and moves on a course. `Places/1.things` holds
 * shapes around their own zero, each piece named `material.shape` (the way
 * Shapes.swift groups them); where each shape stands is CourseThings.swift,
 * and this file is that placing, as sums a test can check. Picture draws
 * what this says, in the one grey material until the materials of 2.4 land
 * (the baked colour in the points is not read as colour, as in grey.mat).
 *
 * Course 1's pack, counted on the real file: 10 pieces, 5,871 points,
 * 7,324 triangles, in 8 shapes - pom, golden, basket (3 pieces), wheel,
 * and awning0 to awning3. There is no lantern shape, cart, jug or cloth in
 * it: a lantern is a flame and a halo of light in CourseThings.swift, and
 * the carts and jugs of the plan belong to other courses' packs. The
 * course has 183 pomegranates, 1 secret, 3 kits, 15 lamps, 7 trampoline
 * plats and 5 ropes; only four awning shapes were baked for its seven
 * trampolines, and the iPhone draws nothing for the other three, so
 * neither does this.
 */
object Things {
    /** The shape a piece belongs to: `cloth.awning0` is awning0. */
    fun shapeOf(pieceName: String): String = pieceName.substringAfter('.', "")

    /** Where a shape stands: a place, a turn about the up axis, a lean
     *  about the forward axis, and a size. [shown] is false when it is
     *  taken, too near, or too far to be worth drawing. */
    class At(
        val p: D3,
        val yaw: Double = 0.0,
        val lean: Double = 0.0,
        val scale: Double = 1.0,
        val scaleY: Double = scale,
        val shown: Boolean = true,
    )

    private fun clamp01(v: Double) = min(1.0, max(0.0, v))

    /**
     * A pomegranate, as CourseThings.swift places it: it grows in from
     * 60 m, shrinks away inside 2.4 m of the eye, bobs and turns. The
     * shape is 0.12 m tall around its zero and is drawn 4.7 times that.
     * [index] is its number among the pomegranates, for the bob's phase.
     * Once the cat is home ([home]) the pomegranates are gone and the
     * lanterns light instead.
     */
    fun pom(item: Course.Item, index: Int, time: Double, eye: D3, home: Boolean): At {
        val d = item.at - eye
        val far = hypot3(d.x, d.y, d.z)
        val shown = !item.got && far > 2.4 && far < 60.0 && !home
        val grow = clamp01((far - 2.4) / 1.8) * clamp01((60.0 - far) / 12.0)
        return At(
            p = D3(item.at.x, item.at.y - 0.24 + sin(time * 2.4 + index * 0.6) * 0.09, item.at.z),
            yaw = time * 1.4 + index * 0.4,
            lean = 0.18,
            scale = 4.7 * max(0.01, grow),
            shown = shown,
        )
    }

    /** The golden secret: bigger, slower, and never hidden by distance. */
    fun golden(item: Course.Item, time: Double): At = At(
        p = D3(item.at.x, item.at.y + sin(time * 2.0) * 0.12 - 0.3, item.at.z),
        yaw = time * 1.5,
        scale = 6.0,
        shown = !item.got,
    )

    /**
     * A lantern's flame and halo. There is no shape for them in the pack;
     * on the iPhone they are balls of glow, and here they are plain boxes
     * of the same size and place until the glow material lands. [lit] is
     * how lit this lantern is, 0 to 1, eased by the caller: a lamp the cat
     * has reached stays lit, and after home they light one after another
     * out from the cat (see [lampLit]).
     */
    fun flame(item: Course.Item, index: Int, time: Double, lit: Double): At {
        val flicker = flicker(index, time)
        return At(
            p = D3(item.at.x + sin(time * 9.0 + index) * 0.01, item.at.y + 1.6, item.at.z),
            scale = 0.09 * lit,
            scaleY = 0.16 * flicker * lit,
            shown = lit > 0.02,
        )
    }

    fun halo(item: Course.Item, index: Int, time: Double, lit: Double): At = At(
        p = D3(item.at.x, item.at.y + 1.6, item.at.z),
        scale = 0.85 * flicker(index, time) * lit,
        shown = lit > 0.02,
    )

    private fun flicker(index: Int, time: Double) =
        0.85 + 0.1 * sin(time * 11.0 + index * 3.0) + 0.07 * sin(time * 23.0 + index)

    /** Whether a lantern wants to be lit: reached, or the homecoming
     *  light has spread [homeSeconds] * 14 metres from the cat. */
    fun lampLit(item: Course.Item, cat: D3, homeSeconds: Double?): Boolean =
        item.got || (homeSeconds != null &&
            homeSeconds * 14.0 > kotlin.math.hypot(item.at.x - cat.x, item.at.z - cat.z))

    /** A kit's beam of light: a box here, a ball of glow on the iPhone. */
    fun beam(item: Course.Item, time: Double): At = At(
        p = D3(item.at.x, item.at.y + 0.5, item.at.z),
        scale = 1.25 + 0.12 * sin(time * 3.0),
        shown = !item.got,
    )

    /**
     * A basket on its rope, and its wheel. The basket shape hangs below
     * its zero (its points run from -2.43 to -0.41), and it is put at the
     * rope's point with the cat's hang added, as on the iPhone. [riding]
     * is whether the cat is on this rope: then the basket takes the
     * rope's own swing and no idle sway. The wheel turns with the rope's
     * travel; its angle is the caller's to keep, as it only ever grows.
     */
    fun basket(rope: Rope, index: Int, time: Double, riding: Boolean): At {
        val q = rope.point(rope.at)
        val way = atan2(-(rope.b.x - rope.a.x), -(rope.b.z - rope.a.z))
        val swing = rope.swing + if (riding) 0.0 else sin(time * 1.1 + index * 7.0) * 0.035
        return At(
            p = D3(q.x, q.y + HANG + rope.bob, q.z),
            yaw = way + if (riding) 0.0 else sin(time * 1.3 + index * 9.0) * 0.02,
            lean = swing,
        )
    }

    /** An awning over a trampoline plat: the shape is baked at the plat's
     *  own size around its zero, so it stands at the plat and only its
     *  height answers the cat. [dip] is the spring's, kept by the caller. */
    fun awning(platX: Double, platY: Double, platZ: Double, dip: Double): At =
        At(p = D3(platX, platY, platZ), scale = 1.0, scaleY = 1.0 + dip * 7.0)

    /** The cat's hang below a rope, Runner.hang in the rules. */
    const val HANG = 2.35

    /** Ease towards a target at [rate] a second, as ease() in the Swift. */
    fun ease(rate: Double, dt: Double): Double = 1.0 - kotlin.math.exp(-rate * dt)

    /** How many of each shape a course asks for, against what the pack
     *  holds: for the report and the test, so a missing shape is named
     *  rather than silently not drawn. */
    fun wanted(course: Course): Map<String, Int> {
        val counts = LinkedHashMap<String, Int>()
        for (item in course.items) {
            val shape = when (item.kind) {
                Course.Item.Kind.pom -> "pom"
                Course.Item.Kind.secret -> "golden"
                Course.Item.Kind.lamp, Course.Item.Kind.kit -> continue
            }
            counts[shape] = (counts[shape] ?: 0) + 1
        }
        course.plats.filter { it.kind == com.jerusalemcat.play.Plat.Kind.tramp }
            .forEachIndexed { i, _ -> counts["awning$i"] = 1 }
        if (course.ropes.isNotEmpty()) {
            counts["basket"] = course.ropes.size
            counts["wheel"] = course.ropes.size
        }
        return counts
    }
}
