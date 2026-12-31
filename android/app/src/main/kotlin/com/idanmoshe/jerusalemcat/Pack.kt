package com.idanmoshe.jerusalemcat

import com.jerusalemcat.play.V3
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.zip.Inflater
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sqrt

/**
 * A `.mesh` or `.things` file, as `Pack` in World.swift reads it and tools/bake.cpp writes it:
 * `CAT1`, the number of pieces, a head of 64 bytes for each, then all the points, then all the
 * indices. Every number is little-endian. A head is a name of 24 bytes (UTF-8, ended by a zero),
 * first point, points, first index and indices as unsigned 32-bit counts, and the low and high
 * corners as three floats each. The indices of a piece number its own points from zero.
 *
 * A point is 44 bytes: place (3 floats), normal, tangent and bitangent (4 signed bytes each, the
 * first three over 127; the fourth byte of the normal is the side of the bitangent, 127 or -127,
 * and the other fourth bytes are zero), uv0 (2 floats), colour (4 bytes, red green blue alpha as
 * they stand), uv1 (2 floats).
 *
 * Filament cannot take that point as it is: it wants one quaternion, TANGENTS, that turns +X to
 * the tangent and +Z to the normal, with the sign of its w for the side of the bitangent, which
 * Filament then takes as cross(normal, tangent) times that sign. [points] makes that point,
 * 40 bytes: place, the quaternion as 4 normalized shorts, uv0, colour, uv1. Only one piece is
 * made at a time, into a direct buffer that the caller can hand to Filament and let go, or keep
 * and pass back in to be filled again, so a place is never in memory twice over.
 */
