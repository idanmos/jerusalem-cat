package com.jerusalemcat.play

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.sqrt
import kotlin.random.Random

/**
 * What a body needs to know of a cat to be drawn, as Mover in Play/Walker.swift.
 * All of it is measured as if the cat had its real size; [size] says how much larger it is shown.
 * Walker itself is not ported yet (the course has Runner), so its two numbers the pose reads
 * and its State and Event live here until it is; the names are the Swift's.
 */
object Walker {
    const val run: Float = 4.8f   // a real cat at a run, metres a second
    const val step: Float = 0.24f // the tallest step it takes in its stride

    enum class State { ground, air, climb }
    sealed class Event {
        object Jump : Event()
        class Land(val v: Float) : Event()
        object Climb : Event()
        object Top : Event()
        object Glide : Event()
    }
}

interface Mover {
    val position: V3
    val velocity: V3
    val yaw: Float
    val state: Walker.State
    val events: List<Walker.Event>
    val gliding: Boolean get() = false
    val crouch: Float? get() = null // seconds until the legs push off
    val sits: Boolean get() = false // sits at once, without waiting
    val swing: Float get() = 0f     // leans to a side, as in a basket
    val haste: Float get() = 1f     // a gallop begins at a lower speed when this is more than 1
    val size: Float get() = 1f
    fun floor(p: V2, below: Float): Float

    val speed: Float get() = length(V2(velocity.x, velocity.z))
}

/**
 * The cat's bones. The shapes of the gaits, the tail and the ears come from the web game (cat.js); new here are the paws:
 * they are set down on the real ground and stay there until the step is over.
 *
 * Ported whole from ios/JerusalemCat/Play/CatPose.swift, same names and numbers. The one
 * addition is [random], so a test can fix the luck the Swift takes from the system.
 *
 * Agent: Pixel (Muse by Meta)
 */
class CatPose(val kitten: Boolean = false, private val random: Random = Random.Default) {

    /** What the cat does besides walking. */
    class Act {
        var scratch = false
        var nap = false
        var glad = false
        var wash = false
        var loaf = false
        var stretch = false
        var paw: Float = 0f
    }

    private class Leg(
        val bones: IntArray, // from the body down
        val paw: V3,         // the sole, from the last bone
        val front: Boolean,
        val left: Boolean,
        val walk: Float,     // when in the round it steps, 0 to 1
        val gallop: Float,
    ) {
        var planted: V3? = null // where it stands now
        var down = false
        var give: Float = 0f    // how firmly it holds that place
    }

    private val legs = arrayOf(
        Leg(intArrayOf(5, 6, 7), V3(0f, -0.5f, -0.24f), front = true, left = true, walk = 0.25f, gallop = 0f),
        Leg(intArrayOf(8, 9, 10), V3(0f, -0.5f, -0.24f), front = true, left = false, walk = 0.75f, gallop = 0.1f),
        Leg(intArrayOf(11, 12, 13, 14), V3(0f, -0.2f, -0.2f), front = false, left = true, walk = 0f, gallop = 0.48f),
        Leg(intArrayOf(15, 16, 17, 18), V3(0f, -0.2f, -0.2f), front = false, left = false, walk = 0.5f, gallop = 0.57f),
    )

    /** For each bone, from the resting body to the moving one, in decimetres. */
    var skin: Array<Mat4> = Array(28) { Mat4() }
        private set

    /** From there to the world, in metres: it carries the decimetre. */
    var body: Mat4 = Mat4()
        private set

    /** Paws that came down in this picture, in the world. */
    val steps: MutableList<V3> = mutableListOf()

    /** 1 is an open eye. */
    var lid: Float = 1f
        private set

