import Foundation
import simd

/// Both cats are home. He turns to whoever is looking and sits down; the kitten comes to his side with its tail up, as cats greet (Cafazzo and Natoli, 2009).
/// The eye does not go around them in search of their faces. It sinks down near to where it is already, in air that was tried, and they turn to it.
struct HomeScene {
    struct View { var position: V3, target: V3, field: Float }
    /// The part of the picture that no words cover: its middle, right and down, and half of its size, with the edges of the picture at 1.
    struct Free: Equatable { var middle: V2, half: V2 }
    /// Where the eye is from the hero: which way, how far, how high over his ground. And the side of him where the first kitten sits; 1 is the right of the picture.
    struct Spot { var bearing: Float, far: Float, high: Float, side: Float }
    /// Whoever or whatever stands about: a person, another cat, a crate.
    typealias Body = (at: V3, wide: Float, high: Float)

    /// A cat of this picture, as it is drawn. The kittens are copies, which go back into the real ones at the end.
    struct Sitter: Mover {
        let place: Place
        var position: V3, yaw: Float, velocity = V3.zero, sits = false, state = Walker.State.ground, events: [Walker.Event] = []
        func floor(_ p: V2, below y: Float) -> Float { place.walkingFloor(p, below: y) }
        func clear(_ p: V3) -> Bool { place.depth(p) <= 0.01 }
        var head: V3 { position + [0, 0.2, 0] }
    }
    struct Guest {
        let index: Int, seat: V2
        fileprivate(set) var cat: Sitter, pose: CatPose
        fileprivate var near: Float = 0, rested: Float = 0, left: (at: V3, yaw: Float)
    }

    let spot: Spot, tried: Bool                          // tried: false if there was no free spot, and the eye stays as high as it was
    let takes: Float                                     // seconds for the eye to come: always gently
    private(set) var guests: [Guest] = []
    private(set) var time: Float = 0, parting = false
    private var turning: Float = 0, sits = false, ground: V3

    /// `eye` is where one looks from now, and `light` the way to the sun or the moon. `staged`: so many kittens come although they were not found, for pictures.
    init(_ hero: Walker, _ life: Life, from eye: V3, light: V3, staged: Int = 0) {
        let at = hero.position
        var kittens = life.kittens.enumerated().filter { $0.element.found && $0.element.walker.state == .ground && simd_length($0.element.walker.position - at) < 4 && abs($0.element.walker.position.y - at.y) < 0.7 }
            .map { (index: $0.offset, at: $0.element.walker.position, yaw: $0.element.walker.yaw, pose: $0.element.pose) }
        for i in 0..<staged where i < life.kittens.count { let a = hero.yaw + Float(i) * 0.9 - 0.4; kittens.append((i, at + V3(sin(a), 0, cos(a)) * (0.7 + 0.3 * Float(i)), hero.yaw, CatPose(kitten: true))) }
        kittens.sort { simd_length($0.at - at) < simd_length($1.at - at) }
        let bodies: [Body] = life.people.filter(\.isOut).map { ($0.position, 0.24, 1.75) } + life.cats.map { ($0.walker.position, 0.2, 0.35) }
            + life.loose.things.filter { !$0.broken && simd_length(V2($0.at.x - at.x, $0.at.z - at.z)) > $0.reach + 0.06 }.map { ($0.at, $0.reach, $0.kind.height) } // not what he sits on
        let found = HomeScene.choose(hero.place, at, Array(kittens.prefix(3).map(\.at)), from: eye, light: light, bodies)
        let off = eye - at
        spot = found ?? Spot(bearing: atan2(off.x, off.z), far: max(0.7, simd_length(V2(off.x, off.z))), high: max(0.3, off.y), side: 1)
        tried = found != nil; ground = at
        takes = clamp(abs(turn(from: atan2(off.x, off.z), to: spot.bearing)) * spot.far / 1.3, 2, 4.5)
        let seats = HomeScene.seats(kittens.count, spot, at)
        guests = kittens.prefix(3).enumerated().map { i, k in
            Guest(index: k.index, seat: found == nil && !hero.place.open(seats[i], wide: 0.1) ? V2(k.at.x, k.at.z) : seats[i], cat: Sitter(place: hero.place, position: k.at, yaw: k.yaw), pose: k.pose, left: (k.at, k.yaw))
        }
    }

    // MARK: where to look from

