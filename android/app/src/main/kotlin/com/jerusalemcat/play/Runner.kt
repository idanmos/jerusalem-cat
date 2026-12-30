package com.jerusalemcat.play

import kotlin.math.exp
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.sqrt

class Runner(val course: Course) {
    data class Wish(
        var x: Double = 0.0, var z: Double = 0.0, var speed: Double = 1.0, var pace: Double = 1.0,
        var ahead: Pair<Double, Double>? = null,
        var jump: Boolean = false, var press: Boolean = false, var dive: Boolean = false,
        var auto: Boolean = true, var hand: Boolean = false
    )

    sealed class Event(val name: String) {
        class Jump(val n: Int) : Event("jump")
        class Land(val v: Double, val plat: Plat) : Event("land")
        object Glide : Event("glide")
        object Soar : Event("soar")
        class Bounce(val plat: Plat) : Event("bounce")
        class Stone(val plat: Plat) : Event("stone")
        class Line(val rope: Rope) : Event("line")
        class Fling(val rope: Rope) : Event("fling")
        object Ring : Event("ring")
        object Boost : Event("boost")
        object Wind : Event("wind")
        class Clink(val v: Double) : Event("clink")
        class TrainEvent(val train: Train) : Event("train")
        class Splash(val y: Double) : Event("splash")
        object Fall : Event("fall")
        object Lift : Event("lift")
        object Set : Event("set")
    }

    enum class State { ground, air, line, carry }

    companion object {
        const val hang = 2.35
        private val earth = Plat(Plat.Kind.real, 0.0, 0.0, 0.0, 1e6, 1e6, -99.0)
        fun sign(v: Double): Double = if (v > 0.0) 1.0 else if (v < 0.0) -1.0 else 0.0
        fun turn(a: Double, b: Double, k: Double): Double {
            var d = (b - a) % (2.0 * PI)
            if (d > PI) d -= 2.0 * PI else if (d < -PI) d += 2.0 * PI
            return a + d * min(1.0, k)
        }
    }

    private val run = 8.5; private val leap = 7.6; private val rise = 13.0; private val cut = 18.0; private val drop = 17.0; private val body = 0.34; private val early = 0.25

    var p: D3; var v = D3.zero; var face: Double; var state = State.air
    var on: Plat? = null; var rope: Rope? = null
    var s = 0.0; var off = 0.0; var time = 0.0; var falls = 0; var boost = 0.0; var gliding = false; var climbing = false
    var gather = 0.0; var ground = 0.0
    var ladder: Plat? = null; var blocked: Plat? = null
    val events = mutableListOf<Event>()

    private var safe: D3; private var home: Triple<Plat, Double, Double>? = null; private var from = D3.zero; private var carried = 0.0
    private var coyote = 0.0; private var buffer = 0.0; private var soar = false; private var glide = 0.0; private var cool = 0.0; private var wind: Pair<Double, Double>? = null
    private var segment = 0; private var far = -1.0; private var held = 0.0; private var low = 0.0; private var lost = 0.0
    private var up: Plat? = null; private var spring: Plat? = null; private var over: Plat? = null; private var lastStone: Plat? = null
    private var small = false; private var leapt = false; private var pressed = false; private var wasGliding = false
    private var rest = 0.0; private var combo = 0; private var ropeAt = 0.0; private var ropeSpeed = 0.0; private var slack = D3.zero

    init {
        val q = course.plats[0]
        p = D3(q.x + q.s * 4.0, q.y, q.z + q.c * 4.0)
        face = q.yaw; safe = p; ground = q.y
    }

    val car: Plat? get() = if (state == State.ground) on?.car else null
    private val flat: Double get() = hypot(v.x, v.z)

    fun step(dt: Double, wish: Wish) {
        val q = car
        rail(dt, q)
        move(dt, wish)
        val n = car
        if (q?.train !== n?.train) {
            listOf(q to 1.0, n to -1.0).forEach { (c, k) ->
                val t = c?.train
                if (c != null && t != null) { val u = t.speed * k; v = D3(v.x - c.s * u, v.y, v.z - c.c * u) }
            }
            val t = n?.train
            if (t != null && !t.met) { t.met = true; events.add(Event.TrainEvent(t)) }
        }
        val t = n?.train
        wind = if (n != null && t != null) (-n.s * t.speed) to (-n.c * t.speed) else if (state != State.air) null else wind
    }

