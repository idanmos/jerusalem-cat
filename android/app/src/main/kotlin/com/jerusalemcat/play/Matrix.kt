package com.jerusalemcat.play

import kotlin.math.acos
import kotlin.math.cos
import kotlin.math.sin
import kotlin.math.sqrt

/**
 * The small piece of simd that CatPose and Cape use, as in Play/Maths.swift on the iPhone:
 * a 4x4 matrix in column-major order (the order Filament and simd both take), quaternions,
 * and the vector sums the Swift gets from SIMD. Pure Kotlin, no Android.
 *
 * Agent: Pixel (Muse by Meta)
 */

/** A turn, as simd_quatf: x, y, z, w. */
class Quat(val x: Float, val y: Float, val z: Float, val w: Float) {
    operator fun times(o: Quat): Quat = Quat(
        w * o.x + x * o.w + y * o.z - z * o.y,
        w * o.y - x * o.z + y * o.w + z * o.x,
        w * o.z + x * o.y - y * o.x + z * o.w,
        w * o.w - x * o.x - y * o.y - z * o.z,
    )

    companion object {
        /** simd_quatf(angle:axis:), the axis a unit vector. */
        fun axisAngle(angle: Float, axis: V3): Quat {
            val s = sin(angle / 2f)
            return Quat(axis.x * s, axis.y * s, axis.z * s, cos(angle / 2f))
        }

        /** simd_quatf(from:to:), both unit vectors: the shortest turn from one to the other. */
        fun fromTo(from: V3, to: V3): Quat {
            val d = dot(from, to)
            if (d < -0.999999f) {
                // Opposite ways: any axis square to `from` will do.
                val axis = normalize(cross(if (kotlin.math.abs(from.x) < 0.9f) V3(1f, 0f, 0f) else V3(0f, 1f, 0f), from))
                return Quat(axis.x, axis.y, axis.z, 0f)
            }
            val c = cross(from, to)
            val w = 1f + d
            val l = sqrt(c.x * c.x + c.y * c.y + c.z * c.z + w * w)
            return Quat(c.x / l, c.y / l, c.z / l, w / l)
        }
    }
}

/** float4x4. [m] is column-major: m[column * 4 + row], as simd and Filament both lay it out. */
class Mat4(val m: FloatArray = identity()) {
    init { require(m.size == 16) { "a Mat4 holds 16 floats, not ${m.size}" } }

    operator fun times(o: Mat4): Mat4 {
        val r = FloatArray(16)
        for (c in 0..3) for (row in 0..3) {
            var sum = 0f
            for (k in 0..3) sum += m[k * 4 + row] * o.m[c * 4 + k]
            r[c * 4 + row] = sum
        }
        return Mat4(r)
    }

    /** The place this matrix carries a point to. */
    fun point(p: V3): V3 = V3(
        m[0] * p.x + m[4] * p.y + m[8] * p.z + m[12],
        m[1] * p.x + m[5] * p.y + m[9] * p.z + m[13],
        m[2] * p.x + m[6] * p.y + m[10] * p.z + m[14],
    )

    /** Where the matrix itself stands: columns.3 in the Swift. */
    val place: V3 get() = V3(m[12], m[13], m[14])

    fun withPlace(p: V3): Mat4 {
        val r = m.copyOf()
        r[12] = p.x; r[13] = p.y; r[14] = p.z; r[15] = 1f
        return Mat4(r)
    }

    /** The turn and size alone, standing at zero: columns 0 to 2 as they are, column 3 [0,0,0,1]. */
    fun withoutPlace(): Mat4 {
        val r = m.copyOf()
        r[12] = 0f; r[13] = 0f; r[14] = 0f; r[15] = 1f
        return Mat4(r)
    }