    private static func out(_ bearing: Float) -> V2 { V2(sin(bearing), cos(bearing)) }      // from the cats to the eye
    private static func right(_ bearing: Float) -> V2 { V2(cos(bearing), -sin(bearing)) }   // in the picture
    /// Beside him and a little nearer to the eye; the second on his other side, the third at his feet.
    private static func seats(_ count: Int, _ s: Spot, _ at: V3) -> [V2] {
        let all: [V2] = count < 2 ? [[0.31, 0.1]] : [[0.31, 0.12], [-0.33, 0.1], [-0.07, 0.38]]
        return all.map { V2(at.x, at.z) + right(s.bearing) * $0.x * s.side + out(s.bearing) * $0.y }
    }

    /// The best of many spots, the nearest to the present eye first: near to it, not against the light, far enough, with some of the place behind the cats.
    static func choose(_ place: Place, _ at: V3, _ kittens: [V3], from eye: V3, light: V3, _ bodies: [Body]) -> Spot? {
        let off = eye - at, now = atan2(off.x, off.z), sun = atan2(light.x, light.z), reach = simd_length(V2(off.x, off.z))
        let natural: Float = kittens.first.map { simd_dot(V2($0.x - at.x, $0.z - at.z), right(now)) < -0.1 ? -1 : 1 } ?? 1
        var best: Spot?, least = Float.infinity
        for k in 0...12 {
            let turned = Float(k) * .pi / 12, steps = 8 + 3 * k
            if turned * 0.4 - 0.25 > least { break }                    // nothing further round can be better
            for way in k == 0 || k == 12 ? [Float(1)] : [1, -1] { for high: Float in [0.3, 0.5] { for side in [natural, -natural] {
                let bearing = now + turned * way, against = smooth(1.7, .pi, abs(turn(from: sun, to: bearing)))
                let cost = turned * 0.4 + against * 0.45 + (high - 0.3) * 0.7 + (side == natural ? 0 : 0.12)
                if cost - 0.25 > least { continue }
                let sits = seats(kittens.count, Spot(bearing: bearing, far: 0, high: high, side: side), at).prefix(kittens.count)
                guard sits.allSatisfy({ seat(place, $0, at, bodies) }) else { continue }
                let heads = [at + [0, 0.36, 0]] + sits.map { V3($0.x, place.walkingFloor($0, below: at.y + 0.15) + 0.18, $0.y) }
                for far: Float in [2.1, 1.85, 1.6, 1.35, 1.1] {
                    let p = at + V3(out(bearing).x * far, high, out(bearing).y * far)
                    guard air(place, p, bodies), heads.allSatisfy({ sees(place, p, $0, bodies) }), (1..<steps).allSatisfy({ // and the way there, around the cats
                        let s = Float($0) / Float(steps), b = now + turned * way * s, r = lerp(reach, far, s)
                        return ![r, r + 0.15, r - 0.15].contains { place.blocked(at + [sin(b) * $0, lerp(off.y, high, s), cos(b) * $0]) }
                    }) else { continue }
                    var deep: Float = 0
                    while deep < 5, !place.blocked(at + V3(-out(bearing).x * (deep + 0.4), 0.5, -out(bearing).y * (deep + 0.4))) { deep += 0.4 }
                    let all = cost + (2.1 - far) * 0.5 - deep * 0.05
                    if all < least { least = all; best = Spot(bearing: bearing, far: far, high: high, side: side) }
                    break
                }
            } } }
        }
        return best
    }
    /// Can a kitten sit there: on floor that is not much lower than his, and beside nothing else?
    private static func seat(_ place: Place, _ p: V2, _ at: V3, _ bodies: [Body]) -> Bool {
        let floor = place.walkingFloor(p, below: at.y + 0.15), here = V3(p.x, floor, p.y)
        guard at.y - floor < 0.6, !place.blocked(here + [0, 0.12, 0]), !place.blocked(here + [0, 0.3, 0]) else { return false }
        return ![V2(0.1, 0), V2(-0.1, 0), V2(0, 0.1), V2(0, -0.1)].contains { place.blocked(here + [$0.x, 0.15, $0.y]) }
            && bodies.allSatisfy { simd_length(V2($0.at.x, $0.at.z) - p) > $0.wide + 0.1 || abs($0.at.y - floor) > 0.6 }
    }
    /// Is there air around the eye?
    private static func air(_ place: Place, _ p: V3, _ bodies: [Body]) -> Bool {
        p.y > place.floor([p.x, p.z], below: p.y + 0.3) + 0.12
            && ![V3.zero, [0.2, 0, 0], [-0.2, 0, 0], [0, 0, 0.2], [0, 0, -0.2], [0, 0.15, 0]].contains { place.blocked(p + $0) }
            && bodies.allSatisfy { simd_length(V2($0.at.x - p.x, $0.at.z - p.z)) > $0.wide + 0.25 }
    }
    /// Is there nothing between the eye and a head?
    static func sees(_ place: Place, _ a: V3, _ b: V3, _ bodies: [Body]) -> Bool {
        let d = b - a, flat = V2(d.x, d.z), n = Int(simd_length(d) / 0.1)
        return bodies.allSatisfy { body in
            let to = V2(body.at.x - a.x, body.at.z - a.z), t = clamp(simd_dot(to, flat) / simd_dot(flat, flat))
            return simd_length(to - flat * t) > body.wide + 0.08 || a.y + d.y * t > body.at.y + body.high + 0.05
        } && (0..<n).allSatisfy { !place.blocked(a + d * (Float($0) / Float(n))) }
    }