    private fun rail(dt: Double, q: Plat?) {
        home?.let { safe = spot(it.first, it.second, it.third) }
        for (t in course.trains) {
            val rides = q?.train === t
            val r = t.step(dt, if (rides) p else null, if (rides) q else null)
            if (rides && r != null) p = r
        }
    }

    private fun spot(q: Plat, x: Double, z: Double): D3 { val w = q.world(x, z); return D3(w.first, q.top(x, z), w.second) }

    private fun move(dt: Double, wish: Wish) {
        time += dt; cool = max(0.0, cool - dt); boost = max(0.0, boost - dt)

        val press = wish.press || wish.jump && !pressed
        pressed = wish.jump
        buffer = if (press) early else max(0.0, buffer - dt)
        if (state == State.carry) { carry(dt); track(); return }
        if (state == State.line) { gather = 0.0; ride(dt, wish); track(); return }

        var m = hypot(wish.x, wish.z)
        val wx = if (m > 0.0) wish.x / m else 0.0; val wz = if (m > 0.0) wish.z / m else 0.0
        val q = clamp((m - 0.1) / 0.86); m = q * (0.35 + 0.65 * q)
        gather = clamp(gather + if (m > 0.9 && flat > run * 0.8) dt / 1.1 * (if (state == State.air) 0.0 else 1.0) else -dt * 2.5)
        val top = (if (boost > 0.0) 13.2 else run + gather * 1.6) * m * wish.pace * wish.speed * (if (small) 0.6 else 1.0)
        val isGround = state == State.ground

        val pull = when {
            wish.hand -> if (isGround) (if (m > 0.0) 17.0 else 18.0) else (if (m > 0.0) 20.0 else 3.0)
            wish.auto && m > 0.0 -> if (isGround) 75.0 else 48.0
            else -> if (isGround) (if (m > 0.0) 42.0 else 36.0) else (if (m > 0.0) 21.0 else 4.0)
        }
        var tx = wx * top; var tz = wz * top
        if (!isGround) wind?.let { tx += it.first; tz += it.second }
        val onPlat = on
        if (isGround && onPlat != null && onPlat.kind == Plat.Kind.slide) { tx = -onPlat.s * 12.5 + wx * 3.0; tz = -onPlat.c * 12.5 + wz * 3.0 }
        val dx = tx - v.x; val dz = tz - v.z; val dl = hypot(dx, dz); val a = min(1.0, pull * dt / (if (dl == 0.0) 1.0 else dl))
        v = D3(v.x + dx * a, v.y, v.z + dz * a)
        val speed = flat
        if (wish.auto && m > 0.0 && v.x * wx + v.z * wz < speed * 0.6) face = turn(face, atan2(-wx, -wz), (9.0 * dt))
        else if (speed > 0.6) { val h = wish.ahead ?: (0.0 to 0.0); face = turn(face, atan2(-v.x - h.first * 7.0, -v.z - h.second * 7.0), ((if (isGround) 10.0 else 6.0) * dt)) }

        jump(dt, press, isGround)
        if (state != State.air || wish.dive) soar = false
        climbing = false; ladder = null; blocked = null

        if (state == State.air) {
            gliding = false
            if ((wish.jump && buffer == 0.0 || soar) && v.y < -1.2 && glide > 0.0) {
                if (!wasGliding) events.add(Event.Glide)
                gliding = true; glide -= dt; v = D3(v.x, lerp(v.y, -1.6, min(1.0, dt * 7.0)), v.z)
            } else {
                v = D3(v.x, v.y - (if (v.y > 0.0) (if (wish.jump) rise else cut) else drop) * dt, v.z)
            }
            if (wish.dive) v = D3(v.x, min(v.y, -15.0), v.z)
            wasGliding = gliding; v = D3(v.x, max(v.y, -24.0), v.z)
            assist(dt, m)
        } else { gliding = false }

        val oldY = p.y
        p += v * dt
        keep(dt)
        collide(oldY, dt, wish, m, wx, wz)
        zones(dt)
        val wet = course.water(p.x, p.z)
        if ((wet != null && p.y < wet - 0.05) || p.y < floor()) {
            events.add(if (wet != null) Event.Splash(wet) else Event.Fall)
            falls += 1; lifted(); gliding = false
        }
        track()
    }

