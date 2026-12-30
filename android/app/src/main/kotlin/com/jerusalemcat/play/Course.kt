package com.jerusalemcat.play

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.sqrt

data class XY(val x: Double, val y: Double)
data class GridKey(val x: Int, val z: Int)

/// The rails of the light rail: a line with a height at every metre. Ported from Rail.swift.
class Track(q: List<Double>) {
    val p: List<D3> = (0 until q.size step 3).map { D3(q[it], q[it + 1], q[it + 2]) }

    fun at(s: Double): D3 {
        val clamped = max(0.0, min((p.size - 1).toDouble() - 0.001, s))
        val i = clamped.toInt()
        val t = clamped - i.toDouble()
        return p[i] + (p[i + 1] - p[i]) * t
    }

    fun place(s: Double, long: Double, q: Plat) {
        val a = at(s - long / 2.0)
        val b = at(s + long / 2.0)
        val dx = b.x - a.x
        val dz = b.z - a.z
        val h = hypot(dx, dz)
        val d = if (h == 0.0) 1.0 else h
        q.x = (a.x + b.x) / 2.0
        q.y = (a.y + b.y) / 2.0
        q.z = (a.z + b.z) / 2.0
        q.yaw = atan2(-dx, -dz)
        q.c = -dz / d
        q.s = -dx / d
        q.slope = (a.y - b.y) / d
    }
}

/// A train waits, leaves when the cat steps on it, and stops where the next one can be reached. Ported from Rail.swift.
class Train(
    val track: Track,
    val rear: Double,
    carsCount: Int,
    val long: Double,
    val travel: Double,
    val top: Double,
    val pull: Double
) {
    companion object {
        const val high = 3.55
        const val half = 1.38
        const val gap = 0.9
    }

    val offsets: List<Double> = (0 until carsCount).map { long / 2.0 + it.toDouble() * (long + gap) }
    val cars: List<Plat> = (0 until carsCount).map { i ->
        val q = Plat(Plat.Kind.car, 0.0, 0.0, 0.0, halfX = half, halfZ = long / 2.0)
        q.guarded = true
        q.climb = i == 0
        q
    }
    var pos = 0.0
    var speed = 0.0
    var hold = 0.0
    var met = false
    private val load = mutableListOf<Pair<Int, Plat>>()
    private val goods = mutableListOf<Pair<Int, Course.Item>>()

    val solo: Boolean get() = cars.size == 1

    init {
        for (q in cars) {
            q.train = this
            q.car = q
        }
        set()
    }

    fun take(q: Plat, on: Int) {
        q.train = this
        q.car = cars[on]
        load.add(on to q)
    }

    fun take(o: Course.Item, on: Int) {
        goods.add(on to o)
    }

    private fun set() {
        for (i in cars.indices) {
            val q = cars[i]
            track.place(rear + offsets[i] + pos, long * 0.7, q)
            q.bottom = q.y
            q.y += high
        }
    }

    private class Was(q: Plat) {
        val x = q.x
        val y = q.y
        val z = q.z
        val c = q.c
        val s = q.s
        val slope = q.slope

        fun carry(p: D3, to: Plat): D3 {
            val dx = p.x - x
            val dz = p.z - z
            val lx = dx * c - dz * s
            val lz = dx * s + dz * c
            return D3(
                to.x + lx * to.c + lz * to.s,
                p.y + (to.y + to.slope * lz - y - slope * lz),
                to.z - lx * to.s + lz * to.c
            )
        }
    }

    fun step(dt: Double, rider: D3?, on: Plat?): D3? {
        hold = if (rider != null) 1.8 else hold - dt
        val left = travel - pos

        if (left < 0.02 || (hold <= 0.0 && speed <= 0.0)) {
            speed = 0.0
            return rider
        }
        speed = max(0.05, minOf(top, speed + pull * dt, sqrt(2.0 * 5.0 * left)))
        val was = cars.map { Was(it) }
        pos += min(speed * dt, left)
        set()
        for ((i, o) in load) {
            val p = was[i].carry(D3(o.x, o.y, o.z), cars[i])
            o.x = p.x
            o.y = p.y
            o.z = p.z
            o.yaw = cars[i].yaw
            o.c = cars[i].c
            o.s = cars[i].s
            o.bottom = cars[i].y
        }
        for ((i, o) in goods) {
            if (!o.got) {
                o.at = was[i].carry(o.at, cars[i])
            }
        }
        if (rider == null || on == null) return rider
        val i = cars.indexOfFirst { it === on }
        if (i < 0) return rider
        return was[i].carry(rider, on)
    }
}