    // MARK: what the cats do

    /// They turn to the eye, and a little to each other.
    private func faces(_ aside: Float) -> Float { let d = HomeScene.out(spot.bearing) + HomeScene.right(spot.bearing) * aside * spot.side; return atan2(-d.x, -d.y) }

    mutating func update(_ dt: Float, _ hero: inout Walker, _ kittens: [Kitten]) {
        time += dt
        let at = V2(hero.position.x, hero.position.z)
        if parting { return part(dt, at, kittens) }
        ground = hero.position
        let off = turn(from: hero.yaw, to: faces(guests.isEmpty ? 0 : 0.32)), most = min(2.7, 1 + 5 * time)
        turning += (clamp(off * 3.2, -most, most) - turning) * ease(12, dt)
        if hero.speed < 0.2 { hero.settle(1, yaw: hero.yaw + turning * dt) }
        sits = sits || time > (abs(off) < 0.2 ? 1 : 2.2)     // beside a wall there may be no room to turn all the way
        for i in guests.indices {
            var g = guests[i]
            let here = V2(g.cat.position.x, g.cat.position.z), d = g.seat - here, l = simd_length(d), there = l < 0.03 || g.near > 1.2   // near enough, if he sits in its way
            g.near += l < 0.35 ? dt : 0
            let wish = there || time < 0.15 + 0.3 * Float(i) ? V2.zero : d / l * min(1.5, 0.12 + l * 2.4)
            step(&g, wish, faces: faces(guests.count > 1 && i > 0 ? 0 : -0.5), around: at, by: abs(off) > 0.5 && !sits ? 0.46 : 0.3, dt) // his nose and tail go round: it waits for that
            g.rested = there ? g.rested + dt : 0
            g.cat.sits = g.rested > 0.45 + 0.2 * Float(i)
            g.pose.update(dt, g.cat, act: .init(glad: true, doze: HomeScene.trust(time - 6.2 - Float(i))), gaze: aside(time - 1.1, 3.3 + Float(i)) ? hero.position + [0, g.cat.sits ? 0.36 : 0.28, 0] + near : eye)
            guests[i] = g
        }
    }

    private func step(_ g: inout Guest, _ wish: V2, faces: Float, around at: V2, by gap: Float, _ dt: Float) {
        var v = V2(g.cat.velocity.x, g.cat.velocity.z), p = V2(g.cat.position.x, g.cat.position.z)
        v += (wish - v) * ease(7, dt)
        if simd_length(v) < 0.02 { v = .zero }
        let was = p
        p += v * dt
        let off = p - at, l = simd_length(off)
        if l < gap, wish != .zero { p += off / max(l, 0.01) * min(gap - l, 1.2 * dt) + V2(-off.y, off.x) / max(l, 0.01) * 0.1 * dt } // around him and not through him
        let pace = simd_length(v), to = pace > 0.12 ? atan2(-v.x, -v.y) : faces
        g.cat.yaw += clamp(turn(from: g.cat.yaw, to: to) * 7, -5, 5) * dt
        let floor = g.cat.floor(p, below: g.cat.position.y + 0.3)
        g.cat.position = [p.x, lerp(g.cat.position.y, floor, ease(12, dt)), p.y]
        g.cat.velocity = dt > 0 ? V3(p.x - was.x, 0, p.y - was.y) / dt : .zero
    }

