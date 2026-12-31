package com.idanmoshe.jerusalemcat

import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.nio.ByteOrder

/**
 * cat.body as tools/cat.mjs writes it, read against the real file in ios/Data: the parts
 * and their sizes, the bones and weights of every point, and the point fur.mat is given.
 * The numbers are the file's today; if the cat is remade, this test is where it shows.
 *
 * Agent: Pixel (Muse by Meta)
 */
class CatBodyTest {
    private val shared = File(System.getProperty("shared")!!)
    private val body = CatBody.open(shared.resolve("Data/cat.body").readBytes())

    @Test
    fun thePartsAreTheHeroThenTheOtherCoats() {
        assertEquals(10, body.parts.size)
        // The hero's skin, then its fur: the fur grows from the light body, as on the iPhone.
        assertEquals(16_000, body.heroSkin.pointCount)
        assertEquals(25_079, body.heroSkin.triangleCount)
        assertEquals(3_091, body.heroFur.pointCount)
        assertEquals(6_178, body.heroFur.triangleCount)
        for (coat in 1..4) {
            assertEquals("coat $coat body points", 3_091, body.otherBody(coat).pointCount)
            assertEquals("coat $coat body triangles", 6_178, body.otherBody(coat).triangleCount)
            assertEquals("coat $coat eye points", 850, body.otherEyes(coat).pointCount)
            assertEquals("coat $coat eye triangles", 1_536, body.otherEyes(coat).triangleCount)
        }
    }

    @Test
    fun theFurLeavesOutWhatNoHairGrowsFrom() {
        // Triangles with at least one point whose fur is 15 or more of 255.
        assertEquals(5_723, body.furryIndices(body.heroFur).size / 3)
        assertEquals(15_853, body.furryIndices(body.heroSkin).size / 3)
        assertEquals(0, body.furryIndices(body.otherEyes(1)).size)
    }

    @Test
    fun everyPointStandsOnItsBones() {
        val bones = IntArray(4)
        val weights = IntArray(4)
        for ((i, part) in body.parts.withIndex()) {
            var eyes = 0
            for (point in 0 until part.pointCount) {
                body.bones(part, point, bones)
                body.weights(part, point, weights)
                assertTrue("part $i point $point bones ${bones.toList()}", bones.all { it in 0..27 })
                assertEquals("part $i point $point weights", 255, weights.sum())
                if (body.eye(part, point)) eyes++
            }
            val want = when {
                i == 0 -> 850 // the eyes are in the hero's skin
                i % 2 == 1 && i > 1 -> 850
                else -> 0
            }
            assertEquals("part $i eye points", want, eyes)
        }
    }

    @Test
    fun theBodyIsTheSizeOfACat() {
        // Decimetres, resting: about 15 cm across, 37 cm to the ear tips, 72 cm nose to tail tip.
        for (part in listOf(body.heroSkin, body.heroFur)) {
            var lowX = Float.MAX_VALUE; var highX = -Float.MAX_VALUE
            var lowY = Float.MAX_VALUE; var highY = -Float.MAX_VALUE
            var lowZ = Float.MAX_VALUE; var highZ = -Float.MAX_VALUE
            for (point in 0 until part.pointCount) {
                val p = body.place(part, point)
                lowX = minOf(lowX, p.x); highX = maxOf(highX, p.x)
                lowY = minOf(lowY, p.y); highY = maxOf(highY, p.y)
                lowZ = minOf(lowZ, p.z); highZ = maxOf(highZ, p.z)
            }
            assertTrue("x $lowX to $highX", highX - lowX in 1.0f..1.7f)
            assertTrue("y $lowY to $highY", highY in 3.5f..3.8f && lowY > -0.1f)
            assertTrue("z $lowZ to $highZ", highZ - lowZ in 7.0f..7.5f)
        }
    }

    @Test
    fun aConvertedPointKeepsPlaceCoatBonesAndWeights() {
        val part = body.heroFur
        val points = body.points(part)
        assertEquals(part.pointCount * CatBody.CONVERTED, points.remaining())
        assertEquals(ByteOrder.LITTLE_ENDIAN, points.order())
        val coat = IntArray(4)
        val bones = IntArray(4)
        val weights = IntArray(4)
        for (point in listOf(0, 1, 1_000, part.pointCount - 1)) {
            val at = point * CatBody.CONVERTED
            val rest = body.place(part, point)
            assertEquals(rest.x, points.getFloat(at + CatBody.PLACE_AT), 0f)
            assertEquals(rest.y, points.getFloat(at + CatBody.PLACE_AT + 4), 0f)
            assertEquals(rest.z, points.getFloat(at + CatBody.PLACE_AT + 8), 0f)
            // The quaternion is unit, and the resting normal beside it is the file's, made unit.
            var q = 0f
            for (k in 0..3) q += points.getFloat(at + CatBody.QUATERNION_AT + k * 4).let { it * it }
            assertEquals(1f, q, 1e-5f)
            var n = 0f
            for (k in 0..2) n += points.getFloat(at + CatBody.NORMAL_AT + k * 4).let { it * it }
            assertEquals(1f, n, 1e-5f)
            body.coat(part, point, coat)
            for (k in 0..3) assertEquals(coat[k], points.get(at + CatBody.COLOUR_AT + k).toInt() and 255)
            assertEquals(rest.x, points.getFloat(at + CatBody.UV0_AT), 0f)
            assertEquals(rest.z, points.getFloat(at + CatBody.UV1_AT), 0f)
            assertEquals(0f, points.getFloat(at + CatBody.UV1_AT + 4), 0f) // no eyes in the fur
            body.bones(part, point, bones)
            body.weights(part, point, weights)
            for (k in 0..3) {
                assertEquals(bones[k].toFloat(), points.getFloat(at + CatBody.BONES_AT + k * 4), 0f)
                assertEquals(weights[k] / 255f, points.getFloat(at + CatBody.WEIGHTS_AT + k * 4), 0f)
            }
        }
        // An eye point of the skin says so in both places fur.mat looks.
        val eye = (0 until body.heroSkin.pointCount).first { body.eye(body.heroSkin, it) }
        val skin = body.points(body.heroSkin)
        assertEquals(-1f, skin.getFloat(eye * CatBody.CONVERTED + CatBody.UV1_AT + 4), 0f)
        assertEquals(1f, skin.getFloat(eye * CatBody.CONVERTED + CatBody.COMB_AT + 12), 0f)
    }

    @Test
    fun indicesAreShortsAndInRange() {
        for (part in body.parts) {
            assertTrue(part.shortIndices)
            val all = body.indices(part, furry = false)
            assertTrue(all.short)
            assertEquals(part.indexCount, all.count)
            assertEquals(part.indexCount * 2, all.buffer.remaining())
            val furry = body.indices(part, furry = true)
            assertEquals(body.furryIndices(part).size, furry.count)
            for (k in 0 until furry.count) {
                val index = furry.buffer.getShort(k * 2).toInt() and 0xFFFF
                assertTrue(index < part.pointCount)
            }
        }
    }

    @Test
    fun aFileThatIsNotABodyIsRefused() {
        assertThrows(IllegalArgumentException::class.java) { CatBody.open(ByteArray(16)) }
        val bytes = shared.resolve("Data/cat.body").readBytes()
        assertThrows(IllegalArgumentException::class.java) { CatBody.open(bytes.copyOf(bytes.size - 4)) }
        assertThrows(IllegalArgumentException::class.java) { CatBody.open(bytes + byteArrayOf(0)) }
    }
}