    /** The full inverse, by cofactors. CatPose inverts the body once a picture. */
    fun inverse(): Mat4 {
        val a = m
        val b00 = a[0] * a[5] - a[1] * a[4]
        val b01 = a[0] * a[6] - a[2] * a[4]
        val b02 = a[0] * a[7] - a[3] * a[4]
        val b03 = a[1] * a[6] - a[2] * a[5]
        val b04 = a[1] * a[7] - a[3] * a[5]
        val b05 = a[2] * a[7] - a[3] * a[6]
        val b06 = a[8] * a[13] - a[9] * a[12]
        val b07 = a[8] * a[14] - a[10] * a[12]
        val b08 = a[8] * a[15] - a[11] * a[12]
        val b09 = a[9] * a[14] - a[10] * a[13]
        val b10 = a[9] * a[15] - a[11] * a[13]
        val b11 = a[10] * a[15] - a[11] * a[14]
        var det = b00 * b11 - b01 * b10 + b02 * b09 + b03 * b08 - b04 * b07 + b05 * b06
        require(det != 0f) { "a Mat4 with no inverse" }
        det = 1f / det
        return Mat4(
            floatArrayOf(
                (a[5] * b11 - a[6] * b10 + a[7] * b09) * det,
                (a[2] * b10 - a[1] * b11 - a[3] * b09) * det,
                (a[13] * b05 - a[14] * b04 + a[15] * b03) * det,
                (a[10] * b04 - a[9] * b05 - a[11] * b03) * det,
                (a[6] * b08 - a[4] * b11 - a[7] * b07) * det,
                (a[0] * b11 - a[2] * b08 + a[3] * b07) * det,
                (a[14] * b02 - a[12] * b05 - a[15] * b01) * det,
                (a[8] * b05 - a[10] * b02 + a[11] * b01) * det,
                (a[4] * b10 - a[5] * b08 + a[7] * b06) * det,
                (a[1] * b08 - a[0] * b10 - a[3] * b06) * det,
                (a[12] * b04 - a[13] * b02 + a[15] * b00) * det,
                (a[9] * b02 - a[8] * b04 - a[11] * b00) * det,
                (a[5] * b07 - a[4] * b09 - a[6] * b06) * det,
                (a[0] * b09 - a[1] * b07 + a[2] * b06) * det,
                (a[13] * b01 - a[12] * b03 - a[15] * b00) * det,
                (a[8] * b03 - a[9] * b01 + a[10] * b00) * det,
            )
        )
    }

    companion object {
        fun identity(): FloatArray = floatArrayOf(1f, 0f, 0f, 0f, 0f, 1f, 0f, 0f, 0f, 0f, 1f, 0f, 0f, 0f, 0f, 1f)

        /** float4x4(move:) in Maths.swift. */
        fun move(p: V3): Mat4 = Mat4(identity().also { it[12] = p.x; it[13] = p.y; it[14] = p.z })

        /** float4x4(scale:) in Maths.swift. */
        fun scale(s: V3): Mat4 = Mat4(floatArrayOf(s.x, 0f, 0f, 0f, 0f, s.y, 0f, 0f, 0f, 0f, s.z, 0f, 0f, 0f, 0f, 1f))

        /** float4x4(_ turn:at:) in Maths.swift. */
        fun turnAt(turn: Quat, at: V3): Mat4 = Mat4(turn).withPlace(at)

        /** x, then y, then z, as three.js does it: float4x4(turnX:y:z:) in Maths.swift. */
        fun turnX(x: Float, y: Float, z: Float): Mat4 = Mat4(
            Quat.axisAngle(x, V3(1f, 0f, 0f)) * Quat.axisAngle(y, V3(0f, 1f, 0f)) * Quat.axisAngle(z, V3(0f, 0f, 1f))
        )
    }

    constructor(q: Quat) : this(
        floatArrayOf(
            1f - 2f * (q.y * q.y + q.z * q.z), 2f * (q.x * q.y + q.z * q.w), 2f * (q.x * q.z - q.y * q.w), 0f,
            2f * (q.x * q.y - q.z * q.w), 1f - 2f * (q.x * q.x + q.z * q.z), 2f * (q.y * q.z + q.x * q.w), 0f,
            2f * (q.x * q.z + q.y * q.w), 2f * (q.y * q.z - q.x * q.w), 1f - 2f * (q.x * q.x + q.y * q.y), 0f,
            0f, 0f, 0f, 1f,
        )
    )
}

// The vector sums SIMD gives the Swift for free. Names follow simd where there is one.

fun dot(a: V2, b: V2): Float = a.x * b.x + a.y * b.y
fun dot(a: V3, b: V3): Float = a.x * b.x + a.y * b.y + a.z * b.z
fun cross(a: V3, b: V3): V3 = V3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
fun length(v: V2): Float = sqrt(dot(v, v))
fun length(v: V3): Float = sqrt(dot(v, v))
fun normalize(v: V3): V3 = v / length(v)

/** simd_mix. */
fun mix(a: V3, b: V3, t: V3): V3 = V3(lerp(a.x, b.x, t.x), lerp(a.y, b.y, t.y), lerp(a.z, b.z, t.z))

/** simd_clamp, part by part. */
fun clampVec(v: V2, low: V2, high: V2): V2 = V2(clamp(v.x, low.x, high.x), clamp(v.y, low.y, high.y))

/** The angle between two unit vectors, for tests. */
fun angleBetween(a: V3, b: V3): Float = acos(clamp(dot(a, b), -1f, 1f))
