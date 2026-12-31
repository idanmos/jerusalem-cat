package com.idanmoshe.jerusalemcat

import android.app.Activity
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.view.Choreographer
import android.view.Gravity
import android.view.KeyEvent
import android.view.SurfaceView
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.view.WindowInsets
import android.view.WindowInsetsController
import android.widget.FrameLayout
import android.widget.TextView
import com.google.android.filament.Filament
import com.jerusalemcat.play.Course
import java.nio.ByteBuffer
import kotlin.concurrent.thread
import kotlin.math.roundToInt

/** Course 1, to feel the steering and to measure the frames. Plain boxes
 *  first, as the gate test on the weak phone; volume up puts the real place
 *  there instead, in one grey material, and volume up again brings the
 *  boxes back. */
class MainActivity : Activity(), Choreographer.FrameCallback {
    private val hands = Hands()
    private lateinit var surface: SurfaceView
    private lateinit var pad: HandsView
    private lateinit var words: TextView
    private var picture: Picture? = null
    private var run: Run? = null
    private var realPlace = false // boxes first: they are the gate test
    private var place: Pack? = null // read the first time the real place is chosen, then kept
    private var catMade = false
    private var furLayers = 10 // the trial of plan 3.2: volume down walks 6, 8, 10, 12
    private var things: Pack? = null // its things (2.7), read with it
    private val quality = QualityChooser() // plan 2.6: chosen by a run, changed between runs
    private var lastDrawn = 0L
    private var loads = 0 // so a load that was overtaken by a newer one puts nothing in the picture
    private var last = 0L       // the frame before
    private val pace = Pace()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        surface = SurfaceView(this).apply { keepScreenOn = true }
        pad = HandsView(this, hands)
        words = TextView(this).apply {
            setTextColor(Color.WHITE)
            setShadowLayer(4f, 0f, 1f, Color.BLACK)
            textSize = 16f
            gravity = Gravity.CENTER
            setText(R.string.loading)
        }
        setContentView(FrameLayout(this).apply {
            addView(surface)
            addView(pad)
            addView(words, FrameLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT, Gravity.TOP))
        })
        words.setOnApplyWindowInsetsListener { _, insets -> fit(insets); insets }
        pad.touched = { if (run.let { it != null && it.phase != Run.Phase.Running && it.ended > 1 }) load() }
        load()
    }

    /** Nothing to press or to read lies under the camera of the phone. */
    private fun fit(insets: WindowInsets) {
        val hole = if (Build.VERSION.SDK_INT >= 28) insets.displayCutout else null
        val edge = (12 * resources.displayMetrics.density).toInt()
        val left = hole?.safeInsetLeft ?: 0
        val right = hole?.safeInsetRight ?: 0
        pad.setPadding(left, 0, right, hole?.safeInsetBottom ?: 0)
        words.setPadding(left + edge, (hole?.safeInsetTop ?: 0) + edge, right + edge, 0)
    }

    /** The course is read, the first time the materials too, and the first
     *  time the real place is chosen the place as well, away from the main
     *  thread. The place is 14 MB squeezed and 47 MB open, so it is read
     *  only when it is asked for, and then kept for the next time. */
    private fun load() {
        // Between runs is the only time the level may change.
        val level = quality.betweenRuns()
        picture?.applyQuality(level, quality.lowStep)
        run = null
        words.setText(R.string.loading)
        val ticket = ++loads
        val first = picture == null
        val mode = realPlace
        val wantPlace = mode && place == null
        val wantCat = mode && !catMade
        val wantThings = mode && things == null
        thread {
            val done = runCatching {
                // Made in the build from materials/*.mat; Filament wants them in direct buffers.
                fun material(name: String) = assets.open("materials/$name.filamat").use { input ->
                    val bytes = input.readBytes()
                    ByteBuffer.allocateDirect(bytes.size).apply { put(bytes); flip() }
                }
                Loaded(
                    plain = if (first) material("plain") else null,
                    grey = if (first) material("grey") else null,
                    course = Course(assets.open("courses/1.json").bufferedReader().use { it.readText() }),
                    // Squeezed with bare deflate, as the places are in ios/Data.
                    place = if (wantPlace) Pack.open(assets.open("places/1.mesh").use { it.readBytes() }, squeezed = true) else null,
                    fur = if (wantCat) material("fur") else null,
                    cape = if (wantCat) material("cape") else null,
                    shade = if (wantCat) material("shade") else null,
                    body = if (wantCat) CatBody(assets.open("cat.body").use { it.readBytes() }) else null,
                    materials = if (wantCat) COURSE_MATERIALS.associateWith { material(it) } else null,
                    things = if (wantThings) Pack.open(assets.open("places/1.things").use { it.readBytes() }, squeezed = true) else null,
                )
            }
            runOnUiThread {
                if (!isDestroyed && ticket == loads) done.mapCatching { loaded ->
                    if (loaded.place != null) place = loaded.place
                    if (loaded.things != null) things = loaded.things
                    val picture = picture ?: Picture(surface, loaded.plain!!, loaded.grey!!).also { picture = it }
                    if (loaded.body != null) {
                        picture.makeCat(loaded.fur!!, loaded.cape!!, loaded.shade!!, loaded.body, furLayers)
                        catMade = true
                    }
                    if (loaded.materials != null) picture.makeMaterials(assets, loaded.materials)
                    picture.setRealCat(mode)
                    run = Run(loaded.course, picture.aspect).also { picture.show(it, if (mode) place else null) }
                    picture.applyQuality(level, quality.lowStep)
                    run = Run(loaded.course, picture.aspect).also {
                        picture.show(it, if (mode) place else null, if (mode) things else null)
                    }
                    hands.takePress()
                }.onFailure { words.text = getString(R.string.broken, it) }
            }
        }
    }

    /** Volume up: boxes, or the real place with the real cat. Either way the run
     *  starts again. Volume down, while the real cat shows, walks the fur trial's
     *  layer counts, so a screenshot and the frame line say what each costs. */
    override fun onKeyDown(keyCode: Int, event: KeyEvent): Boolean {
        if (event.repeatCount != 0) return keyCode == KeyEvent.KEYCODE_VOLUME_UP || keyCode == KeyEvent.KEYCODE_VOLUME_DOWN
        when (keyCode) {
            KeyEvent.KEYCODE_VOLUME_UP -> { realPlace = !realPlace; load() }
            KeyEvent.KEYCODE_VOLUME_DOWN -> {
                if (!realPlace) return super.onKeyDown(keyCode, event)
                furLayers = when (furLayers) { 6 -> 8; 8 -> 10; 10 -> 12; else -> 6 }
                picture?.setCatLayers(furLayers)
            }
            else -> return super.onKeyDown(keyCode, event)
        }
        return true
    }

    private class Loaded(
        val plain: ByteBuffer?, val grey: ByteBuffer?, val course: Course, val place: Pack?,
        val fur: ByteBuffer?, val cape: ByteBuffer?, val shade: ByteBuffer?, val body: CatBody?,
        val things: Pack?, val materials: Map<String, ByteBuffer>?,
    )

    override fun onResume() {
        super.onResume()
        last = 0
        lastDrawn = 0
        pace.restart()
        Choreographer.getInstance().postFrameCallback(this)
    }

    override fun onPause() {
        Choreographer.getInstance().removeFrameCallback(this)
        pad.letGo()
        super.onPause()
    }

    override fun onWindowFocusChanged(focus: Boolean) {
        super.onWindowFocusChanged(focus)
        if (focus && Build.VERSION.SDK_INT >= 30) window.insetsController?.apply {
            hide(WindowInsets.Type.systemBars())
            systemBarsBehavior = WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        }
    }

    override fun onDestroy() {
        picture?.close()
        picture = null
        super.onDestroy()
    }

    override fun doFrame(nanos: Long) {
        Choreographer.getInstance().postFrameCallback(this)
        val dt = if (last == 0L) 0.0 else (nanos - last) / 1e9
        last = nanos
        val run = run ?: return
        run.update(dt.coerceIn(0.0, 0.1), hands)
        if (picture!!.draw(run, nanos)) {
            pace.drawn(nanos) // the frame meter, as it was
            // Only the real place measures the level: the boxes are light
            // on any phone and would climb it to High before it is earned.
            if (realPlace && lastDrawn != 0L) quality.drawn((nanos - lastDrawn) / 1e6)
            lastDrawn = nanos
        }
        val line = when (run.phase) {
            Run.Phase.Running -> getString(R.string.status, run.score.poms, run.score.hearts, pace.rate, pace.slowest) +
                "\n" + getString(if (realPlace) R.string.mode_real else R.string.mode_boxes) +
                if (realPlace) " · fur $furLayers" else ""
                "\n" + getString(if (realPlace) R.string.mode_real else R.string.mode_boxes) +
                " · " + getString(
                    when (quality.level) {
                        Quality.Low -> R.string.quality_low
                        Quality.Middle -> R.string.quality_middle
                        Quality.High -> R.string.quality_high
                    },
                )
            Run.Phase.Home -> getString(R.string.home)
            Run.Phase.Out -> getString(R.string.out)
        }
        if (line != words.text.toString()) words.text = line
    }

    /** Counts the pictures that were really drawn: the screen asks for more than a weak phone can give. */
    private class Pace {
        var rate = 0; private set
        var slowest = 0; private set // milliseconds, in the last second
        private var since = 0L
        private var before = 0L
        private var count = 0
        private var worst = 0L

        fun restart() { since = 0; before = 0; count = 0; worst = 0 }

        fun drawn(nanos: Long) {
            if (before == 0L) { before = nanos; since = nanos; return }
            worst = maxOf(worst, nanos - before)
            before = nanos
            count += 1
            if (nanos - since < 1_000_000_000) return
            rate = (count * 1e9 / (nanos - since)).roundToInt()
            slowest = (worst / 1e6).roundToInt()
            since = nanos
            count = 0
            worst = 0
        }
    }

    private companion object {
        init { Filament.init() }
        // Every material course 1 and its things name, measured from the pack heads.
        val COURSE_MATERIALS = listOf(
            "plain", "prop", "wall", "ashlar", "ground", "plaster", "roof", "wood",
            "tiles", "facade", "metal", "glass", "bark", "leaf", "cloth", "sign", "hill",
        )
    }
}