    private fun jump(dt: Double, press: Boolean, isGround: Boolean) {
        coyote = if (isGround) 0.13 else max(0.0, coyote - dt)
        if (isGround) { rest += dt; up = null; small = false; leapt = false; spring = if (on?.kind == Plat.Kind.tramp) on else null }
        val combos = doubleArrayOf(1.0, 1.0, 1.02, 1.07)
        when {
            buffer > 0.0 && ladder != null -> { up = ladder; leapt = true; buffer = 0.0; events.add(Event.Jump(1)) }
            buffer > 0.0 && coyote > 0.0 && spring != null -> { val q = spring!!; spring = null; v = D3(v.x, 12.2, v.z); leave(); events.add(Event.Bounce(q)) }
            buffer > 0.0 && blocked != null -> { val q = blocked!!; v = D3(v.x, sqrt(2.0 * rise * (q.y - p.y + 0.3)), v.z); small = true; leave(); events.add(Event.Jump(1)) }
            buffer > 0.0 && coyote > 0.0 -> {
                over = if (hurdle()) on else null
                combo = if (rest < 0.24 && flat > 4.0) (combo % 3) + 1 else 1
                v = D3(v.x, leap * combos[combo], v.z); rest = 0.0; leave(); events.add(Event.Jump(combo))
            }
            press && state == State.air && !landing() -> { soar = true; events.add(Event.Soar) }
        }
    }

    private fun leave() { leapt = true; buffer = 0.0; coyote = 0.0; state = State.air; on = null; glide = course.glide }

    private fun landing(): Boolean {
        if (v.y > -1.0) return false
        var t = early / 6.0
        while (t < early + 0.001) {
            val low = p.y + v.y * t - (if (gliding) 0.0 else drop * t * t / 2.0)
            val x = p.x + v.x * t; val z = p.z + v.z * t
            for (q in course.plats) {
                val (lx, lz) = q.local(x, z)
                if (abs(lx) > q.halfX || abs(lz) > q.halfZ) continue
                val y = q.top(lx, lz)
                if (y < p.y + 0.3 && low < y) return true
            }
            t += early / 6.0
        }
        return false
    }

    private fun hurdle(): Boolean {
        val l = if (flat == 0.0) 1.0 else flat
        return course.plats.any { q ->
            val x = q.x - p.x; val z = q.z - p.z; val f = (x * v.x + z * v.z) / l
            q.kind == Plat.Kind.crate && q.train == null && abs(q.y - p.y - 0.8) < 0.6 && f > 0.0 && f < q.halfZ + 5.5 && abs(x * v.z - z * v.x) / l < q.halfX + 0.3
        }
    }

    private fun keep(dt: Double) {
        val ahead = course.outside(p.x + v.x * 0.12, p.z + v.z * 0.12) ?: return
        fun brake(o: Triple<Double, Double, Double>, k: Double) {
            val n = v.x * o.second + v.z * o.third
            if (n > 0.0) v = D3(v.x - o.second * n * k, v.y, v.z - o.third * n * k)
        }
        brake(ahead, min(1.0, dt * 14.0))
        course.outside(p.x, p.z)?.let { o ->
            val k = min(o.first, max(0.06, o.first * min(1.0, dt * 20.0)))
            p = D3(p.x - o.second * k, p.y, p.z - o.third * k)
            brake(o, 1.0)
        }
    }

    private fun floor(): Double = minOf(course.way[max(0, segment - 1)].p.y, course.way[min(course.way.size - 1, segment + 2)].p.y, safe.y) - 7.0
    private fun lifted() { state = State.carry; carried = 0.0; from = p }

    private fun carry(dt: Double) {
        for (l in course.ropes) { l.at = 0.0; l.swing = 0.0; l.swingSpeed = 0.0 }
        carried += dt / 0.7
        val t = clamp(carried); val e = t * t * (3.0 - 2.0 * t)
        p = D3(lerp(from.x, safe.x, e), lerp(from.y, safe.y, e) + sin(t * PI) * 2.4, lerp(from.z, safe.z, e))
        if (t >= 1.0) { state = State.air; v = D3.zero; p = safe; events.add(Event.Set) }
    }

