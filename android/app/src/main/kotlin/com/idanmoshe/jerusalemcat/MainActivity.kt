package com.idanmoshe.jerusalemcat

import android.app.Activity
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.view.Choreographer
import android.view.Gravity
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.ScaleGestureDetector
import android.view.SurfaceView
import android.view.View
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.view.WindowInsets
import android.view.WindowInsetsController
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import com.google.android.filament.Filament
import com.jerusalemcat.play.City
import com.jerusalemcat.play.CityCamera
import com.jerusalemcat.play.Course
import com.jerusalemcat.play.D3
import com.jerusalemcat.play.Device
import com.jerusalemcat.play.Hands
import com.jerusalemcat.play.Onboarding
import com.jerusalemcat.play.MenuChoice
import com.jerusalemcat.play.Menus
import com.jerusalemcat.play.Places
import com.jerusalemcat.play.Result
import com.jerusalemcat.play.Save
import com.jerusalemcat.play.Screen
import com.jerusalemcat.play.V2
import java.io.File
import java.nio.ByteBuffer
import kotlin.concurrent.thread
import kotlin.math.hypot
import kotlin.math.roundToInt

/**
 * The game around the run (plan step 4): a loading screen with the
 * pictures the game drew (4.3), the city map with a pin for every place
 * (4.4), and pause, out and result with the iPhone's buttons in its
 * order (4.9; the album is not on the iPhone yet either, so there is
 * none here). Saving, words, steering, sound and vibration are 4.1,
 * 4.2 and 4.5 to 4.7, as they were.
 *
 * Plain boxes are still the default and the frame meter still shows in
 * a run: they are the gate test on the weak phone. Volume up puts the
 * real place there instead where the app carries one (Places.real: 1,
 * then 7, 5 and 2; every course opens from its pin in boxes), and volume
 * up again brings the boxes back. The one joystick explanation shows at
 * the start only, and never comes back.
 */
class MainActivity : Activity(), Choreographer.FrameCallback {
    private val hands = Hands()
    private lateinit var root: FrameLayout
    private lateinit var surface: SurfaceView
    private lateinit var pad: HandsView
    private lateinit var words: TextView
    private lateinit var pauseButton: Button
    private lateinit var loadingView: LoadingView
    private lateinit var mapLines: MapLinesView
    private lateinit var mapOverlay: FrameLayout
    private lateinit var menuOverlay: FrameLayout
    private lateinit var save: Save
    private lateinit var saveFile: File
    private lateinit var tilt: Tilt
    private lateinit var input: PadAndKeys
    private lateinit var feel: Feel
    private var picture: Picture? = null
    private var run: Run? = null
    private var screen = Screen.loading
    private var chosen = 1 // the place picked on the map
    private var course = 1 // the course of the run, or of the last one
    private var result: Result? = null
    private var picked = 0 // what a key or a controller would press now
    private var realPlace = false // boxes first: they are the gate test
    private var place: Pack? = null // the one real place held open, of placeCourse
    private var placeCourse = -1
    private var catMade = false
    private var othersMade = false
    private var materialsMade = false
    private var furLayers = 10 // the trial of plan 3.2: volume down walks 6, 8, 10, 12
    private var things: Pack? = null // its things (2.7), read with it, of the same course
    private val quality = QualityChooser() // plan 2.6: chosen by a run, changed between runs
    private var city: City? = null
    private var camera: CityCamera? = null
    private var mapHeld = false
    private var mapFramesOwed = 0 // pictures the map still owes when it opens or turns
    private var steeringOpen = false // the steering row on the map
    private var cityMaterialMade = false
    private var mapWide: Boolean? = null
    private val pinButtons = HashMap<Int, Button>()
    private var placePanel: LinearLayout? = null
    private var steeringRow: View? = null
    private var lastDrawn = 0L
    private var loads = 0 // so a load that was overtaken by a newer one puts nothing in the picture
    private var last = 0L // the frame before
    private val pace = Pace()
    private var wasPhase = Run.Phase.Running