class Plat(
    val kind: Kind,
    var x: Double,
    var y: Double,
    var z: Double,
    var halfX: Double = 99.0,
    var halfZ: Double = 99.0,
    var bottom: Double = -99.0
) {
    enum class Kind {
        @SerialName("roof") roof,
        @SerialName("crate") crate,
        @SerialName("tramp") tramp,
        @SerialName("slide") slide,
        @SerialName("steps") steps,
        @SerialName("stone") stone,
        @SerialName("dome") dome,
        @SerialName("deck") deck,
        @SerialName("car") car,
        @SerialName("real") real
    }

    var yaw = 0.0; var c = 1.0; var s = 0.0
    var slope = 0.0
    var peak: Double? = null; var dip = 0.0; var radius = 0.0; var stop: Double? = null
    var guarded = false; var thin = false; var climb = false; var side = false
    var train: Train? = null
    var car: Plat? = null

    fun turn(yaw: Double) { this.yaw = yaw; c = cos(yaw); s = sin(yaw) }
    fun local(px: Double, pz: Double): Pair<Double, Double> { val a = px - x; val b = pz - z; return (a * c - b * s) to (a * s + b * c) }
    fun world(lx: Double, lz: Double): Pair<Double, Double> = (x + lx * c + lz * s) to (z - lx * s + lz * c)
    fun top(lx: Double, lz: Double): Double {
        if (kind == Kind.dome) {
            val d = hypot(lx, lz) / radius
            return if (d < 1.0) y + radius * sqrt(1.0 - d * d) * 0.98 else -1e9
        }
        return min(peak ?: 1e9, y + slope * lz + dip)
    }
}

class Rope(val a: D3, val b: D3, val sag: Double) {
    val length: Double = hypot(b.x - a.x, b.z - a.z)
    var at = 0.0; var wait = 0.0
    var swing = 0.0; var swingSpeed = 0.0; var bob = 0.0; var bobSpeed = 0.0
    fun point(t: Double): D3 = D3(lerp(a.x, b.x, t), lerp(a.y, b.y, t) - sag * 4.0 * t * (1.0 - t), lerp(a.z, b.z, t))
}

class Zone(
    val kind: String,
    val at: D3,
    val yaw: Double,
    val halfX: Double,
    val halfZ: Double,
    val radius: Double,
    val high: Double
) {
    var rest = 0.0; var inside = false; var hot = 0.0; var tilt = V2.zero
}

class Course(jsonText: String) {
    data class Spot(val p: D3, val s: Double, val around: Boolean)
    data class Piece(val corners: List<XY>, val middle: XY, val radius: Double)
    data class Roof(val y: Double, val outline: Piece, val plat: Plat)

    class Item(val kind: Kind, val number: Int, var at: D3, val reach: Double) {
        enum class Kind { @SerialName("pom") pom, @SerialName("lamp") lamp, @SerialName("kit") kit, @SerialName("secret") secret }
        var rope: Rope? = null
        var got = false
    }

    val name: String; val hint: String; val find: String
    val hard: Int; val night: Boolean; val open: Boolean; val street: Boolean; val glide: Double
    val plats: List<Plat>; val goal: Plat; val way: List<Spot>; val line: List<Spot>
    val pieces: List<Piece>; val ropes: List<Rope>; val trains: List<Train>; val zones: List<Zone>; val items: List<Item>; val roofs: List<Roof>
    val long: Double get() = way.last().s
    private val ground = mutableMapOf<GridKey, CourseFile.Square>()

