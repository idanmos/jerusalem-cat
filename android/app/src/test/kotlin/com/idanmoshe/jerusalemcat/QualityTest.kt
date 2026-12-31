package com.idanmoshe.jerusalemcat

import com.jerusalemcat.play.D3
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** Plan 2.6: the levels, the chooser that moves between them only between
 *  runs, and the triangle budget that gives pieces up in the plan's order. */
class QualityTest {
    @Test
    fun theTableIsThePlans() {
        assertEquals(30, Quality.Low.targetFps)
        assertEquals(250_000, Quality.Low.triangleBudget)
        assertEquals(24f, Quality.Low.shadowFar)
        assertEquals(1024, Quality.Low.shadowMap)
        assertFalse(Quality.Low.stoneSecondLook)
        assertEquals(400_000, Quality.Middle.triangleBudget)
        assertEquals(36f, Quality.Middle.shadowFar)
        assertTrue(Quality.Middle.stoneSecondLook)
        assertEquals(46f, Quality.High.shadowFar)
        assertEquals(2048, Quality.High.shadowMap)
    }

    @Test
    fun lowRenders720OnTheShortSideAndEightTenthsWhenAsked() {
        assertEquals(1f, Quality.Low.resolutionScale(1600, 720, lowStep = false), 0.001f)
        assertEquals(0.8f, Quality.Low.resolutionScale(1600, 720, lowStep = true), 0.001f)
        assertEquals(720f / 1080f, Quality.Low.resolutionScale(2400, 1080, lowStep = false), 0.001f)
        assertEquals(1f, Quality.Middle.resolutionScale(2400, 1080, lowStep = true), 0.001f)
        assertEquals(1f, Quality.High.resolutionScale(2400, 1080, lowStep = true), 0.001f)
    }

    private fun run(chooser: QualityChooser, frameMs: Double, frames: Int = 480) { // over two measured seconds even at 8 ms a frame, warm-up aside
        repeat(frames) { chooser.drawn(frameMs) }
    }

    @Test
    fun aFastPhoneClimbsOneLevelARunAndASlowOneFalls() {
        val chooser = QualityChooser()
        assertEquals(Quality.Low, chooser.level)
        run(chooser, 8.0)
        assertEquals(Quality.Low, chooser.level) // never during a run
        assertEquals(Quality.Middle, chooser.betweenRuns())
        run(chooser, 8.0)
        assertEquals(Quality.High, chooser.betweenRuns())
        run(chooser, 8.0)
        assertEquals(Quality.High, chooser.betweenRuns())
        run(chooser, 40.0)
        assertEquals(Quality.Middle, chooser.betweenRuns())
        run(chooser, 40.0)
        assertEquals(Quality.Low, chooser.betweenRuns())
        run(chooser, 40.0)
        assertEquals(Quality.Low, chooser.betweenRuns())
        assertTrue("Low with nowhere to fall takes the 0.8 picture", chooser.lowStep)
        run(chooser, 16.0)
        assertEquals(Quality.Middle, chooser.betweenRuns())
        assertFalse(chooser.lowStep)
    }

    @Test
    fun steadyAtThirtyButNotSixtyIsLow() {
        val chooser = QualityChooser()
        run(chooser, 8.0); chooser.betweenRuns()
        run(chooser, 25.0)
        assertEquals(Quality.Low, chooser.betweenRuns())
        run(chooser, 25.0)
        assertEquals(Quality.Low, chooser.betweenRuns())
        assertFalse("steady at 30 keeps the full picture", chooser.lowStep)
    }

    @Test
    fun tooLittleMeasuredChangesNothing() {
        val chooser = QualityChooser()
        run(chooser, 8.0, frames = 30)
        assertEquals(Quality.Low, chooser.betweenRuns())
        assertEquals(Quality.Low, chooser.betweenRuns())
    }

    private fun piece(material: String, triangles: Int, at: Double, close: Boolean = true) =
        BudgetPiece(material, close, triangles, D3(at, -1.0, -1.0), D3(at + 2, 1.0, 1.0))

    @Test
    fun theBudgetGivesUpPlainBeforeWalls() {
        val eye = D3.zero
        val forward = D3(1.0, 0.0, 0.0)
        val pieces = listOf(
            piece("wall", 120_000, 20.0),
            piece("plain", 150_000, 10.0),
            piece("roof", 90_000, 30.0),
        )
        val keep = TriangleBudget.select(pieces, eye, forward, Quality.Low)
        assertTrue("the wall stays", keep[0])
        assertFalse("plain goes first, though it is nearer", keep[1])
        assertTrue("the roof stays", keep[2])
    }

    @Test
    fun smallPlainBeyondThirtyMetresIsNotDrawnOnLow() {
        val pieces = listOf(piece("plain", 1_000, 40.0), piece("wall", 1_000, 40.0))
        val keep = TriangleBudget.select(pieces, D3.zero, D3(1.0, 0.0, 0.0), Quality.Low)
        assertFalse(keep[0])
        assertTrue(keep[1])
        val middle = TriangleBudget.select(pieces, D3.zero, D3(1.0, 0.0, 0.0), Quality.Middle)
        assertTrue(middle[0])
    }

    @Test
    fun behindTheCameraIsLeftOutUnlessItCastsHere() {
        val pieces = listOf(
            piece("wall", 1_000, -40.0, close = false),
            piece("wall", 1_000, -10.0, close = true), // casts into the picture
            piece("ground", 1_000, -20.0, close = true), // the ground never casts
        )
        val keep = TriangleBudget.select(pieces, D3.zero, D3(1.0, 0.0, 0.0), Quality.Low)
        assertFalse(keep[0])
        assertTrue(keep[1])
        assertFalse(keep[2])
    }

    @Test
    fun highKeepsEverythingAndStandingAmongItIsNeverGivenUp() {
        val pieces = listOf(piece("wall", 900_000, 1.0), piece("plain", 900_000, 100.0))
        assertTrue(TriangleBudget.select(pieces, D3.zero, D3(1.0, 0.0, 0.0), Quality.High).all { it })
        val low = TriangleBudget.select(pieces, D3.zero, D3(1.0, 0.0, 0.0), Quality.Low)
        assertTrue("the wall the cat stands among stays, budget or not", low[0])
        assertFalse(low[1])
    }
}
