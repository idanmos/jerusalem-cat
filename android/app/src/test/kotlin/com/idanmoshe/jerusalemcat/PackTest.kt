package com.idanmoshe.jerusalemcat

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertSame
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Test
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.zip.Deflater
import kotlin.math.acos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sqrt

/**
 * The pack as bake.cpp writes it, and the quaternion Filament is given instead of its three
 * directions. Turning +X and +Z by the quaternion has to give back the tangent and the normal,
 * and cross(normal, tangent) times the sign of w the bitangent: that is how Filament itself
 * reads TANGENTS, and a mirrored frame is no turn, so +Y alone cannot give its bitangent back.
 */
class PackTest {
    @Test
    fun headsSayMaterialClosenessAndCorners() {
        val pack = Pack.open(
            packOf(
                Spec("ashlar.near.3", listOf(point()), intArrayOf(0, 0, 0), low = floatArrayOf(-1f, 2f, -3f), high = floatArrayOf(4f, 5f, 6f)),
                Spec("ground.near.0", listOf(point(), point()), intArrayOf(0, 1, 0)),
                Spec("roof.far.1", listOf(point()), intArrayOf(0, 0, 0)),
            ), squeezed = false,
        )
        assertEquals(3, pack.pieces.size)
        val ashlar = pack.pieces[0]
        assertEquals("ashlar", ashlar.material)
        assertTrue(ashlar.close && ashlar.castShadow)
        assertEquals(0, ashlar.firstPoint); assertEquals(1, ashlar.pointCount)
        assertEquals(0, ashlar.firstIndex); assertEquals(3, ashlar.indexCount)
        assertEquals(-1f, ashlar.low.x); assertEquals(6f, ashlar.high.z)
        assertEquals(1, pack.pieces[1].firstPoint); assertEquals(3, pack.pieces[1].firstIndex)
        assertFalse("the ground never casts", pack.pieces[1].castShadow)
        assertFalse(pack.pieces[2].close || pack.pieces[2].castShadow)
    }

    @Test
    fun aConvertedPointKeepsPlaceColourAndUvs() {
        val made = point(
            place = floatArrayOf(1.5f, -2.25f, 300f), uv0 = floatArrayOf(0.125f, 7f),
            colour = byteArrayOf(10, 20, 30, -1), uv1 = floatArrayOf(-0.5f, 42f),
        )
        val pack = Pack.open(packOf(Spec("plain.near.0", listOf(made), intArrayOf(0, 0, 0))), squeezed = false)
        val points = pack.points(pack.pieces[0])
        assertEquals(Pack.CONVERTED, points.remaining())
        assertEquals(1.5f, points.getFloat(Pack.PLACE_AT)); assertEquals(300f, points.getFloat(Pack.PLACE_AT + 8))
        assertEquals(0.125f, points.getFloat(Pack.UV0_AT)); assertEquals(7f, points.getFloat(Pack.UV0_AT + 4))
        assertEquals(10, points.get(Pack.COLOUR_AT).toInt()); assertEquals(-1, points.get(Pack.COLOUR_AT + 3).toInt())
        assertEquals(-0.5f, points.getFloat(Pack.UV1_AT)); assertEquals(42f, points.getFloat(Pack.UV1_AT + 4))
    }

