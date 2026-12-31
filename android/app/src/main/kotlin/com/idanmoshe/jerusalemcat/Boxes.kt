package com.idanmoshe.jerusalemcat

import com.jerusalemcat.play.Course
import com.jerusalemcat.play.D3
import com.jerusalemcat.play.Plat
import com.jerusalemcat.play.Rope
import com.jerusalemcat.play.XY
import com.jerusalemcat.play.hypot3
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin
import kotlin.math.sqrt

/** The points of plain boxes, as Filament wants them: a place, the normal as a quaternion that turns +Z to it, and a colour. */
class Boxes {
    val places = ArrayList<Float>()   // 3 a point
    val normals = ArrayList<Float>()  // 4 a point
    val colours = ArrayList<Byte>()   // 4 a point
    val corners = ArrayList<Int>()    // 3 a triangle, against the clock as seen from outside

    /** From [a] to [b] along its own z. The heights at each of these ends, so that a box can lean. */
    fun box(x: Double, z: Double, yaw: Double, halfX: Double, a: Double, b: Double, topA: Double, topB: Double, lowA: Double, lowB: Double, colour: Int) {
        val c = cos(yaw)
        val s = sin(yaw)
        val eight = List(8) { i -> // bit 0: +x, bit 1: +z, bit 2: top
            val lx = if (i and 1 > 0) halfX else -halfX
            val back = i and 2 > 0
            val lz = if (back) b else a
            val y = if (i and 4 > 0) (if (back) topB else topA) else (if (back) lowB else lowA)
            D3(x + lx * c + lz * s, y, z - lx * s + lz * c)
        }
        for (side in SIDES) {
            val base = places.size / 3
            val q = turnTo(cross(eight[side[1]] - eight[side[0]], eight[side[2]] - eight[side[0]]))
            for (i in side) {
                val p = eight[i]
                places += p.x.toFloat(); places += p.y.toFloat(); places += p.z.toFloat()
                normals += q
                for (shift in intArrayOf(16, 8, 0)) colours += linear(colour shr shift and 255)
                colours += -1
            }
            for (i in intArrayOf(0, 1, 2, 0, 2, 3)) corners += base + i
        }
    }

    /** What the cat stands on, at its own place or at another one. */
    fun plat(q: Plat, at: D3 = D3(q.x, q.y, q.z), yaw: Double = q.yaw) {
        fun top(z: Double) = at.y - q.y + q.top(0.0, z)
        fun low(z: Double) = if (q.bottom < -50) top(z) - 3 else min(at.y - q.y + q.bottom, top(z) - 0.2)
        val bend = q.peak?.let { (it - q.y) / q.slope }?.takeIf { it > -q.halfZ && it < q.halfZ } // stairs end in a landing
        listOfNotNull(-q.halfZ, bend, q.halfZ).zipWithNext { a, b ->
            box(at.x, at.z, yaw, q.halfX, a, b, top(a), top(b), low(a), low(b), colour(q.kind))
        }
    }

    fun rope(r: Rope) {
        List(9) { r.point(it / 8.0) }.zipWithNext { a, b ->
            val half = hypot(b.x - a.x, b.z - a.z) / 2
            box((a.x + b.x) / 2, (a.z + b.z) / 2, atan2(b.x - a.x, b.z - a.z), 0.04, -half, half, a.y, b.y, a.y - 0.08, b.y - 0.08, 0x553311)
        }
    }

    /**
     * A flat roof beside the way: its outline in the course (corners in x
     * and z, all of them wound the same way in course 1, ten of the 58 not
     * convex), its top at [y], and a skirt down [skirt] metres so it reads
     * as a roof and not a sheet of paper from the side. The top is cut into
     * triangles by ear clipping, which a fan from one corner cannot do for
     * a roof that bends back on itself.
     */
    fun roof(corners: List<XY>, y: Double, colour: Int, skirt: Double = 4.0) {
        if (corners.size < 3) return
        val order = if (signedArea(corners) < 0) corners.reversed() else corners
        for ((a, b, c) in ears(order)) {
            // Wound against the outline, so the face looks up.
            triangle(D3(a.x, y, a.y), D3(c.x, y, c.y), D3(b.x, y, b.y), colour)
        }
        val side = darken(colour)
        for (i in order.indices) {
            val a = order[i]
            val b = order[(i + 1) % order.size]
            val ta = D3(a.x, y, a.y)
            val tb = D3(b.x, y, b.y)
            val ba = D3(a.x, y - skirt, a.y)
            val bb = D3(b.x, y - skirt, b.y)
            triangle(ta, tb, bb, side)
            triangle(ta, bb, ba, side)
        }
    }

    private fun triangle(a: D3, b: D3, c: D3, colour: Int) {
        val base = places.size / 3
        val q = turnTo(cross(b - a, c - a))
        for (p in listOf(a, b, c)) {
            places += p.x.toFloat(); places += p.y.toFloat(); places += p.z.toFloat()
            normals += q
            for (shift in intArrayOf(16, 8, 0)) colours += linear(colour shr shift and 255)
            colours += -1
        }
        corners += base; corners += base + 1; corners += base + 2
    }

    private fun signedArea(corners: List<XY>): Double {
        var area = 0.0
        for (i in corners.indices) {
            val a = corners[i]
            val b = corners[(i + 1) % corners.size]
            area += a.x * b.y - b.x * a.y
        }
        return area / 2
    }

