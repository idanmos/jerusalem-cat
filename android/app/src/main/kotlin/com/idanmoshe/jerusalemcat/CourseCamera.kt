package com.idanmoshe.jerusalemcat

import com.jerusalemcat.play.D3
import com.jerusalemcat.play.Pilot
import com.jerusalemcat.play.Runner
import com.jerusalemcat.play.clamp
import com.jerusalemcat.play.lerp
import com.jerusalemcat.play.upright
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.atan
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.tan

/// The view on a course: always behind the cat, turning by itself along the way. Ported from CourseCamera.swift.
class CourseCamera(cat: Runner, pilot: Pilot, var aspect: Double) {
    var position = D3.zero
        private set
    var target = D3.zero
        private set
    var tilt = 0.0
        private set
    var field: Double
        private set

    private var yaw = 0.0
    private var turning = 0.0
    private var height = 0.0
    private var distance: Double
    private var lift = 0.0
    private var lean = 0.0
    private var rush = 0.0
    private var kick = 0.0
    private var push = 0.0
    private var climb = 0.0
    private var off = 0.0
    private var middle = 0.0
    private var acrossX = 0.0
    private var acrossZ = 0.0
    private var shiftX = 0.0
    private var shiftZ = 0.0
    private var peek = 9.0
    private var peekSide = 1.0
    private var peeking = 0.0
    private var peeked = 0.0
    private var rest = 0.0
    private var tall: Double
    private var wide: Double

    companion object {
        private fun fieldFor(aspect: Double): Double = clamp(2.0 * atan(0.364 / aspect) * 180.0 / PI, 46.0, 66.0)
    }

    init {
        tall = upright(aspect)
        wide = fieldFor(aspect)
        field = wide
        distance = lerp(9.8, 12.0, tall)
        yaw = heading(cat)
        height = cat.p.y
        update(0.0, cat, pilot)
    }

    fun land(v: Double) { push = min(2.6, v * 0.14) }

    fun glide(lane: Double) {
        if (rest <= 0.0) {
            rest = 16.0
            peek = 0.0
            peekSide = if (lane > 0.5) -1.0 else if (lane < -0.5) 1.0 else -peekSide
        }
    }

    private fun heading(cat: Runner): Double {
        val a = cat.along(cat.s - 1.5)
        val b = cat.along(cat.s + 11.0)
        return atan2(a.x - b.x, a.z - b.z)
    }

    fun update(dt: Double, cat: Runner, pilot: Pilot, shown: D3? = null) {
        fun ease(rate: Double): Double = 1.0 - exp(-rate * dt)
        tall = lerp(tall, upright(aspect), ease(7.0))
        wide = lerp(wide, fieldFor(aspect), ease(7.0))
        val p = shown ?: cat.p
        val d = Math.IEEEremainder(heading(cat) - yaw, 2.0 * PI)
        turning = lerp(turning, clamp(d * 1.9, -1.3, 1.3), ease(3.5))
        yaw += turning * dt

        val jumps = cat.state == Runner.State.air && !cat.climbing && !cat.gliding && p.y > cat.ground - 1.0 && p.y < cat.ground + 3.4
        val goal = if (jumps) cat.ground + (p.y - cat.ground) * 0.35 else p.y
        val haste = if (p.y < cat.ground - 1.0) 9.0 else 6.0
        for (k in 0 until 2) {
            climb += (haste * haste * (goal - height) - 2.0 * haste * climb) * dt / 2.0
            height += climb * dt / 2.0
        }
        distance = lerp(distance, lerp(9.8, 12.0, tall) + (if (cat.boost > 0.0) 0.9 else 0.0) + cat.gather * 0.75 + (if (cat.gliding) 0.8 else 0.0), ease(2.0))
        lift = lerp(lift, if (cat.state == Runner.State.line) 1.7 else 0.0, ease(2.6))
        val s = sin(yaw)
        val c = cos(yaw)
        off = lerp(off, pilot.side?.first ?: 0.0, ease(22.0))
        middle = lerp(middle, off * 0.38, ease(5.0))
        pilot.side?.let { q -> acrossX = q.second; acrossZ = q.third }
        val clamped = clamp(off - middle, -2.6, 2.6)
        val toX = acrossX * clamped - shiftX
        val toZ = acrossZ * clamped - shiftZ
        val long = hypot(toX, toZ)
        val stepK = min(ease(22.0), 9.0 * dt / max(long, 1e-9))
        shiftX += toX * stepK
        shiftZ += toZ * stepK
        val x = p.x - shiftX
        val z = p.z - shiftZ
        position = D3(x + s * distance, height + lerp(4.3, 5.9, tall) + lift, z + c * distance)
        target = D3(x - s * 5.0, height + lerp(1.2, 1.4, tall), z - c * 5.0)

        rest -= dt
        peek += dt
        peeking = lerp(peeking, if (peek < 0.8 && cat.gliding) 1.0 else 0.0, ease(6.0))
        peeked = lerp(peeked, peeking, ease(6.0))
        if (peeked > 0.002) {
            val a = yaw + peekSide * 0.66 * peeked
            val far = distance * (1.0 - 0.36 * peeked)
            val goalPos = D3(p.x + sin(a) * far, position.y - peeked * 2.3, p.z + cos(a) * far)
            position = position + (goalPos - position) * peeked
            val goalTgt = D3(p.x - s * 2.6, p.y + 0.7, p.z - c * 2.6)
            target = target + (goalTgt - target) * peeked
        }
        lean = lerp(lean, clamp((cat.v.x * c - cat.v.z * s) / 9.0, -1.0, 1.0), ease(4.0))
        rush = lerp(rush, if (cat.boost > 0.0) 1.0 else cat.gather * 0.45, ease(4.0))
        push += (-kick * 90.0 - push * 17.0) * min(dt, 1.0 / 30.0)
        kick += push * dt
        position = D3(position.x, position.y - kick, position.z)
        tilt = -lean * 0.014 - turning * 0.035
        field = wide * (1.0 + 0.09 * rush)
    }

    fun mayShow(q: D3): Boolean {
        val f = target - position
        val flat = hypot(f.x, f.z)
        if (flat == 0.0) return true
        val x = q.x - position.x
        val z = q.z - position.z
        val ahead = (x * f.x + z * f.z) / flat
        val right = abs(-x * f.z + z * f.x) / flat
        return ahead > -3.0 && right < max(0.0, ahead) * tan(field * PI / 360.0) * aspect * 1.15 + 4.0
    }
}
