package com.idanmoshe.jerusalemcat

import com.jerusalemcat.play.Course
import com.jerusalemcat.play.Hands
import com.jerusalemcat.play.V2
import com.jerusalemcat.play.hypot3
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

class RunTest {
    private fun run(n: Int = 1) = Run(Course(File(System.getProperty("shared")!!).resolve("Data/Courses/$n.json").readText()), 0.45)

    @Test
    fun aJumpIsNeverLostOnAFastScreen() {
        for (wait in 0..3) {
            val run = run()
            val hands = Hands()
            repeat(240 + wait) { run.update(1 / 144.0, hands) } // stands on the first roof
            val floor = run.seen[0].p.y
            hands.press()
            hands.jumping = false // the finger was gone before the next step
            var top = floor
            repeat(60) { run.update(1 / 144.0, hands); top = maxOf(top, run.seen[0].p.y) }
            assertTrue("jumped ${top - floor} m", top - floor > 0.3)
        }
    }

    @Test
    fun theSameRunAtEveryRate() {
        val ends = listOf(30, 60, 90, 120).map { rate ->
            val run = run()
            val hands = Hands().apply { stick = V2(0f, -1f) }
            repeat(rate * 3) { run.update(1.0 / rate, hands) }
            run.seen[0].p
        }
        for (p in ends) assertTrue("$ends", hypot3(p.x - ends[1].x, p.y - ends[1].y, p.z - ends[1].z) < 0.35) // less than two steps of a run
    }

    /** Always ahead, with a jump every so many steps. */
    private fun play(side: Float, every: Int): Run {
        val run = run()
        val hands = Hands().apply { stick = V2(side, -1f) }
        for (t in 0 until 150 * 60) {
            if (t % every == 0) hands.press()
            if (t % every == 15) hands.jumping = false
            run.update(1 / 60.0, hands)
        }
        return run
    }

    @Test
    fun aRunEndsAtHomeOrWithoutHearts() {
        val home = play(0f, 45) // course 1 as re-baked in the Dec 31 merge
        assertEquals(Run.Phase.Home, home.phase)
        assertTrue(home.ended > 1 && home.score.hearts > 0)
        val out = play(-1f, 97)
        assertEquals(Run.Phase.Out, out.phase)
        assertTrue(out.score.hearts <= 0)
    }
}