    /// The player goes on: each copy gets up and goes back into the real kitten, wherever that is by now.
    mutating func part() { parting = true; time = 0; sits = false; for i in guests.indices { guests[i].left = (guests[i].cat.position, guests[i].cat.yaw) } }
    private mutating func part(_ dt: Float, _ at: V2, _ kittens: [Kitten]) {
        let s = smooth(0, 0.8, time)
        guests.removeAll { !kittens.indices.contains($0.index) || s >= 1 }
        for i in guests.indices {
            var g = guests[i]
            let real = kittens[g.index].walker, was = g.cat.position
            g.cat.sits = false
            g.cat.position = g.left.at + (real.position - g.left.at) * s
            g.cat.yaw = g.left.yaw + turn(from: g.left.yaw, to: real.yaw) * s
            g.cat.velocity = dt > 0 ? (g.cat.position - was) / dt : .zero
            g.cat.state = real.state
            g.pose.update(dt, g.cat, act: .init(glad: true), gaze: V3(at.x, ground.y + 0.25, at.y))
            guests[i] = g
        }
    }

    /// The hero as he is drawn. He steps as he turns on the spot.
    func host(_ cat: Walker) -> Sitter {
        Sitter(place: cat.place, position: cat.position, yaw: cat.yaw, velocity: cat.velocity + V3(-sin(cat.yaw), 0, -cos(cat.yaw)) * abs(turning) * 0.14, sits: sits, state: cat.state, events: cat.events)
    }
    /// The kitten as it comes, then whoever is looking, and now and then the kitten again.
    var gaze: V3 { guests.first.flatMap { aside(time, 0) ? $0.cat.head + near : nil } ?? eye }
    private var near: V3 { let d = HomeScene.out(spot.bearing) * 0.35; return [d.x, 0, d.y] }   // not all the way: a face that looks at the other is still seen
    var act: CatPose.Act { .init(doze: HomeScene.trust(time - 3.6)) }
    private func aside(_ t: Float, _ later: Float) -> Bool { t < 1.5 || (t + later).truncatingRemainder(dividingBy: 9) > 7.3 }
    /// Eyes that close slowly are a cat's sign of trust: two half blinks, then a long one (Humphrey and others, 2020, Scientific Reports 10:16503). Every quarter of a minute.
    static func trust(_ t: Float) -> Float {
        guard t > 0 else { return 0 }
        let t = t.truncatingRemainder(dividingBy: 15)
        func close(_ a: Float, _ b: Float) -> Float { smooth(a, a + 0.25, t) * (1 - smooth(b - 0.3, b, t)) }
        return 0.5 * close(0, 0.6) + 0.5 * close(0.75, 1.35) + close(1.6, 2.9)
    }

    // MARK: the picture

    /// The lamp that goes with the cat by night comes round to their faces.
    func lamp(_ over: Float) -> V3 { let d = HomeScene.out(spot.bearing) * 0.95 * over; return [d.x, lerp(2.2, 0.95, over), d.y] }
    private var eye: V3 {
        let b = spot.bearing + sin(time * 0.5) * 0.02                   // it breathes a little
        return ground + [sin(b) * spot.far, spot.high + sin(time * 0.37) * 0.008, cos(b) * spot.far]
    }
    /// The cats fill the free part of the picture, on a phone of any shape. The nearer the walls let it come, the wider it sees.
    func view(_ aspect: Float, _ free: Free) -> View {
        let right = HomeScene.right(spot.bearing), sides = [Float(0)] + guests.map { simd_dot($0.seat - V2(ground.x, ground.z), right) }
        let low = sides.min()! - 0.14, high = sides.max()! + 0.12, mid = (low + high) / 2
        let middle = ground + [right.x * mid, 0.2, right.y * mid], eye = eye, m = middle - eye, d = simd_length(m)
        let tall = max(1.05, 0.46 / (0.62 * free.half.y), (high - low) / (0.86 * free.half.x * aspect)) // metres from below to above, where the cats are
        let t = clamp(tall / (2 * d), 0.23, 0.75)
        let yaw = atan2(-m.x, -m.z) + atan(free.middle.x * t * aspect), pitch = atan2(m.y, simd_length(V2(m.x, m.z))) + atan(free.middle.y * t)
        return View(position: eye, target: eye + V3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch)) * d, field: atan(t) * 360 / .pi)
    }
    /// Part of the way over from another view: around the cats, and never over their heads.
    func view(_ aspect: Float, _ free: Free, from a: View, over s: Float, around at: V3) -> View {
        let b = view(aspect, free)
        guard s < 1 else { return b }
        let p = a.position - at, q = b.position - at, from = atan2(p.x, p.z), yaw = from + turn(from: from, to: atan2(q.x, q.z)) * s, r = lerp(simd_length(V2(p.x, p.z)), simd_length(V2(q.x, q.z)), s)
        return View(position: at + [sin(yaw) * r, lerp(p.y, q.y, s), cos(yaw) * r], target: a.target + (b.target - a.target) * s, field: lerp(a.field, b.field, s))
    }
}