    private fun climbs(q: Plat): Double = if (q.kind == Plat.Kind.steps) max(0.0, q.slope * (v.x * q.s + v.z * q.c)) else 0.0

    private fun collide(oldY: Double, dt: Double, wish: Wish, m: Double, wx: Double, wz: Double) {
        var best: Plat? = null; var by = -1e9
        val was = state
        for (q in course.plats) {
            if (abs(p.x - q.x) > 12.0 + q.halfZ || abs(p.z - q.z) > 12.0 + q.halfZ) continue
            var (lx, lz) = q.local(p.x, p.z)
            if (abs(lx) < q.halfX + 0.18 && abs(lz) < q.halfZ + 0.18) {
                val t = q.top(lx, clamp(lz, -q.halfZ, q.halfZ))
                if (t < -1e8) continue
                val step = if (q.kind == Plat.Kind.dome) 0.9 else if (was == State.ground) 0.5 else 0.25
                if (p.y <= t + (if (was == State.ground && v.y <= 0.0) 0.3 else 0.0) && max(oldY, p.y) >= t - step && v.y <= 0.01 + (if (q.kind == Plat.Kind.dome && was == State.ground) 1.0 else 0.0) + climbs(q)) {
                    if (t > by) { by = t; best = q }
                    continue
                }
            }
            if (q.thin || q.kind == Plat.Kind.dome || q.kind == Plat.Kind.deck) continue
            val t = q.top(lx, clamp(lz, -q.halfZ, q.halfZ)) - q.dip
            if (p.y > t - 0.12 || p.y + 0.6 < q.bottom) continue
            val hx = q.halfX + body; val hz = q.halfZ + body
            if (abs(lx) >= hx || abs(lz) >= hz) continue
            var nx = 0.0; var nz = 0.0
            if (hx - abs(lx) < hz - abs(lz)) { nx = sign(lx); lx = nx * hx } else { nz = sign(lz); lz = nz * hz }
            val w = q.world(lx, lz); p = D3(w.first, p.y, w.second)
            val ax = nx * q.c + nz * q.s; val az = -nx * q.s + nz * q.c; val into = -(wx * ax + wz * az) * m; val vn = v.x * ax + v.z * az
            if (vn < 0.0) v = D3(v.x - vn * ax, v.y, v.z - vn * az)
            if (into <= 0.3) continue
            val need = t - p.y
            when {
                q.climb && nz > 0.0 && up === q -> {
                    climbing = true; v = D3(v.x * 0.5, if (need < 0.7) 6.5 else 5.6, v.z * 0.5); state = State.air; on = null; glide = 0.0
                    face = turn(face, atan2(ax, az), (16.0 * dt))
                }
                need < 0.3 -> { p = D3(p.x, t + 0.01, p.z); v = D3(v.x, max(v.y, 0.0), v.z) }
                leapt && need < 1.0 -> { val wv = sqrt(2.0 * drop * (need + 0.25)); if (v.y < wv) v = D3(v.x, wv * 0.92, v.z); state = State.air; on = null }
                was == State.ground -> { if (q.climb && nz > 0.0) ladder = q; if (q.climb && nz > 0.0 || need < 2.0 || on?.kind == Plat.Kind.tramp) blocked = q }
            }
        }
        val goal = course.goal
        val stop = goal.stop
        if (stop != null && p.y > goal.y - 1.0) {
            val (lx, lz) = goal.local(p.x, p.z)
            if (abs(lx) < goal.halfX + 1.0 && lz < stop && lz > -goal.halfZ - 1.0) {
                p = D3(p.x + (stop - lz) * goal.s, p.y, p.z + (stop - lz) * goal.c)
                val vn = v.x * goal.s + v.z * goal.c
                if (vn < 0.0) v = D3(v.x - vn * goal.s, v.y, v.z - vn * goal.c)
            }
        }
        for (q in course.plats) {
            if (!q.guarded) continue
            val (lx, lz) = q.local(p.x, p.z); val e = q.halfX - 0.12; val y = q.top(lx, lz)
            if (abs(lz) < q.halfZ && abs(lx) > e && abs(lx) < q.halfX + 0.7 && p.y > y - 0.2 && p.y < y + 0.8) {
                val d = clamp(lx, -e, e) - lx
                p = D3(p.x + d * q.c, p.y, p.z - d * q.s)
                val vn = v.x * q.c - v.z * q.s
                if (vn * d < 0.0) v = D3(v.x - vn * q.c, v.y, v.z + vn * q.s)
            }
        }
        if (best == null && v.y <= 0.0) {
            for (r in course.roofs) {
                if (p.y > r.y + 0.02 || max(oldY, p.y) < r.y - 0.3 || hypot(p.x - r.outline.middle.x, p.z - r.outline.middle.y) > r.outline.radius || r.y < by || !Course.inside(r.outline.corners, p.x, p.z)) continue
                by = r.y; best = r.plat
            }
        }
        if (best == null && v.y <= 0.0 && (course.open || course.street) && course.water(p.x, p.z) == null) {
            val y = course.height(p.x, p.z)
            if (p.y <= y + (if (was == State.ground) 0.35 else 0.02)) { by = y; best = earth }
        }
        if (best == null && (if (was == State.air) v.y < -1.0 else on?.kind == Plat.Kind.tramp && v.y <= 0.0)) {
            for (q in course.plats) {
                if (q.kind == Plat.Kind.tramp && p.y < q.y + 0.02 && p.y > q.y - 0.6) {
                    val (lx, lz) = q.local(p.x, p.z)
                    if (abs(lx) < q.halfX + 0.6 && abs(lz) < q.halfZ + 0.6) { best = q; by = q.y }
                }
            }
        }
        if (wish.auto && astray(dt, m)) return
        lost = if (on?.kind == Plat.Kind.real) lost + dt else if (best != null && best.kind != Plat.Kind.real) 0.0 else lost
        if (lost > (if (course.street) 3.0 else 1.6)) { lost = 0.0; events.add(Event.Lift); lifted(); return }
        if (best != null && v.y <= 1.0 + climbs(best)) stand(best, by, was, wish)
        else if (state == State.ground) { state = State.air; on = null; glide = course.glide }
    }

