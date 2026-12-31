package com.jerusalemcat.play

import kotlin.math.max
import kotlin.math.pow
import kotlin.math.sin

/**
 * The hero's cape: in a glide the kerchief unrolls into a long red cape, tied at the neck. It lies over the back as the back bends,
 * and past the hips it is free in the wind. The shape comes from the web game (cape.js); new here is that it follows the spine and swings into a turn.
 *
 * Ported whole from ios/JerusalemCat/Play/Cape.swift, same names and numbers.
 *
 * Agent: Pixel (Muse by Meta)
 */
class Cape {
    class Point(val place: V3, val normal: V3, val uv: V2) // in the world

    var points: List<Point> = emptyList()
        private set

    /** 0 is a kerchief. */
    var open: Float = 0f
        private set

    private var time: Float = 0f
    private var drift: Float = 0f

    fun update(dt: Float, pose: CatPose, gliding: Boolean) {
        time += dt
        open += ((if (gliding) 1f else 0f) - open) * ease(if (gliding) 5f else 8f, dt)
        if (open <= 0.04f) {
            points = emptyList()
            return
        }
        drift += (pose.trail - drift) * ease(5f, dt)
        val t = time
        val chest = pose.body * pose.skin[2]
        val hips = pose.body * pose.skin[0]
        val n = across + 1
        val place = ArrayList<V3>(n * (along + 1))
        for (j in 0..along) {
            val v = j.toFloat() / along
            val z = -1.42f + 5.3f * v * open
            val free = max(0f, v - 0.4f) / 0.6f
            val wide = lerp(0.42f, 1.3f, 1f - (1f - v).pow(1.7f)) * lerp(0.6f, 1f, open)
            val drop = lerp(0.5f, 0.3f, v)
            val follow = smooth(-0.6f, 1f, z)
            for (i in 0..across) {
                val u = i.toFloat() / across * 2f - 1f
                val wave = free * (0.17f * sin(t * 5f - v * 7f + u * 0.7f) + 0.05f * sin(t * 9f - v * 12f - u * 2f)) +
                    0.02f * sin(t * 7f - v * 9f) * v
                val p = V3(
                    u * wide + free * (0.1f * sin(t * 3f - v * 4f) + drift * 1.6f * free),
                    2.2f + high(z) - u * u * drop + wave,
                    z,
                )
                place.add(mix(chest.point(p), hips.point(p), V3(follow, follow, follow)))
            }
        }
        points = place.indices.map { k ->
            val i = k % n
            val j = k / n
            val a = place[j * n + minOf(i + 1, n - 1)] - place[j * n + maxOf(i - 1, 0)]
            val b = place[minOf(j + 1, along) * n + i] - place[maxOf(j - 1, 0) * n + i]
            Point(place[k], normalize(cross(b, a)), V2(i.toFloat() / (n - 1), j.toFloat() / along))
        }
    }

    companion object {
        const val across = 14
        const val along = 22

        // the line of the back that it lies on, fur included: how far back, how high above the chest. In decimetres, as the body
        private val back: List<V2> = listOf(
            V2(-1.42f, 1.02f), V2(-1f, 0.83f), V2(-0.4f, 0.66f), V2(0.2f, 0.56f),
            V2(1f, 0.62f), V2(1.6f, 0.66f), V2(2.6f, 0.72f), V2(4f, 0.62f),
        )

        private fun high(z: Float): Float {
            val first = back.indexOfFirst { it.x > z }
            val i = minOf(back.size - 1, maxOf(1, if (first < 0) back.size - 1 else first))
            val a = back[i - 1]
            val b = back[i]
            return lerp(a.y, b.y, clamp((z - a.x) / (b.x - a.x)))
        }

        /** The same for every picture. */
        val indices: IntArray = run {
            val out = IntArray(along * across * 6)
            var at = 0
            for (j in 0 until along) for (i in 0 until across) {
                val a = j * (across + 1) + i
                val b = a + across + 1
                out[at++] = a; out[at++] = b; out[at++] = a + 1
                out[at++] = a + 1; out[at++] = b; out[at++] = b + 1
            }
            out
        }
    }
}
