package com.jerusalemcat.play

import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

data class V2(val x: Float = 0f, val y: Float = 0f) {
    operator fun plus(o: V2) = V2(x + o.x, y + o.y)
    operator fun minus(o: V2) = V2(x - o.x, y - o.y)
    operator fun times(s: Float) = V2(x * s, y * s)
    operator fun div(s: Float) = V2(x / s, y / s)
    operator fun unaryMinus() = V2(-x, -y)
    fun length(): Float = hypot(x, y)
    companion object { val zero = V2(0f, 0f) }
}

data class V3(val x: Float = 0f, val y: Float = 0f, val z: Float = 0f) {
    operator fun plus(o: V3) = V3(x + o.x, y + o.y, z + o.z)
    operator fun minus(o: V3) = V3(x - o.x, y - o.y, z - o.z)
    operator fun times(s: Float) = V3(x * s, y * s, z * s)
    operator fun div(s: Float) = V3(x / s, y / s, z / s)
    operator fun unaryMinus() = V3(-x, -y, -z)
    companion object { val zero = V3(0f, 0f, 0f) }
}

data class D3(val x: Double = 0.0, val y: Double = 0.0, val z: Double = 0.0) {
    operator fun plus(o: D3) = D3(x + o.x, y + o.y, z + o.z)
    operator fun minus(o: D3) = D3(x - o.x, y - o.y, z - o.z)
    operator fun times(s: Double) = D3(x * s, y * s, z * s)
    operator fun div(s: Double) = D3(x / s, y / s, z / s)
    operator fun unaryMinus() = D3(-x, -y, -z)
    companion object { val zero = D3(0.0, 0.0, 0.0) }
}

fun lerp(a: Float, b: Float, t: Float): Float = a + (b - a) * t
fun lerp(a: Double, b: Double, t: Double): Double = a + (b - a) * t
fun clamp(v: Float, low: Float = 0f, high: Float = 1f): Float = min(high, max(low, v))
fun clamp(v: Double, low: Double = 0.0, high: Double = 1.0): Double = min(high, max(low, v))
fun smooth(a: Float, b: Float, v: Float): Float { val t = clamp((v - a) / (b - a)); return t * t * (3f - 2f * t) }
fun hypot3(a: Double, b: Double, c: Double): Double = kotlin.math.sqrt(a * a + b * b + c * c)
fun ease(rate: Float, dt: Float): Float = 1f - exp(-rate * dt)
fun turn(from: Float, to: Float): Float = atan2(sin(to - from), cos(to - from))
fun upright(aspect: Double): Double = clamp((0.85 - aspect) / 0.35)
