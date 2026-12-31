package com.jerusalemcat.play

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.abs
import kotlin.random.Random

/**
 * The cape on its own: shut it is a kerchief and draws nothing, in a glide it opens
 * behind the cat, and it shuts again when the glide ends.
 *
 * Agent: Pixel (Muse by Meta)
 */
class CapeTest {
    private class FakeCat(
        override var position: V3 = V3(0f, 10f, 0f),
        override var velocity: V3 = V3.zero,
        override var yaw: Float = 0f,
        override var state: Walker.State = Walker.State.ground,
        override var gliding: Boolean = false,
    ) : Mover {
        override val events: List<Walker.Event> = emptyList()
        override fun floor(p: V2, below: Float): Float = 10f
    }

    @Test
    fun itOpensInAGlideAndShutsAfter() {
        val pose = CatPose(random = Random(7))
        val cape = Cape()
        val dt = 1f / 60f
        val standing = FakeCat()
        repeat(60) {
            pose.update(dt, standing)
            cape.update(dt, pose, gliding = false)
        }
        assertTrue("shut on a standing cat: ${cape.open}", cape.points.isEmpty())

        val gliding = FakeCat(velocity = V3(0f, -1f, -6f), state = Walker.State.air, gliding = true)
        repeat(180) {
            gliding.position += gliding.velocity * dt
            pose.update(dt, gliding)
            cape.capeOpenOf(pose)
            cape.update(dt, pose, gliding = true)
        }
        assertTrue("open in a glide: ${cape.open}", cape.open > 0.9f)
        assertEquals((Cape.across + 1) * (Cape.along + 1), cape.points.size)
        assertEquals(Cape.across * Cape.along * 6, Cape.indices.size)
        for (index in Cape.indices) assertTrue(index in cape.points.indices)
        for (point in cape.points) {
            assertEquals("a cape normal is unit", 1f, length(point.normal), 1e-4f)
            assertTrue(point.uv.x in 0f..1f && point.uv.y in 0f..1f)
            for (v in listOf(point.place.x, point.place.y, point.place.z)) assertTrue(v.isFinite())
        }
        // Tied at the neck and streaming behind: the far row is behind the cat (+z at yaw 0)
        // and wider than the row at the neck.
        val n = Cape.across + 1
        val neck = cape.points[0].place
        val hem = cape.points[Cape.along * n].place
        assertTrue("hem $hem behind neck $neck", hem.z > neck.z + 0.2f)
        val neckWide = abs(cape.points[Cape.across].place.x - neck.x)
        val hemWide = abs(cape.points[Cape.along * n + Cape.across].place.x - hem.x)
        assertTrue("hem $hemWide wider than neck $neckWide", hemWide > neckWide)

        repeat(180) {
            pose.update(dt, standing)
            cape.update(dt, pose, gliding = false)
        }
        assertTrue("shut again: ${cape.open}", cape.points.isEmpty())
    }

    // The kerchief shrinks as the cape opens, as the caller on the iPhone sets it.
    private fun Cape.capeOpenOf(pose: CatPose) {
        pose.capeOpen = open
    }
}
