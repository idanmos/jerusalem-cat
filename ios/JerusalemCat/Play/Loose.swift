import Foundation
import simd

/// What a rolling thing feels under it and beside it: the streets of the free roaming (Place), or the roofs of a course (RoofFloor).
protocol Footing {
    func floor(_ p: V2, below y: Float) -> Float
    func push(_ p: inout V3, radius: Float, step: Float) -> Place.Wall?
}
extension Place: Footing {}

/// Round things that lie in the street and really roll: a football, and oranges that fell off a crate. The cat pushes them with its body, people with their feet.
/// They have weight, they bounce, they begin to roll by rubbing on the ground, run down a slope, fall off a roof, and lie still in the end.
struct Loose {
    enum Kind: String, CaseIterable {
        case orange, football
        var radius: Float { self == .orange ? 0.037 : 0.11 }     // a football is 68 to 70 cm around, an orange 7 to 8 cm across
        var mass: Float { self == .orange ? 0.2 : 0.43 }
        var bounce: Float { self == .orange ? 0.35 : 0.72 }      // the speed that is left after a fall
        var hollow: Float { self == .orange ? 0.4 : 0.667 }      // how its weight is spread: a full ball 2/5, an empty one 2/3
        var drag: Float { self == .orange ? 0.035 : 0.022 }      // what rolling on paving stones costs, against its weight (judged by eye)
    }
    struct Ball {
        let kind: Kind, home: V3
        var at: V3, velocity = V3.zero, spin = V3.zero           // metres and turns a second, in the world
        var turned = simd_quatf(angle: 0, axis: [0, 1, 0]), still: Float = 1, asleep = true
        init(_ kind: Kind, _ p: V3) { self.kind = kind; home = p + [0, kind.radius, 0]; at = home }
    }
    private struct Body { let at: V3, wide: Float, velocity: V3 }
    struct Hit { let kind: Kind, at: V3, speed: Float }

    private(set) var balls: [Ball]
    private(set) var hits: [Hit] = []                            // what can be heard in this picture
    private static let step: Float = 1.0 / 120, rub: Float = 0.6 // friction of a skin or leather on stone
    private var left: Float = 0

    init(_ balls: [Ball]) { self.balls = balls }

    /// `feet`: where people stand, and how they move.
    mutating func update(_ dt: Float, _ place: some Footing, hero: some Mover, feet: [(at: V3, velocity: V3)] = []) {
        hits.removeAll(keepingCapacity: true)
        let ahead = V3(-sin(hero.yaw), 0, -cos(hero.yaw))
        var bodies = [Body(at: hero.position + ahead * 0.16 + [0, 0.13, 0], wide: 0.1, velocity: hero.velocity), Body(at: hero.position - ahead * 0.1 + [0, 0.13, 0], wide: 0.1, velocity: hero.velocity)]
        bodies += feet.map { Body(at: $0.at + [0, 0.1, 0], wide: 0.14, velocity: $0.velocity) }
        let near = balls.indices.filter { i in !balls[i].asleep || bodies.contains { simd_length($0.at - balls[i].at) < $0.wide + balls[i].kind.radius + 0.1 } }
        if near.isEmpty { return }
        left = min(left + dt, 0.1)
        while left >= Loose.step {
            left -= Loose.step
            for i in near { move(i, place, bodies) }
            for i in near { for j in balls.indices where j != i && (j > i || balls[j].asleep) { knock(i, j) } }
        }
    }
    /// Somebody puts back what rolled out of the neighbourhood, when the cat is not there to see it.
    mutating func tidy(_ hero: V3) {
        for i in balls.indices where simd_length(V2(balls[i].at.x, balls[i].at.z)) > Place.reach - 2 && simd_length(balls[i].at - hero) > 12 { balls[i] = Ball(balls[i].kind, balls[i].home - [0, balls[i].kind.radius, 0]) }
    }

    /// Sets one of them going.
    mutating func wake(_ i: Int, _ velocity: V3) { balls[i].velocity = velocity; balls[i].asleep = false; balls[i].still = 0 }

