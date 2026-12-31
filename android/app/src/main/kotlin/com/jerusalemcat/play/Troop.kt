package com.jerusalemcat.play

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

/**
 * The three kittens (plan step 3.4): each waits where it was lost and calls.
 * Once found it goes in the hero's steps, sits around a hero that rests, and
 * rides along in the basket. Ported whole from Play/Troop.swift, where
 * CourseCat stands at its head (already in CourseCat.kt); same names and
 * numbers. How a kitten is drawn is CatView's, in the app.
 *
 * Agent: Pixel (Muse by Meta)
 */
class Kit(val item: Course.Item, course: Course) {
    val number: Int = item.number
    val cat: CourseCat = CourseCat(course)
    val pose = CatPose(kitten = true)
    /** It calls in this picture. */
    var calls = false
        private set
    private var p: D3 = item.at
    private var yaw: Double
    private var rank: Int? = null
    private var seated = false
    private var next: Double = 2.0 + item.number

    init {
        yaw = course.plats.minByOrNull { hypot(it.x - item.at.x, it.z - item.at.z) }
            ?.let { it.yaw + PI * 0.85 } ?: 0.0
    }

    fun join(rank: Int) { this.rank = rank }

    /** [view]: which way the camera looks. [home]: the hero has come home. */
    fun update(dt: Double, hero: Runner, trail: Steps, view: Double, home: Boolean) {
        calls = false
        val was = p
        val rank = rank
        if (rank == null) {
            next -= dt
            if (hypot(hero.p.x - p.x, hero.p.z - p.z) < 26 && next < 0) { next = 4.0; calls = true }
            cat.show(p, velocity = D3.zero, yaw = yaw, state = Walker.State.ground, ground = p.y, sits = true)
            val head = hero.p + D3(0.0, 0.6, 0.0)
            pose.update(
                dt.toFloat(), cat,
                gaze = if (hypot(hero.p.x - p.x, hero.p.z - p.z) < 14)
                    V3(head.x.toFloat(), head.y.toFloat(), head.z.toFloat()) / CourseCat.size else null,
            )
            return
        }
        if (hero.state == Runner.State.line) {
            val (x, z, turn) = seat[rank % 3]
            val s = sin(hero.face); val c = cos(hero.face); val swing = hero.rope?.swing ?: 0.0
            val goal = hero.p + D3(x * c + z * s, 0.1 - x * sin(swing) * 0.5, -x * s + z * c)
            p += (goal - p) * (if (seated) 1.0 else 1 - exp(-dt * 9))
            if (hypot3(p.x - goal.x, p.y - goal.y, p.z - goal.z) < 0.25) seated = true
            yaw = Runner.turn(yaw, hero.face + turn, dt * 9)
            cat.show(p, velocity = D3.zero, yaw = yaw, state = Walker.State.ground, ground = p.y, sits = true, swing = swing)
        } else {
            seated = false
            var step = trail.spot((rank + 1) * 10)
            if (trail.rest > 0.12 || home) { // a place in the circle around the hero, on the same roof
                val a = if (home) hero.face + PI - circle[rank % 3] else view + circle[rank % 3]
                val q = hero.on ?: hero.course.goal
                val l = q.local(hero.p.x + sin(a) * 1.15, hero.p.z + cos(a) * 1.15)
                val w = q.world(
                    min(max(l.first, -q.halfX + 0.3), q.halfX - 0.3),
                    min(max(l.second, -q.halfZ + 0.3), q.halfZ - 0.3),
                )
                step = Steps.Step(D3(w.first, hero.p.y, w.second), air = false)
            }
            p += (step.p - p) * (1 - exp(-dt * (if (hypot(step.p.x - p.x, step.p.z - p.z) > 4) 5.0 else 11.0)))
            val v = (p - was) / max(dt, 0.001)
            val speed = hypot(v.x, v.z)
            if (speed > 0.5) yaw = Runner.turn(yaw, atan2(-v.x, -v.z), dt * 10)
            else if (home) yaw = Runner.turn(yaw, hero.face, dt * 4)
            cat.show(
                p, velocity = if (speed < 0.3) D3.zero else v, yaw = yaw,
                state = if (step.air) Walker.State.air else Walker.State.ground,
                ground = step.p.y, sits = speed < 0.3 && !step.air,
            )
        }
        pose.update(dt.toFloat(), cat)
    }

    private companion object {
        val seat = listOf(
            Triple(0.0, -0.5, 0.0), Triple(-0.36, 0.3, 0.7), Triple(0.36, 0.3, -0.7),
        )
        val circle = listOf(1.9, -1.9, 2.75)
    }
}

/** Where the hero has been: a place for every 12 centimetres, the newest first. */
class Steps {
    class Step(val p: D3, val air: Boolean)
    private val steps = ArrayList<Step>()
    /** How long the hero has stood still. */
    var rest = 0.0
        private set

    fun update(dt: Double, hero: Runner) {
        val last = steps.firstOrNull()
        if (last == null || hypot3(last.p.x - hero.p.x, last.p.y - hero.p.y, last.p.z - hero.p.z) > 0.12) {
            steps.add(0, Step(hero.p, air = hero.state == Runner.State.air || hero.state == Runner.State.carry))
            if (steps.size > 60) steps.removeAt(steps.size - 1)
        }
        rest = if (hero.state == Runner.State.ground && hero.on != null && hypot(hero.v.x, hero.v.z) < 1) rest + dt else 0.0
    }

    fun spot(i: Int): Step = if (steps.isEmpty()) Step(D3.zero, air = false) else steps[min(i, steps.size - 1)]
}