class Pack private constructor(
    private val data: ByteArray,
    val pieces: List<Piece>,
    private val pointsAt: Int,
    private val indicesAt: Int,
) {
    class Piece internal constructor(
        val name: String,
        val firstPoint: Int,
        val pointCount: Int,
        val firstIndex: Int,
        val indexCount: Int,
        val low: V3,
        val high: V3,
    ) {
        /** The name up to the first dot: `ashlar.near.3` is ashlar. */
        val material: String get() = name.substringBefore('.')

        /** Close to the way, as the name says. */
        val close: Boolean get() = name.contains(".near.")

        /** Only close pieces cast a shadow, and never the ground (World.swift). */
        val castShadow: Boolean get() = close && material != "ground"

        /** Indices fit in unsigned shorts. The largest index is pointCount - 1. */
        val shortIndices: Boolean get() = pointCount <= 65_536
    }

    /**
     * The points of [piece] in Filament's 40 bytes each, little-endian (the phone is too), ready
     * to read from the start. Pass a direct buffer of an earlier piece as [into] to use it again:
     * it is cleared, its order is set, and its limit is the end of this piece.
     */
    fun points(piece: Piece, into: ByteBuffer? = null): ByteBuffer {
        val bytes = piece.pointCount * CONVERTED
        val out = room(into, bytes)
        for (i in 0 until piece.pointCount) {
            val at = pointsAt + (piece.firstPoint + i) * POINT
            out.put(data, at, 12) // the place, as it stands
            quaternion(at, out)
            out.put(data, at + 24, 20) // uv0, colour and uv1 follow each other in both layouts
        }
        return out.flip() as ByteBuffer
    }

    /** The indices of [piece], shorts where they fit and ints where they do not, little-endian. */
    fun indices(piece: Piece, into: ByteBuffer? = null): ByteBuffer {
        val size = if (piece.shortIndices) 2 else 4
        val out = room(into, piece.indexCount * size)
        for (i in 0 until piece.indexCount) {
            val index = u32(indicesAt + (piece.firstIndex + i) * 4)
            require(index in 0 until piece.pointCount) { "${piece.name}: index $index of ${piece.pointCount} points" }
            if (size == 2) out.putShort(index.toShort()) else out.putInt(index)
        }
        return out.flip() as ByteBuffer
    }

    /**
     * The normal, tangent and bitangent of one point as the file has them, each over 127 and not
     * made unit, into [into] at 0, 3 and 6. For checking the quaternion against the file.
     */
    fun frame(piece: Piece, point: Int, into: FloatArray) {
        require(point in 0 until piece.pointCount) { "${piece.name}: point $point of ${piece.pointCount}" }
        require(into.size >= 9) { "frame needs room for 9 floats" }
        val at = pointsAt + (piece.firstPoint + point) * POINT
        for (k in 0..8) into[k] = data[at + 12 + k + k / 3].toInt() / 127f // each direction has a fourth byte after it
    }

    private fun room(into: ByteBuffer?, bytes: Int): ByteBuffer {
        if (into == null) return ByteBuffer.allocateDirect(bytes).order(ByteOrder.LITTLE_ENDIAN)
        require(into.capacity() >= bytes) { "buffer of ${into.capacity()} for $bytes bytes" }
        into.clear()
        return into.order(ByteOrder.LITTLE_ENDIAN)
    }

    /**
     * The quaternion of the point at [at], as 4 normalized shorts. The normal is kept as the file
     * has it and the tangent is made square to it, because the normal is what the light answers
     * to; in the file the two are already square to within the rounding of a signed byte, except
     * where bake.cpp had no tangent worth the name and put a plain axis. The bitangent is not
     * carried over: only its side is, in the sign of w, as Filament reads it.
     */
    private fun quaternion(at: Int, out: ByteBuffer) {
        var nx = data[at + 12] / 127f
        var ny = data[at + 13] / 127f
        var nz = data[at + 14] / 127f
        var length = sqrt(nx * nx + ny * ny + nz * nz)
        if (length < 1e-6f) { nx = 0f; ny = 1f; nz = 0f; length = 1f } // no normal in the file: up
        nx /= length; ny /= length; nz /= length

        var tx = data[at + 16] / 127f
        var ty = data[at + 17] / 127f
        var tz = data[at + 18] / 127f
        var along = tx * nx + ty * ny + tz * nz
        tx -= along * nx; ty -= along * ny; tz -= along * nz
        length = sqrt(tx * tx + ty * ty + tz * tz)
        if (length < 1e-6f) { // no tangent, or one along the normal: the axis the normal leans on least
            when {
                abs(nx) <= abs(ny) && abs(nx) <= abs(nz) -> { tx = 1f; ty = 0f; tz = 0f }
                abs(ny) <= abs(nz) -> { tx = 0f; ty = 1f; tz = 0f }
                else -> { tx = 0f; ty = 0f; tz = 1f }
            }
            along = tx * nx + ty * ny + tz * nz
            tx -= along * nx; ty -= along * ny; tz -= along * nz
            length = sqrt(tx * tx + ty * ty + tz * tz)
        }
        tx /= length; ty /= length; tz /= length

        // cross(normal, tangent) is the bitangent of a right-handed frame. The file's bitangent
        // says which side it is on; where it says nothing, the fourth byte of the normal does.
        val bx = ny * tz - nz * ty
        val by = nz * tx - nx * tz
        val bz = nx * ty - ny * tx
        val side = bx * data[at + 20] + by * data[at + 21] + bz * data[at + 22]
        val hand = when {
            side > 1e-6f -> 1f
            side < -1e-6f -> -1f
            data[at + 15] < 0 -> -1f
            else -> 1f
        }
        // The turn whose columns are tangent, cross(normal, tangent), normal: a mirrored frame
        // is no turn at all, so the file's bitangent enters only through the sign of w below,
        // and Filament makes it again as cross(normal, tangent) times that sign.
        val gx = bx
        val gy = by
        val gz = bz

        // That turn as a quaternion (x, y, z, w).
        // The largest part is worked out first, so that no division is by something near zero.
        val trace = tx + gy + nz
        var x: Float
        var y: Float
        var z: Float
        var w: Float
        when {
            trace > 0f -> {
                val s = sqrt(trace + 1f) * 2f
                w = s / 4f; x = (gz - ny) / s; y = (nx - tz) / s; z = (ty - gx) / s
            }
            tx > gy && tx > nz -> {
                val s = sqrt(1f + tx - gy - nz) * 2f
                w = (gz - ny) / s; x = s / 4f; y = (gx + ty) / s; z = (nx + tz) / s
            }
            gy > nz -> {
                val s = sqrt(1f + gy - tx - nz) * 2f
                w = (nx - tz) / s; x = (gx + ty) / s; y = s / 4f; z = (ny + gz) / s
            }
            else -> {
                val s = sqrt(1f + nz - tx - gy) * 2f
                w = (ty - gx) / s; x = (nx + tz) / s; y = (ny + gz) / s; z = s / 4f
            }
        }
        length = sqrt(x * x + y * y + z * z + w * w)
        x /= length; y /= length; z /= length; w /= length
        // A quaternion and its opposite are the same turn. Take the one whose w has the side of
        // the bitangent for its sign, which is the whole of how Filament is told that side.
        if (w * hand < 0f) { x = -x; y = -y; z = -z; w = -w }
        out.putShort(short(x)); out.putShort(short(y)); out.putShort(short(z))
        val ws = short(w)
        out.putShort(if (ws.toInt() == 0) hand.toInt().toShort() else ws) // a w of zero has no sign to read
    }

    private fun short(v: Float): Short = (min(1f, max(-1f, v)) * 32_767f).roundToInt().toShort()

    private fun u32(at: Int): Int =
        (data[at].toInt() and 255) or ((data[at + 1].toInt() and 255) shl 8) or
            ((data[at + 2].toInt() and 255) shl 16) or ((data[at + 3].toInt() and 255) shl 24)

    companion object {
        const val POINT = 44 // a point in the file
        const val CONVERTED = 40 // a point as Filament takes it

        // Where each part of a converted point lies, for the VertexBuffer that reads it.
        const val PLACE_AT = 0 // 3 floats
        const val QUATERNION_AT = 12 // 4 normalized shorts, TANGENTS
        const val UV0_AT = 20 // 2 floats
        const val COLOUR_AT = 28 // 4 bytes, as the file has them
        const val UV1_AT = 32 // 2 floats

        /**
         * Opens a pack. The files under Places/ are squeezed with bare deflate, the rest are as
         * they stand (Files.data in World.swift goes by the path). With no word on it, a file
         * that does not begin with CAT1 is taken to be squeezed.
         */
        fun open(bytes: ByteArray, squeezed: Boolean = !isPack(bytes)): Pack =
            read(if (squeezed) unsqueeze(bytes) else bytes)

        private fun isPack(bytes: ByteArray) =
            bytes.size >= 4 && bytes[0] == 'C'.code.toByte() && bytes[1] == 'A'.code.toByte() &&
                bytes[2] == 'T'.code.toByte() && bytes[3] == '1'.code.toByte()

        private fun unsqueeze(bytes: ByteArray): ByteArray {
            val inflater = Inflater(true) // bare deflate, no zlib head on it
            try {
                inflater.setInput(bytes)
                val out = ByteArrayOutputStream(max(64, bytes.size * 3))
                val chunk = ByteArray(64 * 1024)
                while (!inflater.finished()) {
                    val made = inflater.inflate(chunk)
                    if (made > 0) out.write(chunk, 0, made)
                    else require(!inflater.needsInput() && !inflater.needsDictionary()) { "the squeezed pack ends early" }
                }
                return out.toByteArray()
            } finally {
                inflater.end()
            }
        }

        private fun read(data: ByteArray): Pack {
            require(data.size > 8 && isPack(data)) { "not a CAT1 pack" }
            fun u32(at: Int): Long =
                (data[at].toLong() and 255) or ((data[at + 1].toLong() and 255) shl 8) or
                    ((data[at + 2].toLong() and 255) shl 16) or ((data[at + 3].toLong() and 255) shl 24)
            fun count(at: Int, what: String): Int {
                val v = u32(at)
                require(v <= Int.MAX_VALUE) { "$what is $v, more than can be held" }
                return v.toInt()
            }
            fun f32(at: Int) = Float.fromBits(u32(at).toInt())

            val heads = count(4, "pieces")
            val pointsAt = 8L + heads * 64L
            require(pointsAt <= data.size) { "$heads piece heads in ${data.size} bytes" }
            var allPoints = 0L
            for (i in 0 until heads) allPoints += u32(8 + i * 64 + 28)
            val indicesAt = pointsAt + allPoints * POINT
            require(indicesAt <= data.size) { "$allPoints points in ${data.size} bytes" }

            val pieces = List(heads) { i ->
                val h = 8 + i * 64
                var nameEnd = h
                while (nameEnd < h + 24 && data[nameEnd].toInt() != 0) nameEnd++
                val piece = Piece(
                    name = String(data, h, nameEnd - h, Charsets.UTF_8),
                    firstPoint = count(h + 24, "first point"),
                    pointCount = count(h + 28, "points"),
                    firstIndex = count(h + 32, "first index"),
                    indexCount = count(h + 36, "indices"),
                    low = V3(f32(h + 40), f32(h + 44), f32(h + 48)),
                    high = V3(f32(h + 52), f32(h + 56), f32(h + 60)),
                )
                require(pointsAt + (piece.firstPoint.toLong() + piece.pointCount) * POINT <= indicesAt) {
                    "${piece.name}: points past the indices"
                }
                require(indicesAt + (piece.firstIndex.toLong() + piece.indexCount) * 4 <= data.size) {
                    "${piece.name}: indices past the end of the file"
                }
                piece
            }
            return Pack(data, pieces, pointsAt.toInt(), indicesAt.toInt())
        }
    }
}