    @Test
    fun theQuaternionGivesBackTheFrame() {
        val frames = listOf(
            frame(floatArrayOf(0f, 0f, 1f), floatArrayOf(1f, 0f, 0f), 1), // as it stands
            frame(floatArrayOf(0f, 0f, 1f), floatArrayOf(1f, 0f, 0f), -1), // mirrored: bitangent the other way
            frame(floatArrayOf(0f, 1f, 0f), floatArrayOf(1f, 0f, 0f), 1), // a roof
            frame(floatArrayOf(0.3f, 0.8f, 0.52f), floatArrayOf(1f, 0.2f, -0.4f), 1),
            frame(floatArrayOf(-0.6f, 0.25f, 0.76f), floatArrayOf(0.1f, 1f, 0.3f), -1),
            frame(floatArrayOf(0f, 0f, -1f), floatArrayOf(1f, 0f, 0f), 1), // half a turn: w is zero before its sign is put in
            frame(floatArrayOf(0f, 0f, -1f), floatArrayOf(1f, 0f, 0f), -1),
        )
        val points = frames.map { (n, t, b, hand) -> point(normal = n, tangent = t, bitangent = b, hand = hand) }
        val pack = Pack.open(packOf(Spec("wall.near.0", points, IntArray(3))), squeezed = false)
        val made = pack.points(pack.pieces[0])
        for ((i, f) in frames.withIndex()) {
            val (n, t, b, hand) = f
            val (tangent, bitangent, normal, w) = turn(made, i)
            assertTrue("point $i: w has the side of the bitangent for its sign", w * hand > 0)
            assertAngle("point $i normal", normal, quantized(n))
            assertAngle("point $i tangent", tangent, quantized(t))
            assertAngle("point $i bitangent", bitangent, quantized(b))
        }
    }

    @Test
    fun degeneratePointsStillGiveATurn() {
        val zero = floatArrayOf(0f, 0f, 0f)
        val points = listOf(
            point(normal = zero, tangent = zero, bitangent = zero, hand = 1),
            point(normal = floatArrayOf(0f, 0f, 1f), tangent = floatArrayOf(0f, 0f, 1f), bitangent = zero, hand = -1),
            point(normal = zero, tangent = floatArrayOf(1f, 0f, 0f), bitangent = floatArrayOf(0f, 1f, 0f), hand = 1),
        )
        val pack = Pack.open(packOf(Spec("plain.far.0", points, IntArray(3))), squeezed = false)
        val made = pack.points(pack.pieces[0])
        for (i in points.indices) {
            val q = quaternion(made, i)
            assertTrue("point $i is a unit quaternion", q.all { it.isFinite() })
            assertEquals("point $i", 1.0, sqrt(q.sumOf { (it * it).toDouble() }), 0.001)
            assertTrue("point $i: w is never zero, so its sign can be read", q[3] != 0f)
        }
        val (_, bitangent, normal, w) = turn(made, 1)
        assertTrue("the side is taken from the normal's fourth byte", w < 0)
        assertAngle("the normal that was there is kept", normal, floatArrayOf(0f, 0f, 1f))
        assertTrue("and the bitangent is square to it", bitangent.all { it.isFinite() })
    }

    @Test
    fun squeezedAndRawOpenTheSameAndBadFilesDoNot() {
        val raw = packOf(Spec("ashlar.near.3", listOf(point(), point()), intArrayOf(0, 1, 0)))
        assertEquals(1, Pack.open(raw).pieces.size)
        val squeezed = squeeze(raw)
        assertEquals("ashlar.near.3", Pack.open(squeezed).pieces[0].name)
        assertEquals(2, Pack.open(squeezed, squeezed = true).pieces[0].pointCount)
        assertThrows(IllegalArgumentException::class.java) { Pack.open(byteArrayOf(1, 2, 3), squeezed = false) }
        assertThrows(IllegalArgumentException::class.java) { Pack.open(raw.copyOf(raw.size - 4), squeezed = false) }
        assertThrows(IllegalArgumentException::class.java) { Pack.open(squeezed.copyOf(squeezed.size / 2), squeezed = true) }
    }

