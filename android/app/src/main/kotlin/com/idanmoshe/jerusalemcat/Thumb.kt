package com.idanmoshe.jerusalemcat

import com.jerusalemcat.play.Pilot
import com.jerusalemcat.play.V2
import kotlin.math.abs
import kotlin.math.exp
import kotlin.math.pow

/// A thumb on the glass, eased and with a quiet middle. Ported from Hands.swift.
class Thumb {
    private var at = V2.zero

    fun push(hand: V2, dt: Double): Pilot.Push {
        val k = (1.0 - exp(-dt * 9.0)).toFloat()
        at = at + (hand - at) * k
        return shape(at)
    }

    companion object {
        fun shape(v: V2): Pilot.Push {
            fun soft(x: Float): Double {
                val a = abs(x).toDouble()
                return if (a < 0.1) 0.0 else ((a - 0.1) / 0.9).pow(1.5) * (if (x < 0f) -1.0 else 1.0)
            }
            return Pilot.Push(side = soft(v.x), ahead = soft(-v.y))
        }
    }
}
