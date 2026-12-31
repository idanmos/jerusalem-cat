package com.idanmoshe.jerusalemcat

import com.jerusalemcat.play.Birds
import com.jerusalemcat.play.Course
import com.jerusalemcat.play.D3
import com.jerusalemcat.play.Hands
import com.jerusalemcat.play.Onboarding
import com.jerusalemcat.play.Passers
import com.jerusalemcat.play.Runner
import com.jerusalemcat.play.Save
import com.jerusalemcat.play.Steps
import com.jerusalemcat.play.V2
import com.jerusalemcat.play.V3
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import kotlin.math.hypot
import kotlin.random.Random

/**
 * Plan 3.4, the others, and 4.8, the lesson: the kittens, the dove and the
 * flocks and the people, ported from Play/Troop.swift, Birds.swift and
 * Passers.swift and checked on the real courses, walks and packs of the four
 * real places; and the one joystick explanation, which is all of the lesson
 * Idan kept on Dec 31.
 */
class OthersTest {
    private fun shared() = File(System.getProperty("shared")!!)
    private fun course(number: Int) =
        Course(shared().resolve("Data/Courses/$number.json").readText())
    private fun walks(number: Int) =
        shared().resolve("Data/Courses/${number}walks.json").readText()
    private fun pack(name: String) =
        Pack.open(shared().resolve("Data/Places/$name.things").readBytes(), squeezed = true)

    @Test
    fun everyRealCourseHasThreeKittensFourFlocksAndPeople() {
        for (number in listOf(1, 7, 5, 2)) {
            val course = course(number)
            val run = Run(course, 0.45, number = number, walks = walks(number), people = 32)
            assertEquals("course $number kittens", 3, run.kittens.size)
            assertEquals("course $number kitten numbers", listOf(0, 1, 2), run.kittens.map { it.number }.sorted())
            // Four flocks of five, on roofs of the course, in three coats -
            // counted Dec 31: course 7's first two roofs hold only four each
            // with room for themselves, as the same sums do on the iPhone.
            val counted = mapOf(1 to 20, 7 to 18, 5 to 20, 2 to 20)
            assertEquals("course $number pigeons", counted[number], run.birds.pigeons.size)
            assertEquals("course $number flocks", setOf(0, 1, 2, 3), run.birds.pigeons.map { it.flock }.toSet())
            for (flock in 0..3) {
                assertTrue("course $number flock $flock", run.birds.pigeons.count { it.flock == flock } in 4..5)
            }
            assertTrue(run.birds.pigeons.all { it.coat in 0..2 })
            // The same roofs every time: the seeded dice of Birds.swift.
            val again = Birds(course(number), number)
            assertEquals(
                run.birds.pigeons.map { it.home },
                again.pigeons.map { it.home },
            )
            assertNotNull("course $number people", run.passers)
            assertTrue("course $number people walk", run.passers!!.figures.isNotEmpty())
            assertTrue(run.passers!!.figures.size <= 32)
        }
    }

    @Test
    fun thePacksHoldEveryShapeTheOthersAskFor() {
        val dove = pack("birds")
        val doveShapes = dove.pieces.groupBy { Things.shapeOf(it.name) }
        assertEquals(
            setOf("dove", "dove.tucked", "dove.reach") +
                (0..2).flatMap { s -> (0..15).map { "beat.$s.$it" } },
            doveShapes.keys,
        )
        assertEquals(setOf("feather", "plain"), dove.pieces.map { it.material }.toSet())

        val pigeons = pack("pigeons")
        val pigeonShapes = pigeons.pieces.groupBy { Things.shapeOf(it.name) }
        assertEquals(
            setOf("legs") + (0..2).flatMap { coat ->
                listOf("stand.$coat", "fly.$coat") + (0..9).map { "flap.$coat.$it" }
            },
            pigeonShapes.keys,
        )
        assertEquals(setOf("plume"), pigeons.pieces.map { it.material }.toSet())

        val people = pack("people")
        val peopleShapes = people.pieces.groupBy { Things.shapeOf(it.name) }
        assertEquals(
            (0..7).flatMap { listOf("body$it", "far$it") }.toSet(),
            peopleShapes.keys,
        )
        assertEquals(setOf("person"), people.pieces.map { it.material }.toSet())
        // The far body is the light one, for every variant.
        for (i in 0..7) {
            val full = peopleShapes.getValue("body$i").sumOf { it.indexCount }
            val far = peopleShapes.getValue("far$i").sumOf { it.indexCount }
            assertTrue("person $i far $far of $full", far < full)
        }
    }

    @Test
    fun aWaitingKittenCallsAndAFoundOneFollows() {
        val course = course(1)
        val hero = Runner(course)
        val kit = course.items.first { it.kind == Course.Item.Kind.kit }
        val run = Run(course, 0.45, number = 1, walks = walks(1))
        run.othersActive = true
        val hands = Hands()
        // Standing at the start, the others move and nothing breaks: the dove
        // settles ahead of the cat, the people walk, the kittens wait.
        repeat(60 * 5) { run.update(1 / 60.0, hands) }
        val doveAt = run.birds.dove.p
        assertTrue("dove $doveAt", hypot(doveAt.x - hero.p.x, doveAt.z - hero.p.z) < 60)
        assertTrue(run.passers!!.figures.all { it.position.x.isFinite() && it.yaw.isFinite() })

        // Found, a kitten joins and comes to the hero's steps.
        val steps = Steps()
        val found = run.kittens.first()
        found.join(0)
        repeat(60 * 3) {
            steps.update(1 / 60.0, hero)
            found.update(1 / 60.0, hero, steps, view = 0.0, home = false)
        }
        val at = found.cat.position * com.jerusalemcat.play.CourseCat.size
        assertTrue(
            "kitten at $at, hero at ${hero.p}",
            hypot(at.x - hero.p.x, at.z - hero.p.z) < 6,
        )
        assertEquals(kit.number, run.kittens.first().number)
    }

