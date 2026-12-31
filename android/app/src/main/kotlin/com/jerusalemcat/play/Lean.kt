package com.jerusalemcat.play

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.acos
import kotlin.math.asin
import kotlin.math.atan2
import kotlin.math.exp
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sqrt

/**
 * Steering by leaning the phone: the pull of the earth goes in, a stick comes out.
 * The way the phone is held at the start is the middle. Ported from Lean.swift,
 * with the easing Android needs (plan step 4.5): the phone to aim at, the Redmi
 * 15C, has an accelerometer and a compass but no gyroscope, so what arrives is
 * noisier than the iPhone's fused gravity and carries the hand's own shaking.
 * The vector is therefore eased here, with a time constant of [tau] seconds,
 * before any angle is taken from it, and how fast the phone turns - which the
 * Swift is told by the gyroscope - is read off the eased vector itself.
 *
 * [feel] takes the sensor's own numbers, in metres a second squared, in the
 * phone's natural axes (x to the right edge, y to the top, z out of the screen):
 * at rest they point up, away from the earth, where the Swift's gravity points
 * down. The sign is turned here, once.
 */
class Lean(private val tau: Double = 0.09) {
    enum class Hold { upright, upsideDown, topLeft, topRight } // how the picture stands on the phone, by where the phone's top is

    var stick = V2.zero // right and down, up to 1 long
        private set
    var aside = 0f // to a side only, from -1 to 1: 2.5 degrees are none, 20 are all the way. As tilt.js of the web game
        private set

    private var hold: Hold? = null
    private var turned = 0.0
    private var ready = false
    private var middle = 0.0
    private var middleAside = 0.0

    // The eased pull of the earth, a unit vector pointing down, as the Swift has it.
    private var gx = 0.0
    private var gy = 0.0
    private var gz = 0.0
    private var eased = false
    private var spin = 0.0 // radians a second, read off the eased vector

    /** The way the phone is held now is straight ahead. */
    fun start() {
        hold = null
        eased = false
        stick = V2.zero
        aside = 0f
    }

    /**
     * One reading of the sensor. [dt] seconds since the last one, [time] any
     * steady clock in seconds. The picture turns before the hands are done, so
     * after that it steers again only once the phone is held still, and that is
     * the new middle.
     */
    fun feel(ax: Double, ay: Double, az: Double, dt: Double, time: Double, hold now: Hold) {
        val size = sqrt(ax * ax + ay * ay + az * az)
        // In free fall, or shaken hard, the direction says nothing about the lean.
        if (size < 3.0 || size > 25.0) return
        val x = -ax / size
        val y = -ay / size
        val z = -az / size
        // The picture has turned: the eased vector still holds the old way up,
        // and the new middle would be taken from it half-settled. Start the
        // easing again from where the phone is now.
        val turnedNow = eased && hold != null && now != hold
        if (!eased || turnedNow || dt <= 0.0 || dt > 0.5) {
            gx = x; gy = y; gz = z; eased = true; spin = 0.0
        } else {
            val k = 1.0 - exp(-dt / tau)
            val px = gx; val py = gy; val pz = gz
            gx += (x - gx) * k
            gy += (y - gy) * k
            gz += (z - gz) * k
            val l = sqrt(gx * gx + gy * gy + gz * gz)
            if (l > 1e-9) { gx /= l; gy /= l; gz /= l }
            val dot = max(-1.0, min(1.0, px * gx + py * gy + pz * gz))
            spin = acos(dot) / dt
        }

        val (right, up) = when (now) {
            Hold.upright -> gx to gy
            Hold.upsideDown -> -gx to -gy
            Hold.topLeft -> -gy to gx
            Hold.topRight -> gy to -gx
        }
        val pitch = atan2(-up, -gz)
        val side = asin(max(-1.0, min(1.0, right)))
        if (now != hold) {
            turned = if (hold == null) Double.NEGATIVE_INFINITY else time
            ready = false
            hold = now
        }
        if (!ready) {
            val since = time - turned
            if (!(since > 1.5 || (since > 0.3 && spin < 0.6))) {
                stick = V2.zero
                aside = 0f
                return
            }
            ready = true
            middle = pitch
            middleAside = side
        }
        var leanY = (pitch - middle) % (2 * PI)
        if (leanY > PI) leanY -= 2 * PI else if (leanY < -PI) leanY += 2 * PI
        val lean = V2(side.toFloat(), leanY.toFloat()) / 0.24f
        val length = hypot(lean.x, lean.y)
        stick = if (length < 0.18f) V2.zero else lean / length * min(1f, (length - 0.18f) / 0.82f)
        val d = (side - middleAside) * 180.0 / PI
        aside = if (abs(d) < 2.5) 0f else (min(1.0, (abs(d) - 2.5) / 17.5) * (if (d < 0) -1 else 1)).toFloat()
    }
}