    init {
        val decoder = Json { ignoreUnknownKeys = true }
        val f = decoder.decodeFromString<CourseFile>(jsonText)
        name = f.name; hint = f.hint; find = f.find
        hard = f.hard; night = f.night; open = f.open; street = f.street; glide = f.glide
        val tracks = f.tracks.map { Track(it) }
        val trains = f.trains.map { Train(tracks[it.track], it.rear, it.cars, it.long, it.travel, it.top, it.pull) }
        val basePlats = mutableListOf<Plat>()
        for (q in f.plats) {
            val o = Plat(q.kind, q.at[0], q.at[1], q.at[2], q.half[0], q.half[1], q.bottom)
            o.turn(q.yaw)
            o.slope = q.slope ?: 0.0; o.peak = q.peak; o.dip = q.dip ?: 0.0; o.radius = q.radius ?: 0.0; o.stop = q.stop
            o.guarded = q.guard ?: false; o.thin = q.thin ?: false; o.climb = q.climb ?: false; o.side = q.side ?: false
            q.on?.let { trains[it[0]].take(o, it[1]) }
            basePlats.add(o)
        }
        goal = basePlats[f.goal]
        this.trains = trains
        plats = basePlats + trains.flatMap { it.cars }
        var sAcc = 0.0
        way = f.way.mapIndexed { i, p ->
            if (i > 0) { val a = f.way[i - 1]; sAcc += hypot(p[0] - a[0], p[2] - a[2]) }
            Spot(D3(p[0], p[1], p[2]), sAcc, (p.getOrNull(3) ?: 0.0) > 0.0)
        }
        line = way.filter { !it.around }
        pieces = f.course.map { pieceFrom(it) }
        val ropes = f.lines.map { Rope(D3(it.a[0], it.a[1], it.a[2]), D3(it.b[0], it.b[1], it.b[2]), it.sag) }
        zones = f.zones.map { z ->
            Zone(z.kind, D3(z.at[0], z.at[1], z.at[2]), z.yaw ?: 0.0, z.half?.getOrNull(0) ?: 0.0, z.half?.getOrNull(1) ?: 0.0, z.radius ?: 0.0, z.high ?: 0.0)
        }
        val counts = mutableMapOf<Item.Kind, Int>()
        items = f.items.map { q ->
            val n = counts[q.kind] ?: 0
            counts[q.kind] = n + 1
            val o = Item(q.kind, n, D3(q.at[0], q.at[1], q.at[2]), q.reach)
            q.line?.let { o.rope = ropes[it] }
            q.on?.let { trains[it[0]].take(o, it[1]) }
            o
        }
        this.ropes = ropes
        roofs = f.roofs.map { r ->
            val p = pieceFrom(r.p)
            Roof(r.y, p, Plat(Plat.Kind.real, p.middle.x, r.y, p.middle.y))
        }
        for (g in f.ground) { ground[GridKey(g.x / 32, g.z / 32)] = g }
    }

    private fun pieceFrom(q: List<Double>): Piece {
        val pts = (0 until q.size step 2).map { XY(q[it], q[it + 1]) }
        val n = pts.size.toDouble()
        val m = XY(pts.sumOf { it.x } / n, pts.sumOf { it.y } / n)
        val rad = pts.maxOf { hypot(it.x - m.x, it.y - m.y) }
        return Piece(pts, m, rad)
    }

    private fun square(x: Double, z: Double): CourseFile.Square? = ground[GridKey(floor(x / 32.0).toInt(), floor(z / 32.0).toInt())]

    fun height(x: Double, z: Double): Double {
        val g = square(x, z) ?: return -99.0
        val u = (x - g.x.toDouble()) / 2.0; val v = (z - g.z.toDouble()) / 2.0
        val i = min(15, u.toInt()); val j = min(15, v.toInt())
        val a = u - i.toDouble(); val b = v - j.toDouble()
        fun h(ii: Int, jj: Int): Double = g.h[jj * 17 + ii] / 100.0
        return (h(i, j) * (1.0 - a) + h(i + 1, j) * a) * (1.0 - b) + (h(i, j + 1) * (1.0 - a) + h(i + 1, j + 1) * a) * b
    }