    @Test
    fun indicesAreShortsWhereTheyFitAndIntsWhereTheyDoNot() {
        fun packOfPoints(count: Int): Pack {
            val one = point()
            return Pack.open(packOf(Spec("plain.near.0", List(count) { one }, intArrayOf(0, count - 1, 1))), squeezed = false)
        }
        val fits = packOfPoints(65_536) // the largest index, 65535, is the largest unsigned short
        assertTrue(fits.pieces[0].shortIndices)
        val shorts = fits.indices(fits.pieces[0])
        assertEquals(6, shorts.remaining())
        assertEquals(65_535, shorts.getShort(2).toInt() and 0xFFFF)
        val tooMany = packOfPoints(65_537)
        assertFalse(tooMany.pieces[0].shortIndices)
        val ints = tooMany.indices(tooMany.pieces[0])
        assertEquals(12, ints.remaining())
        assertEquals(65_536, ints.getInt(4))
    }

    @Test
    fun aBufferCanBeFilledAgain() {
        val pack = Pack.open(
            packOf(
                Spec("wall.near.0", listOf(point(), point()), intArrayOf(0, 1, 0)),
                Spec("roof.near.0", listOf(point()), intArrayOf(0, 0, 0)),
            ), squeezed = false,
        )
        val first = pack.points(pack.pieces[0])
        assertEquals(2 * Pack.CONVERTED, first.remaining())
        val again = pack.points(pack.pieces[1], first)
        assertSame(first, again)
        assertEquals(Pack.CONVERTED, again.remaining())
        assertThrows(IllegalArgumentException::class.java) {
            pack.points(pack.pieces[0], ByteBuffer.allocateDirect(8))
        }
    }

    /**
     * The four courses that are built, every point of them. The files are in ios/Data/Places and
     * the build tells the test where ios/ is, as RecordedRunTest is told. Away from the
     * repository they may not be there, and then this is skipped with the reason said; in CI,
     * where the whole repository is checked out, their absence is a failure and not a skip.
     */
    @Test
    fun everyPointOfTheFourCoursesTurnsBackWithinTwoDegrees() {
        val shared = System.getProperty("shared")?.let { File(it) }
        val files = listOf(1, 2, 5, 7).map { course -> course to shared?.resolve("Data/Places/$course.mesh") }
        val missing = files.filter { it.second?.isFile != true }.map { it.first }
        if (missing.isNotEmpty()) {
            val why = "no ${missing.joinToString { "Data/Places/$it.mesh" }} under shared=$shared"
            if (System.getenv("CI") != null) throw AssertionError("$why, and CI has the whole repository")
            assumeTrue("$why; skipped away from the repository", false)
        }

        val cosTwoDegrees = 0.99939083 // cos(2 degrees): a dot below this is more than 2 degrees away
        val worst = DoubleArray(3) { 1.0 } // normal, tangent, bitangent
        val where = arrayOfNulls<String>(3)
        var degenerate = 0
        var zeroW = 0
        var notSquare = 0 // the file's own tangent is not square to its normal: no turn gives all three back
        val frame = FloatArray(9)
        for ((course, file) in files) {
            val pack = Pack.open(file!!.readBytes(), squeezed = true) // under Places/, so squeezed
            var points = 0
            for (piece in pack.pieces) {
                val made = pack.points(piece)
                val indices = pack.indices(piece) // every index is checked against the piece as it is read
                assertEquals(piece.indexCount * if (piece.shortIndices) 2 else 4, indices.remaining())
                for (i in 0 until piece.pointCount) {
                    pack.frame(piece, i, frame)
                    val (tangent, bitangent, normal, w) = turn(made, i)
                    if (w == 0f) zeroW++
                    // Bake's fallback tangents on smooth kinds (plain, prop, leaf, hill, metal,
                    // glass, cloth) lean up to 26 degrees from square to the normal, measured
                    // Dec 31 on all four courses: 52,757 of course 1's 878,071 points. No
                    // quaternion is within 2 degrees of all three stored directions there,
                    // because they are not a frame. Pack keeps the normal exact and squares
                    // the tangent, so the normal is checked on every point and the tangent
                    // and bitangent where the file's frame is square to begin with.
                    val storedNormal = frame.copyOfRange(0, 3)
                    val storedTangent = frame.copyOfRange(3, 6)
                    val lean = dot(storedNormal, storedTangent) /
                        (length(storedNormal) * length(storedTangent))
                    val square = kotlin.math.abs(lean) <= 0.035 // within 2 degrees of square
                    if (!square) notSquare++
                    assertTrue(
                        "course $course, ${piece.name}, point $i: the turned tangent is square to the turned normal",
                        kotlin.math.abs(dot(tangent, normal)) <= 0.035f,
                    )
                    val turned = listOf(normal, tangent, bitangent)
                    for (k in 0..2) {
                        if (k > 0 && !square) continue
                        val stored = floatArrayOf(frame[k * 3], frame[k * 3 + 1], frame[k * 3 + 2])
                        val length = length(stored)
                        if (length < 0.5f) { degenerate++; continue }
                        val dot = dot(turned[k], stored) / (length(turned[k]) * length)
                        if (dot < worst[k]) {
                            worst[k] = dot.toDouble()
                            where[k] = "course $course, ${piece.name}, point $i" +
                                " (file normal.tangent %.3f)".format(dot(frame.copyOfRange(0, 3), frame.copyOfRange(3, 6)))
                        }
                    }
                }
                points += piece.pointCount
            }
            println(
                "course $course: ${pack.pieces.size} pieces, $points points, farthest so far " +
                    worst.joinToString { "%.3f degrees".format(Math.toDegrees(acos(min(1.0, it)))) },
            )
        }
        println("points whose stored tangent is not square to the normal: $notSquare")
        assertEquals("points with no direction in the file", 0, degenerate)
        assertEquals("quaternions whose w is zero, so Filament reads no side for the bitangent", 0, zeroW)
        for (k in 0..2) {
            assertTrue(
                "${listOf("normal", "tangent", "bitangent")[k]} of ${where[k]} is " +
                    "%.3f degrees from the file, more than 2".format(Math.toDegrees(acos(min(1.0, worst[k])))),
                worst[k] >= cosTwoDegrees,
            )
        }
    }

