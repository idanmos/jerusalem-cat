package com.idanmoshe.jerusalemcat

import com.jerusalemcat.play.V3
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.sqrt

/**
 * `ios/Data/cat.body`, as CatFur in Scene/CatBody.swift reads it and tools/cat.mjs writes it:
 * `BODY`, the number of parts, for each its points and indices, then the parts one after
 * another, each its points and then its indices. Every number is little-endian.
 *
 * The parts, in order: the hero's skin (the fine model, the scarf, the whiskers and the eyes),
 * the hero's fur (the light body in the hero's colours, and nothing else), then for each of
 * the other coats 1 to 4 the light body and its eyes. The fur grows from the light body even
 * on the hero, so a layer of it is 3,091 points, not 16,000.
 *
 * A point is 32 bytes, as BodyPoint in Fur.metal: place (3 shorts, 6000 to a decimetre),
 * eye (a short, 1 on the eyes), normal (3 signed bytes and a zero), the way the hair is
 * combed (3 signed bytes over 127 and a zero), coat (colour and length of the fur, 4 bytes),
 * 4 bones, 4 weights, and 4 bytes that are always zero today.
 *
 * Filament cannot take that point as it is, and there is no compute step to grow the fur
 * into a mesh as Fur.metal does, so [points] turns a part into the point fur.mat reads,
 * 112 bytes: place in decimetres, the normal as a quaternion that turns +Z to it (TANGENTS),
 * coat as colour, the resting place again as uv0 and uv1.x with the eye in uv1.y, then
 * four custom float4s: the comb and the eye, the bones, the weights, and the resting
 * normal again (the vertex block cannot read the tangents quaternion back). The vertex block
 * does what growFur does. It is wide on purpose for the first trial; packing it tighter
 * (shorts and bytes) is worth doing only once the look is settled.
 *
 * Agent: Pixel (Muse by Meta)
 */
