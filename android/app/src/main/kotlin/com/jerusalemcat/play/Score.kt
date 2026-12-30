package com.jerusalemcat.play

import kotlin.math.min
import kotlin.math.abs
import kotlin.math.hypot

class Score(private val course: Course) {
    sealed class News {
        data class Pom(val item: Course.Item, val chain: Int) : News()
        data class Lantern(val item: Course.Item) : News()
        data class Kitten(val item: Course.Item, val count: Int) : News()
        data class Golden(val item: Course.Item) : News()
        object Heart : News()
        data class Streak(val worth: Int) : News()
        object Leap : News()
        object Basket : News()
        object Bump : News()
    }

    var poms = 0; private set; var flow = 0; private set; var hearts = 3; private set; var lanterns = 0; private set; var kittens = 0; private set; var golden = false; private set
    var home: Double? = null; private set
    var lost = false; private set
    val news = mutableListOf<News>()
    val lanternsInAll: Int = course.items.count { it.kind == Course.Item.Kind.lamp }
    val worth: Int get() = if (flow >= 25) 3 else if (flow >= 10) 2 else 1
    val warm: Double get() = clamp(left / patience)
    val found: Int get() = (0 until 3).count { (kittens shr it) and 1 > 0 }

    private val patience = 2.6
    private var left = 0.0; private var chain = 0; private var last = -9.0; private var over: Plat? = null
    private val leapt = mutableSetOf<Int>()
    private val full = mutableSetOf<Int>()

    fun step(dt: Double, cat: Runner, wish: Runner.Wish, fast: Double) {
        val p = cat.p
        if (fast > 5.0 && wish.x * wish.x + wish.z * wish.z > 0.5 && hypot(cat.v.x, cat.v.z) < 2.5) { flow = 0; news.add(News.Bump) }
        for (e in cat.events) {
            when (e) {
                is Runner.Event.Land -> { if (over != null && cat.on?.kind != Plat.Kind.crate) { more(2); poms += worth; news.add(News.Leap) }; over = null }
                is Runner.Event.Fling -> { val on = course.items.filter { it.rope === e.rope }; val id = System.identityHashCode(e.rope); if (on.isNotEmpty() && !full.contains(id) && on.all { it.got }) { full.add(id); poms += 10; news.add(News.Basket) } }
                is Runner.Event.Bounce -> more(2)
                is Runner.Event.Fall, is Runner.Event.Splash -> { flow = 0; over = null; hearts -= 1 }
                is Runner.Event.Set -> if (hearts <= 0) lost = true
                else -> {}
            }
        }
        for (o in course.items) if (!o.got) reach(o, p, dt, cat.time)
        if (cat.state == Runner.State.air) {
            for (q in course.plats) {
                val id = System.identityHashCode(q)
                if (q.kind == Plat.Kind.crate && p.y > q.y - 0.05 && p.y < q.y + 1.7 && !leapt.contains(id)) {
                    val (lx, lz) = q.local(p.x, p.z)
                    if (abs(lx) < q.halfX && abs(lz) < q.halfZ) { leapt.add(id); over = q }
                }
            }
        }
        if (cat.state != Runner.State.carry && cat.state != Runner.State.line && cat.car?.train?.solo != true) left -= dt
        if (left <= 0.0) flow = 0
        if (home == null && cat.state == Runner.State.ground && cat.on === course.goal && course.goal.local(p.x, p.z).second < course.goal.halfZ - 2.6) home = cat.time
    }

    private fun more(n: Int) { val was = worth; flow += n; left = patience; if (worth > was) news.add(News.Streak(worth)) }

    private fun reach(o: Course.Item, p: D3, dt: Double, time: Double) {
        if (o.kind == Course.Item.Kind.pom && o.rope == null) {
            val a = p.x - o.at.x; val b = p.y + 0.5 - o.at.y; val c = p.z - o.at.z; val d = hypot3(a, b, c)
            if (d < 2.1 && d > 0.01) o.at += D3(a, b, c) * min(1.0, dt * (14.0 - d * 4.0) / d)
        }
        val dx = o.at.x - p.x; val dz = o.at.z - p.z; val dy = o.at.y - p.y - (if (o.kind == Course.Item.Kind.kit) 0.0 else 0.3)
        if (dx * dx + dz * dz > o.reach * o.reach || abs(dy) > (if (o.kind == Course.Item.Kind.lamp) 2.6 else 1.9)) return
        o.got = true
        when (o.kind) {
            Course.Item.Kind.pom -> { more(1); val was = poms / 40; poms += worth; if (poms / 40 > was && hearts < 3) { hearts += 1; news.add(News.Heart) }; chain = if (time - last < 1.1) minOf(10, chain + 1) else 0; last = time; news.add(News.Pom(o, chain)) }
            Course.Item.Kind.lamp -> { lanterns += 1; more(2); news.add(News.Lantern(o)) }
            Course.Item.Kind.kit -> { more(3); kittens = kittens or (1 shl o.number); news.add(News.Kitten(o, found)) }
            Course.Item.Kind.secret -> { golden = true; news.add(News.Golden(o)) }
        }
    }
}