    // ---- making a pack by hand, as bake.cpp writes one ----

    private class Spec(
        val name: String,
        val points: List<ByteArray>,
        val indices: IntArray,
        val low: FloatArray = floatArrayOf(0f, 0f, 0f),
        val high: FloatArray = floatArrayOf(1f, 1f, 1f),
    )

    private fun packOf(vararg specs: Spec): ByteArray {
        val out = ByteArrayOutputStream()
        fun bytes(block: ByteBuffer.() -> Unit) {
            val buffer = ByteBuffer.allocate(64).order(ByteOrder.LITTLE_ENDIAN)
            buffer.block()
            out.write(buffer.array(), 0, buffer.position())
        }
        out.write("CAT1".toByteArray(Charsets.US_ASCII))
        bytes { putInt(specs.size) }
        var firstPoint = 0
        var firstIndex = 0
        for (spec in specs) {
            val name = ByteArray(24)
            spec.name.toByteArray(Charsets.UTF_8).copyInto(name, 0, 0, min(23, spec.name.length))
            out.write(name)
            bytes {
                putInt(firstPoint); putInt(spec.points.size); putInt(firstIndex); putInt(spec.indices.size)
                spec.low.forEach { putFloat(it) }; spec.high.forEach { putFloat(it) }
            }
            firstPoint += spec.points.size
            firstIndex += spec.indices.size
        }
        for (spec in specs) for (point in spec.points) out.write(point)
        for (spec in specs) for (index in spec.indices) bytes { putInt(index) }
        return out.toByteArray()
    }