    @Test
    fun aFlockTakesOffWhenTheCatComesNearAndComesHome() {
        val course = course(1)
        val birds = Birds(course, 1)
        val hero = Runner(course)
        val home = birds.pigeons.first().home
        var fright = false
        // The cat stands on the flock's roof: somebody takes fright.
        repeat(60 * 3) {
            birds.update(1 / 60.0, it / 60.0, hero, at = home, kitten = null)
            if (birds.fright != null) fright = true
        }
        assertTrue("the flock took fright", fright)
        assertTrue(birds.pigeons.any { it.state != com.jerusalemcat.play.Pigeon.State.peck })
        // Quiet again, far away: in time they are all back on the roof.
        repeat(60 * 40) {
            birds.update(1 / 60.0, 3.0 + it / 60.0, hero, at = D3(home.x + 200, home.y, home.z), kitten = null)
        }
        assertTrue(
            "all home: ${birds.pigeons.map { it.state }}",
            birds.pigeons.all { it.state == com.jerusalemcat.play.Pigeon.State.peck },
        )
    }

    @Test
    fun peopleWalkTheirPathsAndNoticeTheCat() {
        val passers = Passers(walks(1), 32, Random(7))!!
        val before = passers.figures.map { it.position }
        val cat = V3(before[0].x + 5f, before[0].y, before[0].z)
        var waved = false
        repeat(60 * 10) {
            passers.update(1 / 60f, it / 60f, cat)
            if (passers.figures.any { f -> f.wave > 0.1f }) waved = true
        }
        assertTrue(passers.figures.all { it.position.x.isFinite() && it.stride.isFinite() })
        assertTrue(
            "somebody walked",
            passers.figures.indices.any {
                hypot(passers.figures[it].position.x - before[it].x, passers.figures[it].position.z - before[it].z) > 1f
            },
        )
        // Not everybody is friendly (three in five are): over a few seeds,
        // somebody standing by the cat waves at it.
        if (!waved) {
            for (seed in 0..20) {
                val crowd = Passers(walks(1), 32, Random(seed))!!
                val by = crowd.figures[0].position
                repeat(60 * 5) {
                    crowd.update(1 / 60f, it / 60f, V3(by.x + 4f, by.y, by.z))
                    if (crowd.figures.any { f -> f.wave > 0.1f }) waved = true
                }
                if (waved) break
            }
        }
        assertTrue("somebody waved at the cat", waved)
        assertNull(Passers("not json", 32))
        assertNull(Passers("[]", 32))
    }

    @Test
    fun theLessonIsTheJoystickExplanationOnly() {
        // At the start of a stick run, and nowhere else: not for the other
        // ways of steering, not once taught, not after the run.
        assertTrue(Onboarding.shows(Save.Steering.stick, emptySet(), running = true))
        assertFalse(Onboarding.shows(Save.Steering.swipe, emptySet(), running = true))
        assertFalse(Onboarding.shows(Save.Steering.tilt, emptySet(), running = true))
        assertFalse(Onboarding.shows(Save.Steering.stick, setOf(Save.Steering.stick), running = true))
        assertFalse(Onboarding.shows(Save.Steering.stick, emptySet(), running = false))
        // The first real push teaches it; a resting thumb does not.
        assertFalse(Onboarding.learned(Save.Steering.stick, emptySet(), 0.3f))
        assertTrue(Onboarding.learned(Save.Steering.stick, emptySet(), 0.31f))
        assertFalse(Onboarding.learned(Save.Steering.swipe, emptySet(), 1f))
        assertFalse(Onboarding.learned(Save.Steering.stick, setOf(Save.Steering.stick), 1f))
        assertEquals(0.3f, Onboarding.PUSH)
    }

    @Test
    fun theOthersAreCheaperOnLow() {
        // The plan's Low: half of the flock, one kitten seen, 4 fur layers,
        // fewer people and always the light body. High is the iPhone's way.
        assertEquals(2, Quality.Low.flockShare)
        assertEquals(1, Quality.Low.kittensSeen)
        assertEquals(4, Quality.Low.kittenLayers)
        assertFalse(Quality.Low.peopleFullBody)
        assertTrue(Quality.Low.people < Quality.Middle.people)
        assertTrue(Quality.Middle.people < Quality.High.people)
        assertEquals(32, Quality.High.people)
        assertEquals(75f, Quality.High.peopleReach)
        assertEquals(1, Quality.High.flockShare)
        assertEquals(7, Quality.High.kittenLayers)
        // And the boxes are still the default the gate test opens in: a run
        // that was not told to show the others does not update them.
        val run = Run(course(1), 0.45, number = 1, walks = walks(1))
        val doveBefore = run.birds.dove.p
        repeat(60) { run.update(1 / 60.0, Hands().apply { stick = V2(0f, -1f) }) }
        assertEquals(doveBefore, run.birds.dove.p)
    }
}