    private var time: Float = 0f
    private var round: Float = 0f
    private var still: Float = 0f
    private var walk: Float = 0f
    private var run: Float = 0f
    private var gallop: Float = 0f
    private var air: Float = 0f
    private var climb: Float = 0f
    private var sit: Float = 0f
    private var wash: Float = 0f
    private var washed: Float = 0f
    private var loaf: Float = 0f
    private var stretch: Float = 0f
    private var fly: Float = 0f
    private var nap: Float = 0f
    private var rear: Float = 0f
    private var paw: Float = 0f
    private var glad: Float = 0f
    private var cape: Float = 0f
    private var blink: Float = 2f
    private var side: Float = 0f
    private var bank: Float = 0f
    private var pitch: Float = 0f
    private var slope: Float = 0f
    private var nod: Float = 0f
    private var call: Float = 0f
    private var ground: Float? = null
    private var squash: Float = 0f
    private var squashing: Float = 0f
    private var dip: Float = 0f
    private var dipping: Float = 0f
    private var heat: Float = 0f
    private var breath: Float = 0f
    private var look = V2.zero
    private var glance = V2.zero
    private var glanceIn: Float = 1f
    private var lastYaw: Float? = null
    private val tail = Array(6) { V2.zero }
    private val sway = Array(6) { V2.zero }
    private var ears = V2.zero
    private var listen = V2.zero
    private var listenIn: Float = 1f

    val sitting: Boolean get() = sit > 0.9f
    val trail: Float get() = tail[2].y // how far the tail swings aside
    var capeOpen: Float = 0f           // the loose end of the kerchief goes into the cape (Cape)

    fun meow() { call = 1.4f }

