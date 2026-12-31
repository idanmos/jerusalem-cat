package com.idanmoshe.jerusalemcat

import android.app.Activity
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.view.Choreographer
import android.view.Gravity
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

/** Course 1 in plain boxes, to feel the steering and to measure the frames. */
class MainActivity : Activity(), Choreographer.FrameCallback {
    private val hands = Hands()
    private lateinit var surface: SurfaceView
    private lateinit var pad: HandsView
    private lateinit var words: TextView
    private var picture: Picture? = null
    private var run: Run? = null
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

    /** The course is read, and the first time the material too, away from the main thread. */
    private fun load() {
        run = null
        words.setText(R.string.loading)
        val first = picture == null
        thread {
            val done = runCatching {
                // Made in the build from materials/plain.mat; Filament wants it in a direct buffer.
                val plain = if (first) assets.open("materials/plain.filamat").use { input ->
                    val bytes = input.readBytes()
                    ByteBuffer.allocateDirect(bytes.size).apply { put(bytes); flip() }
                } else null
                plain to Course(assets.open("courses/1.json").bufferedReader().use { it.readText() })
            }
            runOnUiThread {
                if (!isDestroyed) done.mapCatching { (plain, course) ->
                    val picture = picture ?: Picture(surface, plain!!).also { picture = it }
                    run = Run(course, picture.aspect).also(picture::show)
                    hands.takePress()
                }.onFailure { words.text = getString(R.string.broken, it) }
            }
        }
    }

    override fun onResume() {
        super.onResume()
        last = 0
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
        if (picture!!.draw(run, nanos)) pace.drawn(nanos)
        val line = when (run.phase) {
            Run.Phase.Running -> getString(R.string.status, run.score.poms, run.score.hearts, pace.rate, pace.slowest)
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

    private companion object { init { Filament.init() } }
}
