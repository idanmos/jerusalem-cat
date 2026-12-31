package com.jerusalemcat.play

import java.io.File
import java.io.FileOutputStream
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.decodeFromString
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

/**
 * What is kept between visits, in one small file. Places are named by their numbers
 * in the web game, which never change. Ported from Save.swift (plan step 4.1):
 * the same `save.json` fields and values, so a file written by one game is read
 * by the other. No Android in here; the app says where the file lives.
 */
@Serializable
data class Save(
    var places: MutableMap<Int, Place> = mutableMapOf(),
    var steering: Steering = Steering.stick,
    var muted: Boolean = false,
    var taught: MutableSet<Steering> = mutableSetOf(),
    /** Of the free roaming; null in older files, and until one is chosen. */
    var view: View? = null,
    /** How often each of the neighbours in the free roaming has met the cat; null in older files. */
    var known: MutableList<Int>? = null,
) {
    @Serializable
    data class Place(
        var time: Double? = null, // the best run, in seconds
        var kittens: Int = 0, // one bit for each of the three
        var lanterns: Int = 0,
        var poms: Int = 0,
        var golden: Boolean = false,
    ) {
        val found: Int get() = (0 until 3).count { (kittens shr it) and 1 > 0 }
    }

    enum class Steering {
        @SerialName("stick") stick,
        @SerialName("swipe") swipe,
        @SerialName("tilt") tilt,
    }

    /** FollowCamera.View in the Swift; the camera itself is not ported yet. */
    enum class View {
        @SerialName("close") close,
        @SerialName("middle") middle,
        @SerialName("far") far,
    }

    /** Where to go next: the first place that the cat has not come home from yet. */
    val next: Int get() = order.firstOrNull { places[it]?.time == null } ?: order[0]

    val kittens: Int get() = places.values.sumOf { it.found }

    /**
     * The cat is home: keeps the best of this run and of those before.
     * Answers whether it was the first, and whether the fastest.
     */
    fun home(place: Int, score: Score): Pair<Boolean, Boolean> =
        home(place, score.home, score.kittens, score.lanterns, score.poms, score.golden)

    fun home(
        place: Int,
        time: Double?,
        kittens: Int,
        lanterns: Int,
        poms: Int,
        golden: Boolean,
    ): Pair<Boolean, Boolean> {
        if (time == null) return false to false
        val p = places.getOrPut(place) { Place() }
        val old = p.time
        p.time = minOf(old ?: time, time)
        p.kittens = p.kittens or kittens
        p.golden = p.golden || golden
        p.lanterns = maxOf(p.lanterns, lanterns)
        p.poms = maxOf(p.poms, poms)
        return (old == null) to (old?.let { time < it } ?: true)
    }

    // MARK: the file

    /**
     * Written beside the old one, flushed to the disc, and then renamed over it,
     * so that a write that was cut off spoils nothing: the old file is whole
     * until the new one is. The rename is one step on Android's file system.
     */
    fun store(file: File) {
        val parent = file.absoluteFile.parentFile
        parent?.mkdirs()
        val beside = File(parent, file.name + ".tmp")
        try {
            FileOutputStream(beside).use { out ->
                out.write(json.encodeToString(this).toByteArray(Charsets.UTF_8))
                out.flush()
                out.fd.sync()
            }
            if (!beside.renameTo(file)) {
                // Some file systems will not rename over a file that is there.
                // Only then is the old one let go, with the new one already whole.
                if (file.exists() && !file.delete()) throw IllegalStateException("cannot replace $file")
                if (!beside.renameTo(file)) throw IllegalStateException("cannot rename $beside to $file")
            }
        } catch (e: Exception) {
            beside.delete()
            throw e
        }
    }

    companion object {
        /** The order of a visit to the city. A place keeps its number for good, and only this order changes. */
        val order = listOf(4, 0, 1, 9, 2, 7, 5, 8, 3, 10, 6, 11)

        // The same shape the Swift writes: defaults are written, a null is left out,
        // and a field this version does not know does not spoil the file.
        private val json = Json {
            ignoreUnknownKeys = true
            encodeDefaults = true
            explicitNulls = false
        }

        /**
         * A file that cannot be read is put aside as `save.json.broken`, not written over,
         * and a new game begins. [first]: how the cat is steered as long as nothing was chosen.
         */
        fun load(file: File, first: Steering = Steering.stick): Save {
            if (!file.exists()) return Save(steering = first)
            val bytes = try {
                file.readBytes()
            } catch (e: Exception) {
                putAside(file, null)
                return Save(steering = first)
            }
            return try {
                json.decodeFromString<Save>(bytes.decodeToString())
            } catch (e: Exception) {
                putAside(file, bytes)
                Save(steering = first)
            }
        }

        private fun putAside(file: File, bytes: ByteArray?) {
            val broken = File(file.absoluteFile.parentFile, file.name + ".broken")
            try {
                if (broken.exists()) broken.delete()
                if (!file.renameTo(broken) && bytes != null) {
                    broken.writeBytes(bytes)
                    file.delete()
                }
            } catch (e: Exception) {
                // The game still opens; the next store writes a fresh file.
            }
        }
    }
}