    /** The real shapes are in the app for the places of Places.real. */
    private val realShown: Boolean get() = realPlace && course in Places.real

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        surface = SurfaceView(this).apply { keepScreenOn = true }
        pad = HandsView(this, hands)
        words = TextView(this).apply {
            setTextColor(Color.WHITE)
            setShadowLayer(4f, 0f, 1f, Color.BLACK)
            textSize = 16f
            gravity = Gravity.CENTER
        }
        pauseButton = Look.button(this, "❚❚") { if (screen == Screen.playing) pause() }.apply {
            contentDescription = getString(R.string.pause)
            minWidth = Look.dp(this@MainActivity, 56f)
        }
        loadingView = LoadingView(this)
        mapLines = MapLinesView(this)
        mapOverlay = FrameLayout(this)
        menuOverlay = FrameLayout(this)
        root = FrameLayout(this).apply {
            addView(surface)
            addView(mapLines)
            addView(pad)
            addView(words, FrameLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT, Gravity.TOP))
            addView(
                pauseButton,
                FrameLayout.LayoutParams(WRAP_CONTENT, WRAP_CONTENT, Gravity.TOP or Gravity.END).apply {
                    topMargin = Look.dp(this@MainActivity, 10f)
                    marginEnd = Look.dp(this@MainActivity, 12f)
                },
            )
            addView(mapOverlay)
            addView(menuOverlay)
            addView(loadingView)
        }
        setContentView(root)
        root.addOnLayoutChangeListener { _, _, _, _, _, _, _, _, _ ->
            val wide = aspect() > 1
            if (screen == Screen.map && mapWide != null && mapWide != wide) {
                mapWide = wide
                root.post { if (screen == Screen.map) buildMap() }
                mapFramesOwed = maxOf(mapFramesOwed, 3)
            } else if (screen == Screen.map) {
                mapWide = wide
            }
        }
        words.setOnApplyWindowInsetsListener { _, insets -> fit(insets); insets }
        show(Screen.loading)
        loadingView.progress = 0.05
        // The first picture first: the save, the sounds and the city are
        // read after the loading screen has been drawn once.
        root.post { start() }
    }

    private fun start() {
        if (isDestroyed) return
        saveFile = File(filesDir, "save.json")
        save = Save.load(saveFile)
        tilt = Tilt(this)
        input = PadAndKeys(hands)
        feel = Feel(this, Buzz(this))
        feel.muted = save.muted
        feel.problems.forEach { Log.w("JerusalemCat", it) }
        chosen = Places.next(save)
        course = chosen

        pad.touched = {
            input.touched()
            pad.quiet = false
        }
        input.device.playing = { screen == Screen.playing }
        input.device.mirrored =
            resources.configuration.layoutDirection == View.LAYOUT_DIRECTION_RTL
        input.device.onUse = { pad.quiet = true; refreshMenus() }
        input.device.onPause = { if (screen == Screen.playing) pause() }
        input.device.onAct = { if (screen == Screen.playing) feel.meow() }
        input.device.onView = { /* the course camera chooses its own view; roaming's is 4.10 */ }
        input.device.onGo = { go(it) }
        applySteering(save.steering, keep = false)
        toMap()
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

    // MARK: the screens

    private fun show(next: Screen) {
        if (screen != next) picked = 0
        screen = next
        loadingView.visibility = if (next == Screen.loading || next == Screen.failed) View.VISIBLE else View.GONE
        mapOverlay.visibility = if (next == Screen.map) View.VISIBLE else View.GONE
        mapLines.visibility = if (next == Screen.map) View.VISIBLE else View.GONE
        menuOverlay.visibility =
            if (next == Screen.paused || next == Screen.out || next == Screen.result) View.VISIBLE else View.GONE
        pad.visibility = if (next == Screen.playing) View.VISIBLE else View.GONE
        pauseButton.visibility = if (next == Screen.playing) View.VISIBLE else View.GONE
        words.visibility = if (next == Screen.playing) View.VISIBLE else View.GONE
        if (::input.isInitialized) input.device.refresh()
    }

    private fun fail(why: Throwable) {
        Log.w("JerusalemCat", "load: $why")
        show(Screen.failed)
        words.visibility = View.VISIBLE
        words.bringToFront()
        words.text = getString(R.string.broken, why.message ?: why.toString())
    }

    /** The city, from above: the map screen, with the credit and its links always visible. */
    private fun toMap() {
        hands.letGo()
        if (::feel.isInitialized) feel.rest()
        if (::tilt.isInitialized) tilt.stop()
        run = null
        result = null
        show(Screen.loading)
        loadingView.progress = 0.1
        val ticket = ++loads
        val first = picture == null
        thread {
            val done = runCatching {
                fun material(name: String) = assets.open("materials/$name.filamat").use { input ->
                    val bytes = input.readBytes()
                    ByteBuffer.allocateDirect(bytes.size).apply { put(bytes); flip() }
                }
                val plain = if (first) material("plain") else null
                val grey = if (first) material("grey") else null
                progress(ticket, 0.3)
                val city = City(assets.open("City.json").bufferedReader().use { it.readText() })
                progress(ticket, 0.45)
                // Squeezed with bare deflate, as the places are in ios/Data.
                val shapes = Pack.open(assets.open("places/city.mesh").use { it.readBytes() }, squeezed = true)
                progress(ticket, 0.75)
                val cityMaterial = if (!cityMaterialMade) material("city") else null
                CityLoaded(plain, grey, cityMaterial, city, shapes)
            }
            runOnUiThread {
                if (isDestroyed || ticket != loads) return@runOnUiThread
                done.onSuccess { loaded ->
                    val picture = picture ?: Picture(surface, loaded.plain!!, loaded.grey!!).also { picture = it }
                    if (loaded.cityMaterial != null) {
                        picture.makeMaterials(assets, mapOf("city" to loaded.cityMaterial), sheet = "Places/city")
                        cityMaterialMade = true
                    }
                    picture.applyQuality(quality.level, quality.lowStep)
                    picture.showCity(loaded.shapes) // the pack is let go here: 43 MB open
                    picture.setRealCat(false)
                    city = loaded.city
                    val aspect = aspect()
                    camera = CityCamera(
                        loaded.city.at(chosen),
                        far = if (aspect > 1) 28f else 40f,
                        aspect = aspect,
                    ).apply { go(to = loaded.city.at(chosen)) }
                    mapLines.city = loaded.city
                    mapLines.camera = camera
                    buildMap()
                    loadingView.progress = 1.0
                    show(Screen.map)
                    mapFramesOwed = 6 // the first pictures of a place are slow
                    feel.birds()
                }.onFailure {
                    // The map is not the gate test: if the city cannot be
                    // read, Nahlaot in boxes still opens, and the failure
                    // is in the log. The pause menu's map tries again.
                    Log.w("JerusalemCat", "city: $it")
                    loadCourse(1)
                }
            }
        }
    }

    private class CityLoaded(
        val plain: ByteBuffer?, val grey: ByteBuffer?, val cityMaterial: ByteBuffer?,
        val city: City, val shapes: Pack,
    )

    private fun aspect(): Float {
        val w = if (root.width > 0) root.width else resources.displayMetrics.widthPixels
        val h = if (root.height > 0) root.height else resources.displayMetrics.heightPixels
        return w.toFloat() / maxOf(1, h)
    }

    private fun progress(ticket: Int, value: Double) {
        runOnUiThread { if (!isDestroyed && ticket == loads) loadingView.progress = value }
    }

    private fun buildMap() {
        val city = city ?: return
        mapOverlay.removeAllViews()
        pinButtons.clear()

        // A finger moves the city, two bring it closer. The pins and the
        // panel stand over this and take their own touches.
        val touch = View(this)
        var lastX = 0f
        var lastY = 0f
        var dragged = false
        val pinch = ScaleGestureDetector(this, object : ScaleGestureDetector.SimpleOnScaleGestureListener() {
            override fun onScale(detector: ScaleGestureDetector): Boolean {
                val camera = camera ?: return false
                mapHeld = true
                camera.zoom(
                    detector.scaleFactor,
                    V2(
                        (detector.focusX - mapOverlay.width / 2f) / maxOf(1, mapOverlay.height),
                        detector.focusY / maxOf(1, mapOverlay.height) - 0.5f,
                    ),
                )
                return true
            }
        })
        touch.setOnTouchListener { _, event ->
            pinch.onTouchEvent(event)
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    input.touched(); pad.quiet = false
                    lastX = event.x; lastY = event.y; dragged = false; mapHeld = true
                }
                MotionEvent.ACTION_MOVE -> if (event.pointerCount == 1 && !pinch.isInProgress) {
                    val dx = event.x - lastX
                    val dy = event.y - lastY
                    if (hypot(dx, dy) > Look.dp(this, 6f)) dragged = true
                    if (dragged) {
                        camera?.pan(V2(dx / maxOf(1, mapOverlay.height), dy / maxOf(1, mapOverlay.height)))
                        lastX = event.x; lastY = event.y
                    }
                }
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> mapHeld = false
            }
            true
        }
        mapOverlay.addView(touch, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))

        for (pin in city.courses) mapOverlay.addView(pinButton(pin.number))
        mapOverlay.addView(pinButton(Places.ROAMING))

        val head = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.START
            addView(Look.words(this@MainActivity, getString(R.string.app_name), 34f, bold = true).apply {
                gravity = Gravity.START
            })
            addView(Look.words(this@MainActivity, getString(R.string.where_to_today), 19f, bold = true).apply {
                gravity = Gravity.START
            })
        }
        mapOverlay.addView(
            head,
            FrameLayout.LayoutParams(WRAP_CONTENT, WRAP_CONTENT, Gravity.TOP or Gravity.START).apply {
                topMargin = Look.dp(this@MainActivity, 14f)
                marginStart = Look.dp(this@MainActivity, 18f)
            },
        )

        steeringRow = steeringRow(this, save.steering, tilt.isThere, pickedSteering()) { applySteering(it, keep = true); buildMap() }
            .apply { visibility = if (steeringOpen) View.VISIBLE else View.GONE }
        val steeringButton = Look.button(this, "≡") {
            steeringOpen = !steeringOpen
            steeringRow?.visibility = if (steeringOpen) View.VISIBLE else View.GONE
        }.apply {
            contentDescription = getString(R.string.how_is_steered, getString(R.string.tai_lung))
            minWidth = Look.dp(this@MainActivity, 56f)
        }
        mapOverlay.addView(
            steeringButton,
            FrameLayout.LayoutParams(WRAP_CONTENT, WRAP_CONTENT, Gravity.TOP or Gravity.END).apply {
                topMargin = Look.dp(this@MainActivity, 14f)
                marginEnd = Look.dp(this@MainActivity, 14f)
            },
        )
        mapOverlay.addView(
            steeringRow,
            FrameLayout.LayoutParams(
                minOf(Look.dp(this, 440f), resources.displayMetrics.widthPixels - Look.dp(this, 32f)),
                WRAP_CONTENT, Gravity.TOP or Gravity.END,
            ).apply {
                topMargin = Look.dp(this@MainActivity, 78f)
                marginEnd = Look.dp(this@MainActivity, 14f)
            },
        )

        placePanel = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            background = Look.pane(this@MainActivity)
            setPadding(Look.dp(this@MainActivity, 20f), Look.dp(this@MainActivity, 14f),
                Look.dp(this@MainActivity, 20f), Look.dp(this@MainActivity, 14f))
        }
        val wide = aspect() > 1
        mapOverlay.addView(
            placePanel,
            FrameLayout.LayoutParams(
                minOf(Look.dp(this, 440f), resources.displayMetrics.widthPixels - Look.dp(this, 32f)),
                WRAP_CONTENT,
                if (wide) Gravity.CENTER_VERTICAL or Gravity.START else Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL,
            ).apply {
                marginStart = Look.dp(this@MainActivity, 16f)
                bottomMargin = Look.dp(this@MainActivity, 44f)
            },
        )

        mapOverlay.addView(
            Look.mapCredit(this, links = true) { url ->
                runCatching { startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url))) }
            },
            FrameLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT, Gravity.BOTTOM).apply {
                bottomMargin = Look.dp(this@MainActivity, 8f)
            },
        )
        choose(chosen)
        placePins()
    }

    private fun pinButton(number: Int): Button {
        val city = city!!
        val name = if (number < 0) getString(R.string.free_roaming)
        else Look.catalog(this, city.pin(number)?.name ?: "")
        return Button(this).apply {
            isAllCaps = false
            textSize = 17f
            typeface = android.graphics.Typeface.create(
                android.graphics.Typeface.DEFAULT, android.graphics.Typeface.BOLD,
            )
            minWidth = Look.dp(this@MainActivity, 46f)
            minHeight = Look.dp(this@MainActivity, 56f)
            setPadding(0, 0, 0, Look.dp(this@MainActivity, 8f))
            contentDescription = name
            layoutParams = FrameLayout.LayoutParams(
                Look.dp(this@MainActivity, 46f), Look.dp(this@MainActivity, 56f), Gravity.TOP or Gravity.START,
            )
            setOnClickListener { choose(number) }
            pinButtons[number] = this
        }
    }

    private fun stylePin(number: Int) {
        val button = pinButtons[number] ?: return
        val record = save.places[number]
        val home = record?.time != null
        val ready = Places.ready(number)
        val isChosen = chosen == number
        button.text = when {
            number < 0 -> "•"
            ready -> Places.orderOf(number).toString()
            else -> "…"
        }
        val fill = when {
            number < 0 -> Look.sea
            !ready -> Color.rgb(107, 107, 107)
            home -> Look.lamp
            else -> Look.cape
        }
        button.setTextColor(if (home) Look.night else Look.stone)
        button.background = Look.capsule(this, fill, if (isChosen) Look.lamp else Look.stone)
        val scale = if (isChosen) 1.32f else 1f
        button.scaleX = scale
        button.scaleY = scale
        button.elevation = if (isChosen) Look.dp(this, 8f).toFloat() else Look.dp(this, 3f).toFloat()
    }

    /** Where the pins are on the screen, their tips on their places. */
    private fun placePins() {
        val city = city ?: return
        val camera = camera ?: return
        val w = mapOverlay.width
        val h = mapOverlay.height
        if (w == 0 || h == 0) return
        for ((number, button) in pinButtons) {
            val at = camera.seen(city.at(number))
            if (!Places.onScreen(at)) {
                button.visibility = View.GONE
                continue
            }
            button.visibility = View.VISIBLE
            button.translationX = at!!.x * w - button.width / 2f
            button.translationY = at.y * h - button.height + Look.dp(this, 4f)
            button.z = if (chosen == number) 100f else at.y
        }
        mapLines.chosen = chosen
        mapLines.invalidate()
    }

    private fun choose(number: Int) {
        chosen = number
        camera?.go(to = city?.at(number) ?: return)
        for (pin in pinButtons.keys) stylePin(pin)
        buildPanel()
        placePins()
    }

    /** What there is to know of the picked place, and the way into it. */
    private fun buildPanel() {
        val panel = placePanel ?: return
        val city = city ?: return
        panel.removeAllViews()
        val pin = city.pin(chosen)
        val record = save.places[chosen]
        val ready = Places.ready(chosen)
        panel.addView(Look.words(
            this,
            if (pin != null) Look.catalog(this, pin.name) else getString(R.string.free_roaming),
            26f, bold = true,
        ))
        panel.addView(Look.spaced(
            Look.words(
                this,
                if (pin != null) Look.catalog(this, pin.hint)
                else getString(R.string.the_alleys_of_nahlaot_with_no_course_and_1758af),
                16f,
            ), this, top = 4f,
        ))
        if (pin != null) {
            val facts = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER
            }
            val hard = when (pin.hard) {
                1 -> R.string.easy
                2 -> R.string.medium
                else -> R.string.hard
            }
            facts.addView(Look.words(this, "▂▄▆ " + getString(hard), 14f, bold = true))
            facts.addView(PawsView(this, record?.kittens ?: 0, 16f).apply {
                layoutParams = LinearLayout.LayoutParams(WRAP_CONTENT, WRAP_CONTENT).apply {
                    marginStart = Look.dp(this@MainActivity, 14f)
                }
            })
            record?.time?.let { time ->
                facts.addView(Look.words(this, "◷ " + Result.clock(time), 14f, bold = true).apply {
                    layoutParams = LinearLayout.LayoutParams(WRAP_CONTENT, WRAP_CONTENT).apply {
                        marginStart = Look.dp(this@MainActivity, 14f)
                    }
                })
            }
            if (record?.golden == true) {
                facts.addView(Look.words(this, "★", 16f, bold = true).apply {
                    setTextColor(Look.lamp)
                    layoutParams = LinearLayout.LayoutParams(WRAP_CONTENT, WRAP_CONTENT).apply {
                        marginStart = Look.dp(this@MainActivity, 10f)
                    }
                })
            }
            panel.addView(Look.spaced(facts, this, top = 8f))
        }
        val go = Look.button(
            this,
            when {
                !ready -> getString(R.string.still_being_built)
                record?.time == null -> getString(R.string.off_we_go)
                else -> getString(R.string.go_again)
            },
            big = true,
        ) { if (Places.ready(chosen)) loadCourse(chosen) }
        go.isEnabled = ready
        go.alpha = if (ready) 1f else 0.5f
        panel.addView(Look.spaced(go, this, top = 12f))
    }

    // MARK: pause, out, result

    private fun pause() {
        if (screen != Screen.playing) return
        hands.letGo()
        feel.rest()
        tilt.stop()
        show(Screen.paused)
        buildMenu()
    }

    private fun resume() {
        hands.letGo()
        if (save.steering == Save.Steering.tilt) tilt.start()
        show(Screen.playing)
    }

    private fun pickedChoice(): MenuChoice? =
        if (::input.isInitialized && input.inUse) Menus.choices(screen, tilt.isThere).getOrNull(picked) else null

    private fun pickedSteering(): Save.Steering? = pickedChoice()?.let { Menus.steeringOf(it) }

    private fun refreshMenus() {
        if (screen == Screen.paused || screen == Screen.out || screen == Screen.result) buildMenu()
    }

    /**
     * The menu over the still picture, as MenuView and ResultView have
     * them: the same buttons in the same order (Menus.choices), one red
     * button for what comes next, the steering between again and the map.
     */
    private fun buildMenu() {
        menuOverlay.removeAllViews()
        val dim = View(this).apply { setBackgroundColor(Color.argb(115, 14, 20, 41)) }
        menuOverlay.addView(dim, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
        val panel = Look.column(this).apply { background = Look.pane(this@MainActivity) }
        when (screen) {
            Screen.paused -> {
                panel.addView(Look.words(this, getString(R.string.paused), 30f, bold = true))
                panel.addView(Look.spaced(
                    Look.button(this, getString(R.string.keep_going), big = true,
                        picked = pickedChoice() == MenuChoice.resume) { take(MenuChoice.resume) },
                    this, top = 14f,
                ))
                panel.addView(Look.spaced(
                    Look.button(this, getString(R.string.from_the_start),
                        picked = pickedChoice() == MenuChoice.again) { take(MenuChoice.again) },
                    this, top = 10f,
                ))
                panel.addView(Look.spaced(steeringRow(this, save.steering, tilt.isThere, pickedSteering()) {
                    take(Menus.choices(screen, tilt.isThere).first { c -> Menus.steeringOf(c) == it })
                }, this, top = 10f))
                panel.addView(Look.spaced(
                    Look.button(this, getString(R.string.to_the_city_map),
                        picked = pickedChoice() == MenuChoice.map) { take(MenuChoice.map) },
                    this, top = 10f,
                ))
            }
            Screen.out -> {
                panel.addView(Look.words(
                    this,
                    getString(R.string.needs_a_little_rest, getString(R.string.tai_lung)),
                    28f, bold = true,
                ))
                panel.addView(Look.spaced(
                    Look.button(this, getString(R.string.once_more), big = true,
                        picked = pickedChoice() == MenuChoice.again) { take(MenuChoice.again) },
                    this, top = 14f,
                ))
                panel.addView(Look.spaced(steeringRow(this, save.steering, tilt.isThere, pickedSteering()) {
                    take(Menus.choices(screen, tilt.isThere).first { c -> Menus.steeringOf(c) == it })
                }, this, top = 10f))
                panel.addView(Look.spaced(
                    Look.button(this, getString(R.string.to_the_city_map),
                        picked = pickedChoice() == MenuChoice.map) { take(MenuChoice.map) },
                    this, top = 10f,
                ))
            }
            Screen.result -> {
                val r = result
                panel.addView(Look.words(this, getString(R.string.the_neighborhood_is_lit), 28f, bold = true))
                if (r != null) {
                    panel.addView(Look.spaced(
                        PawsView(this, r.kittens, 30f).apply {
                            layoutParams = LinearLayout.LayoutParams(WRAP_CONTENT, WRAP_CONTENT).apply {
                                gravity = Gravity.CENTER_HORIZONTAL
                            }
                        }, this, top = 10f,
                    ))
                    val numbers = LinearLayout(this).apply {
                        orientation = LinearLayout.HORIZONTAL
                        gravity = Gravity.CENTER
                    }
                    fun number(value: String, name: Int) {
                        val cell = LinearLayout(this@MainActivity).apply {
                            orientation = LinearLayout.VERTICAL
                            gravity = Gravity.CENTER_HORIZONTAL
                            setPadding(Look.dp(this@MainActivity, 14f), 0, Look.dp(this@MainActivity, 14f), 0)
                        }
                        cell.addView(Look.words(this@MainActivity, value, 22f, bold = true))
                        cell.addView(Look.words(this@MainActivity, getString(name), 13f))
                        numbers.addView(cell)
                    }
                    number("${r.lanterns}/${r.lanternsInAll}", R.string.lanterns)
                    number("${r.poms}", R.string.pomegranates)
                    number(Result.clock(r.time), if (r.newRecord) R.string.new_record else R.string.time)
                    panel.addView(Look.spaced(numbers, this, top = 10f))
                    if (r.golden) {
                        panel.addView(Look.spaced(
                            Look.words(this, "★ " + getString(R.string.golden_pomegranate), 17f, bold = true)
                                .apply { setTextColor(Look.lamp) },
                            this, top = 8f,
                        ))
                    }
                }
                panel.addView(Look.spaced(
                    Look.button(this, getString(R.string.to_the_next_place), big = true,
                        picked = pickedChoice() == MenuChoice.onward) { take(MenuChoice.onward) },
                    this, top = 16f,
                ))
                panel.addView(Look.spaced(
                    Look.button(this, getString(R.string.once_more),
                        picked = pickedChoice() == MenuChoice.again) { take(MenuChoice.again) },
                    this, top = 10f,
                ))
            }
            else -> return
        }
        val scroll = android.widget.ScrollView(this).apply {
            isFillViewport = true
            setPadding(Look.dp(this@MainActivity, 16f), Look.dp(this@MainActivity, 12f),
                Look.dp(this@MainActivity, 16f), Look.dp(this@MainActivity, 12f))
            addView(
                panel,
                FrameLayout.LayoutParams(
                    minOf(Look.dp(this@MainActivity, 460f),
                        resources.displayMetrics.widthPixels - Look.dp(this@MainActivity, 32f)),
                    WRAP_CONTENT, Gravity.CENTER,
                ),
            )
        }
        menuOverlay.addView(scroll, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
    }

    /** What a button, a key and a controller all end in, as Game.take has it. */
    private fun take(choice: MenuChoice) {
        when (choice) {
            MenuChoice.resume -> resume()
            MenuChoice.again -> loadCourse(course)
            MenuChoice.map -> toMap()
            MenuChoice.onward -> {
                chosen = Places.next(save)
                toMap()
            }
            MenuChoice.stick, MenuChoice.swipe, MenuChoice.tilt -> {
                Menus.steeringOf(choice)?.let { applySteering(it, keep = true) }
                refreshMenus()
                if (screen == Screen.map) buildMap()
            }
        }
    }

    /** Without touch: along the pins on the map, along the buttons in a menu, as Game.go has it. */
    private fun go(way: Device.Go) {
        val step = if (way == Device.Go.back) -1 else 1
        when {
            screen == Screen.map && (way == Device.Go.back || way == Device.Go.on) ->
                choose(Places.step(chosen, step))
            screen == Screen.map && way == Device.Go.choose ->
                if (Places.ready(chosen)) loadCourse(chosen)
            screen == Screen.map && way == Device.Go.leave -> finish()
            screen == Screen.paused && way == Device.Go.leave -> resume()
            (screen == Screen.out || screen == Screen.result) && way == Device.Go.leave -> toMap()
            (way == Device.Go.back || way == Device.Go.on) && Menus.choices(screen, tilt.isThere).isNotEmpty() -> {
                val choices = Menus.choices(screen, tilt.isThere)
                picked = (picked + step + choices.size) % choices.size
                refreshMenus()
            }
            way == Device.Go.choose ->
                Menus.choices(screen, tilt.isThere).getOrNull(picked)?.let { take(it) }
            else -> Unit
        }
    }

    private fun applySteering(way: Save.Steering, keep: Boolean) {
        save.steering = way
        pad.steering = way
        run?.steering = way
        input.device.strokes = way == Save.Steering.swipe
        input.device.refresh()
        if (way == Save.Steering.tilt && screen == Screen.playing) tilt.start() else tilt.stop()
        if (keep) keepSave()
    }

    private fun keepSave() {
        try {
            save.store(saveFile)
        } catch (e: Exception) {
            Log.w("JerusalemCat", "Save: $e")
        }
    }

    // MARK: a run

    /**
     * The course is read, the first time the materials too, and when the
     * real place is chosen its place as well, away from the main thread.
     * A place is 20 to 35 MB squeezed and 62 to 105 MB open, so it is read
     * only when it is asked for, and only one is kept: asking for another
     * real place lets the last one go before the next is read, so the
     * phone never holds two. Restarting the same place reads nothing.
     */
    private fun loadCourse(number: Int) {
        course = number
        chosen = number
        // Between runs is the only time the level may change.
        val level = quality.betweenRuns()
        picture?.applyQuality(level, quality.lowStep)
        run = null
        result = null
        wasPhase = Run.Phase.Running
        hands.letGo()
        show(Screen.loading)
        loadingView.progress = 0.1
        val ticket = ++loads
        val first = picture == null
        val mode = realShown
        if (mode && placeCourse != number) {
            // Another place: let the last one go first (above).
            place = null
            things = null
            placeCourse = -1
        }
        val wantPlace = mode && place == null
        val wantCat = mode && !catMade
        val wantOthers = mode && !othersMade
        val wantMaterials = mode && !materialsMade
        val wantThings = mode && things == null
        thread {
            val done = runCatching {
                fun material(name: String) = assets.open("materials/$name.filamat").use { input ->
                    val bytes = input.readBytes()
                    ByteBuffer.allocateDirect(bytes.size).apply { put(bytes); flip() }
                }
                val plain = if (first) material("plain") else null
                val grey = if (first) material("grey") else null
                progress(ticket, 0.3)
                val loadedCourse = Course(
                    assets.open("courses/$number.json").bufferedReader().use { it.readText() },
                )
                // The footpaths the people walk (plan 3.4); a course without
                // them simply has nobody out.
                val walks = runCatching {
                    assets.open("courses/${number}walks.json").bufferedReader().use { it.readText() }
                }.getOrNull()
                progress(ticket, 0.45)
                // Squeezed with bare deflate, as the places are in ios/Data.
                val loadedPlace = if (wantPlace) {
                    Pack.open(assets.open("places/$number.mesh").use { it.readBytes() }, squeezed = true)
                } else null
                progress(ticket, 0.7)
                Loaded(
                    plain = plain,
                    grey = grey,
                    course = loadedCourse,
                    place = loadedPlace,
                    fur = if (wantCat) material("fur") else null,
                    cape = if (wantCat) material("cape") else null,
                    shade = if (wantCat) material("shade") else null,
                    body = if (wantCat) CatBody.open(assets.open("cat.body").use { it.readBytes() }) else null,
                    materials = if (wantMaterials) COURSE_MATERIALS.associateWith { material(it) } else null,
                    things = if (wantThings) {
                        Pack.open(assets.open("places/$number.things").use { it.readBytes() }, squeezed = true)
                    } else null,
                    walks = walks,
                    // The dove, flocks and people (plan 3.4), the same shapes
                    // on every course, read once. A build made with
                    // -Pothers=false carries none of them (plan step 5) and
                    // the real place simply has nobody else in it.
                    others = if (wantOthers) runCatching {
                        Triple(
                            Pack.open(assets.open("places/birds.things").use { it.readBytes() }, squeezed = true),
                            Pack.open(assets.open("places/pigeons.things").use { it.readBytes() }, squeezed = true),
                            Pack.open(assets.open("places/people.things").use { it.readBytes() }, squeezed = true),
                        )
                    }.getOrNull() else null,
                )
            }
            runOnUiThread {
                if (isDestroyed || ticket != loads) return@runOnUiThread
                done.onSuccess { loaded ->
                    if (loaded.place != null) place = loaded.place
                    if (loaded.things != null) things = loaded.things
                    if (mode) placeCourse = number
                    val picture = picture ?: Picture(surface, loaded.plain!!, loaded.grey!!).also { picture = it }
                    if (loaded.body != null) {
                        picture.makeCat(loaded.fur!!, loaded.cape!!, loaded.shade!!, loaded.body, furLayers)
                        catMade = true
                    }
                    if (loaded.materials != null) {
                        picture.makeMaterials(
                            assets, loaded.materials,
                            sheet = Places.sheet(number), map = Places.map(number),
                        )
                        materialsMade = true
                    }
                    if (loaded.others != null) {
                        val (dove, pigeons, people) = loaded.others
                        picture.makeOthers(dove, pigeons, people)
                        othersMade = true
                    }
                    // This place's own sheet and map, and the last place's let go.
                    if (mode) picture.dress(assets, Places.sheet(number), Places.map(number))
                    picture.applyQuality(level, quality.lowStep)
                    val newRun = Run(
                        loaded.course, picture.aspect, save.steering,
                        number = number, walks = loaded.walks, people = level.people,
                    )
                    newRun.othersActive = mode
                    picture.show(newRun, if (mode) place else null, if (mode) things else null)
                    picture.setRealCat(mode)
                    run = newRun
                    hands.takePress()
                    loadingView.progress = 1.0
                    show(Screen.playing)
                    if (save.steering == Save.Steering.tilt) tilt.start()
                    feel.begin() // the song and the wind, now that the scene is on the screen
                }.onFailure { fail(it) }
            }
        }
    }

    private class Loaded(
        val plain: ByteBuffer?, val grey: ByteBuffer?, val course: Course, val place: Pack?,
        val fur: ByteBuffer?, val cape: ByteBuffer?, val shade: ByteBuffer?, val body: CatBody?,
        val things: Pack?, val materials: Map<String, ByteBuffer>?,
        val walks: String?, val others: Triple<Pack, Pack, Pack>?,
    )

    override fun onResume() {
        super.onResume()
        last = 0
        lastDrawn = 0
        pace.restart()
        if (::feel.isInitialized) feel.resume()
        if (::save.isInitialized && save.steering == Save.Steering.tilt && screen == Screen.playing) tilt.start()
        if (screen == Screen.map) mapFramesOwed = maxOf(mapFramesOwed, 3)
        Choreographer.getInstance().postFrameCallback(this)
    }

    override fun onPause() {
        Choreographer.getInstance().removeFrameCallback(this)
        pad.letGo()
        if (::input.isInitialized) input.letGo()
        if (::tilt.isInitialized) tilt.stop()
        if (::feel.isInitialized) feel.pause()
        if (screen == Screen.playing) {
            // Leaving pauses, as on the iPhone; the menu is there on return.
            show(Screen.paused)
            buildMenu()
        }
        if (::save.isInitialized) keepSave()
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
        if (::feel.isInitialized) feel.release()
        picture?.close()
        picture = null
        super.onDestroy()
    }

    override fun onKeyDown(keyCode: Int, event: KeyEvent): Boolean {
        // Volume up: boxes, or the real place with the real cat. In a run
        // the run starts again either way; on the map it only chooses.
        // Volume down, while the real cat shows, walks the fur trial's
        // layer counts (plan 3.2).
        if (keyCode == KeyEvent.KEYCODE_VOLUME_UP || keyCode == KeyEvent.KEYCODE_VOLUME_DOWN) {
            if (event.repeatCount == 0) when (keyCode) {
                KeyEvent.KEYCODE_VOLUME_UP -> {
                    realPlace = !realPlace
                    if (screen == Screen.playing || screen == Screen.paused ||
                        screen == Screen.out || screen == Screen.result
                    ) loadCourse(course)
                }
                else -> if (realShown) {
                    furLayers = when (furLayers) { 6 -> 8; 8 -> 10; 10 -> 12; else -> 6 }
                    picture?.setCatLayers(furLayers)
                } else return super.onKeyDown(keyCode, event)
            }
            return true
        }
        return (::input.isInitialized && input.key(event)) || super.onKeyDown(keyCode, event)
    }

    override fun onKeyUp(keyCode: Int, event: KeyEvent): Boolean =
        (::input.isInitialized && input.key(event)) || super.onKeyUp(keyCode, event)

    override fun onGenericMotionEvent(event: MotionEvent): Boolean =
        (::input.isInitialized && input.motion(event)) || super.onGenericMotionEvent(event)

    override fun doFrame(nanos: Long) {
        Choreographer.getInstance().postFrameCallback(this)
        val dt = if (last == 0L) 0.0 else (nanos - last) / 1e9
        last = nanos
        when (screen) {
            Screen.map -> {
                val camera = camera ?: return
                camera.aspect = aspect()
                camera.update(dt.coerceIn(0.0, 0.1).toFloat(), held = mapHeld)
                if (camera.moving || mapHeld || mapFramesOwed > 0) {
                    if (picture?.drawCity(camera, nanos) == true && mapFramesOwed > 0) mapFramesOwed--
                    placePins()
                }
            }
            Screen.playing, Screen.out, Screen.result -> {
                val run = run ?: return
                if (screen == Screen.playing) {
                    val lean = if (save.steering == Save.Steering.tilt) tilt.aside() else null
                    run.update(dt.coerceIn(0.0, 0.1), hands, lean)
                    hear(run)
                    if (run.phase != wasPhase) {
                        wasPhase = run.phase
                        when (run.phase) {
                            Run.Phase.Home -> {
                                val (first, best) = save.home(course, run.score)
                                result = Result.of(run.score, first, best)
                                keepSave()
                                feel.arrive(run.catAt)
                                pad.letGo()
                                show(Screen.result)
                                buildMenu()
                            }
                            Run.Phase.Out -> {
                                feel.sad()
                                pad.letGo()
                                show(Screen.out)
                                buildMenu()
                            }
                            Run.Phase.Running -> Unit
                        }
                    }
                    learnStick()
                } else {
                    // The still picture behind the menu keeps its cat:
                    // ended time passes, nothing is steered or heard.
                    run.update(dt.coerceIn(0.0, 0.1), hands, null)
                }
                if (picture!!.draw(run, nanos)) {
                    pace.drawn(nanos) // the frame meter, as it was
                    // Only the real place measures the level: the boxes are light
                    // on any phone and would climb it to High before it is earned.
                    if (realShown && lastDrawn != 0L) quality.drawn((nanos - lastDrawn) / 1e6)
                    lastDrawn = nanos
                }
                if (screen == Screen.playing) {
                    val line = words(run)
                    if (line != words.text.toString()) words.text = line
                }
            }
            else -> Unit // loading, paused, failed: nothing moves
        }
    }

    private fun hear(run: Run) {
        feel.earAt = run.catAt
        val eye = run.camera.position
        val target = run.camera.target
        feel.earForward = D3(target.x - eye.x, target.y - eye.y, target.z - eye.z)
        for (e in run.heardEvents) feel.hear(e)
        for (n in run.heardNews) feel.hear(n)
        run.heardEvents.clear()
        run.heardNews.clear()
        for ((at, soft) in run.kittenCalls) feel.mew(at, soft)
        run.kittenCalls.clear()
        run.flockFright?.let { feel.flutter(it) }
    }

    /**
     * The one explanation, at the start only: which thumb leads. It goes when
     * the stick is first pushed, and never comes back. The other ways of
     * steering explain nothing on the screen.
     */
    private fun learnStick() {
        if (Onboarding.learned(save.steering, save.taught, hands.stick.length())) {
            save.taught.add(Save.Steering.stick)
            keepSave()
        }
    }

    private fun words(run: Run): String {
        val line = getString(R.string.status, run.score.poms, run.score.hearts, pace.rate, pace.slowest) +
            "\n" + getString(if (realShown) R.string.mode_real else R.string.mode_boxes) +
            " · " + getString(
                when (quality.level) {
                    Quality.Low -> R.string.quality_low
                    Quality.Middle -> R.string.quality_middle
                    Quality.High -> R.string.quality_high
                },
            ) + if (realShown) " · fur $furLayers" else ""
        val under = if (Onboarding.shows(save.steering, save.taught, run.phase == Run.Phase.Running))
            getString(R.string.the_right_thumb_leads_the_left_thumb_jumps) else null
        return if (under == null) line else line + "\n" + under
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
        // Every material the four real places and their things name,
        // measured from the pack heads (the same set on 1, 7, 5 and 2),
        // and glow for the lanterns and kits no pack holds a shape for.
        val COURSE_MATERIALS = listOf(
            "plain", "prop", "wall", "ashlar", "ground", "plaster", "roof", "wood",
            "tiles", "facade", "metal", "glass", "bark", "leaf", "cloth", "sign", "hill",
            "glow",
            // The others of plan 3.4: the dove's feathers, the pigeons'
            // plumage, and the people.
            "feather", "plume", "person",
        )
    }
}
