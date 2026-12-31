package com.idanmoshe.jerusalemcat

import com.jerusalemcat.play.Course
import com.jerusalemcat.play.D3
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

/** Plan 2.7: the shapes of Places/N.things and where CourseThings.swift
 *  puts them, checked against the real courses and the real packs of the
 *  four real places (1, then 7, 5, 2). */
class ThingsTest {
    private fun course(number: Int = 1) = Course(
        File(System.getProperty("shared")!!).resolve("Data/Courses/$number.json").readText(),
    )

    private fun pack(number: Int = 1) = Pack.open(
        File(System.getProperty("shared")!!).resolve("Data/Places/$number.things").readBytes(),
        squeezed = true,
    )

    @Test
    fun thePackHoldsElevenShapes() {
        val pack = pack()
        assertEquals(13, pack.pieces.size)
        assertEquals(6_261, pack.pieces.sumOf { it.pointCount })
        assertEquals(7_972, pack.pieces.sumOf { it.indexCount } / 3)
        val shapes = pack.pieces.groupBy { Things.shapeOf(it.name) }
        assertEquals(
            setOf("pom", "golden", "basket", "wheel", "awning0", "awning1", "awning2", "awning3", "awning4", "awning5", "awning6"),
            shapes.keys,
        )
        assertEquals(3, shapes.getValue("basket").size)
        for (piece in pack.pieces) {
            assertTrue(piece.name, piece.material.isNotEmpty())
            assertTrue(piece.name, Things.shapeOf(piece.name).isNotEmpty())
        }
    }

    @Test
    fun everyShapeEachRealCourseAsksForWasBaked() {
        // Counted on the real courses and packs, Dec 31: pomegranates,
        // secrets, ropes and trampolines a course. Every awning shape a
        // course asks for is in its pack, and no pack holds a lantern or
        // kit shape: those are glow balls, and every course has both.
        val counted = mapOf(
            1 to listOf(183, 1, 5, 7),
            7 to listOf(250, 2, 4, 10),
            5 to listOf(230, 2, 3, 9),
            2 to listOf(252, 1, 4, 3),
        )
        for ((number, counts) in counted) {
            val course = course(number)
            val wanted = Things.wanted(course)
            assertEquals("course $number pom", counts[0], wanted["pom"])
            assertEquals("course $number golden", counts[1], wanted["golden"])
            assertEquals("course $number basket", counts[2], wanted["basket"])
            assertEquals("course $number wheel", counts[2], wanted["wheel"])
            assertEquals(
                "course $number awnings", counts[3],
                wanted.keys.count { it.startsWith("awning") },
            )
            val shapes = pack(number).pieces.map { Things.shapeOf(it.name) }.toSet()
            assertEquals(
                "course $number missing shapes",
                emptyList<String>(), wanted.keys.filter { it !in shapes },
            )
            assertTrue("course $number lamps are glow", course.items.any { it.kind == Course.Item.Kind.lamp })
            assertTrue("course $number kits are glow", course.items.any { it.kind == Course.Item.Kind.kit })
            assertFalse("course $number pack has no lamp shape", "lamp" in shapes)
            assertFalse("course $number pack has no kit shape", "kit" in shapes)
        }
    }

    @Test
    fun aPomegranateGrowsInAndShrinksAway() {
        val item = course().items.first { it.kind == Course.Item.Kind.pom }
        val far = Things.pom(item, 0, 0.0, item.at + D3(100.0, 0.0, 0.0), home = false)
        assertFalse("beyond 60 m it is not drawn", far.shown)
        val near = Things.pom(item, 0, 0.0, item.at + D3(1.0, 0.0, 0.0), home = false)
        assertFalse("inside 2.4 m of the eye it is not drawn", near.shown)
        val seen = Things.pom(item, 0, 0.0, item.at + D3(20.0, 0.0, 0.0), home = false)
        assertTrue(seen.shown)
        assertEquals(4.7, seen.scale, 0.001)
        val home = Things.pom(item, 0, 0.0, item.at + D3(20.0, 0.0, 0.0), home = true)
        assertFalse("once home, the lanterns light instead", home.shown)
        item.got = true
        assertFalse(Things.pom(item, 0, 0.0, item.at + D3(20.0, 0.0, 0.0), home = false).shown)
    }

    @Test
    fun aLanternLightsWhenReachedAndAfterHome() {
        val course = course()
        val lamp = course.items.first { it.kind == Course.Item.Kind.lamp }
        assertFalse(Things.lampLit(lamp, lamp.at + D3(50.0, 0.0, 0.0), homeSeconds = null))
        assertFalse(Things.lampLit(lamp, lamp.at + D3(50.0, 0.0, 0.0), homeSeconds = 1.0))
        assertTrue(Things.lampLit(lamp, lamp.at + D3(50.0, 0.0, 0.0), homeSeconds = 10.0))
        lamp.got = true
        assertTrue(Things.lampLit(lamp, lamp.at + D3(50.0, 0.0, 0.0), homeSeconds = null))
        val flame = Things.flame(lamp, 0, 0.0, lit = 0.0)
        assertFalse(flame.shown)
        assertTrue(Things.flame(lamp, 0, 0.0, lit = 1.0).shown)
        assertEquals(lamp.at.y + 1.6, Things.halo(lamp, 0, 0.0, lit = 1.0).p.y, 0.001)
    }

    @Test
    fun aBasketHangsAtItsRope() {
        val rope = course().ropes.first()
        val at = Things.basket(rope, 0, 0.0, riding = false)
        val q = rope.point(rope.at)
        assertEquals(q.x, at.p.x, 0.001)
        assertEquals(q.y + Things.HANG + rope.bob, at.p.y, 0.001)
        assertEquals(q.z, at.p.z, 0.001)
    }
}
