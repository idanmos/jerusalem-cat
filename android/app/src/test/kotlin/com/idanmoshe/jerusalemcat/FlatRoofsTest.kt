package com.idanmoshe.jerusalemcat

import com.jerusalemcat.play.Course
import com.jerusalemcat.play.D3
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import kotlin.math.abs
import kotlin.math.sqrt

/** The flat roofs beside the way, in the boxes: the cat that strays onto
 *  one must not seem to stand on air. */
class FlatRoofsTest {
    private fun course(n: Int) = Course(
        File(System.getProperty("shared")!!).resolve("Data/Courses/$n.json").readText(),
    )

    @Test
    fun courseOneHasItsFiftyEightRoofs() {
        val course = course(1)
        assertEquals(58, course.roofs.size)
        val b = Boxes.flatRoofs(course)
        // 166 triangles of tops (ear-clipped) and 564 of skirts, counted
        // on the real outlines; every triangle is three points.
        assertEquals(730, b.corners.size / 3)
        assertEquals(b.corners.size, b.places.size / 3)
        assertTrue(b.places.all { it.isFinite() })
    }

    @Test
    fun everyTopLooksUpAndCoversItsRoof() {
        val course = course(1)
        val b = Boxes.flatRoofs(course)
        fun point(i: Int) = D3(b.places[i * 3].toDouble(), b.places[i * 3 + 1].toDouble(), b.places[i * 3 + 2].toDouble())
        var topArea = 0.0
        var tops = 0
        for (t in b.corners.indices step 3) {
            val (p, q, r) = List(3) { point(b.corners[t + it]) }
            val u = q - p
            val v = r - p
            val turned = D3(u.y * v.z - u.z * v.y, u.z * v.x - u.x * v.z, u.x * v.y - u.y * v.x)
            val (x, y, z, w) = List(4) { b.normals[b.corners[t] * 4 + it].toDouble() }
            val normal = D3(2 * (x * z + w * y), 2 * (y * z - w * x), 1 - 2 * (x * x + y * y))
            val length = sqrt(turned.x * turned.x + turned.y * turned.y + turned.z * turned.z)
            assertTrue("triangle ${t / 3} faces its normal", normal.x * turned.x + normal.y * turned.y + normal.z * turned.z > 0.99 * length)
            if (abs(normal.y - 1.0) < 0.001) {
                tops++
                topArea += abs(turned.y) / 2
                assertTrue("a top is at its roof's height", course.roofs.any { abs(it.y - p.y) < 0.001 })
            }
        }
        assertEquals(166, tops)
        // The outlines cover 18,002.6 square metres between them.
        assertEquals(18_002.6, topArea, 1.0)
    }

    @Test
    fun noCourseBreaks() {
        for (n in 0..11) {
            val b = Boxes.flatRoofs(course(n))
            assertTrue("course $n", b.places.all { it.isFinite() })
            assertEquals("course $n", b.corners.size, b.places.size / 3)
        }
    }
}
