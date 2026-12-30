package com.jerusalemcat.play

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import org.junit.Assert.assertEquals
import org.junit.Test
import java.io.File
import kotlin.math.hypot

/** The runs recorded from the browser game, played again: every place, event and score has to come out the same. */
class RecordedRunTest {
    @Serializable
    private data class Recording(
        val course: Int, val how: String, val steps: Int, val every: Int,
        val presses: List<List<Double>>, val places: List<Double>, val events: List<List<String>>, val score: List<List<Int>>
    )

    private val shared = File(System.getProperty("shared")!!)
    private val json = Json { ignoreUnknownKeys = true; isLenient = true } // an event is [12,"jump"]

    @Test
    fun everyRecordingComesOutTheSame() {
        val files = shared.resolve("tools/linux/runs").listFiles { f -> f.extension == "json" }!!.sortedBy { it.name }
        assertEquals("recordings", 36, files.size)
        val wrong = files.mapNotNull { f -> compare(json.decodeFromString(f.readText()))?.let { "${f.name}: $it" } }
        assertEquals(wrong.joinToString("\n"), 0, wrong.size)
    }

    /** What differs, or null when nothing does. */
    private fun compare(rec: Recording): String? {
        val course = Course(shared.resolve("Data/Courses/${rec.course}.json").readText())
        val cat = Runner(course)
        val pilot = Pilot(cat)
        val score = Score(course)
        val dt = 1.0 / 60.0
        val sums = mutableListOf<List<Int>>()
        val events = mutableListOf<List<String>>()
        var next = 0
        var now = emptyList<Double>()
        var worst = 0.0

        // A press: step, jump held, jump pressed, dive, brake, change of lane, and for stick and tilt the push aside and ahead.
        fun on(i: Int) = now.getOrElse(i) { 0.0 } > 0.0
        for (t in 0 until rec.steps) {
            if (next < rec.presses.size && rec.presses[next][0].toInt() == t) now = rec.presses[next++]
            if (now.size > 5 && now[5] != 0.0) pilot.step(now[5])
            val push = if (now.size > 6) Pilot.Push(now[6], now[7], rec.how == "tilt") else null
            val wish = pilot.steer(dt, brake = on(4), push = push)
            wish.jump = on(1); wish.press = on(2); wish.dive = on(3)
            val fast = if (cat.state == Runner.State.ground) hypot(cat.v.x, cat.v.z) else 0.0
            cat.step(dt, wish)
            score.step(dt, cat, wish, fast)

            val sum = listOf(score.poms, score.flow, score.hearts, score.lanterns, score.kittens, if (score.golden) 1 else 0, if (score.home == null) 0 else 1)
            if (sums.lastOrNull()?.drop(1) != sum) sums += listOf(t) + sum
            for (e in cat.events) {
                events += listOf("$t", e.name)
                if (e is Runner.Event.Set) pilot.restart()
            }
            cat.events.clear()
            if (t % rec.every == 0) {
                val k = t / rec.every * 3
                worst = maxOf(worst, hypot3(cat.p.x - rec.places[k], cat.p.y - rec.places[k + 1], cat.p.z - rec.places[k + 2]))
            }
        }
        println("${rec.course}-${rec.how}: ${rec.steps} steps, ${events.size} events, farthest %.6f m".format(worst))
        return when {
            worst >= 0.01 -> "$worst m away"
            events != rec.events -> "events"
            sums != rec.score -> "score"
            else -> null
        }
    }
}
