package com.idanmoshe.jerusalemcat

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.SoundPool
import android.os.Handler
import android.os.Looper
import com.jerusalemcat.play.D3
import com.jerusalemcat.play.Runner
import com.jerusalemcat.play.Score
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.log10
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin

/**
 * How loud, and left or right, a sound is at the ear (plan step 4.6).
 * The ear is where the cat is, looking the way the camera looks, so a kitten
 * can be found by ear: its mew is on the side it sits, and quieter far away.
 * Pure numbers, so they can be tested without a phone.
 */
object Ear {
    /** A gain in decibels, as Feel.swift writes them, to a volume 0..1. */
    fun linear(gainDb: Double): Float =
        if (gainDb <= -60.0) 0f else 10.0.pow(min(0.0, gainDb) / 20.0).toFloat()

    /**
     * Left and right volumes for a sound at [at], heard from [ear] looking
     * along [forward]. Within [near] metres it is as loud as its gain says;
     * farther it falls as a real sound does, by 20*log10 of the distance.
     */
    fun place(ear: D3, forward: D3, at: D3, gainDb: Double, near: Double = 4.0): Pair<Float, Float> {
        val dx = at.x - ear.x
        val dz = at.z - ear.z
        val distance = hypot(dx, hypot(at.y - ear.y, dz))
        val fall = if (distance <= near) 0.0 else maxOf(-36.0, -20.0 * log10(distance / near))
        val volume = linear(gainDb + fall)
        val flat = hypot(dx, dz)
        val facing = hypot(forward.x, forward.z)
        if (flat < 0.01 || facing < 0.01) return volume to volume
        // The right hand of somebody looking along forward, x east and z south.
        val rightX = -forward.z / facing
        val rightZ = forward.x / facing
        val pan = ((dx * rightX + dz * rightZ) / flat).coerceIn(-1.0, 1.0)
        // Equal power, so a sound crossing the middle does not dip.
        val angle = (pan + 1.0) * Math.PI / 4.0
        return (volume * cos(angle)).toFloat() to (volume * sin(angle)).toFloat()
    }
}

/**
 * Sound and touch (plan steps 4.6 and 4.7), after Feel.swift: the same files,
 * the same gains, the same taps. The short sounds are in a SoundPool, so none
 * is late by more than a frame or two. The long loops - music of about 105
 * seconds, birds, wind - are not: a SoundPool holds its sounds decoded, and
 * the music alone would be some 18 MB of it on a phone with little to spare,
 * so those three loop in a MediaPlayer each, which reads them as they play.
 * The purr is three seconds and loops in the pool, as a short sound.
 *
 * All of it stops when a call comes in: the audio focus is asked for, and
 * losing it pauses every loop and every short sound until it comes back.
 */