    private fun stand(q: Plat, y: Double, was: State, wish: Wish) {
        if (was == State.air && v.y < -3.0) events.add(Event.Land(-v.y, q))
        p = D3(p.x, y, p.z); ground = y; v = D3(v.x, 0.0, v.z); state = State.ground; on = q; glide = course.glide
        if (q.kind == Plat.Kind.stone && lastStone !== q) { lastStone = q; events.add(Event.Stone(q)) }
        if (q.kind != Plat.Kind.stone) lastStone = null
        if (q.kind == Plat.Kind.roof || q.kind == Plat.Kind.stone) {
            val (lx, lz) = q.local(p.x, p.z); val k = min(1.1, q.halfX * 0.6)
            val w = q.world(clamp(lx, -q.halfX + k, q.halfX - k), clamp(lz + (if (wish.auto) 3.2 else 0.0), -q.halfZ + k, q.halfZ - k))
            home = null; safe = D3(w.first, q.y, w.second)
        }
        if (q.kind == Plat.Kind.car) home = Triple(q, 0.0, clamp(q.local(p.x, p.z).second, -q.halfZ + 1.0, q.halfZ - 1.0))
    }

    private fun astray(dt: Double, m: Double): Boolean {
        val under = on?.kind == Plat.Kind.real && home == null && (p.y < along(s).y - 1.0 || off > 4.5)
        if (s > far + 0.4 || climbing || blocked != null || m < 0.1 || car != null || on?.side == true || course.zones.any { it.inside }) { far = s; held = 0.0 } else { held += dt }
        low = if (under) low + dt else 0.0
        if (low < 0.2 && held < 1.8) return false
        low = 0.0; held = 0.0; safe = onward() ?: safe
        events.add(Event.Lift); lifted()
        return true
    }

    private fun onward(): D3? {
        fun firm(q: D3): Boolean = course.plats.any { o ->
            if (o.kind == Plat.Kind.crate || o.kind == Plat.Kind.dome || o.side) return@any false
            val (lx, lz) = o.local(q.x, q.z)
            abs(lx) < o.halfX && abs(lz) < o.halfZ && abs(o.y + o.slope * lz - q.y) < 0.6
        }
        var t = s + 1.0
        while (t < min(s + 40.0, course.long)) { val a = along(t); if (firm(a) && firm(along(t + 3.0))) return a; t += 1.0 }
        return null
    }

