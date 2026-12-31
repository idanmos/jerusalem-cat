package com.jerusalemcat.play

import kotlin.math.cos
import kotlin.math.sin
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Plan step 4.5: tilt from the accelerometer alone, as on the Redmi 15C.
 * The numbers are the sensor's: at rest upright it says (0, 9.81, 0), and
 * rolled right by an angle it says (-sin, cos, 0) of that.
 */
class LeanTest {
    private val g = 9.81

    private fun Lean.feed(ax: Double, ay: Double, az: Double, seconds: Double, from: Double, hold: Lean.Hold): Double {
        var time = from
        val steps = (seconds / 0.02).toInt()
        repeat(steps) {
            time += 0.02
            feel(ax, ay, az, 0.02, time, hold)
        }
        return time
    }

    private fun Lean.roll(degrees: Double, seconds: Double, from: Double): Double {
        val a = Math.toRadians(degrees)
        return feed(-sin(a) * g, cos(a) * g, 0.0, seconds, from, Lean.Hold.upright)
    }

    @Test
    fun theWayItIsHeldAtTheStartIsTheMiddle() {
        val lean = Lean()
        var time = lean.roll(10.0, 1.0, 0.0) // held already rolled: that is straight ahead
        assertEquals(0f, lean.aside, 0.001f)
        time = lean.roll(30.0, 1.0, time) // 20 degrees more is all the way
        assertEquals(1f, lean.aside, 0.001f)
        lean.roll(-10.0, 1.0, time) // 20 the other way
        assertEquals(-1f, lean.aside, 0.001f)
    }

    @Test
    fun twoDegreesAreNoneAndTwentyAreAllTheWay() {
        val lean = Lean()
        var time = lean.roll(0.0, 1.0, 0.0)
        time = lean.roll(2.0, 1.0, time)
        assertEquals(0f, lean.aside, 0.001f)
        time = lean.roll(11.25, 1.0, time) // halfway between 2.5 and 20
        assertEquals(0.5f, lean.aside, 0.02f)
        lean.roll(25.0, 1.0, time)
        assertEquals(1f, lean.aside, 0.001f)
        assertTrue(lean.stick.length() <= 1f)
    }

    @Test
    fun shakingDoesNotSteer() {
        val lean = Lean()
        var time = lean.roll(0.0, 1.0, 0.0)
        // The hand's own shaking on top of the pull of the earth, back and forth.
        repeat(100) { i ->
            time += 0.02
            lean.feel(if (i % 2 == 0) 1.5 else -1.5, g, 0.0, 0.02, time, Lean.Hold.upright)
            assertEquals("step $i", 0f, lean.aside, 0.001f)
        }
        // In free fall the sensor says nothing, and the lean stays what it was.
        lean.feel(0.0, 0.0, 0.0, 0.02, time + 0.02, Lean.Hold.upright)
        assertEquals(0f, lean.aside, 0.001f)
    }

    @Test
    fun turningThePhoneWaitsForStillnessAndTakesANewMiddle() {
        val lean = Lean()
        var time = lean.roll(0.0, 1.0, 0.0)
        // Turned on its side, top to the left: the pull of the earth is along -x
        // in the phone's axes, so the sensor says (+9.81, 0, 0).
        time = lean.feed(g, 0.0, 0.0, 0.1, time, Lean.Hold.topLeft)
        assertEquals("not yet: the hands are still turning it", 0f, lean.aside, 0.001f)
        time = lean.feed(g, 0.0, 0.0, 1.0, time, Lean.Hold.topLeft)
        assertEquals("held still on its side is the new middle", 0f, lean.aside, 0.001f)
        // Rolled 20 degrees from there, top still to the left: gravity gains a
        // part along -y of the phone, so the sensor gains +y... and the cat goes right.
        val a = Math.toRadians(20.0)
        lean.feed(cos(a) * g, sin(a) * g, 0.0, 1.0, time, Lean.Hold.topLeft)
        assertEquals(1f, lean.aside, 0.05f)
    }
}