class CatBody private constructor(
    private val data: ByteArray,
    val parts: List<Part>,
) {
    class Part internal constructor(
        val pointCount: Int,
        val indexCount: Int,
        internal val pointsAt: Int,
        internal val indicesAt: Int,
    ) {
        val triangleCount: Int get() = indexCount / 3

        /** Indices fit in unsigned shorts. The largest index is pointCount - 1. */
        val shortIndices: Boolean get() = pointCount <= 65_536
    }

    /** The hero's skin and eyes: drawn once, as layer 0. */
    val heroSkin: Part get() = parts[0]

    /** The hero's fur: the light body, drawn once a layer. */
    val heroFur: Part get() = parts[1]

    /** The light body of another coat, 1 to 4: its skin and its fur in one part. */
    fun otherBody(coat: Int): Part {
        require(coat in 1..4) { "coat $coat, the file holds 1 to 4" }
        return parts[2 * coat]
    }

    /** The eyes of another coat, 1 to 4. */
    fun otherEyes(coat: Int): Part {
        require(coat in 1..4) { "coat $coat, the file holds 1 to 4" }
        return parts[2 * coat + 1]
    }

    // One point of a part, as the file has it. For checking, and for the conversion below.

    fun place(part: Part, point: Int): V3 {
        val at = at(part, point)
        return V3(short(at) / 6000f, short(at + 2) / 6000f, short(at + 4) / 6000f)
    }

    fun eye(part: Part, point: Int): Boolean = short(at(part, point) + 6) != 0

    fun normal(part: Part, point: Int): V3 {
        val at = at(part, point) + 8
        return V3(data[at].toFloat(), data[at + 1].toFloat(), data[at + 2].toFloat())
    }

    fun comb(part: Part, point: Int): V3 {
        val at = at(part, point) + 12
        return V3(data[at] / 127f, data[at + 1] / 127f, data[at + 2] / 127f)
    }

    /** Colour and length of the fur, each 0 to 255, into [into] at 0. */
    fun coat(part: Part, point: Int, into: IntArray) {
        val at = at(part, point) + 16
        for (k in 0..3) into[k] = data[at + k].toInt() and 255
    }

    fun bones(part: Part, point: Int, into: IntArray) {
        val at = at(part, point) + 20
        for (k in 0..3) into[k] = data[at + k].toInt() and 255
    }

    fun weights(part: Part, point: Int, into: IntArray) {
        val at = at(part, point) + 24
        for (k in 0..3) into[k] = data[at + k].toInt() and 255
    }

    fun index(part: Part, i: Int): Int {
        require(i in 0 until part.indexCount) { "index $i of ${part.indexCount}" }
        return u32(part.indicesAt + i * 4)
    }

    /**
     * The indices without the triangles that no hair grows from: nose, pads, lips.
     * What furSurface leaves out is not even drawn, as Part.furry in CatBody.swift.
     */
    fun furryIndices(part: Part): IntArray {
        fun bare(i: Int): Boolean = (data[part.pointsAt + i * POINT + 19].toInt() and 255) < 15 // 0.06 of 255, as in furSurface
        val kept = ArrayList<Int>(part.indexCount)
        for (t in 0 until part.indexCount step 3) {
            val a = index(part, t)
            val b = index(part, t + 1)
            val c = index(part, t + 2)
            if (!(bare(a) && bare(b) && bare(c))) {
                kept.add(a); kept.add(b); kept.add(c)
            }
        }
        return kept.toIntArray()
    }

    /**
     * The points of [part] in fur.mat's 112 bytes each, little-endian (the phone is too),
     * ready to read from the start, in a direct buffer Filament can be handed.
     */
    fun points(part: Part): ByteBuffer {
        val out = ByteBuffer.allocateDirect(part.pointCount * CONVERTED).order(ByteOrder.LITTLE_ENDIAN)
        val coat = IntArray(4)
        val bones = IntArray(4)
        val weights = IntArray(4)
        for (i in 0 until part.pointCount) {
            val rest = place(part, i)
            out.putFloat(rest.x); out.putFloat(rest.y); out.putFloat(rest.z)
            for (q in turnTo(normal(part, i))) out.putFloat(q)
            coat(part, i, coat)
            for (k in 0..3) out.put(coat[k].toByte())
            out.putFloat(rest.x); out.putFloat(rest.y) // uv0
            out.putFloat(rest.z) // uv1.x
            out.putFloat(if (eye(part, i)) -1f else 0f) // uv1.y, as Fur.metal writes it
            val comb = comb(part, i)
            out.putFloat(comb.x); out.putFloat(comb.y); out.putFloat(comb.z)
            out.putFloat(if (eye(part, i)) 1f else 0f) // custom0.w
            bones(part, i, bones)
            for (k in 0..3) out.putFloat(bones[k].toFloat()) // custom1
            weights(part, i, weights)
            for (k in 0..3) out.putFloat(weights[k] / 255f) // custom2
            val n = normal(part, i)
            val length = sqrt(n.x * n.x + n.y * n.y + n.z * n.z)
            if (length < 1e-6f) {
                out.putFloat(0f); out.putFloat(0f); out.putFloat(1f)
            } else {
                out.putFloat(n.x / length); out.putFloat(n.y / length); out.putFloat(n.z / length)
            }
            out.putFloat(0f) // custom3
        }
        return out.flip() as ByteBuffer
    }

    /** Indices ready for Filament: shorts where they fit and ints where they do not. */
    class Indices(val buffer: ByteBuffer, val short: Boolean, val count: Int)

    fun indices(part: Part, furry: Boolean): Indices {
        val all = if (furry) furryIndices(part) else IntArray(part.indexCount) { index(part, it) }
        val short = part.shortIndices
        val out = ByteBuffer.allocateDirect(all.size * if (short) 2 else 4).order(ByteOrder.LITTLE_ENDIAN)
        for (i in all) if (short) out.putShort(i.toShort()) else out.putInt(i)
        return Indices(out.flip() as ByteBuffer, short, all.size)
    }

    private fun at(part: Part, point: Int): Int {
        require(point in 0 until part.pointCount) { "point $point of ${part.pointCount}" }
        return part.pointsAt + point * POINT
    }

    private fun short(at: Int): Int =
        ((data[at].toInt() and 255) or ((data[at + 1].toInt() and 255) shl 8)).toShort().toInt()

    private fun u32(at: Int): Int =
        (data[at].toInt() and 255) or ((data[at + 1].toInt() and 255) shl 8) or
            ((data[at + 2].toInt() and 255) shl 16) or ((data[at + 3].toInt() and 255) shl 24)

    companion object {
        const val POINT = 32 // a point in the file
        const val CONVERTED = 112 // a point as fur.mat takes it

        // Where each part of a converted point lies, for the VertexBuffer that reads it.
        const val PLACE_AT = 0 // 3 floats, decimetres
        const val QUATERNION_AT = 12 // 4 floats, TANGENTS
        const val COLOUR_AT = 28 // 4 bytes, coat: colour and length of the fur
        const val UV0_AT = 32 // 2 floats, the resting place x and y
        const val UV1_AT = 40 // 2 floats, the resting place z and the eye
        const val COMB_AT = 48 // custom0: comb xyz, eye in w
        const val BONES_AT = 64 // custom1: 4 bone numbers as floats
        const val WEIGHTS_AT = 80 // custom2: 4 weights, 0 to 1
        const val NORMAL_AT = 96 // custom3: the resting normal, made unit, and a zero

        fun open(bytes: ByteArray): CatBody {
            require(bytes.size > 8 && bytes[0] == 'B'.code.toByte() && bytes[1] == 'O'.code.toByte() &&
                bytes[2] == 'D'.code.toByte() && bytes[3] == 'Y'.code.toByte()) { "not a BODY file" }
            fun u32(at: Int): Long =
                (bytes[at].toLong() and 255) or ((bytes[at + 1].toLong() and 255) shl 8) or
                    ((bytes[at + 2].toLong() and 255) shl 16) or ((bytes[at + 3].toLong() and 255) shl 24)
            fun count(at: Int, what: String): Int {
                val v = u32(at)
                require(v <= Int.MAX_VALUE) { "$what is $v, more than can be held" }
                return v.toInt()
            }

            val parts = count(4, "parts")
            require(parts > 0 && 8L + parts * 8L <= bytes.size) { "$parts part heads in ${bytes.size} bytes" }
            var at = 8L + parts * 8L
            val made = List(parts) { i ->
                val points = count(8 + i * 8, "points of part $i")
                val indices = count(12 + i * 8, "indices of part $i")
                require(indices % 3 == 0) { "part $i has $indices indices, not whole triangles" }
                val pointsAt = at
                val indicesAt = pointsAt + points.toLong() * POINT
                at = indicesAt + indices.toLong() * 4
                require(at <= bytes.size) { "part $i runs past the end of the file" }
                Part(points, indices, pointsAt.toInt(), indicesAt.toInt())
            }
            require(at == bytes.size.toLong()) { "${bytes.size - at} bytes left over after $parts parts" }
            val body = CatBody(bytes, made)
            for ((i, part) in made.withIndex()) for (k in 0 until part.indexCount) {
                val index = body.index(part, k)
                require(index in 0 until part.pointCount) { "part $i: index $index of ${part.pointCount} points" }
            }
            return body
        }

        /** The quaternion that turns +Z to [n], as Boxes.turnTo makes it for a box side. */
        private fun turnTo(n: V3): FloatArray {
            val length = sqrt(n.x * n.x + n.y * n.y + n.z * n.z)
            if (length < 1e-6f) return floatArrayOf(0f, 0f, 0f, 1f) // no normal in the file: +Z itself
            val x = n.x / length
            val y = n.y / length
            val z = n.z / length
            if (z < -0.9999f) return floatArrayOf(1f, 0f, 0f, 0f)
            val l = sqrt(y * y + x * x + (1f + z) * (1f + z))
            return floatArrayOf(-y / l, x / l, 0f, (1f + z) / l)
        }
    }
}
