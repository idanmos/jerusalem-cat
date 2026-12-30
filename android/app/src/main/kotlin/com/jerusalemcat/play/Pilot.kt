package com.jerusalemcat.play

import kotlin.math.abs
import kotlin.math.atan
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.tan

class Pilot(private val cat: Runner) {
    data class Push(val side: Double = 0.0, val ahead: Double = 0.0, val place: Boolean = false)
    private enum class How(val value: Double) { ground(7.8), air(5.4), glide(4.2) }
    private class Drift { var ease = How.ground.value; var x = 0.0; var v = 0.0
        fun toLane(lane: Double, here: Double, dt: Double, how: How): Double {
            ease = lerp(ease, how.value, min(1.0, dt * 12.0))
            if (abs(here - x) > 1.2) { x = here; v = 0.0 }
            v += clamp(ease * ease * (lane - x) - 2.0 * ease * v, -44.0, 44.0) * dt
            x += v * dt
            return v + (x - here) * 8.0
        }
    }

    companion object {
        private const val lanes = 2.1; private const val look = 2.4; private const val edge = 0.42
        private const val turnMost = 0.85; private const val offMost = 1.15
        private const val run = 8.5; private const val aside = 5.2
        private fun sign(v: Double): Int = if (v > 0.0) 1 else if (v < 0.0) -1 else 0
    }

    private val drift = Drift(); private var push: Push? = null; private var train: Plat? = null; private var aim: Plat? = null
    private var rest = 0.6; private var leg = 0; private var t = 0.0; private var out = 0.0
    var lane = 0.0; private set; var room = 3.0; private set
    var side: Triple<Double, Double, Double>? = null; private set
    var waiting = false; private set

    fun step(d: Double) {
        val to = listOf(-lanes, 0.0, lanes).filter { (it - lane) * d > 0.3 }.minWithOrNull { a, b -> if ((a - b) * d < 0.0) -1 else 1 }
        if (to == null || abs(to) > room + 1.0) out = 1.2
        if (to != null) lane = to
    }

    fun restart() { rest = 0.12; lane = 0.0; train = null }

    fun steer(dt: Double, brake: Boolean = false, push: Push? = null): Runner.Wish {
        this.push = push; waiting = false; side = null; rest -= dt; out -= dt
        if (cat.state == Runner.State.line) return lean()
        if (push != null) slide(dt) else if (rest > 0.0 || brake && cat.state == Runner.State.ground) return wish(0.0, 0.0)
        val car = cat.car; if (car != null) train = car else if (cat.state == Runner.State.ground) train = null
        train?.let { return onTrain(dt, it) }
        if (cat.on?.side == true) { aim = null; lane = 0.0; waiting = true; return wish(0.0, 0.0) }
        sideRoof()?.let { q -> val a = q.x - cat.p.x; val b = q.z - cat.p.z; val h = hypot(a, b); val d = if (h == 0.0) 1.0 else h; return wish(a / d, b / d) }
        return onWay(dt)
    }

    private fun wish(x: Double, z: Double) = Runner.Wish(x = x, z = z, hand = push != null)

    private fun slide(dt: Double) {
        val p = push ?: return
        if (p.place) { if (abs(p.side) > 0.97) out = 0.3; lane = lerp(lane, p.side * room, min(1.0, dt * 8.0)); return }
        if (abs(p.side) > 0.5 && abs(lane) > room - 0.1 && p.side * lane > 0.0) out = 0.3
        lane = clamp(if (p.side != 0.0) lane + p.side * aside * dt else lerp(lane, drift.x + drift.v * 0.1, min(1.0, dt * 14.0)), -room, room)
    }

    private fun onWay(dt: Double): Runner.Wish {
        val line = cat.course.line; val p = cat.p
        while (leg < line.size - 2 && line[leg + 1].s <= cat.s) leg += 1
        var best = 1e9; var at = 0
        for (i in max(0, leg - 3) until min(line.size - 1, leg + 6)) {
            val a = line[i].p; val c = line[i + 1].p; val x = c.x - a.x; val z = c.z - a.z; val l = x * x + z * z
            val u = clamp(((p.x - a.x) * x + (p.z - a.z) * z) / (if (l == 0.0) 1.0 else l))
            val d = hypot(p.x - a.x - x * u, p.z - a.z - z * u) + abs(p.y - lerp(a.y, c.y, u)) * 0.3
            if (d < best) { best = d; at = i; t = u }
        }
        leg = at
        val a = ahead(0.2); val q = ahead(look); val dx = q.x - a.x; val dz = q.y - a.y; val h = hypot(dx, dz); val l = if (h == 0.0) 1.0 else h; val fx = dx / l; val fz = dz / l
        room = lerp(room, width(q), min(1.0, dt * 9.0))
        if (cat.state == Runner.State.ground && abs(lane) > room + 0.05) lane = if (lane < 0.0) -room else room
        val n = line[at].p; val m = line[at + 1].p; val here = (p.x - lerp(n.x, m.x, t)) * -fz + (p.z - lerp(n.z, m.z, t)) * fx
        val miss = clamp(lane, -room, room) - here; val most = if (abs(miss) > 3.2) offMost else turnMost; val speed = max(6.0, cat.v.x * fx + cat.v.z * fz)
        val how = if (cat.gliding) How.glide else if (cat.state == Runner.State.air) How.air else How.ground
        val turnVal = clamp(atan(drift.toLane(here + miss, here, dt, how) / speed), -most, most); val c = cos(turnVal); val k = sin(turnVal)
        side = Triple(here, -fz, fx)
        push?.let { return drive(it, fx, fz, speed * tan(turnVal)) }
        return wish(fx * c - fz * k, fz * c + fx * k).apply { pace = min(1.5, 1.0 / c); ahead = fx to fz }
    }

