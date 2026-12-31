package com.idanmoshe.jerusalemcat

import android.content.res.AssetManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import com.google.android.filament.Engine
import com.google.android.filament.MaterialInstance
import com.google.android.filament.Texture
import com.google.android.filament.TextureSampler
import java.io.FileNotFoundException
import java.nio.ByteBuffer

/**
 * Plan step 2.5, the pictures. The JPEG and PNG files are copied into the
 * APK from ios/Data by the build (copyPictures in app/build.gradle.kts);
 * there is no second copy of them in android/. A name is read exactly as
 * World.swift reads it: `Places/1map`, `ground_map`, `ashlar`, `sky0`.
 *
 * First the files as they are, so that everything can be seen to be right;
 * when the build is told to make ASTC (`-PastcPictures=true`), each picture
 * also arrives as a `.astcpack` beside it and that is preferred where the
 * phone can read ASTC, with the JPEG/PNG still there as the way back.
 * Course 1's pictures open to about 131 MB as RGBA with their smaller
 * sizes, and about 28 MB in the ASTC blocks chosen below (measured from
 * the sizes of the real files; see REPORT.md of this lane).
 *
 * Nothing here is drawn yet by itself: the materials of plan 2.4 take a
 * picture with [bind]. Until they land, loading is exercised only where a
 * caller asks for it, so the boxes and the grey place pay nothing.
 */
object Pictures {
    /**
     * Numbers, not colours: the same rule as World.picture in World.swift,
     * on the last part of the name. These are read as linear data; every
     * other picture is sRGB colour. Getting this wrong does not break the
     * picture, it quietly bends every normal and every paving choice.
     */
    fun isLinear(name: String): Boolean {
        val base = name.substringAfterLast('/')
        return base.endsWith("_n") || base.startsWith("ground_") ||
            base.endsWith("map") || base == "sky0" || base == "clouds"
    }

    /**
     * The ASTC block for a picture, by what it is for. 6x6 (3.56 bits a
     * dot) for stone, ground and the rest of the colour pictures; 4x4
     * (8 bits a dot) where a block's error is read as a number or an edge:
     * the normal pictures, ground_map and the place maps (their colours
     * choose the paving), the sky (a smooth gradient bands), the cut-out
     * leaves and feathers, and a place's sheet of signs and cloths, which
     * has writing on it. The build makes the same choice; the two are
     * checked against each other in PicturesTest's table, and the pack
     * itself also carries the block it was made with.
     */
    fun block(name: String): Int {
        val base = name.substringAfterLast('/')
        return when {
            base.endsWith("_n") || base.endsWith("map") -> 4
            base in setOf("sky0", "leaves", "feathers") -> 4
            name.startsWith("Places/") -> 4 // the sheet: signs and cloths
            else -> 6
        }
    }

    /** How a picture is sampled. Tiling pictures repeat; a place's map and
     *  sheet and the sky are one picture over one thing, and clamp. */
    fun sampler(name: String, quality: Quality): TextureSampler {
        val base = name.substringAfterLast('/')
        val clamp = base.endsWith("map") || base == "sky0" || name.startsWith("Places/")
        val wrap = if (clamp) TextureSampler.WrapMode.CLAMP_TO_EDGE else TextureSampler.WrapMode.REPEAT
        return TextureSampler().apply {
            setMinFilter(TextureSampler.MinFilter.LINEAR_MIPMAP_LINEAR)
            setMagFilter(TextureSampler.MagFilter.LINEAR)
            setWrapModeS(wrap)
            setWrapModeT(wrap)
            setWrapModeR(wrap)
            setAnisotropy(quality.anisotropy)
        }
    }