    private fun assist(dt: Double, m: Double) {
        if (v.y > 3.0 || climbing) return
        val speed = flat
        if (speed < 3.0) return
        val fx = v.x / speed; val fz = v.z / speed; val g = if (gliding) 0.0 else drop
        var bd = if (over != null) 3.8 else 1.5; var bx = 0.0; var bz = 0.0
        for (q in course.plats) {
            if (q.kind == Plat.Kind.dome || q.kind == Plat.Kind.crate || p.y < q.y - 0.1 || hypot(p.x - q.x, p.z - q.z) > q.halfX + q.halfZ + 9.0) continue
            val h = p.y - q.y; val t = if (g > 0.0) (v.y + sqrt(max(0.0, v.y * v.y + 2.0 * g * h))) / g else min(1.2, h / 1.7); val w = (q.train?.speed ?: 0.0) * t
            val (lx, lz) = q.local(p.x + v.x * t + q.s * w, p.z + v.z * t + q.c * w); val e = if (q === over) 1.2 else 0.35
            val ox = lx - clamp(lx, -q.halfX + 0.35, q.halfX - 0.35); val oz = lz - clamp(lz, -q.halfZ + e, q.halfZ - e); val d = hypot(ox, oz) + (if (e > 1.0 && oz != 0.0) 0.9 else 0.0)
            if (d < 0.01) return
            if (d < bd) {
                val ax = -(ox * q.c + oz * q.s); val az = -(-ox * q.s + oz * q.c)
                if (q === over || ax * v.x + az * v.z > -0.5 * d * speed || m < 0.1) { bd = d; val k = 1.0 / max(t, 0.18); bx = ax * k; bz = az * k }
            }
        }
        val k = clamp(bx * fx + bz * fz, -2.5, if (over != null) 4.0 else 3.0) * min(1.0, dt * 9.0)
        v = D3(v.x + fx * k, v.y, v.z + fz * k)
    }

    private fun ride(dt: Double, wish: Wish) {
        val l = rope ?: return
        val fx = (l.b.x - l.a.x) / l.length; val fz = (l.b.z - l.a.z) / l.length; val lean = clamp(-wish.x * fz + wish.z * fx, -1.0, 1.0)
        ropeSpeed = lerp(ropeSpeed, 11.5, dt * 1.3); ropeAt = min(1.0, ropeAt + ropeSpeed * dt / l.length); l.at = ropeAt; l.wait = 0.7
        l.swingSpeed += (lean * 9.5 - l.swing * 13.0 - l.swingSpeed * 2.1) * dt; l.swing = clamp(l.swing + l.swingSpeed * dt, -0.85, 0.85)
        l.bobSpeed += (-l.bob * 150.0 - l.bobSpeed * 9.0) * dt; l.bob += l.bobSpeed * dt
        val q = l.point(ropeAt); val aside = sin(l.swing) * hang
        slack *= exp(-dt * 6.0)
        p = D3(q.x - fz * aside + slack.x, q.y + l.bob + hang * (1.0 - cos(l.swing)) + slack.y, q.z + fx * aside + slack.z)
        face = turn(face, atan2(-fx, -fz), (12.0 * dt))
        val hop = buffer > 0.0; leapt = hop
        if (hop || ropeAt >= 1.0) {
            val w = l.swingSpeed * hang * 0.35; val g = if (hop) 8.0 else 6.6
            buffer = 0.0; state = State.air; on = null; cool = 0.6
            v = D3(fx * g - fz * w * 0.6, if (hop) leap else 2.2, fz * g + fx * w * 0.6)
            glide = course.glide; l.bobSpeed = 2.0
            events.add(if (hop) Event.Jump(1) else Event.Fling(l))
        }
    }

