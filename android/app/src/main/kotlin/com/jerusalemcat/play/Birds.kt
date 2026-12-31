package com.jerusalemcat.play

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin

/** The seeded luck of Course.swift, so a course's birds stand where the iPhone's stand. */
class Dice(var state: ULong) {
    fun roll(): Double {
        state = state * 6364136223846793005uL + 1442695040888963407uL
        return (state shr 33).toDouble() / (1L shl 31).toDouble()
    }
}

/**
 * The birds of a course (plan step 3.4): the white dove that leads the way and
 * brings the cat back after a fall, and the pigeons on the roofs. They move by
 * the rules and numbers of Play/Birds.swift, ported whole; how they look is in
 * OthersView, from Places/birds.things and Places/pigeons.things as
 * Scene/BirdBodies.swift draws them.
 *
 * A bird's [Look] is where it is and which of its shapes is seen, in the
 * course's metres: the Swift makes a matrix of it, the drawing here makes its
 * own from the same numbers. A wing is one shape for both sides, the left one
 * mirrored.
 *
 * Agent: Pixel (Muse by Meta)
 */
class Birds(course: Course, number: Int) {
    class Look(
        val p: D3, val yaw: Double, val pitch: Double, val roll: Double, val size: Float,
        val wing: String?, val legs: Look? = null,
    )

    val dove = Dove()
    val pigeons = ArrayList<Pigeon>()
    private val alarms = ArrayList<Double>() // for each flock, the seconds since one of it took fright
    /** A flock takes off here, in this picture. */
    var fright: D3? = null
        private set

    init {
        // Four flocks of five, always on the same roofs: far from the start,
        // and not on the house at the end.
        val dice = Dice(number.toULong() * 977uL + 5uL)
        val roofs = course.plats.withIndex()
            .filter { it.index > 3 && it.value.kind == Plat.Kind.roof && !it.value.side && it.value !== course.goal }
            .map { it.value }
        if (roofs.isNotEmpty()) {
            for (k in 0 until 4) {
                val q = roofs[((k + 0.4 + dice.roll() * 0.4) / 4 * roofs.size).toInt()]
                val side = if (dice.roll() < 0.5) 1.0 else -1.0
                alarms.add(0.0)
                val spots = ArrayList<Pair<Double, Double>>()
                var tries = 0
                while (tries < 60 && spots.size < 5) { // each has room for itself
                    tries++
                    val x = side * (0.45 + dice.roll() * 0.47) * q.halfX
                    val z = (dice.roll() - 0.5) * q.halfZ * 1.3
                    if (spots.all { hypot(it.first - x, it.second - z) > Pigeon.room }) spots.add(x to z)
                }
                for ((x, z) in spots) {
                    val at = q.world(x, z)
                    pigeons.add(
                        Pigeon(
                            home = D3(at.first, q.y + q.slope * z, at.second),
                            yaw = dice.roll() * 6, coat = (dice.roll() * 3).toInt(), flock = k,
                        ),
                    )
                }
            }
        }
    }

    /** [kitten]: one that waits nearby, and then the dove shows it. */
    fun update(dt: Double, time: Double, hero: Runner, at: D3, kitten: D3?) {
        // It holds the cat by the scarf, behind its head. Its spring is stiff:
        // one long picture would throw it past the cat.
        val steps = max(1, kotlin.math.ceil(dt * 60).toInt())
        repeat(steps) {
            dove.update(
                dt / steps, time,
                hero = at + D3(sin(hero.face) * 0.3, 0.0, cos(hero.face) * 0.3),
                carries = hero.state == Runner.State.carry,
                way = kitten ?: hero.along(hero.s + 9.5),
            )
        }
        fright = null
        for (i in alarms.indices) alarms[i] = max(0.0, alarms[i] - dt)
        for (bird in pigeons) {
            val k = bird.flock
            if (bird.update(dt, time, hero = at, alarm = alarms[k])) {
                alarms[k] = Pigeon.alarmSpan; fright = bird.p
            }
        }
    }
}

class Dove {
    var p: D3 = D3.zero
        private set
    var carries = false
        private set
    private var v = D3.zero
    private var yaw = 0.0
    private var pitch = 0.1
    private var bank = 0.0
    private var climb = 0.0
    private var beat = 1.0
    private var phase = 0.0
    private var here = false

    /** It flies like something with weight: speeds up, banks into the turn, and glides when it sinks. */
    fun update(dt: Double, time: Double, hero: D3, carries: Boolean, way: D3) {
        this.carries = carries
        val goal = if (carries) hero + hold
            else way + D3(sin(time * 0.8) * 1.7, 2.9 + sin(time * 1.3) * 0.35, cos(time * 0.8) * 1.2)
        val d = goal - p
        if (!here || hypot3(d.x, d.y, d.z) > 45) { p = goal; v = D3.zero; here = true }
        else {
            v += d * (dt * (if (carries) 160.0 else 9.0))
            v *= exp(-dt * (if (carries) 15.0 else 4.2))
            p += v * dt
        }
        fun ease(rate: Double) = 1 - exp(-rate * dt)
        val speed = hypot(v.x, v.z)
        val to = if (speed > 0.6) atan2(-v.x, -v.z) else yaw
        val spin = clamp(atan2(sin(to - yaw), cos(to - yaw)) * 5, -3.4, 3.4)
        yaw += spin * dt
        bank = lerp(bank, clamp(spin * 0.24, -0.7, 0.7), ease(6.0))
        climb = lerp(climb, v.y, ease(4.0))
        beat = lerp(
            beat,
            if (carries) 1.15 else if (climb < -0.4 && speed > 4) 0.12
                else clamp(0.55 + climb * 0.12 + (if (speed < 3) 0.45 else 0.0), 0.4, 1.1),
            ease(5.0),
        )
        pitch = lerp(pitch, clamp(climb * 0.05 + (if (speed < 3) 0.42 else 0.06), -0.35, 0.6), ease(5.0))
        phase = (phase + dt * (if (carries) 34.0 else 25.0)) % (2 * PI)
    }