    fun water(x: Double, z: Double): Double? {
        val g = square(x, z) ?: return null
        val wArr = g.w ?: return null
        val idx = (floor((z - g.z.toDouble()) / 2.0 + 0.5).toInt()) * 17 + (floor((x - g.x.toDouble()) / 2.0 + 0.5).toInt())
        return wArr.getOrNull(idx)?.div(100.0)
    }

    fun outside(x: Double, z: Double): Triple<Double, Double, Double>? {
        var best: Triple<Double, Double, Double>? = null
        var d = 1e9
        for (q in pieces) {
            if (hypot(x - q.middle.x, z - q.middle.y) - q.radius > min(d, 30.0)) continue
            var sign = 0.0; var within = true
            for (i in 0 until 4) {
                val a = q.corners[i]; val b = q.corners[(i + 1) % 4]
                val ux = b.x - a.x; val uz = b.y - a.y; val l = ux * ux + uz * uz
                if (l < 1e-6) continue
                val side = ux * (z - a.y) - uz * (x - a.x)
                if (side * sign < 0.0) within = false
                if (sign == 0.0) sign = side
                val t = clamp(((x - a.x) * ux + (z - a.y) * uz) / l)
                val ox = x - a.x - ux * t; val oz = z - a.y - uz * t; val e = hypot(ox, oz)
                if (e < d) { d = e; best = Triple(e, ox / (if (e == 0.0) 1.0 else e), oz / (if (e == 0.0) 1.0 else e)) }
            }
            if (within) return null
        }
        return best
    }

    companion object {
        fun inside(p: List<XY>, x: Double, z: Double): Boolean {
            var c = false; var j = p.size - 1
            for (i in p.indices) {
                if ((p[i].y > z) != (p[j].y > z) && x < (p[j].x - p[i].x) * (z - p[i].y) / (p[j].y - p[i].y) + p[i].x) c = !c
                j = i
            }
            return c
        }
    }

    @Serializable
    private data class CourseFile(
        val name: String, val hint: String, val find: String,
        val hard: Int, val night: Boolean, val glide: Double, val open: Boolean, val street: Boolean, val goal: Int,
        val plats: List<PlatJson>, val way: List<List<Double>>, val course: List<List<Double>>,
        val lines: List<LineJson>, val tracks: List<List<Double>>, val trains: List<RideJson>,
        val items: List<ItemJson>, val zones: List<ZoneJson>, val roofs: List<RoofJson>, val ground: List<Square>
    ) {
        @Serializable data class PlatJson(val kind: Plat.Kind, val at: List<Double>, val yaw: Double, val half: List<Double>, val bottom: Double, val slope: Double? = null, val peak: Double? = null, val dip: Double? = null, val radius: Double? = null, val stop: Double? = null, val guard: Boolean? = null, val thin: Boolean? = null, val climb: Boolean? = null, val side: Boolean? = null, val on: List<Int>? = null)
        @Serializable data class LineJson(val a: List<Double>, val b: List<Double>, val sag: Double)
        @Serializable data class RideJson(val track: Int, val rear: Double, val cars: Int, val long: Double, val travel: Double, val top: Double, val pull: Double)
        @Serializable data class ItemJson(val kind: Item.Kind, val at: List<Double>, val reach: Double, val line: Int? = null, val on: List<Int>? = null)
        @Serializable data class ZoneJson(val kind: String, val at: List<Double>, val yaw: Double? = null, val half: List<Double>? = null, val radius: Double? = null, val high: Double? = null)
        @Serializable data class RoofJson(val y: Double, val p: List<Double>)
        @Serializable data class Square(val x: Int, val z: Int, val h: List<Double>, val w: List<Double?>? = null)
    }
}