class Feel(private val context: Context, private val buzz: Buzz) :
    AudioManager.OnAudioFocusChangeListener {

    private val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val later = Handler(Looper.getMainLooper())
    private val pool: SoundPool
    private val ids = mutableMapOf<String, Int>()
    private val loaded = mutableSetOf<Int>()
    private var purrStream = 0
    private var purring = false

    private class Loop(val player: MediaPlayer, val gainDb: Double, var ready: Boolean = false)
    private val loops = mutableMapOf<String, Loop>()

    private var begun = false
    private var paused = false
    private var focused = false
    private var ducked = false
    private var birdsWanted = false
    private var focusRequest: AudioFocusRequest? = null

    var muted = false
        set(value) {
            field = value
            applyLoops()
            if (value) stopPurr()
        }

    /** Where the cat is, and which way the camera looks. Set once a picture. */
    var earAt = D3.zero
    var earForward = D3(0.0, 0.0, -1.0)

    val problems = mutableListOf<String>()

    init {
        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_GAME)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        pool = SoundPool.Builder().setMaxStreams(12).setAudioAttributes(attributes).build()
        pool.setOnLoadCompleteListener { _, id, status ->
            if (status == 0) loaded.add(id) else problems.add("sound $id did not load ($status)")
        }
        for (name in ONCE + "purr") {
            try {
                context.assets.openFd("sound/$name.wav").use { fd ->
                    ids[name] = pool.load(fd, 1)
                }
            } catch (e: Exception) {
                problems.add("$name: ${e.message}")
            }
        }
        for ((name, gain) in LOOP_GAINS) {
            try {
                val player = MediaPlayer()
                player.setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_GAME)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build()
                )
                context.assets.openFd("sound/$name.mp3").use { fd ->
                    player.setDataSource(fd.fileDescriptor, fd.startOffset, fd.length)
                }
                player.isLooping = true
                val loop = Loop(player, gain)
                player.setOnPreparedListener { loop.ready = true; applyLoops() }
                player.setOnErrorListener { _, what, extra ->
                    problems.add("$name: $what/$extra"); true
                }
                loops[name] = loop
                player.prepareAsync()
            } catch (e: Exception) {
                problems.add("$name: ${e.message}")
            }
        }
    }

    /** The song and the wind. Not before the scene is on the screen. */
    fun begin() {
        if (begun) return
        begun = true
        askFocus()
        applyLoops()
    }

    /** Birds sing from the trees of a place that is about as large as life; on a course they are in the wind. */
    fun birds() {
        if (!loops.containsKey("birds")) return
        birdsWanted = true
        begun = true
        askFocus()
        applyLoops()
    }

    fun pause() {
        paused = true
        later.removeCallbacksAndMessages(null)
        pool.autoPause()
        buzz.cancel()
        purring = false
        purrStream = 0
        applyLoops()
        focusRequest?.let { audio.abandonAudioFocusRequest(it) }
        focused = false
    }

    fun resume() {
        paused = false
        if (begun) {
            askFocus()
            pool.autoResume()
        }
        applyLoops()
    }

    fun release() {
        pause()
        pool.release()
        loops.values.forEach { it.player.release() }
        loops.clear()
    }

    override fun onAudioFocusChange(change: Int) {
        when (change) {
            AudioManager.AUDIOFOCUS_GAIN -> {
                focused = true
                ducked = false
                if (!paused) pool.autoResume()
                applyLoops()
            }
            AudioManager.AUDIOFOCUS_LOSS, AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> {
                // A call, or another app that must be heard: everything stops.
                focused = false
                ducked = false
                pool.autoPause()
                buzz.cancel()
                applyLoops()
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> {
                ducked = true
                applyLoops()
            }
        }
    }

    private fun askFocus() {
        if (focused) return
        val request = focusRequest ?: AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_GAME)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build()
            )
            .setOnAudioFocusChangeListener(this, later)
            .build()
            .also { focusRequest = it }
        focused = audio.requestAudioFocus(request) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
    }

    private fun applyLoops() {
        val play = begun && !paused && focused && !muted
        for ((name, loop) in loops) {
            // The birds wait until they are asked for; the song and wind begin with the scene.
            val wanted = play && (name != "birds" || birdsWanted)
            try {
                val volume = Ear.linear(loop.gainDb) * if (ducked) 0.2f else 1f
                loop.player.setVolume(volume, volume)
                if (wanted && loop.ready && !loop.player.isPlaying) loop.player.start()
                if (!wanted && loop.ready && loop.player.isPlaying) loop.player.pause()
            } catch (e: IllegalStateException) {
                problems.add("$name: ${e.message}")
            }
        }
    }

    // MARK: what happened

    /** What happened on a course, as Feel.swift hears it. */
    fun hear(e: Runner.Event) {
        when (e) {
            is Runner.Event.Jump -> if (e.n > 1) play("bell${e.n}", -14.0)
            is Runner.Event.Bounce -> { play("push", -4.0); play("cape", -8.0); buzz.tap(0.8f, 0.2f) }
            is Runner.Event.Line -> { play("cape", -6.0); play("claws", -14.0); buzz.tap(0.6f, 0.4f) }
            is Runner.Event.Fling -> { play("cape", -5.0); play("bell4", -10.0); buzz.tap(0.4f, 0.4f) }
            is Runner.Event.Ring, is Runner.Event.Boost, is Runner.Event.Wind ->
                { play("cape", -4.0); play("bell5", -10.0) }
            is Runner.Event.Clink -> { play("push", -12.0 + min(8.0, e.v)); buzz.tap(0.4f, 0.8f) }
            is Runner.Event.TrainEvent -> { play("bell4", -6.0); buzz.tap(0.5f, 0.3f) }
            is Runner.Event.Stone -> { play("bell${(1..5).random()}", -12.0); buzz.tap(0.3f, 0.6f) }
            is Runner.Event.Fall, is Runner.Event.Splash ->
                { play("mew", -4.0); play("cape", -4.0); buzz.tap(1f, 0.1f) }
            else -> Unit
        }
    }

    fun hear(n: Score.News) {
        when (n) {
            is Score.News.Pom -> { play("bell${min(5, n.chain + 1)}", -10.0, n.item.at); buzz.tap(0.3f, 0.7f) }
            is Score.News.Lantern -> {
                play("bell3", -7.0, n.item.at); play("bell5", -9.0); buzz.tap(0.5f, 0.5f)
            }
            is Score.News.Kitten -> {
                play("chord", -6.0); play("mew", -1.0, n.item.at); buzz.twice()
            }
            is Score.News.Golden, is Score.News.Heart -> { play("chord", -4.0); buzz.twice() }
            is Score.News.Basket -> { play("chord", -6.0); buzz.twice() }
            is Score.News.Streak -> play("bell${n.worth + 2}", -5.0)
            is Score.News.Leap -> play("bell5", -9.0)
            is Score.News.Bump -> { play("push", -5.0); buzz.tap(0.7f, 0.3f) }
        }
    }

    // The roaming cat's own events, as Feel.update hears them. A course does
    // not call these: there, hear() above is the whole of it, as on the iPhone.
    fun jump() = buzz.tap(0.35f, 0.5f)
    fun land(v: Float) {
        play("land", -14.0 + min(v, 6f) * 2.0)
        buzz.tap(min(1f, 0.25f + v * 0.12f), 0.25f)
    }
    fun climb() { play("claws", -8.0); buzz.tap(0.5f, 0.9f) }
    fun top() = buzz.tap(0.4f, 0.6f)
    fun glide() { play("cape", -10.0); buzz.tap(0.3f, 0.2f) }
    fun step(speed: Float, haste: Float) {
        play("step${(1..3).random()}", -26.0 + speed * haste * 3.0)
        if (speed * haste > 2.5f) buzz.tap(0.12f, 0.35f)
    }

    fun mew(at: D3, soft: Double) = play("mew", -3.0 - soft * 14.0, at)
    fun flutter(at: D3) = play("cape", -9.0, at) // wings that start all at once
    fun hooves(at: D3) = play("hooves", -8.0, at)

    fun arrive(at: D3) {
        play("chord", -2.0, at)
        buzz.twice()
        later.postDelayed({ meow() }, 900)
    }

    fun sad() { play("meow", -8.0); buzz.tap(0.8f, 0.1f) }
    fun meow() { play("meow", -6.0); buzz.tap(0.3f, 0.2f) }
    fun rest() = stopPurr()

    /** A cat that sits purrs, in the ear and in the hand. */
    fun setPurring(content: Boolean) {
        if (content == purring) return
        if (content) startPurr() else stopPurr()
    }

    private fun startPurr() {
        if (muted || paused || !focused) return
        purring = true
        val id = ids["purr"]
        if (id != null && id in loaded) {
            val volume = Ear.linear(-10.0)
            purrStream = pool.play(id, volume, volume, 1, -1, 1f)
        }
        buzz.startPurr()
    }

    private fun stopPurr() {
        purring = false
        if (purrStream != 0) pool.stop(purrStream)
        purrStream = 0
        buzz.stopPurr()
    }

    /** A sound at the cat, or at a place in the world if [at] is given. */
    private fun play(name: String, gainDb: Double, at: D3? = null) {
        if (muted || paused || !focused) return
        val id = ids[name] ?: return
        if (id !in loaded) return // still loading: a late sound is worse than none
        val (left, right) = Ear.place(earAt, earForward, at ?: earAt, gainDb)
        if (left <= 0f && right <= 0f) return
        pool.play(id, left, right, 1, 0, 1f)
    }

    private companion object {
        val ONCE = listOf(
            "step1", "step2", "step3", "land", "claws", "meow", "mew", "scratch", "push",
            "crash", "bell1", "bell2", "bell3", "bell4", "bell5", "chord", "cape", "shoe", "hooves",
        )
        // Birds are the loudest of the three where they sing; the gains of
        // Feel.begin for the other two, and a course's birds in the wind.
        val LOOP_GAINS = mapOf("music" to -21.0, "wind" to -26.0, "birds" to -18.0)
    }
}
