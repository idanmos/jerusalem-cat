package com.jerusalemcat.play

import kotlinx.serialization.json.Json
import kotlin.math.atan2
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.random.Random

/** Somebody as they are seen: where they are, and what the body does (Play/Passers.swift). */
class Figure(
    var position: V3,
    var yaw: Float,
    var size: Float,
    var stride: Float = 0f,
    var speed: Float = 0f,
    var wave: Float = 0f,
    var head: Float = 0f,
    var isOut: Boolean = true,
)

/**
 * People out for a walk on the real footpaths beside a course
 * (`tools/walks.js`, Courses/Nwalks.json; plan step 3.4). Each has a pace of
 * their own and goes on from path to path; they keep to the right, stop for a
 * look over the park, and turn to the cat when it runs by above them.
 * Ported whole from Play/Passers.swift, same names and numbers. The one
 * addition is [random], so a test can fix the luck the Swift takes from the
 * system (as CatPose has it). How a person is drawn is OthersView's, from
 * Places/people.things as Scene/PeopleBodies.swift draws them; the roaming's
 * Person.swift, with doors to go to, waits for the roaming (plan 4.10).
 *
 * Agent: Pixel (Muse by Meta)
 */
class Passers private constructor(
    val paths: List<Path>,
    private val meets: List<List<Pair<Int, Float>>>,
    private val walkers: MutableList<Walker>,
    private val random: Random,
) {
    class Path(val points: List<V3>, val long: Float)

    private class Walker(
        val figure: Figure, var path: Int, var at: Float, var back: Boolean,
        val pace: Float, val phase: Float, val friendly: Boolean,
        var wait: Float = 0f, var bored: Float = 0f, var notice: Float = -1f,
        var side: Float,
    )

    val figures: List<Figure> get() = walkers.map { it.figure }

    /** Where somebody is, a little to the right of the middle, and which way they go. */
    private fun place(w: Walker): Pair<V3, V2> {
        val p = paths[w.path].points
        val t = min(max(w.at / step, 0f), (p.size - 1).toFloat())
        val i = min(t.toInt(), p.size - 2)
        var way = V2(p[i + 1].x - p[i].x, p[i + 1].z - p[i].z)
        way *= (if (w.back) -1f else 1f) / way.length()
        return (p[i] + (p[i + 1] - p[i]) * (t - i) + V3(-way.y, 0f, way.x) * w.side) to way
    }

    fun update(dt: Float, time: Float, cat: V3) {
        for (i in walkers.indices) {
            val w = walkers[i]
            val f = w.figure
            val to = V2(cat.x - f.position.x, cat.z - f.position.z)
            val near = to.length()
            if (near >= 130f) continue // who is far away waits for the cat to come
            w.bored -= dt
            if (w.notice < 0 && w.bored < 0 && near < 13) w.notice = 0f
            var top = w.pace
            var look = sin(time * 0.6f + w.phase) * 0.3f
            var waving = 0f
            var (goal, way) = place(w)
            var yaw = atan2(-way.x, -way.y)
            if (w.notice >= 0) { // a cat with a red cape does not pass every day
                w.notice += dt; top = 0f; yaw = atan2(-to.x, -to.y)
                look = clamp(turn(f.yaw, yaw), -1f, 1f)
                waving = if (w.friendly && w.notice > 0.6f && w.notice < 3f) 1f else 0f
                if (w.notice > 4 || near > 17) { w.notice = -1f; w.bored = random.nextFloat() * 20f + 20f }
            } else if (w.wait > 0) {
                w.wait -= dt; top = 0f; yaw = f.yaw
            }
            for ((j, o) in walkers.withIndex()) {
                if (j == i) continue // nobody walks into the back of somebody else
                val d = V2(o.figure.position.x - f.position.x, o.figure.position.z - f.position.z)
                val l = d.length()
                if (l < 0.8f) {
                    val off = if (l > 0.05f) d / l else V2(-way.y, way.x) * (if (i < j) 1f else -1f)
                    goal -= V3(off.x, 0f, off.y) * (0.8f - l) * 1.6f // arm's length
                }
                if (l < 1.3f && (d.x * way.x + d.y * way.y) > 0.6f * l && (o.back == w.back || o.path != w.path)) {
                    top = min(top, o.figure.speed * 0.8f)
                }
            }
            f.speed += (top - f.speed) * ease(5f, dt)
            w.at += f.speed * dt * (if (w.back) -1f else 1f)
            if (w.at < 0 || w.at > paths[w.path].long) { // the end of a path: on to one that meets it, or a look around and back
                val next = meets[w.path * 2 + (if (w.back) 0 else 1)]
                if (next.isEmpty()) {
                    w.at = min(max(w.at, 0f), paths[w.path].long); w.back = !w.back
                    w.wait = random.nextFloat() * 6f + 3f
                } else {
                    val n = next[random.nextInt(next.size)]
                    val long = paths[n.first].long
                    w.path = n.first; w.at = n.second
                    w.back = if (n.second > long * 0.8f) true else if (n.second < long * 0.2f) false else random.nextBoolean()
                }
            }
            val stepVec = (goal - f.position) * ease(4f, dt)
            val longStep = hypot(stepVec.x, hypot(stepVec.y, stepVec.z))
            f.position += stepVec * (min(1f, 2 * dt / max(longStep, 1e-5f)) * (if (top > 0 || f.speed > 0.1f) 1f else 0f))
            f.yaw += turn(f.yaw, yaw) * ease(4f, dt)
            f.stride += f.speed * dt * 4.1f / f.size
            f.wave += (waving - f.wave) * ease(6f, dt)
            f.head += (look - f.head) * ease(5f, dt)
        }
    }

    companion object {
        private const val step: Float = 2f // between two points of a path, about

        /** [data] is Courses/Nwalks.json as it stands; null when it holds no paths. */
        operator fun invoke(data: String, count: Int, random: Random = Random.Default): Passers? {
            val lines = try {
                Json.decodeFromString<List<List<Int>>>(data)
            } catch (e: Exception) {
                return null
            }
            if (lines.isEmpty()) return null
            val paths = lines.map { q ->
                val p = (0 until q.size - 2 step 3).map { V3(q[it].toFloat(), q[it + 1].toFloat(), q[it + 2].toFloat()) / 100f }
                Path(p, step * (p.size - 1))
            }
            // What begins or passes near the start and the end of each path.
            val meets = paths.indices.flatMap { i ->
                listOf(paths[i].points.first(), paths[i].points.last()).map { end ->
                    paths.indices.mapNotNull { j ->
                        if (j == i) return@mapNotNull null
                        val k = paths[j].points.indices.minByOrNull { at ->
                            val d = paths[j].points[at] - end
                            hypot(d.x, hypot(d.y, d.z))
                        } ?: return@mapNotNull null
                        val d = paths[j].points[k] - end
                        if (hypot(d.x, hypot(d.y, d.z)) < 3f) j to step * k else null
                    }
                }
            }
            val all = paths.sumOf { it.long.toDouble() }.toFloat()
            val most = min(count, (all / 40).toInt())
            val walkers = ArrayList<Walker>()
            val passers = Passers(paths, meets, walkers, random)
            for (i in 0 until most) { // spread over all the paths alike
                var at = all * (i + random.nextFloat()) / most
                var path = 0
                while (path < paths.size - 1 && at > paths[path].long) { at -= paths[path].long; path++ }
                val w = Walker(
                    figure = Figure(V3.zero, 0f, size = 0.96f + random.nextFloat() * 0.08f),
                    path = path, at = min(at, paths[path].long), back = random.nextBoolean(),
                    pace = 1f + random.nextFloat() * 0.4f, phase = random.nextFloat() * 6f,
                    friendly = random.nextFloat() < 0.6f, side = 0.35f + random.nextFloat() * 0.45f,
                )
                val (p, way) = passers.place(w)
                w.figure.position = p
                w.figure.yaw = atan2(-way.x, -way.y)
                w.figure.stride = w.phase
                walkers.add(w)
            }
            return passers
        }
    }
}