    /** [gaze] is what the cat looks at. */
    fun update(dt: Float, cat: Mover, act: Act = Act(), gaze: V3? = null) {
        time += dt
        steps.clear()
        val speed = if (cat.state == Walker.State.climb) 0f else cat.speed
        val flying = cat.state == Walker.State.air
        val up = cat.state == Walker.State.climb
        val busy = act.scratch || act.nap || act.paw > 0f
        still = if (cat.sits) 9f else if (speed < 0.1f && cat.state == Walker.State.ground && !busy) still + dt else 0f
        for (e in cat.events) if (e is Walker.Event.Land) {
            squashing -= min(1.4f, e.v * 0.2f)
            dipping -= min(1.7f, e.v * 0.24f)
            for (i in 1 until 6) sway[i] = V2(sway[i].x - (2f + i * 0.7f), sway[i].y)
        }

        fun toward(x: Float, to: Float, rate: Float): Float = x + (to - x) * ease(rate, dt)
        val haste = speed * cat.haste
        walk = toward(walk, clamp(speed / 0.6f), 12f)
        run = toward(run, clamp(haste / Walker.run), 10f)
        gallop = toward(gallop, clamp((haste - 1.7f) / 1.8f), 7f)
        air = toward(air, if (flying) 1f else 0f, if (flying) 16f else 20f)
        climb = toward(climb, if (up || act.scratch) 1f else 0f, if (act.scratch) 7f else 14f)
        sit = toward(sit, if (still > 3.5f && !act.loaf && !act.stretch) 1f else 0f, if (still > 8.9f) 6f else if (still > 3.5f) 3f else 7f)
        wash = toward(wash, if (act.wash) 1f else 0f, if (act.wash) 4f else 9f)
        loaf = toward(loaf, if (act.loaf) 1f else 0f, if (act.loaf) 2.6f else 9f)
        stretch = toward(stretch, if (act.stretch) 1f else 0f, if (act.stretch) 3.2f else 9f)
        washed = if (act.wash) washed + dt else 0f
        fly = toward(fly, if (flying && cat.gliding) 1f else 0f, if (flying) 6f else 14f)
        nap = toward(nap, if (act.nap) 1f else 0f, 2.6f)
        rear = toward(rear, if (act.scratch) 1f else 0f, 7f)
        paw = toward(paw, act.paw, 18f)
        glad = toward(glad, if (act.glad) 1f - clamp(run * 1.6f) else 0f, 3f)
        heat = toward(heat, run, if (run > heat) 0.25f else 0.12f)
        breath += dt * (1.7f + run * 4f + heat * 7f)
        squashing += (-squash * 210f - squashing * 17f) * dt
        squash = clamp(squash + squashing * dt, -0.3f, 0.3f)
        // the legs give: they bend before a jump, and take up the landing
        dipping += ((if (cat.crouch == null) 0f else -0.075f) - dip) * 420f * dt - dipping * 26f * dt
        dip = if (flying) dip * (1f - ease(20f, dt)) else clamp(dip + dipping * dt, -0.1f, 0.012f)
        if (flying) dipping = 0f
        val turned = lastYaw?.let { turn(it, cat.yaw) / max(dt, 0.004f) } ?: 0f
        lastYaw = cat.yaw

        // One round of the four legs. A paw is on the ground for `down` of it, and in that time the body passes over it by `reach`: so nothing slides.
        val down = lerp(lerp(0.62f, 0.46f, clamp((haste - 0.8f) / 1.6f)), 0.3f, gallop)
        val reach = lerp(0.27f, 0.42f, clamp(speed / 3.5f)) * (if (kitten) 0.52f else 1f)
        round += dt * (if (speed > 0.05f) max(0.6f, down * speed / reach) else 0f)
        val m = (1f - air) * (1f - climb) * (1f - sit)
        val swing = (walk * (1f - gallop) * 0.62f + gallop * 0.95f) * m
        val fold = gallop * m
        fun phase(start: Float): Float { // pi/2 to 3pi/2 is the time on the ground
            val t = (round + start) % 1f
            return if (t < down) (PI / 2).toFloat() + PI.toFloat() * t / down
            else (PI * 1.5).toFloat() + PI.toFloat() * (t - down) / (1f - down)
        }
        val beat = phase(0f)
        // it washes: licks the paw a few times, then wipes it over ear and cheek, and again
        val turnOf = washed % 3.4f
        val wipe = wash * smooth(1.7f, 2f, turnOf) * (1f - smooth(3.1f, 3.4f, turnOf))
        val lick = (wash - wipe) * sin(washed * 13f)
        val rub = wipe * sin((turnOf - 2f) * 8.5f)

        val local = Array(28) { Mat4() }
        fun bend(bone: Int, x: Float, y: Float = 0f, z: Float = 0f) { local[bone] = Mat4.turnX(x, y, z) }

        // back: a gallop folds and stretches it, a turn bends it to the side
        val arch = sin(beat) * 0.2f * fold
        val rise = if (flying) clamp(cat.velocity.y / 4.5f, -1f, 1f) else 0f
        val crown = 1f - abs(rise)
        // a jump: the hind legs push off long, at the top everything is gathered under the body, then the front paws reach for the ground
        fun flight(off: Float, top: Float, down: Float): Float = max(0f, rise) * off + crown * top + max(0f, -rise) * down
        pitch = toward(
            pitch,
            when {
                up -> 1.32f
                act.stretch -> -0.62f
                act.loaf -> 0.16f
                act.scratch -> 1.12f
                flying -> lerp(flight(lerp(0.6f, 0.4f, run), 0.08f, -0.42f), 0.1f + 0.05f * sin(time * 1.7f), fly)
                else -> slope
            },
            9f,
        )
        side = toward(side, clamp(turned * 0.075f, -0.42f, 0.42f) * (1f - sit), 7f)
        side = toward(side, 1.35f, 9f * nap)
        val sitUp = sit * 0.7f
        bend(0, pitch + sitUp - arch * 0.55f - 0.05f * sit, -side * 0.45f, sin(beat) * 0.035f * walk * (1f - gallop))
        bend(1, arch + sit * 0.1f + stretch * 0.26f + air * lerp(flight(0.12f, -0.2f, 0.1f), 0.08f, fly), side * 0.55f)
        bend(2, arch * 0.75f - sit * 0.17f + stretch * 0.1f - air * 0.06f, side * 0.6f, -sin(beat) * 0.03f * walk * (1f - gallop))
        val chest = 1f + (0.012f + 0.018f * heat * (1f - run)) * sin(breath)
        local[2] = local[2] * Mat4.scale(V3(chest, chest, 1f))

        // legs
        for (leg in legs) {
            val q = phase(lerp(leg.walk, leg.gallop, gallop))
            val c = sin(q)
            val lift = max(0f, cos(q))
            val out: Float = if (leg.left) 1f else -1f
            val pull = sin(time * 13f + (if (leg.left == leg.front) 0f else PI.toFloat()))
            val b = leg.bones
            if (leg.front) {
                val fl = lift * (walk * 0.75f * (1f - gallop) + gallop * 1.45f) * m
                var u: Float = c * swing * 1.02f + 0.06f * m - fl * 0.12f
                var f: Float = -fl * 0.95f + max(0f, -c) * 0.1f * swing
                var p: Float = fl * -0.7f + c * 0.18f * swing
                // gliding, it flies like a hero: one paw stretched ahead, the other held to the chest
                val heroU: Float = if (leg.left) 0.2f else 1.5f
                val heroF: Float = if (leg.left) -1.6f else -0.4f
                val heroP: Float = if (leg.left) -0.9f else -0.3f
                u += air * lerp(flight(0.85f, 1.05f, 0.95f), heroU, fly)
                f += air * lerp(flight(-1.0f, -1.45f, -0.2f), heroF, fly)
                p += air * lerp(flight(-0.5f, -0.6f, 0.3f), heroP, fly)
                u = lerp(u, 1.5f + 0.62f * pull, climb) - sit * 0.6f
                f = lerp(f, -0.35f - 0.5f * max(0f, -pull), climb) + sit * 0.06f
                p = lerp(p, 0.35f, climb) - sit * 0.06f
                p -= if (up) 0f else pitch * 0.25f
                u = lerp(u, 1.25f, nap); f = lerp(f, -2.1f, nap); p = lerp(p, 1.1f, nap)
                if (leg.left) { u = lerp(u, 1.35f, paw); f = lerp(f, -0.5f, paw); p = lerp(p, 0.5f, paw) }
                var aside: Float = 0f
                if (leg.left) { // the paw at the mouth, then over the ear
                    val high = wipe * 0.3f + rub * 0.22f
                    u = lerp(u, 1.02f + high + lick * 0.04f, wash)
                    f = lerp(f, 1.35f + high * 0.3f, wash)
                    p = lerp(p, -0.9f, wash)
                    aside = wash * -0.2f
                }
                u = lerp(u, 1.3f, stretch); f = lerp(f, 0.06f, stretch); p = lerp(p, 0.1f, stretch)
                u = lerp(u, -0.85f, loaf); f = lerp(f, 1.95f, loaf); p = lerp(p, 0.15f, loaf)
                bend(b[0], u, 0f, out * (0.02f + air * 0.05f) + aside); bend(b[1], f); bend(b[2], p)
            } else {
                val fl = lift * (walk * 0.55f * (1f - gallop) + gallop * 1.15f) * m
                var u: Float = c * swing * 0.98f - 0.02f * m + fl * 0.5f
                var f: Float = -fl * 0.85f + c * 0.1f * swing
                var p: Float = fl * 0.75f - c * 0.15f * swing
                u += air * lerp(flight(-0.95f, 0.55f, 0.75f), if (leg.left) -1.15f else -1.3f, fly)
                f += air * lerp(flight(0.45f, -1.35f, -0.75f), 0.3f, fly)
                p += air * lerp(flight(-0.6f, 1.05f, 0.6f), -0.45f, fly)
                u = lerp(u, 0.35f + 0.5f * pull, climb) + sit * 0.42f
                f = lerp(f, -0.5f - 0.25f * pull, climb) - sit * 1.62f
                p = lerp(p, 0.35f, climb) + sit * 1.72f
                var t: Float = -sit * 1.12f - 0.35f * max(0f, -c) * swing + 0.2f * lift * swing
                u = lerp(lerp(u, -0.62f, rear), 1.3f, nap)
                f = lerp(lerp(f, -0.62f, rear), -2.05f, nap)
                p = lerp(lerp(p, 0.5f, rear), 1.95f, nap)
                t = lerp(lerp(t, -0.35f, rear), -1.2f, nap)
                u = lerp(u, 0.5f, stretch); f = lerp(f, 0f, stretch); p = lerp(p, 0f, stretch); t = lerp(t, 0f, stretch)
                u = lerp(u, 1.05f, loaf); f = lerp(f, -2.1f, loaf); p = lerp(p, 1.9f, loaf); t = lerp(t, -0.9f, loaf)
                bend(b[0], u, -out * sit * 0.22f, out * (sit * 0.13f + air * 0.05f)); bend(b[1], f); bend(b[2], p); bend(b[3], t)
            }
        }

        // head: steady while the body works, looks where it goes, and around when there is time
        bank = toward(bank, clamp(turned * 0.05f, -0.35f, 0.35f) * run, 8f)
        glanceIn -= dt
        if (glanceIn < 0f) {
            glanceIn = 0.8f + random.nextFloat() * (3f - 0.8f)
            glance = V2(-0.9f + random.nextFloat() * 1.8f, -0.15f + random.nextFloat() * 0.5f)
        }
        var idle = (1f - clamp(speed * 2f)) * (1f - wash) * (1f - stretch * 0.7f)
        var goal = glance
        if (gaze != null && nap < 0.1f && wash < 0.1f) { // towards what it has found, as far as a neck turns
            val d = gaze - cat.position
            val far = max(0.2f, length(V2(d.x, d.z)))
            goal = V2(
                clamp(turn(cat.yaw, atan2(-d.x, -d.z)), -1.1f, 1.1f),
                clamp(atan2(d.y - 0.1f, far), -0.4f, 0.6f),
            )
            idle = 1f - 0.5f * run
        }
        call = max(0f, call - dt)
        nod = toward(nod, if (flying) (if (rise < 0f) rise * 0.42f else rise * 0.16f) else 0f, 7f)
        look = V2(
            toward(look.x, clamp(goal.x * idle + clamp(turned * 0.06f, -0.5f, 0.5f), -1.1f, 1.1f), 5f),
            toward(look.y, goal.y * idle + nod, 6f),
        )
        val lean = pitch * (1f - climb * 0.45f) + sitUp
        val open = smooth(0f, 0.25f, call) * 0.35f
        bend(3, -lean * 0.42f - arch * 0.9f + look.y * 0.4f - run * 0.12f * m + sit * 0.12f + open - nap * 0.75f - wash * 0.35f + stretch * 0.3f, look.x * 0.45f + nap * 0.5f + wash * 0.12f)
        bend(4, -lean * 0.4f - arch * 0.55f + look.y * 0.6f + run * 0.14f * m - sit * 0.02f + open * 0.85f - nap * 0.25f - wash * 0.5f + lick * 0.07f - rub * 0.12f, look.x * 0.6f + nap * 0.45f + wash * 0.15f, -bank * 0.4f + wipe * 0.3f + rub * 0.12f)
        listenIn -= dt
        if (listenIn < 0f) {
            listenIn = 0.5f + random.nextFloat() * (2.3f - 0.5f)
            listen = if (random.nextBoolean()) V2(-0.55f + random.nextFloat() * 1.1f, listen.y)
            else V2(listen.x, -0.55f + random.nextFloat() * 1.1f)
        }
        ears += (listen * (1f - run * 0.7f) * (1f - air) - ears) * ease(13f, dt)
        val flat = 0.28f * run + 0.35f * air
        bend(25, -flat, -0.1f * flat + ears.x, -0.12f * flat)
        bend(26, -flat, 0.1f * flat + ears.y, 0.12f * flat)

        // tail: each joint follows the one before it, with weight and wind
        var before = clamp(-turned * 0.075f, -0.5f, 0.5f)
        val wind = sin(time * 2.3f) * 0.06f + sin(time * 5.1f) * 0.03f
        for (i in 0 until 6) {
            val k = i.toFloat()
            val stand = standing[i]
            val fast = running[i]
            val soar = lerp(flyingTail[i] - rise * 0.16f, gliding[i] + sin(time * 3.4f - k * 0.8f) * 0.06f, fly)
            val sat = seated[i]
            val slow = sin(time * 1.5f + k * 0.75f) * 0.13f * (1f - run * 0.55f)
            val quick = sin(beat * 0.5f - k * 0.6f) * 0.1f * run
            val y = slow + quick + before + wind * 0.4f
            val wave = sin(beat - k * 0.55f) * 0.11f * fold
            var x = lerp(stand * (0.65f + 0.12f * sin(time * 0.8f)), fast + wave, run)
            x = lerp(lerp(lerp(x, soar, air), sat, sit * 0.9f), 0.15f, climb)
            x = lerp(lerp(x, happy[i], glad * (1f - air) * (1f - sit)), asleep[i], nap)
            x = lerp(lerp(x, lying[i], loaf), standing[i] - 0.1f, stretch)
            val stiff = V2(14f - k * 0.9f, 13f - k * 1.1f)
            val damp = V2(0.5f, 0.42f)
            val pull = V2((x - tail[i].x) * stiff.x * stiff.x, (y - tail[i].y) * stiff.y * stiff.y)
            val drag = V2(damp.x * stiff.x * sway[i].x * 2f, damp.y * stiff.y * sway[i].y * 2f)
            sway[i] += (pull - drag) * dt
            tail[i] = clampVec(tail[i] + sway[i] * dt, V2(-1.4f, -0.9f), V2(1.1f, 0.9f))
            before = tail[i].y * 0.55f
            bend(19 + i, tail[i].x, tail[i].y + sit * 0.45f + loaf * (if (i > 1) 0.4f else 0.1f))
        }

        // the kerchief on its back, which opens in the air. A blink now and then
        cape = toward(cape, -(clamp(speed / 5f) * 0.42f + air * (if (cat.velocity.y < 0f) 0.75f else 0.12f)), 8f)
        bend(27, cape + sit * 0.5f + loaf * 0.35f + sin(time * 13f) * 0.08f * run + sin(time * 2.6f) * 0.03f, 0f, sin(time * 9f) * 0.06f * run)
        if (capeOpen > 0f) {
            val s = max(0.01f, 1f - capeOpen * 1.6f)
            local[27] = local[27] * Mat4.scale(V3(s, s, s))
        }
        blink -= dt
        if (blink < 0f) blink = 1.6f + random.nextFloat() * (5.6f - 1.6f)
        lid = min(1f - 0.85f * nap - 0.45f * loaf - 0.6f * wash, if (blink < 0.1f) 0.12f else 1f)
        if (kitten) { // a large head on a small body
            local[4] = local[4] * Mat4.scale(V3(1.3f, 1.3f, 1.3f))
            for (i in 25..26) local[i] = local[i] * Mat4.scale(V3(0.88f, 0.88f, 0.88f))
            for (i in 19..24) {
                val s = if (i == 19) 0.8f else 0.97f
                local[i] = local[i] * Mat4.scale(V3(s, s, s))
            }
        }

        // from the joints to the world
        val world = Array(28) { Mat4() }
        for (i in 0 until 28) {
            val p = parents[i]
            val hang = rest[i] - (if (p < 0) V3.zero else rest[p])
            val own = Mat4.move(hang) * local[i]
            world[i] = if (p < 0) own else world[p] * own
        }
        val s = if (kitten) V3(decimetre * 0.52f, decimetre * 0.5f, decimetre * 0.46f) else V3(decimetre, decimetre, decimetre)
        val frame = Mat4.turnAt(
            Quat.axisAngle(cat.yaw, V3(0f, 1f, 0f)) * Quat.axisAngle(bank + 0.3f * nap + cat.swing, V3(0f, 0f, 1f)),
            cat.position,
        ) * Mat4.scale(V3(s.x, s.y * (1f + squash * 0.8f), s.z))
        val soles = legs.map { frame.point(world[it.bones.last()].point(it.paw)) }

        // the lowest paw touches the ground
        val lowest = soles.minOf { it.y } - cat.position.y
        val want = if (flying || up) 0f else lerp(-lowest, -1.5f * s.y, loaf) + fold * max(0f, sin(beat + 1.1f)) * 0.02f
        val height = lerp(ground ?: want, want, ease(if (flying || up) 12f else 26f, dt))
        ground = height
        val lie = height - nap * 0.62f * s.y /* it lies down, on a cushion of 7 cm */ + dip * (if (kitten) 0.5f else 1f)
        body = Mat4.move(if (up) V3(sin(cat.yaw) * 0.02f, height, cos(cat.yaw) * 0.02f) else V3(0f, lie, 0f)) * frame

        // paws: set down on what is there, a step or a slope, and held
        val footing = cat.state == Walker.State.ground && sit < 0.4f && loaf < 0.05f && stretch < 0.05f && nap < 0.05f && rear < 0.05f && paw < 0.02f
        val back = body.inverse()
        var ahead: Float = 0f
        var behind: Float = 0f
        for (i in legs.indices) {
            val leg = legs[i]
            val sole = soles[i] + V3(0f, lie, 0f)
            val flatPaw = V2(sole.x, sole.z)
            val q = phase(lerp(leg.walk, leg.gallop, gallop))
            val standingPaw = speed < 0.12f || cos(q) < -0.05f
            val floor = cat.floor(flatPaw, cat.position.y + Walker.step)
            val level = if (abs(floor - cat.position.y) < 0.3f) floor else cat.position.y
            if (leg.front) ahead += level / 2f else behind += level / 2f
            val hold = footing && standingPaw
            if (hold && !leg.down) {
                if (speed > 0.2f) steps.add(V3(sole.x, level, sole.z))
                leg.planted = V3(sole.x, level, sole.z)
            }
            leg.down = hold
            leg.give += ((if (hold) 1f else 0f) - leg.give) * ease(if (hold) 30f else 16f, dt)
            val planted = leg.planted
            if (planted != null && length(V2(planted.x - flatPaw.x, planted.z - flatPaw.y)) > 0.13f) {
                // too far to hold: it gives way
                leg.planted = if (hold) V3(lerp(planted.x, sole.x, 0.35f), level, lerp(planted.z, sole.z, 0.35f)) else null
            }
            var goal = sole
            leg.planted?.let { goal = mix(sole, it, V3(leg.give, leg.give, leg.give)) }
            val laid = max(stretch, if (leg.front) loaf else 0f) // lying and stretching, the paws are laid on the ground
            if (laid > 0.05f) goal = V3(goal.x, lerp(goal.y, level, laid), goal.z)
            if (footing) goal = V3(goal.x, max(goal.y, level), goal.z) // and a lifted paw does not pass through a step
            val shift = back.point(goal) - back.point(sole)
            if (length(shift) > 1e-4f) reach(world, leg.bones, shift)
        }
        val tilt = if (footing) clamp(atan2(ahead - behind, 0.19f), -0.5f, 0.5f) else 0f
        slope += (tilt - slope) * ease(8f, dt)

        for (i in 0 until 28) skin[i] = world[i] * Mat4.move(-rest[i])
        if (cat.size != 1f) {
            body = Mat4.scale(V3(cat.size, cat.size, cat.size)) * body
            for (i in steps.indices) steps[i] = steps[i] * cat.size
        }
    }