    private fun zones(dt: Double) {
        for (l in course.ropes) {
            if (state != State.line || rope !== l) { l.bobSpeed += (-l.bob * 150.0 - l.bobSpeed * 9.0) * dt; l.bob += l.bobSpeed * dt }
            l.wait -= dt
            if (l.wait < 0.0) l.at = max(0.0, l.at - dt * (if (state == State.carry) 60.0 else 12.0) / l.length)
            l.swingSpeed += (-l.swing * 13.0 - l.swingSpeed * 1.6) * dt; l.swing += l.swingSpeed * dt
            if (cool > 0.0) continue
            val ax = l.b.x - l.a.x; val az = l.b.z - l.a.z; val d = p - l.point(l.at); val al = (d.x * ax + d.z * az) / l.length
            if (l.at < 0.8 && abs(al) < 1.15 && abs(d.x * az - d.z * ax) / l.length < 2.6 && d.y < 3.4 && d.y > -1.6 && (al > -0.75 || state == State.air) && v.x * ax + v.z * az > -1.0) {
                state = State.line; on = null; rope = l; ropeAt = l.at; slack = d; ropeSpeed = max(3.5, flat * 0.6)
                l.swingSpeed += clamp((-d.x * az + d.z * ax) / l.length, -1.0, 1.0); l.bobSpeed = -2.6; gliding = false
                events.add(Event.Line(l)); return
            }
        }
        for (f in course.zones) {
            val dx = p.x - f.at.x; val dz = p.z - f.at.z; val d = hypot(dx, dz)
            when (f.kind) {
                "carpet" -> { val c = cos(f.yaw); val s = sin(f.yaw); if (state == State.ground && abs(p.y - f.at.y) < 0.6 && abs(dx * c - dz * s) < f.halfX && abs(dx * s + dz * c) < f.halfZ) { if (boost < 0.8) events.add(Event.Boost); boost = 1.5 } }
                "ring" -> { if (f.rest > 0.0) f.rest -= dt else if (d < 2.4 && abs(p.y + 0.5 - f.at.y) < 3.0) { val h = if (flat == 0.0) 1.0 else flat; val k = max(h, 9.6) / h; v = D3(v.x * k, leap, v.z * k); state = State.air; on = null; glide = course.glide; f.rest = 1.2; events.add(Event.Ring) } }
                "jar", "solid" -> {
                    val r = f.radius + 0.26
                    if (d < r && p.y > f.at.y - 0.3 && p.y < f.at.y + 0.75) {
                        val nx = dx / (if (d == 0.0) 1.0 else d); val nz = dz / (if (d == 0.0) 1.0 else d); val vn = -(v.x * nx + v.z * nz)
                        p = D3(f.at.x + nx * r, p.y, f.at.z + nz * r)
                        if (vn > 0.0) { v = D3(v.x + nx * vn, v.y, v.z + nz * vn); if (f.kind == "jar" && vn > 1.2 && f.hot <= 0.0) { f.hot = 0.35; val m = min(vn, 9.0) * 0.55; f.tilt = V2((f.tilt.x - nx * m).toFloat(), (f.tilt.y - nz * m).toFloat()); events.add(Event.Clink(vn)) } }
                    }
                    if (f.hot > 0.0) f.hot -= dt
                }
                "wind" -> { if (d < 2.7 && p.y > f.at.y - 3.0 && p.y < f.at.y + f.high) { v = D3(v.x, min(11.0, v.y + 48.0 * dt), v.z); gather = 0.0; state = State.air; on = null; glide = course.glide; if (!f.inside) events.add(Event.Wind); f.inside = true } else { f.inside = false } }
            }
        }
    }

    private fun track() {
        val r = course.way; var b = 1e9; var i = max(0, segment - 3)
        while (i < min(r.size - 1, segment + 4)) {
            val a = r[i].p; val x = r[i + 1].p.x - a.x; val z = r[i + 1].p.z - a.z; val l = x * x + z * z
            val t = clamp(((p.x - a.x) * x + (p.z - a.z) * z) / (if (l == 0.0) 1.0 else l))
            val d = hypot(p.x - a.x - x * t, p.z - a.z - z * t)
            if (d < b) { b = d; segment = i; s = lerp(r[i].s, r[i + 1].s, t) }
            i += 1
        }
        off = b
    }

    fun along(s: Double): D3 {
        val r = course.way; var i = segment
        while (i < r.size - 2 && r[i + 1].s < s) i += 1
        while (i > 0 && r[i].s > s) i -= 1
        val l = r[i + 1].s - r[i].s; val t = min(1.0, (s - r[i].s) / (if (l == 0.0) 1.0 else l))
        return r[i].p + (r[i + 1].p - r[i].p) * t
    }
}
