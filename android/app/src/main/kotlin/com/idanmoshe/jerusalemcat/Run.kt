package com.idanmoshe.jerusalemcat

import com.jerusalemcat.play.Course
import com.jerusalemcat.play.CourseCat
import com.jerusalemcat.play.D3
import com.jerusalemcat.play.Hands
import com.jerusalemcat.play.Pilot
import com.jerusalemcat.play.Plat
import com.jerusalemcat.play.Rope
import com.jerusalemcat.play.Runner
import com.jerusalemcat.play.Save
import com.jerusalemcat.play.Score
import com.jerusalemcat.play.hypot3
import kotlin.math.hypot
import kotlin.math.min

/** Where something is seen. */
data class Place(val p: D3, val yaw: Double) {
    /** Between here and there. What was put somewhere else at once is not drawn on its way. */
    fun toward(b: Place, k: Double): Place {
        if (hypot3(b.p.x - p.x, b.p.y - p.y, b.p.z - p.z) > 1.0) return b
        return Place(p + (b.p - p) * k, Runner.turn(yaw, b.yaw, k))
    }
}

/** One run of a course: sixty steps a second at any rate of the screen, which shows the moment between the last two. */
class Run(val course: Course, aspect: Double, var steering: Save.Steering = Save.Steering.stick) {
    enum class Phase { Running, Out, Home }

    val score = Score(course)
    val moving: List<Plat> = course.plats.filter { it.train != null }
    var phase = Phase.Running; private set
    var ended = 0.0; private set

    /** What the drawing needs of the cat beyond where it is seen: the plat
     *  it stands on (an awning dips under it), the rope it rides (its
     *  basket swings with it), and the last trampoline it bounced on, with
     *  a count so the same one bouncing twice is seen twice. Read only:
     *  the rules do not answer to the drawing. */
    val onPlat: Plat? get() = cat.on
    val onRope: Rope? get() = if (cat.state == Runner.State.line) cat.rope else null
    var bouncePlat: Plat? = null; private set
    var bounces = 0; private set
    private val cat = Runner(course)
    val runner: Runner get() = cat
    /** How far the drawn cat lags the rules, so a sudden step of theirs is seen as a glide. */
    var slack: D3 = D3.zero; private set
    private val shownEvents = mutableListOf<Runner.Event>()
    fun takeEvents(): List<Runner.Event> = shownEvents.toList().also { shownEvents.clear() }
    private val pilot = Pilot(cat)
    private val thumb = Thumb()
    val camera = CourseCamera(cat, pilot, aspect)
    private var left = 0.0
    private var before = places()
    private var now = before

    /** The cat first, and then each of [moving]. */
    var seen = now; private set

    /**
     * What happened since the last picture, for sound and vibration (Feel).
     * The activity takes them and clears them; the rules do not wait for it.
     */
    val heardEvents = mutableListOf<Runner.Event>()
    val heardNews = mutableListOf<Score.News>()

    /** Where the cat is and how it goes, for the ear. */
    val catAt: D3 get() = cat.p
    val catFace: Double get() = cat.face
    val catSpeed: Double get() = hypot(cat.v.x, cat.v.z)
    val catOnGround: Boolean get() = cat.state == Runner.State.ground

    private fun places() = listOf(Place(cat.p, cat.face)) + moving.map { Place(D3(it.x, it.y, it.z), it.yaw) }

    /**
     * [leanAside] is how far the phone leans to a side, -1 to 1, when tilt
     * steers; null when there is no sensor, and then the stick leads, as in
     * Run.swift. With keys or a controller in hand the stick leads too.
     */
    fun update(dt: Double, hands: Hands, leanAside: Float? = null) {
        if (phase != Phase.Running) { ended += dt; return }
        left = min(left + dt, 4 * STEP) // a phone that cannot follow slows the game down
        while (left >= STEP && phase == Phase.Running) {
            left -= STEP
            step(hands, leanAside)
            before = now
            now = places()
        }
        val k = left / STEP
        seen = before.zip(now) { a, b -> a.toward(b, k) }
        camera.update(dt, cat, pilot, seen[0].p)
    }

    private fun way(hands: Hands, leanAside: Float?): Save.Steering =
        if (steering == Save.Steering.tilt && (leanAside == null || hands.byDevice)) Save.Steering.stick else steering

    private fun step(hands: Hands, leanAside: Float?) {
        var push: Pilot.Push? = null
        var brake = false
        when (way(hands, leanAside)) {
            Save.Steering.stick -> push = thumb.push(hands.stick, STEP)
            Save.Steering.tilt -> push = Pilot.Push(side = (leanAside ?: 0f).toDouble(), ahead = 1.0, place = true)
            Save.Steering.swipe -> {
                for (d in hands.takeStrokes()) if (d.y == 0f) pilot.step(d.x.toDouble())
                brake = hands.down && cat.state == Runner.State.ground
            }
        }
        val press = hands.takePress()
        val wish = pilot.steer(STEP, brake = brake, push = push)
        wish.jump = hands.jumping || press
        wish.press = press
        wish.dive = steering == Save.Steering.swipe && hands.down && cat.state == Runner.State.air
        val fast = if (cat.state == Runner.State.ground) hypot(cat.v.x, cat.v.z) else 0.0
        val at = cat.p
        val speed = hypot3(cat.v.x, cat.v.y, cat.v.z)
        cat.step(STEP, wish)
        slack = CourseCat.ease(slack, at, cat, speed, STEP)
        shownEvents += cat.events
        score.step(STEP, cat, wish, fast)
        for (e in cat.events) when (e) {
            is Runner.Event.Set -> pilot.restart()
            is Runner.Event.Land -> camera.land(e.v)
            is Runner.Event.Glide -> camera.glide(pilot.lane)
            is Runner.Event.Bounce -> { bouncePlat = e.plat; bounces++ }
            else -> {}
        }
        heardEvents.addAll(cat.events)
        heardNews.addAll(score.news)
        cat.events.clear()
        score.news.clear()
        if (score.lost) phase = Phase.Out else if (score.home != null) phase = Phase.Home
    }

    companion object { const val STEP = 1.0 / 60.0 }
}