    val look: Birds.Look get() {
        val strength = strengths.indices.minByOrNull { abs(strengths[it] - beat) }!!
        val stage = (phase / (2 * PI) * stages).roundToInt() % stages
        val rise = -(cos(phase) - 0.2) * 0.075 * beat * size // the body goes up as the wings go down
        return Birds.Look(p + D3(0.0, rise, 0.0), yaw, pitch, bank, size, wing = "beat.$strength.$stage")
    }

    companion object {
        const val size: Float = 0.62f
        val hold = D3(0.0, 1.5, 0.0)
        val strengths = listOf(0.12, 0.6, 1.1)
        const val stages = 16 // as in tools/birds.mjs
    }
}

/**
 * On its roof it stands, walks and pecks. When the cat comes near, the whole
 * flock flies up, one a moment after the other, and comes home when it is quiet.
 */
class Pigeon(val home: D3, yaw: Double, val coat: Int, val flock: Int) {
    enum class State { peck, fly, home }

    var p: D3 = home
        private set
    var state = State.peck
        private set
    private var v = D3.zero
    private var yaw: Double = yaw
    private var pitch = 0.0
    private var bank = 0.0
    private var clock = 0.0
    private var phase: Double
    private val seed: Double
    private val nerve: Double

    init {
        seed = abs(home.x * 7.3 + home.z * 3.1) % 6
        nerve = seed / 6 * 0.35
        phase = seed
    }

    /** Answers whether it is the first of its flock to take fright. */
    fun update(dt: Double, time: Double, hero: D3, alarm: Double): Boolean {
        val t = time + seed
        val near = hypot(hero.x - p.x, hero.z - p.z)
        val quiet = hypot(hero.x - home.x, hero.z - home.z) > 13
        fun ease(rate: Double) = 1 - exp(-rate * dt)
        clock += dt
        when (state) {
            State.peck -> {
                val mood = sin(t * 1.3)
                val off = p - home
                pitch = lerp(pitch, if (mood > 0.6) -0.85 * abs(sin(t * 7)) else 0.0, ease(16.0))
                if (mood < -0.7 && hypot3(off.x, off.y, off.z) < (room - 0.65) / 2) {
                    p += D3(-sin(yaw) * dt * 0.4, 0.0, -cos(yaw) * dt * 0.4)
                } else if (mood > 0.97) yaw += dt * 2
                if (alarm > 0 && alarm < alarmSpan - nerve) {
                    val away = 2.5 / max(near, 0.1)
                    v = D3((p.x - hero.x) * away, 4.4, (p.z - hero.z) * away)
                    state = State.fly; clock = 0.0
                }
                return alarm <= 0 && near < 5.2 && abs(p.y - hero.y) < 5
            }
            State.fly -> {
                v = D3(v.x, v.y + dt * (if (clock < 2.5) 1.4 else -1.2), v.z)
                val a = atan2(v.x, v.z) + dt * 0.7
                val s = min(11.0, hypot(v.x, v.z) + dt * 4)
                v = D3(sin(a) * s, v.y, cos(a) * s)
                if (clock > 7) { if (quiet) state = State.home; clock = 0.0 }
            }
            State.home -> {
                val d = home - p
                val far = hypot3(d.x, d.y, d.z)
                if (far < 0.25) { p = home; v = D3.zero; state = State.peck; clock = 0.0; return false }
                v += (d * (min(9.0, 1 + far * 0.9) / far) - v) * ease(2.5)
                if (far < 9 && !quiet) { v = D3(v.x, 4.0, v.z); state = State.fly; clock = 0.0 }
            }
        }
        p += v * dt
        phase = (phase + dt * 34) % (2 * PI)
        val to = atan2(-v.x, -v.z)
        val spin = atan2(sin(to - yaw), cos(to - yaw))
        yaw += spin * ease(9.0)
        bank = lerp(bank, clamp(spin * 2, -0.6, 0.6), ease(6.0))
        // Up on its tail when it starts and when it lands.
        pitch = lerp(pitch, clamp(v.y * 0.13 + (if (hypot(v.x, v.z) < 3) 0.35 else 0.0), -0.3, 0.7), ease(8.0))
        return false
    }

    val look: Birds.Look get() {
        if (state != State.peck) {
            return Birds.Look(
                p + D3(0.0, 0.13, 0.0), yaw, pitch, bank, size,
                wing = "flap.$coat.${(phase / (2 * PI) * stages).roundToInt() % stages}",
            )
        }
        val hip = p + D3(0.0, (hip * size).toDouble(), 0.0)
        return Birds.Look(
            hip, yaw, pitch, 0.0, size, wing = null,
            legs = Birds.Look(hip, yaw, 0.0, 0.0, size, wing = null),
        )
    }

    companion object {
        /** How long a flock's alarm lasts, in seconds (the Swift's `alarm`). */
        const val alarmSpan = 1.2
        const val room = 1.25
        const val size: Float = 0.5f
        const val hip: Float = 0.264f
        const val stages = 10
    }
}
