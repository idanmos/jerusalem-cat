package com.idanmoshe.jerusalemcat

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

/** Plan 2.5: which pictures are numbers and which are colours, which ASTC
 *  block each gets, and the pack the build writes. The table here is the
 *  one makeAstcPictures in the build must agree with. */
class PicturesTest {
    @Test
    fun numbersAreLinearAndColoursAreSrgb() {
        for (name in listOf(
            "block_n", "dirt_n", "pave_n", "plaster_n", "roof_n", "rtile_n", "wood_n",
            "ground_map", "ground_light", "Places/7map", "Places/5map", "Places/2map", "sky0", "clouds",
        )) assertTrue("$name is numbers", Pictures.isLinear(name))
        for (name in listOf(
            "ashlar", "asph", "block", "dirt", "feathers", "leaves", "pave",
            "plaster", "props", "roof", "rtile", "wood", "Places/1", "Places/7", "Places/5", "Places/2",
        )) assertFalse("$name is colour", Pictures.isLinear(name))
    }

    @Test
    fun blocksByKind() {
        for (name in listOf("block_n", "rtile_n", "ground_map", "Places/7map", "sky0", "leaves", "feathers", "Places/1", "Places/7", "Places/5", "Places/2")) {
            assertEquals("$name at 4x4", 4, Pictures.block(name))
        }
        for (name in listOf("ashlar", "block", "dirt", "pave", "plaster", "props", "roof", "rtile", "wood", "clouds", "ground_light", "asph")) {
            assertEquals("$name at 6x6", 6, Pictures.block(name))
        }
    }

    @Test
    fun everyPictureTheBuildCopiesIsInTheTable() {
        val shared = File(System.getProperty("shared")!!).resolve("Data")
        val names = shared.listFiles()!!
            .filter { it.isFile && (it.extension == "jpg" || it.extension == "png") }
            .map { it.nameWithoutExtension } +
            listOf("Places/1", "Places/7", "Places/7map", "Places/5", "Places/5map", "Places/2", "Places/2map")
        assertEquals(30, names.size)
        for (name in names) {
            assertTrue("$name has a block", Pictures.block(name) in setOf(4, 6))
        }
    }

    private fun pack(width: Int, height: Int, block: Int, linear: Boolean): ByteArray {
        val levels = AstcPack.levelSizes(width, height)
        val sizes = levels.map { (w, h) -> ((w + block - 1) / block) * ((h + block - 1) / block) * 16 }
        val out = java.io.ByteArrayOutputStream()
        fun u16(v: Int) { out.write(v and 255); out.write(v shr 8 and 255) }
        fun u32(v: Int) { for (k in 0..3) out.write(v shr (8 * k) and 255) }
        out.write("AST1".toByteArray())
        u16(width); u16(height)
        out.write(block); out.write(if (linear) 1 else 0); out.write(levels.size); out.write(0)
        for (size in sizes) u32(size)
        for (size in sizes) out.write(ByteArray(size))
        return out.toByteArray()
    }

    @Test
    fun anAstcPackReadsBack() {
        val bytes = pack(1024, 512, 6, linear = false)
        val read = AstcPack.read(bytes, "ashlar")
        assertEquals(1024, read.width)
        assertEquals(512, read.height)
        assertEquals(6, read.block)
        assertFalse(read.linear)
        assertEquals(11, read.levels)
        assertEquals(bytes.size, read.levelAt(read.levels - 1) + read.levelBytes(read.levels - 1))
        // 1024x512 in 6x6 blocks: 171 by 86 blocks of 16 bytes.
        assertEquals(171 * 86 * 16, read.levelBytes(0))
    }

    @Test
    fun aBrokenAstcPackIsNamedNotDrawn() {
        assertThrows(IllegalStateException::class.java) { AstcPack.read(ByteArray(4), "ashlar") }
        val bytes = pack(64, 64, 4, linear = true)
        assertThrows(IllegalStateException::class.java) { AstcPack.read(bytes.copyOf(bytes.size - 16), "block_n") }
        val wrong = bytes.copyOf()
        wrong[8] = 5
        assertThrows(IllegalStateException::class.java) { AstcPack.read(wrong, "block_n") }
    }

    @Test
    fun levelSizesHalveToOneDot() {
        assertEquals(
            listOf(4096 to 1064, 2048 to 532, 1024 to 266, 512 to 133, 256 to 66, 128 to 33,
                64 to 16, 32 to 8, 16 to 4, 8 to 2, 4 to 1, 2 to 1, 1 to 1),
            AstcPack.levelSizes(4096, 1064),
        )
    }
}