    private mutating func move(_ i: Int, _ place: some Footing, _ bodies: [Body]) {
        let h = Loose.step, kind = balls[i].kind, r = kind.radius, g: Float = 9.81
        var b = balls[i]
        defer { balls[i] = b }

        // paws and shoes
        for body in bodies {
            let d = b.at - body.at, l = simd_length(d)
            guard l < body.wide + r, l > 1e-4 else { continue }
            var n = d / l; n.y = clamp(n.y, 0, 0.25); n = simd_normalize(n)
            let closing = simd_dot(b.velocity - body.velocity, n)
            b.at += n * (body.wide + r - l)
            if closing < 0 { b.velocity -= n * closing * 1.25; b.asleep = false; b.still = 0; if closing < -0.6 { hits.append(Hit(kind: kind, at: b.at, speed: -closing)) } }
        }
        if b.asleep { return }

        b.velocity.y -= g * h
        b.at += b.velocity * h

        // walls and what stands beside them
        let was = b.at
        var foot = b.at - [0, r, 0]
        _ = place.push(&foot, radius: r, step: 0.05)
        let out = V3(foot.x - was.x, 0, foot.z - was.z), far = simd_length(out)
        if far > 1e-5 {
            let n = out / far, into = simd_dot(b.velocity, n)
            b.at += out
            if into < 0 { b.velocity -= n * into * (1 + kind.bounce * 0.8); if into < -0.5 { hits.append(Hit(kind: kind, at: b.at, speed: -into)) } }
        }

        // the ground: a floor under the middle, and its slope
        let p = V2(b.at.x, b.at.z), floor = place.floor(p, below: b.at.y + 0.02)
        if b.at.y - r < floor {
            let e: Float = 0.06, x = place.floor(p + [e, 0], below: b.at.y + 0.02) - place.floor(p - [e, 0], below: b.at.y + 0.02), z = place.floor(p + [0, e], below: b.at.y + 0.02) - place.floor(p - [0, e], below: b.at.y + 0.02)
            let n = simd_normalize(V3(abs(x) < 0.06 ? -x : 0, 2 * e, abs(z) < 0.06 ? -z : 0)) // a step is no slope
            b.at.y = floor + r
            let into = simd_dot(b.velocity, n)
            if into < 0 {
                let up = into < -0.35 ? kind.bounce : 0, push = -into * (1 + up)
                b.velocity += n * push
                if into < -0.7 { hits.append(Hit(kind: kind, at: b.at, speed: -into)) }
                // where it touches it slides, until rubbing has set it rolling
                let arm = -n * r, slide = b.velocity + simd_cross(b.spin, arm), s = slide - n * simd_dot(slide, n), l = simd_length(s)
                if l > 1e-5 {
                    let grip = -s / l * min(Loose.rub * push, l / (1 + 1 / kind.hollow))
                    b.velocity += grip
                    b.spin += simd_cross(arm, grip) / (kind.hollow * r * r)
                }
            }
            let v = simd_length(b.velocity)
            if v > 1e-4 { let k = max(0, 1 - kind.drag * g * h / v); b.velocity *= k; b.spin *= k }
            b.still = v < 0.05 ? b.still + h : 0
            if b.still > 0.4 { b.asleep = true; b.velocity = .zero; b.spin = .zero }
        }
        if b.at.y < b.home.y - 15 { b.asleep = true }               // over the edge of a roof and out of the game
        let w = simd_length(b.spin)
        if w > 1e-3 { b.turned = simd_normalize(simd_quatf(angle: w * h, axis: b.spin / w) * b.turned) }
    }

    /// Two that meet share the push by their weight.
    private mutating func knock(_ i: Int, _ j: Int) {
        let d = balls[j].at - balls[i].at, l = simd_length(d), r = balls[i].kind.radius + balls[j].kind.radius
        guard l < r, l > 1e-4 else { return }
        let n = d / l, a = balls[i].kind.mass, b = balls[j].kind.mass, share = b / (a + b)
        balls[i].at -= n * (r - l) * share; balls[j].at += n * (r - l) * (1 - share)
        let closing = simd_dot(balls[j].velocity - balls[i].velocity, n)
        guard closing < 0 else { return }
        let push = -closing * (1 + min(balls[i].kind.bounce, balls[j].kind.bounce))
        balls[i].velocity -= n * push * share; balls[j].velocity += n * push * (1 - share)
        for k in [i, j] { balls[k].asleep = false; balls[k].still = 0 }
    }
}
