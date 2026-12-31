package com.jerusalemcat.play

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.abs
import kotlin.random.Random

/**
 * The pose on its own, until the Swift side writes the bones of a run to compare against
 * (step 3.1 of the Android plan): it stands, walks, gallops, sits and glides without a
 * number going bad, the body stands where the cat is, and the paws come down.
 * The luck is fixed, so a failure here is a failure of the port, not of the day.
 *
 * Agent: Pixel (Muse by Meta)
 */
class CatPoseTest {
    private class FakeCat(
        override var position: V3 = V3(0f, 10f, 0f),
        override var velocity: V3 = V3.zero,
        override var yaw: Float = 0f,
        override var state: Walker.State = Walker.State.ground,
        override var gliding: Boolean = false,
    ) : Mover {
        override val events: MutableList<Walker.Event> = mutableListOf()
        override fun floor(p: V2, below: Float): Float = 10f
    }

    private fun run(cat: FakeCat, seconds: Float, act: CatPose.Act = CatPose.Act(), pose: CatPose = CatPose(random = Random(7))): CatPose {
        val dt = 1f / 60f
        var steps = 0
        repeat((seconds / dt).toInt()) {
            cat.position += cat.velocity * dt
            pose.update(dt, cat, act)
            steps += pose.steps.size
            cat.events.clear()
            for (bone in pose.skin) for (v in bone.m) assertTrue("a bone went bad: $v", v.isFinite())
            for (v in pose.body.m) assertTrue("the body went bad: $v", v.isFinite())
        }
        assertTrue("paws came down: $steps", cat.speed < 0.1f || cat.state != Walker.State.ground || steps > 0)
        return pose
    }

    @Test
    fun itStandsWhereTheCatIs() {
        val cat = FakeCat()
        val pose = run(cat, 1f)
        assertEquals(28, pose.skin.size)
        assertEquals(28, CatPose.names.size)
        // The body carries the decimetre and stands on the floor the cat stands on.
        assertEquals(0.1f, pose.body.m[0], 0.02f)
        assertTrue("body y ${pose.body.place.y}", abs(pose.body.place.y - 10f) < 0.05f)
        assertTrue("lid ${pose.lid}", pose.lid in 0f..1f)
    }

    @Test
    fun itWalksRunsAndGallops() {
        for (speed in listOf(0.5f, 2f, 4.8f, 8f)) {
            val cat = FakeCat(velocity = V3(0f, 0f, -speed))
            val pose = run(cat, 3f)
            assertTrue("speed $speed, body ${pose.body.place}", abs(pose.body.place.z - cat.position.z) < 0.1f)
        }
    }

    @Test
    fun itSitsWhenItWaits() {
        val pose = run(FakeCat(), 9f)
        assertTrue("sitting after nine seconds still", pose.sitting)
    }

    @Test
    fun itFliesAndGlides() {
        val falling = FakeCat(velocity = V3(0f, -3f, -6f), state = Walker.State.air)
        run(falling, 2f)
        val gliding = FakeCat(velocity = V3(0f, -1f, -6f), state = Walker.State.air, gliding = true)
        val pose = run(gliding, 2f)
        assertTrue("the tail trails in a glide: ${pose.trail}", abs(pose.trail) < 1f)
    }

    @Test
    fun aLandingIsTakenInTheLegs() {
        val cat = FakeCat()
        val pose = run(cat, 1f)
        cat.events.add(Walker.Event.Land(6f))
        run(cat, 1f, pose = pose)
    }

    @Test
    fun aKittenIsSmallWithABigHead() {
        val pose = run(FakeCat(), 1f, pose = CatPose(kitten = true, random = Random(7)))
        assertTrue("kitten body scale ${pose.body.m[0]}", pose.body.m[0] < 0.08f)
    }

    @Test
    fun theMatrixSumsHold() {
        val m = Mat4.turnAt(Quat.axisAngle(0.7f, V3(0f, 1f, 0f)), V3(3f, 4f, 5f)) * Mat4.scale(V3(0.1f, 0.1f, 0.1f))
        val p = V3(1f, 2.2f, -1f)
        val back = m.inverse().point(m.point(p))
        assertEquals(p.x, back.x, 1e-4f)
        assertEquals(p.y, back.y, 1e-4f)
        assertEquals(p.z, back.z, 1e-4f)
        // x, then y, then z: a turn about x alone sends +y towards +z.
        val turned = Mat4.turnX(1.5707963f, 0f, 0f).point(V3(0f, 1f, 0f))
        assertEquals(0f, turned.y, 1e-5f)
        assertEquals(1f, turned.z, 1e-5f)
        // The shortest turn from one way to another carries the first onto the second.
        val from = normalize(V3(1f, 2f, 3f))
        val to = normalize(V3(-2f, 1f, 0.5f))
        val carried = Mat4(Quat.fromTo(from, to)).point(from)
        assertEquals(to.x, carried.x, 1e-5f)
        assertEquals(to.y, carried.y, 1e-5f)
        assertEquals(to.z, carried.z, 1e-5f)
    }
}
