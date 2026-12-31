package com.idanmoshe.jerusalemcat

import com.jerusalemcat.play.Course
import com.jerusalemcat.play.D3
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

/** Plan 2.7: the shapes of Places/1.things and where CourseThings.swift
 *  puts them, checked against the real course and the real pack. */
class ThingsTest {
    private fun course() = Course(
        File(System.getProperty("shared")!!).resolve("Data/Courses/1.json").readText(),
    )

    private fun pack() = Pack.open(
        File(System.getProperty("shared")!!).resolve("Data/Places/1.things").readBytes(),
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
    fun everyAwningTheCourseAsksForWasBaked() {
        val wanted = Things.wanted(course())
        assertEquals(183, wanted["pom"])
        assertEquals(1, wanted["golden"])
        assertEquals(5, wanted["basket"])
        assertEquals(5, wanted["wheel"])
        // Seven trampolines and, since the Dec 31 merge re-baked the pack,
        // all seven awning shapes are in it.
        val shapes = pack().pieces.map { Things.shapeOf(it.name) }.toSet()
        val missing = wanted.keys.filter { it !in shapes }
        assertEquals(emptyList<String>(), missing)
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