    /**
     * Loads one picture into Filament, with all its smaller sizes, on the
     * main thread (Filament's thread). Throws with the name in the message
     * if the picture is not in the APK or cannot be read: a missing
     * picture is a broken build, not something to draw around.
     */
    fun load(engine: Engine, assets: AssetManager, name: String): Texture {
        astc(engine, assets, name)?.let { return it }
        val bytes = try {
            assets.open("pictures/$name.jpg").use { it.readBytes() }
        } catch (missing: FileNotFoundException) {
            try {
                assets.open("pictures/$name.png").use { it.readBytes() }
            } catch (alsoMissing: FileNotFoundException) {
                throw IllegalStateException("no picture $name in the APK (looked for .jpg and .png)", alsoMissing)
            }
        }
        val options = BitmapFactory.Options().apply {
            inScaled = false // the picture as it stands, whatever the screen
            inPremultiplied = false // leaves and feathers are cut out by their alpha
            inPreferredConfig = Bitmap.Config.ARGB_8888
        }
        val bitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
            ?: throw IllegalStateException("picture $name could not be read")
        try {
            val texture = Texture.Builder()
                .width(bitmap.width)
                .height(bitmap.height)
                .levels(0xff) // all the smaller sizes there are
                .sampler(Texture.Sampler.SAMPLER_2D)
                .format(if (isLinear(name)) Texture.InternalFormat.RGBA8 else Texture.InternalFormat.SRGB8_A8)
                .usage(Texture.Usage.DEFAULT or Texture.Usage.GEN_MIPMAPPABLE)
                .build(engine)
            texture.setImage(
                engine, 0,
                Texture.PixelBufferDescriptor(pixels(bitmap), Texture.Format.RGBA, Texture.Type.UBYTE),
            )
            texture.generateMipmaps(engine)
            return texture
        } finally {
            bitmap.recycle()
        }
    }

    /** Gives a loaded picture to a material parameter, sampled as above. */
    fun bind(instance: MaterialInstance, parameter: String, name: String, texture: Texture, quality: Quality) {
        instance.setParameter(parameter, texture, sampler(name, quality))
    }

    /** The picture's dots as RGBA bytes, row by row from the top. No flip:
     *  the bake's uv and Filament both count v from the top of the picture,
     *  as RealityKit does on the iPhone. If a screenshot ever shows a
     *  picture upside down against the iPhone's, this is the one place. */
    private fun pixels(bitmap: Bitmap): ByteBuffer {
        val out = ByteBuffer.allocateDirect(bitmap.width * bitmap.height * 4)
        val row = IntArray(bitmap.width)
        for (y in 0 until bitmap.height) {
            bitmap.getPixels(row, 0, bitmap.width, 0, y, bitmap.width, 1)
            for (dot in row) {
                out.put((dot shr 16).toByte()) // red
                out.put((dot shr 8).toByte()) // green
                out.put(dot.toByte()) // blue
                out.put((dot shr 24).toByte()) // alpha
            }
        }
        return out.flip() as ByteBuffer
    }

    /**
     * The ASTC form, if the build made one and this phone reads ASTC.
     * Null means "use the JPEG/PNG": no pack in the APK, or a phone
     * without ASTC (the Mali-G52 of the 15C reads it). A pack that is
     * there but broken throws, with the name: that is a broken build.
     */
    private fun astc(engine: Engine, assets: AssetManager, name: String): Texture? {
        val bytes = try {
            assets.open("pictures/$name.astcpack").use { it.readBytes() }
        } catch (missing: FileNotFoundException) {
            return null
        }
        val pack = AstcPack.read(bytes, name)
        require(pack.linear == isLinear(name) && pack.block == block(name)) {
            "$name: the ASTC pack was made for another kind of picture"
        }
        val format = when {
            pack.block == 4 && pack.linear -> Texture.InternalFormat.RGBA_ASTC_4x4
            pack.block == 4 -> Texture.InternalFormat.SRGB8_ALPHA8_ASTC_4x4
            pack.linear -> Texture.InternalFormat.RGBA_ASTC_6x6
            else -> Texture.InternalFormat.SRGB8_ALPHA8_ASTC_6x6
        }
        if (!Texture.isTextureFormatSupported(engine, format)) return null
        val texture = Texture.Builder()
            .width(pack.width)
            .height(pack.height)
            .levels(pack.levels)
            .sampler(Texture.Sampler.SAMPLER_2D)
            .format(format)
            .build(engine)
        for (level in 0 until pack.levels) {
            val at = pack.levelAt(level)
            val buffer = ByteBuffer.allocateDirect(pack.levelBytes(level))
            buffer.put(bytes, at, pack.levelBytes(level))
            buffer.flip()
            val compressed = when (format) {
                Texture.InternalFormat.RGBA_ASTC_4x4 -> Texture.CompressedType.RGBA_ASTC_4x4
                Texture.InternalFormat.SRGB8_ALPHA8_ASTC_4x4 -> Texture.CompressedType.SRGB8_ALPHA8_ASTC_4x4
                Texture.InternalFormat.RGBA_ASTC_6x6 -> Texture.CompressedType.RGBA_ASTC_6x6
                else -> Texture.CompressedType.SRGB8_ALPHA8_ASTC_6x6
            }
            texture.setImage(engine, level, Texture.PixelBufferDescriptor(buffer, compressed, pack.levelBytes(level)))
        }
        return texture
    }
}