    /** Ear clipping of a simple polygon wound positively in x/z. A corner
     *  is an ear when it bends the same way as the whole and no other
     *  corner lies inside its triangle. If no ear is found (a degenerate
     *  outline), what is left is fanned rather than dropped: a roof with a
     *  wrong triangle still reads better than a hole the cat stands on. */
    private fun ears(corners: List<XY>): List<Triple<XY, XY, XY>> {
        val left = corners.toMutableList()
        val out = ArrayList<Triple<XY, XY, XY>>()
        fun cross2(a: XY, b: XY, c: XY) =
            (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
        var guard = 0
        while (left.size > 3 && guard++ < corners.size * corners.size) {
            var cut = -1
            for (i in left.indices) {
                val a = left[(i + left.size - 1) % left.size]
                val b = left[i]
                val c = left[(i + 1) % left.size]
                if (cross2(a, b, c) <= 1e-9) continue
                val inside = left.any { p ->
                    p !== a && p !== b && p !== c &&
                        cross2(a, b, p) > 1e-9 && cross2(b, c, p) > 1e-9 && cross2(c, a, p) > 1e-9
                }
                if (!inside) { cut = i; break }
            }
            if (cut < 0) break
            val a = left[(cut + left.size - 1) % left.size]
            val b = left[cut]
            val c = left[(cut + 1) % left.size]
            out += Triple(a, b, c)
            left.removeAt(cut)
        }
        if (left.size == 3) out += Triple(left[0], left[1], left[2])
        else for (i in 1 until left.size - 1) out += Triple(left[0], left[i], left[i + 1])
        return out
    }

    private fun darken(colour: Int): Int {
        fun part(shift: Int) = ((colour shr shift and 255) * 0.72).toInt() shl shift
        return part(16) or part(8) or part(0)
    }
    companion object {
        private val SIDES = arrayOf(intArrayOf(6, 7, 5, 4), intArrayOf(0, 1, 3, 2), intArrayOf(3, 1, 5, 7), intArrayOf(0, 2, 6, 4), intArrayOf(2, 3, 7, 6), intArrayOf(1, 0, 4, 5))

        /** All of a course that never moves. */
        fun still(course: Course) = Boxes().apply {
            for (q in course.plats) if (q.train == null) plat(q)
            for (r in course.ropes) rope(r)
            for (o in course.zones) if (o.kind == "solid" || o.kind == "jar") { // what the cat bumps into
                box(o.at.x, o.at.z, 0.0, o.radius, -o.radius, o.radius, o.at.y + 0.75, o.at.y + 0.75, o.at.y, o.at.y, if (o.kind == "jar") 0xB5653A else 0x8C8577)
            }
        }

        /**
         * The flat roofs beside the way, which a cat that strays can stand
         * on. They were left out of the boxes, so there the cat seemed to
         * stand on air (TASKS.md); the real place has them in its shapes,
         * so this is for the boxes only, drawn beside [still] as its own
         * mesh so that what the cat stands on is never culled by quality.
         * Course 1 has 58 of them, 4 to 22 corners each.
         */
        fun flatRoofs(course: Course) = Boxes().apply {
            for (r in course.roofs) roof(r.outline.corners, r.y, 0xD9C3A3)
        }

        /** Around its own middle, to be moved. */
        fun one(halfX: Double, halfY: Double, halfZ: Double, colour: Int) = Boxes().apply { box(0.0, 0.0, 0.0, halfX, -halfZ, halfZ, halfY, halfY, -halfY, -halfY, colour) }

        /**
         * A ball of radius 1 around its own middle, to be moved and sized by
         * its transform: the glow balls of CourseThings.swift (a lantern's
         * flame and halo, a kit's beam), which no `.things` pack holds a
         * shape for. Each point's normal is its own direction, as the glow
         * material reads the geometric normal to fade the ball's edge, so
         * the ball is fine enough that the fade shows no facets: 24 sides
         * by 16 rings, 720 triangles, against a place's million.
         */
        fun ball(colour: Int, sides: Int = 24, rings: Int = 16) = Boxes().apply {
            fun at(side: Int, ring: Int): D3 {
                val yaw = 2 * Math.PI * side / sides
                val pitch = Math.PI * ring / rings // 0 at the top pole, pi at the bottom
                return D3(sin(pitch) * sin(yaw), cos(pitch), sin(pitch) * cos(yaw))
            }
            for (ring in 0 until rings) {
                for (side in 0 until sides) {
                    val a = at(side, ring)
                    val b = at(side + 1, ring)
                    val c = at(side + 1, ring + 1)
                    val d = at(side, ring + 1)
                    // Wound so the face looks out of the ball, as the boxes do.
                    if (ring > 0) triangle(a, d, b, colour)
                    if (ring < rings - 1) triangle(b, d, c, colour)
                }
            }
        }

        private fun colour(kind: Plat.Kind) = when (kind) {
            Plat.Kind.roof -> 0xD9C3A3
            Plat.Kind.crate -> 0x9C6635
            Plat.Kind.tramp -> 0xE05246
            Plat.Kind.slide -> 0xCC4B37
            Plat.Kind.steps -> 0xC2B299
            Plat.Kind.stone -> 0xE6DFD3
            Plat.Kind.dome -> 0xB8A382
            Plat.Kind.deck -> 0x7B8B99
            Plat.Kind.car -> 0x3E6E8C
            Plat.Kind.real -> 0x888888
        }

        private fun linear(v: Int): Byte = ((v / 255.0).pow(2.2) * 255).toInt().toByte()
        private fun cross(a: D3, b: D3) = D3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)

        private fun turnTo(v: D3): List<Float> {
            val n = v / hypot3(v.x, v.y, v.z)
            if (n.z < -0.9999) return listOf(1f, 0f, 0f, 0f)
            val l = sqrt(n.y * n.y + n.x * n.x + (1 + n.z) * (1 + n.z))
            return listOf((-n.y / l).toFloat(), (n.x / l).toFloat(), 0f, ((1 + n.z) / l).toFloat())
        }
    }
}