    private fun drive(push: Push, fx: Double, fz: Double, aside: Double): Runner.Wish {
        val on = (if (push.ahead > 0.0) push.ahead else push.ahead * 0.45) * run; val l = hypot(on, aside)
        if (l < 0.15) return wish(0.0, 0.0)
        return wish((fx * on - fz * aside) / l, (fz * on + fx * aside) / l).apply { speed = min(1.3, l / run); if (push.ahead >= 0.0) ahead = fx to fz }
    }

    private fun ahead(metres: Double): XY {
        val line = cat.course.line; var i = leg; var u = t; var d = metres
        while (true) {
            val a = line[i].p; val c = line[i + 1].p; val long = hypot(c.x - a.x, c.z - a.z); val left = long * (1.0 - u)
            if (d <= left || i == line.size - 2) { val k = u + d / (if (long == 0.0) 1.0 else long); return XY(lerp(a.x, c.x, k), lerp(a.z, c.z, k)) }
            d -= left; i += 1; u = 0.0
        }
    }

    private fun width(p: XY): Double {
        var best = 4.0; var r = room
        for (q in cat.course.plats) {
            if (q.kind == Plat.Kind.crate || q.kind == Plat.Kind.dome || q.side || abs(q.x - p.x) + abs(q.z - p.y) > 40.0) continue
            val (lx, lz) = q.local(p.x, p.y); val d = max(abs(lz) - q.halfZ, 0.0) + max(abs(lx) - q.halfX, 0.0)
            if (d < best) { best = d; r = max(0.3, q.halfX - edge) }
        }
        return r
    }

    private fun sideRoof(): Plat? {
        if (cat.state != Runner.State.air) { aim = null; return null }
        if (out <= 0.0 || aim != null) return aim
        val p = cat.p
        aim = cat.course.plats.firstOrNull { q ->
            if (!q.side || hypot(q.x - p.x, q.z - p.z) > 11.0) return@firstOrNull false
            val a = q.x - p.x; val b = q.z - p.z; val across = a * q.c - b * q.s; val along = -(a * q.s + b * q.c)
            sign(across) == sign(lane) && along > -2.0 && along < 8.0
        }
        return aim
    }

    private fun onTrain(dt: Double, on: Plat): Runner.Wish {
        var car = on; val ride = car.train!!; val cars = ride.cars; val air = cat.state == Runner.State.air
        var (lx, lz) = car.local(cat.p.x, cat.p.z)
        if (air && lz < -car.halfZ && car !== cars.last()) { car = cars[(cars.indexOfFirst { it === car }.takeIf { it >= 0 } ?: -1) + 1]; train = car; val p2 = car.local(cat.p.x, cat.p.z); lx = p2.first; lz = p2.second }
        room = lerp(room, car.halfX - 0.3, min(1.0, dt * 9.0))
        val front = car === cars.last(); val next = if (ride.pos > ride.travel - 14.0) nextCar(ride) else null; val there = ride.pos > ride.travel - 0.6
        if (air && front && (next != null || there && follows(ride) == null)) {
            val nxt = next ?: return onWay(dt)
            val (qx, qz) = nxt.local(cat.p.x, cat.p.z)
            return inCar(nxt, -qx / 1.2, if (qz > nxt.halfZ) -1.0 else if (qz > 1.0 - nxt.halfZ) -0.8 else -0.1)
        }
        val left = lz + car.halfZ - 1.3; val end = front && left < 1.6
        waiting = front && !air && left < 1.5 && (next != null || there)
        side = Triple(lx, car.c, -car.s)
        val how = if (air) How.air else How.ground
        return inCar(car, if (end) 0.0 else drift.toLane(clamp(lane, -room, room), lx, dt, how) / 8.5, (if (end) -clamp(left / 1.6) else -1.0) * (push?.ahead ?: 1.0))
    }

    private fun inCar(car: Plat, x: Double, z: Double): Runner.Wish { val l = max(1.0, hypot(x, z)); return wish((x * car.c + z * car.s) / l, (-x * car.s + z * car.c) / l) }
    private fun follows(ride: Train): Train? { val all = cat.course.trains; val i = all.indexOfFirst { it === ride }; if (i < 0 || i + 1 >= all.size || all[i + 1].solo) return null; val a = ride.cars.last(); val b = all[i + 1].cars[0]; return if (hypot(a.x - b.x, a.z - b.z) < 60.0) all[i + 1] else null }
    private fun nextCar(ride: Train): Plat? { val t = follows(ride) ?: return null; val p = cat.p; val near = t.cars.minByOrNull { hypot(it.x - p.x, it.z - p.z) } ?: return null; return if (hypot(near.x - p.x, near.z - p.z) < 11.0) near else null }
    private fun lean(): Runner.Wish { val l = cat.rope!!; val k = push?.side ?: clamp(lane / 1.7, -1.0, 1.0); room = 2.4; return wish(-(l.b.z - l.a.z) / l.length * k, (l.b.x - l.a.x) / l.length * k) }
}
