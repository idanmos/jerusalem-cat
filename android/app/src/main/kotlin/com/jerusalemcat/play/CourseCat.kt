package com.jerusalemcat.play

import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.exp
import kotlin.math.max
import kotlin.math.min

/**
 * The cat of a course as it is drawn. On a course cats are three and a third times as large as life, so that they are seen well:
 * the same body and the same gaits serve both, and everything here is counted in the metres of a real cat.
 *
 * Ported from Play/Troop.swift, where it stands at the head of the kittens; they are step
 * 3.4 and not here yet. Same names and numbers.
 *
 * Agent: Pixel (Muse by Meta)
 */
class CourseCat(val course: Course) : Mover {
    override var position: V3 = V3.zero
        private set
    override var velocity: V3 = V3.zero
        private set
    override var yaw: Float = 0f
        private set
    override var state: Walker.State = Walker.State.ground
        private set
    override var events: List<Walker.Event> = emptyList()
        private set
    override var gliding: Boolean = false
        private set
    override var sits: Boolean = false
        private set
    override var swing: Float = 0f
        private set
    private var near: List<Plat> = emptyList()
    private var ground: Float = 0f
    private var turned: Float = 0f
    private var spin: Float = 0f
    override val haste: Float = 1.35f
    override val size: Float get() = CourseCat.size

    /**
     * The hero, [slack] metres from where the rules say: a sudden step of the rules is seen as a glide.
     * Its body turns with some weight, a moment after the rules.
     * [events] are the rules' events since the last picture, gathered by the caller:
     * Runner's own list is emptied at every step of the rules, and a picture may hold several.
     */
    fun follow(cat: Runner, slack: D3, sitting: Boolean, dt: Float, events: List<Runner.Event> = cat.events) {
        val leant = swing
        val was = yaw
        show(
            cat.p + slack,
            velocity = if (sitting || cat.state == Runner.State.line || cat.state == Runner.State.carry) D3.zero else cat.v,
            yaw = cat.face,
            state = when {
                cat.climbing -> Walker.State.climb
                cat.state == Runner.State.air || cat.state == Runner.State.carry -> Walker.State.air
                else -> Walker.State.ground
            },
            ground = cat.ground,
        )
        val off = turn(was, yaw)
        spin += (off * 110f - spin * 19f) * min(dt, 1f / 30f) // a soft spring, without overshoot
        if (dt < 1f && cat.state != Runner.State.line && cat.state != Runner.State.carry) {
            yaw = was + spin * dt
        } else {
            spin = 0f
        }
        gliding = cat.gliding || cat.state == Runner.State.carry
        sits = sitting || cat.state == Runner.State.line
        swing = when {
            cat.state == Runner.State.line -> (cat.rope?.swing ?: 0.0).toFloat()
            abs(leant) < 0.01f -> 0f
            else -> leant * 0.85f // out of the basket it straightens in the air
        }
        this.events = events.mapNotNull { e ->
            when (e) {
                is Runner.Event.Jump, is Runner.Event.Bounce -> Walker.Event.Jump
                is Runner.Event.Land -> Walker.Event.Land((e.v / size).toFloat())
                is Runner.Event.Glide -> Walker.Event.Glide
                else -> null
            }
        }
    }

    /** Any other cat of the course: a kitten that waits, or goes along. */
    fun show(p: D3, velocity: D3, yaw: Double, state: Walker.State, ground: Double, sits: Boolean = false, swing: Double = 0.0) {
        position = V3(p.x.toFloat(), p.y.toFloat(), p.z.toFloat()) / size
        this.velocity = V3(velocity.x.toFloat(), velocity.y.toFloat(), velocity.z.toFloat()) / size
        this.yaw = yaw.toFloat()
        this.state = state
        this.sits = sits
        this.swing = swing.toFloat()
        this.ground = (ground / size).toFloat()
        near = course.plats.filter {
            it.kind != Plat.Kind.car &&
                abs(it.x - p.x) < it.halfX + it.halfZ + 2 &&
                abs(it.z - p.z) < it.halfX + it.halfZ + 2
        }
    }

    /** Turns towards a point, as at the end of the way. [q] is in the course's metres. */
    fun face(q: V3, ease: Float) {
        val d = q / size - position
        turned += turn(yaw + turned, atan2(-d.x, -d.z)) * ease
        yaw += turned
    }

    override fun floor(p: V2, below: Float): Float {
        val x = (p.x * size).toDouble()
        val z = (p.y * size).toDouble()
        val top = (below * size).toDouble()
        var best = -1e9
        for (q in near) {
            val l = q.local(x, z)
            if (abs(l.first) < q.halfX && abs(l.second) < q.halfZ) {
                val t = q.top(l.first, l.second)
                if (t < top && t > best) best = t
            }
        }
        return if (best > -1e8) (best / size).toFloat() else ground
    }

    companion object {
        const val size: Float = 1f / 0.3f

        /** A step of the rules that is longer than the cat's speed allows is seen as a short glide: this is how far the picture still lags behind. */
        fun ease(slack: D3, from: D3, to: Runner, speed: Double, dt: Double): D3 {
            val d = to.p - from
            val long = hypot3(d.x, d.y, d.z)
            val most = max(speed, hypot3(to.v.x, to.v.y, to.v.z)) * dt + 0.12
            val more = if (long > most && to.state != Runner.State.carry &&
                to.events.none { it is Runner.Event.Set }
            ) d * (1.0 - most / long) else D3.zero
            return (slack - more) * exp(-dt * 9.0)
        }
    }
}