/**
 * One picture in ASTC with all its smaller sizes, as the build writes it
 * (makeAstcPictures in app/build.gradle.kts): `AST1`, width and height as
 * unsigned shorts, the block (4 or 6), whether it is numbers not colours,
 * the count of sizes, a spare byte, then a byte count for each size, then
 * the blocks of each size in order. Little-endian, like the packs.
 * Each size is the one before halved, down to one dot, and its blocks are
 * 16 bytes each over whole blocks.
 */
class AstcPack private constructor(
    val width: Int,
    val height: Int,
    val block: Int,
    val linear: Boolean,
    val levels: Int,
    private val sizes: IntArray,
    private val dataAt: Int,
) {
    fun levelBytes(level: Int): Int = sizes[level]
    fun levelAt(level: Int): Int = dataAt + (0 until level).sumOf { sizes[it] }

    companion object {
        const val HEAD = 12

        fun read(bytes: ByteArray, name: String = "picture"): AstcPack {
            fun fail(why: String): Nothing = throw IllegalStateException("$name: broken ASTC pack, $why")
            if (bytes.size < HEAD || bytes[0] != 'A'.code.toByte() || bytes[1] != 'S'.code.toByte() ||
                bytes[2] != 'T'.code.toByte() || bytes[3] != '1'.code.toByte()
            ) fail("no AST1 head")
            fun u16(at: Int) = (bytes[at].toInt() and 255) or ((bytes[at + 1].toInt() and 255) shl 8)
            fun u32(at: Int) = (0..3).fold(0) { all, k -> all or ((bytes[at + k].toInt() and 255) shl (8 * k)) }
            val width = u16(4)
            val height = u16(6)
            val block = bytes[8].toInt()
            val linear = bytes[9].toInt() != 0
            val levels = bytes[10].toInt()
            if (width == 0 || height == 0 || (block != 4 && block != 6) || levels !in 1..16) {
                fail("head says ${width}x$height, block $block, $levels sizes")
            }
            val dataAt = HEAD + levels * 4
            if (bytes.size < dataAt) fail("ends inside its own head")
            val sizes = IntArray(levels) { u32(HEAD + it * 4) }
            for (level in 0 until levels) {
                val w = maxOf(1, width shr level)
                val h = maxOf(1, height shr level)
                val want = ((w + block - 1) / block) * ((h + block - 1) / block) * 16
                if (sizes[level] != want) fail("size $level is ${sizes[level]} bytes, ${w}x$h in ${block}x$block blocks is $want")
            }
            if (dataAt + sizes.sum() != bytes.size) fail("${bytes.size} bytes for ${dataAt + sizes.sum()} of head and blocks")
            return AstcPack(width, height, block, linear, levels, sizes, dataAt)
        }

        /** The sizes a picture of [width] by [height] has, largest first. */
        fun levelSizes(width: Int, height: Int): List<Pair<Int, Int>> {
            val sizes = ArrayList<Pair<Int, Int>>()
            var level = 0
            while (true) {
                val w = maxOf(1, width shr level)
                val h = maxOf(1, height shr level)
                sizes += w to h
                if (w == 1 && h == 1) return sizes
                level++
            }
        }
    }
}
