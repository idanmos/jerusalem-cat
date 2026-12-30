package com.idanmoshe.jerusalemcat

import com.jerusalemcat.play.Course
import com.jerusalemcat.play.D3
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

class BoxesTest {
    private fun course(n: Int) = Course(File(System.getProperty("shared")!!).resolve("Data/Courses/$n.json").readText())

    /** Filament leaves out what is seen from behind, and lights by the normals: both have to look out of the box. */
    @Test
    fun everySideLooksOut() {
        for (n in 0..11) {
            val b = Boxes.still(course(n))
            fun point(i: Int) = D3(b.places[i * 3].toDouble(), b.places[i * 3 + 1].toDouble(), b.places[i * 3 + 2].toDouble())
            assertTrue(b.corners.size / 3 % 12 == 0 && b.places.all { it.isFinite() })
            for (t in b.corners.indices step 3) {
                val (p, q, r) = List(3) { point(b.corners[t + it]) }
                val box = b.corners[t] / 24 * 24
                val middle = (0 until 24).fold(D3.zero) { a, i -> a + point(box + i) } / 24.0
                val u = q - p
                val v = r - p
                val turned = D3(u.y * v.z - u.z * v.y, u.z * v.x - u.x * v.z, u.x * v.y - u.y * v.x)
                val (x, y, z, w) = List(4) { b.normals[b.corners[t] * 4 + it].toDouble() }
                val normal = D3(2 * (x * z + w * y), 2 * (y * z - w * x), 1 - 2 * (x * x + y * y)) // +Z turned by it
                assertEquals(1.0, dot(normal, normal), 1e-4)
                assertTrue("course $n, triangle ${t / 3}", dot(turned, p - middle) > 0 && dot(normal, turned) > 0.99 * Math.sqrt(dot(turned, turned)))
            }
        }
    }

    private fun dot(a: D3, b: D3) = a.x * b.x + a.y * b.y + a.z * b.z
}