    private fun point(
        place: FloatArray = floatArrayOf(0f, 0f, 0f),
        normal: FloatArray = floatArrayOf(0f, 0f, 1f),
        tangent: FloatArray = floatArrayOf(1f, 0f, 0f),
        bitangent: FloatArray = floatArrayOf(0f, 1f, 0f),
        hand: Int = 1,
        uv0: FloatArray = floatArrayOf(0f, 0f),
        colour: ByteArray = byteArrayOf(-1, -1, -1, -1),
        uv1: FloatArray = floatArrayOf(0f, 0f),
    ): ByteArray {
        val buffer = ByteBuffer.allocate(Pack.POINT).order(ByteOrder.LITTLE_ENDIAN)
        place.forEach { buffer.putFloat(it) }
        normal.forEach { buffer.put(signedByte(it)) }
        buffer.put((127 * hand).toByte())
        tangent.forEach { buffer.put(signedByte(it)) }
        buffer.put(0)
        bitangent.forEach { buffer.put(signedByte(it)) }
        buffer.put(0)
        uv0.forEach { buffer.putFloat(it) }
        buffer.put(colour)
        uv1.forEach { buffer.putFloat(it) }
        return buffer.array()
    }

    private fun signedByte(v: Float): Byte = (127f * min(1f, max(-1f, v))).roundToInt().toByte()
    private fun quantized(v: FloatArray) = FloatArray(3) { signedByte(v[it]) / 127f }

    /** A normal, a tangent square to it, and the bitangent on the side [hand] says. */
    private data class Frame(val normal: FloatArray, val tangent: FloatArray, val bitangent: FloatArray, val hand: Int)

    private fun frame(normal: FloatArray, towards: FloatArray, hand: Int): Frame {
        val n = unit(normal)
        val along = dot(towards, n)
        val t = unit(FloatArray(3) { towards[it] - along * n[it] })
        val b = FloatArray(3) { hand * cross(n, t)[it] }
        return Frame(n, t, b, hand)
    }

    private fun squeeze(raw: ByteArray): ByteArray {
        val deflater = Deflater(Deflater.BEST_COMPRESSION, true) // bare deflate, as under Places/
        try {
            deflater.setInput(raw)
            deflater.finish()
            val out = ByteArrayOutputStream()
            val chunk = ByteArray(4096)
            while (!deflater.finished()) out.write(chunk, 0, deflater.deflate(chunk))
            return out.toByteArray()
        } finally {
            deflater.end()
        }
    }

    // ---- reading a converted point back, as Filament does ----

    private fun quaternion(points: ByteBuffer, i: Int): FloatArray =
        FloatArray(4) { points.getShort(i * Pack.CONVERTED + Pack.QUATERNION_AT + it * 2) / 32767f }

    /** Tangent, bitangent, normal and w of point [i]: +X and +Z turned, cross(normal, tangent) by the sign of w. */
    private data class Turned(val tangent: FloatArray, val bitangent: FloatArray, val normal: FloatArray, val w: Float)

    private fun turn(points: ByteBuffer, i: Int): Turned {
        val (x, y, z, w) = quaternion(points, i)
        val tangent = floatArrayOf(1 - 2 * (y * y + z * z), 2 * (x * y + w * z), 2 * (x * z - w * y))
        val normal = floatArrayOf(2 * (x * z + w * y), 2 * (y * z - w * x), 1 - 2 * (x * x + y * y))
        val side = if (w > 0) 1f else if (w < 0) -1f else 0f
        val bitangent = FloatArray(3) { side * cross(normal, tangent)[it] }
        return Turned(tangent, bitangent, normal, w)
    }

    private fun assertAngle(what: String, turned: FloatArray, stored: FloatArray) {
        val dot = dot(turned, stored) / (length(turned) * length(stored))
        val degrees = Math.toDegrees(acos(min(1f, max(-1f, dot)).toDouble()))
        assertTrue("$what is $degrees degrees from the file, more than 2", degrees <= 2.0)
    }

    private fun cross(a: FloatArray, b: FloatArray) =
        floatArrayOf(a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])

    private fun dot(a: FloatArray, b: FloatArray) = a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
    private fun length(a: FloatArray) = sqrt(dot(a, a))
    private fun unit(a: FloatArray) = FloatArray(3) { a[it] / length(a) }
}