    companion object {
        const val decimetre: Float = 0.1f // life size: the model is measured in decimetres
        val names = listOf(
            "hips", "spine", "chest", "neck", "head", "fl1L", "fl2L", "fl3L", "fl1R", "fl2R", "fl3R",
            "hl1L", "hl2L", "hl3L", "hl4L", "hl1R", "hl2R", "hl3R", "hl4R",
            "t0", "t1", "t2", "t3", "t4", "t5", "earL", "earR", "cape",
        )
        private val parents = intArrayOf(-1, 0, 1, 2, 3, 2, 5, 6, 2, 8, 9, 0, 11, 12, 13, 0, 15, 16, 17, 0, 19, 20, 21, 22, 23, 4, 4, 2)
        private val bodyRest = listOf(V3(0f, 2.2f, 1f), V3(0f, 2.2f, 0.2f), V3(0f, 2.2f, -0.6f), V3(0f, 2.3f, -1.25f), V3(0f, 2.85f, -1.8f))
        private val ends = listOf(V3(0.25f, 3.22f, -1.95f), V3(-0.25f, 3.22f, -1.95f), V3(0f, 2.62f, -1.2f))
        private val tailRest = List(6) { V3(0f, 2.3f, 1.55f + it * 0.44f) }
        private fun front(k: Float) = listOf(V3(k * 0.32f, 2f, -0.85f), V3(k * 0.33f, 1.34f, -0.6f), V3(k * 0.31f, 0.5f, -0.78f))
        private fun hind(k: Float) = listOf(V3(k * 0.3f, 1.95f, 1f), V3(k * 0.36f, 1.3f, 0.64f), V3(k * 0.33f, 0.75f, 1.36f), V3(k * 0.33f, 0.2f, 1.18f))
        private val rest: List<V3> = bodyRest + front(1f) + front(-1f) + hind(1f) + hind(-1f) + tailRest + ends

        // the tail, joint by joint. `flying` in the Swift is flyingTail here, so it is not
        // mistaken for the state of the same name in update.
        private val standing = floatArrayOf(-0.62f, 0.12f, 0.26f, 0.3f, 0.28f, 0.24f)
        private val running = floatArrayOf(0.12f, 0.02f, 0.04f, 0.05f, 0.06f, 0.06f)
        private val flyingTail = floatArrayOf(-0.2f, 0.1f, 0.12f, 0.1f, 0.08f, 0.06f)
        private val seated = floatArrayOf(-0.75f, 0.18f, 0.1f, 0.05f, 0f, 0f)
        private val gliding = floatArrayOf(-0.1f, 0.03f, 0.05f, 0.05f, 0.04f, 0.03f)
        private val happy = floatArrayOf(-1.15f, -0.16f, -0.08f, 0.06f, 0.26f, 0.42f)
        private val asleep = floatArrayOf(0.42f, 0.05f, -0.05f, -0.1f, -0.1f, -0.1f)
        private val lying = floatArrayOf(0.62f, -0.05f, -0.32f, -0.02f, 0.16f, 0.14f)

        /** Moves the lower end of a leg by [shift]: the first two bones turn like an arm that reaches, the rest goes along. */
        private fun reach(world: Array<Mat4>, bones: IntArray, shift: V3) {
            val a = world[bones[0]].place
            val b = world[bones[1]].place
            val c = world[bones[2]].place
            val upper = length(b - a)
            val lower = length(c - b)
            val way = c + shift - a
            val far = clamp(length(way), abs(upper - lower) * 1.05f + 0.02f, (upper + lower) * 0.998f)
            val line = normalize(way)
            val along = (upper * upper - lower * lower + far * far) / (2f * far)
            val out = sqrt(max(0f, upper * upper - along * along))
            var elbow = b - a - line * dot(b - a, line)
            elbow = if (length(elbow) > 1e-4f) normalize(elbow) else normalize(cross(V3(1f, 0f, 0f), line))
            val knee = a + line * along + elbow * out
            val end = a + line * far
            fun swing(m: Mat4, from: V3, to: V3, at: V3): Mat4 =
                Mat4(Quat.fromTo(normalize(from), normalize(to)) ).let { turn ->
                    // the turn alone, then the rest of the bone's own turn and size, standing at `at`
                    (turn * m.withoutPlace()).withPlace(at)
                }
            world[bones[0]] = swing(world[bones[0]], b - a, knee - a, a)
            world[bones[1]] = swing(world[bones[1]], c - b, end - knee, knee)
            for (i in 2 until bones.size) {
                val bone = bones[i]
                world[bone] = world[bone].withPlace(world[bone].place + end - c)
            }
        }
    }
}
