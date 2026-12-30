package com.idanmoshe.jerusalemcat

import com.jerusalemcat.play.Course
import com.jerusalemcat.play.D3
import com.jerusalemcat.play.Plat
import com.jerusalemcat.play.Rope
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

        /** Around its own middle, to be moved. */
        fun one(halfX: Double, halfY: Double, halfZ: Double, colour: Int) = Boxes().apply { box(0.0, 0.0, 0.0, halfX, -halfZ, halfZ, halfY, halfY, -halfY, -halfY, colour) }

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
