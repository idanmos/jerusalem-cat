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
    private(set) var things: [Thing] = []                        // what tips and slides: pots, jugs, crates, buckets
    private(set) var hanging: [Hanging] = []                     // what swings on a cord or a hook
    private(set) var cloths: [Cloth] = []                        // laundry and awnings, point by point
    private(set) var lines: [Line] = []                          // what the laundry hangs from
    private(set) var hits: [Hit] = []                            // what can be heard in this picture
    private(set) var knocks: [Knock] = []                        // the same, for the things above, by their material
    private static let step: Float = 1.0 / 120, rub: Float = 0.6 // friction of a skin or leather on stone
    private var left: Float = 0, time: Float = 0

    init(_ balls: [Ball], things: [Thing] = [], hanging: [Hanging] = [], cloths: [Cloth] = [], lines: [Line] = []) {
        self.balls = balls; self.things = things; self.hanging = hanging; self.cloths = cloths; self.lines = lines
    }

    /// `feet`: where people stand, and how they move.
    mutating func update(_ dt: Float, _ place: some Footing, hero: some Mover, feet: [(at: V3, velocity: V3)] = [], mounting: Bool = false) {
        hits.removeAll(keepingCapacity: true); knocks.removeAll(keepingCapacity: true)
        time += dt
        let ahead = V3(-sin(hero.yaw), 0, -cos(hero.yaw))
        var bodies = [Body(at: hero.position + ahead * 0.16 + [0, 0.13, 0], wide: 0.1, velocity: hero.velocity), Body(at: hero.position - ahead * 0.1 + [0, 0.13, 0], wide: 0.1, velocity: hero.velocity)]
        bodies += feet.map { Body(at: $0.at + [0, 0.1, 0], wide: 0.14, velocity: $0.velocity) }
        // Only what is awake or within reach of a body is worked on; the rest sleeps and costs nothing.
        // Nothing here ever pushes back on the cat: a thing answers, and the cat goes on as the rules say.
        let near = balls.indices.filter { i in !balls[i].asleep || bodies.contains { simd_length($0.at - balls[i].at) < $0.wide + balls[i].kind.radius + 0.1 } }
        let nearThings = things.indices.filter { i in !things[i].asleep || bodies.contains { simd_length($0.at - things[i].at) < $0.wide + things[i].reach + 0.15 } }
        let nearHanging = hanging.indices.filter { i in !hanging[i].asleep || bodies.contains { simd_length($0.at - hanging[i].bob) < $0.wide + hanging[i].kind.reach + 0.15 } }
        let nearCloths = cloths.indices.filter { i in (cloths[i].awake && simd_length(bodies[0].at - cloths[i].middle) < 30) || bodies.contains { simd_length($0.at - cloths[i].middle) < $0.wide + cloths[i].reach + 0.2 } }
        if near.isEmpty && nearThings.isEmpty && nearHanging.isEmpty && nearCloths.isEmpty { return }
        left = min(left + dt, 0.1)
        while left >= Loose.step {
            left -= Loose.step
            for i in near { move(i, place, bodies) }
            for i in near { for j in balls.indices where j != i && (j > i || balls[j].asleep) { knock(i, j) } }
            for i in nearThings {
                if let rise = things[i].supportHeight, mounting || hero.position.y >= things[i].at.y + rise - 0.03 {
                    // Feet on top do not shove the prop sideways. Passers still can.
                    moveThing(i, place, Array(bodies.dropFirst(2)))
                } else { moveThing(i, place, bodies) }
            }
            for i in nearThings { for j in things.indices where j != i && (j > i || things[j].asleep) { bump(i, j) } }
            for i in near { for j in nearThings { bumpBall(i, j) } }
            for i in nearHanging { swing(i, bodies) }
            for i in nearCloths { flutter(i, bodies) }
        }
    }
    /// Correct residual overlap after a movable prop has had a chance to slide or tip.
    /// - Parameter hero: Grounded player. Leave landings, broken pottery and fallen objects alone.
    func separatePlayer(_ hero: inout Walker) {
        guard hero.state == .ground, !hero.mounting else { return }
        let feet = hero.position
        var blocking: [(V3, Float)] = []
        for item in things where !item.kind.fixed && !item.broken && !item.fallen {
            let delta = item.at - feet
            guard abs(delta.x) < 0.65, abs(delta.z) < 0.65,
                  delta.y < 0.28, delta.y + (item.supportHeight ?? item.kind.height) > 0.04 else { continue }
            blocking.append((item.at, item.reach))
        }
        if !blocking.isEmpty { hero.keepOut(of: blocking) }
    }

    /// The wind of the place, in metres a second: a slow breath with gusts, the same for everything loose.
    var wind: V3 {
        let gust = 0.55 + 0.45 * sin(time * 0.37) * sin(time * 0.11 + 1.7)
        return [sin(time * 0.05) * 0.8 + 0.6, 0, cos(time * 0.043) * 0.5] * (1.1 * gust)
    }
    /// Somebody puts back what rolled out of the neighbourhood, and mends and rights what
    /// broke or fell, when the cat is far enough not to see it happen.
    mutating func tidy(_ hero: V3) {
        for i in balls.indices where simd_length(balls[i].at - balls[i].home) > 30 && simd_length(balls[i].home - hero) > 25 { balls[i] = Ball(balls[i].kind, balls[i].home - [0, balls[i].kind.radius, 0]) }
        for i in things.indices where (things[i].broken || things[i].fallen) && simd_length(things[i].home - hero) > 25 {
            things[i] = Thing(things[i].kind, things[i].home, yaw: things[i].yaw)
        }
        for i in hanging.indices where !hanging[i].asleep && simd_length(hanging[i].anchor - hero) > 25 {
            hanging[i] = Hanging(hanging[i].kind, anchor: hanging[i].anchor, length: hanging[i].length, yaw: hanging[i].yaw)
        }
        for i in cloths.indices where cloths[i].slipped && simd_length(cloths[i].middle - hero) > 25 { cloths[i].reset() }
    }

    /// Sets one of them going.
    mutating func wake(_ i: Int, _ velocity: V3) { balls[i].velocity = velocity; balls[i].asleep = false; balls[i].still = 0 }
    /// A landing on an awning, or a hand through the washing.
    mutating func stirCloth(_ i: Int, _ velocity: V3) { cloths[i].stir(velocity) }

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

// MARK: - What tips, what hangs, what is cloth
//
// The numbers are the real thing's, as far as they are known (docs/realism.md): a clay pot of 30 cm
// with its earth weighs about 4 kg, a wooden crate 3, a plastic bucket well under 1. Friction on dry
// stone is from the usual tables (wood on stone 0.2-0.4, wood on concrete 0.62; clay and plastic are
// judged between those, and are marked as judged in the plan). A thing tips when its middle passes
// over the edge of its foot, and not before; a hanging thing is a pendulum, theta'' = -(g/L) sin theta
// with a little damping, so it settles in five to eight seconds as the plan asks.

extension Loose {
    enum Material: String { case clay, wood, plastic, metal, cloth }
    struct Knock { let material: Material, at: V3, speed: Float, broke: Bool }

    /// A pot, a jug, a crate, a bucket: it slides by its friction, rocks on its foot, tips over the
    /// edge, falls, and clay breaks. Its shape stands on its own zero, base in the middle.
    struct Thing {
        enum Kind: String, CaseIterable {
            case pot, jug, crate, bucket, chair, tank
            var material: Material { self == .crate ? .wood : self == .bucket || self == .chair ? .plastic : self == .tank ? .metal : .clay }
            var half: V2 { self == .crate ? [0.21, 0.16] : self == .bucket ? [0.15, 0.15] : self == .jug ? [0.085, 0.085] : self == .chair ? [0.22, 0.22] : self == .tank ? [0.28, 0.28] : [0.15, 0.15] } // half its foot
            var height: Float { self == .crate ? 0.32 : self == .bucket ? 0.3 : self == .jug ? 0.31 : self == .chair ? 0.8 : self == .tank ? 0.9 : 0.3 }
            var mass: Float { self == .crate ? 3 : self == .bucket ? 0.6 : self == .jug ? 2.2 : self == .chair ? 2.5 : self == .tank ? 40 : 4 }  // with earth, with oranges, empty, full of water
            var grip: (still: Float, sliding: Float) { // on dry stone
                switch self { case .crate: (0.45, 0.32); case .bucket: (0.35, 0.25); case .pot, .jug: (0.55, 0.42); case .chair: (0.35, 0.25); case .tank: (0.6, 0.5) }
            }
            var bounce: Float { self == .bucket ? 0.35 : self == .crate ? 0.18 : self == .tank ? 0.05 : 0.08 }   // of the speed it lands with
            var fixed: Bool { self == .tank }   // a full water tank does not move; it only answers with a knock
            var breaks: Float { material == .clay ? 5.4 : .infinity }                     // a fall of about 1.5 m
            var middle: Float { height * (self == .jug ? 0.42 : 0.48) }                   // where its weight sits
            /// The shape of tools/loose.py in short: its foot, and how high it is widest. It lies on these two.
            var outline: (foot: V2, wide: V2, up: Float, round: Bool) {
                switch self {
                case .pot: ([0.106, 0.106], [0.174, 0.174], 0.29, true)
                case .jug: ([0.05, 0.05], [0.086, 0.086], 0.115, true)
                case .bucket: ([0.111, 0.111], [0.158, 0.158], 0.29, true)
                case .crate: ([0.21, 0.16], [0.21, 0.16], 0.318, false)
                case .chair: ([0.256, 0.242], [0.276, 0.288], 0.8, false)
                case .tank: ([0.292, 0.292], [0.292, 0.292], 0.9, true)
                }
            }
        }
        let kind: Kind, home: V3
        var at: V3, yaw: Float, velocity = V3.zero
        var lean: V2 = [1, 0], angle: Float = 0, turning: Float = 0   // which way it tips, how far, how fast
        var fallen = false, broken = false, spilt = false, asleep = true
        fileprivate var still: Float = 1, fellFrom: Float = 0, hot: Float = 0
        init(_ kind: Kind, _ p: V3, yaw: Float = 0) { self.kind = kind; home = p; at = p; self.yaw = yaw }
        var supportHeight: Float? {
            guard !fallen, !broken, kind.fixed || asleep && abs(angle) < 0.02 else { return nil } // a knock does not move a full tank
            switch kind {
            case .chair: return 0.47
            case .crate, .tank: return kind.height
            case .bucket, .jug, .pot: return nil
            }
        }
        var reach: Float { max(kind.half.x, kind.half.y) }
        /// How far it must lean before its weight is over the edge of its foot and it cannot come back.
        var overEdge: Float { atan(reach / kind.middle) }
        /// Where and how it is drawn: it turns about the edge of its foot, the way it was pushed, and what has fallen lies on its side on the ground.
        var shown: (at: V3, turned: simd_quatf) {
            let c = cos(yaw), s = sin(yaw), o = kind.outline, far = min(angle / 1.35, 1)
            var way = V2(lean.x * c - lean.y * s, lean.x * s + lean.y * c)   // the push, as the thing itself feels it
            if !o.round { way = simd_normalize(way + ((abs(way.x) > abs(way.y) ? [way.x < 0 ? -1 : 1, 0] : [0, way.y < 0 ? -1 : 1]) - way) * far) }   // a box comes to lie on a side, not on a corner
            let foot = o.round ? o.foot.x : abs(way.x) * o.foot.x + abs(way.y) * o.foot.y, wide = o.round ? o.wide.x : abs(way.x) * o.wide.x + abs(way.y) * o.wide.y
            let tip = far * atan2(o.up, wide - foot), lift = max(foot * sin(tip), wide * sin(tip) - o.up * cos(tip)), out = V3(way.x * c + way.y * s, 0, way.y * c - way.x * s)
            return (at + out * (foot * (1 - cos(tip))) + [0, lift, 0], simd_quatf(angle: -tip, axis: [-out.z, 0, out.x]) * simd_quatf(angle: yaw, axis: [0, 1, 0]))
        }
        mutating func shove(_ speed: Float, toward dir: V2) { // for the tests, and a paw from the side
            lean = dir; turning += speed / max(kind.middle, 0.05) * 0.55; asleep = false; still = 0
        }
    }

    /// A jug, a lamp or a sign on a cord: a pendulum that the cat can brush, and the wind can stir.
    struct Hanging {
        enum Kind: String, CaseIterable {
            case jug, lamp, sign
            var material: Material { self == .sign ? .wood : self == .lamp ? .metal : .clay }
            var mass: Float { self == .jug ? 1.8 : self == .lamp ? 1.2 : 2.5 }
            var reach: Float { self == .sign ? 0.3 : 0.16 }
            var damping: Float { self == .sign ? 0.2 : 0.15 } // of critical: quiet again in five to eight seconds
        }
        let kind: Kind, anchor: V3, length: Float, yaw: Float
        var wall: V3?                   // where the iron arm that holds it is fixed
        var swing = V2.zero, speed = V2.zero, asleep = true
        fileprivate var hot: Float = 0  // angles from straight down, x and z
        init(_ kind: Kind, anchor: V3, length: Float, yaw: Float = 0) { (self.kind, self.anchor, self.length, self.yaw) = (kind, anchor, length, yaw) }
        var bob: V3 { anchor + [sin(swing.x) * cos(swing.y), -cos(swing.x) * cos(swing.y), sin(swing.y)] * length }
        var shown: (at: V3, turned: simd_quatf) {
            (bob, simd_quatf(angle: swing.x, axis: [0, 0, 1]) * simd_quatf(angle: -swing.y, axis: [1, 0, 0]) * simd_quatf(angle: yaw, axis: [0, 1, 0]))   // its cord always ends at the anchor
        }
        mutating func brush(_ velocity: V3) { speed += V2(velocity.x, velocity.z) / length; asleep = false }
    }

    /// A drying line: two iron posts with a rope on each side of them, or two arms from the wall under a window. `from` and `to` are their tops.
    struct Line {
        static let high: Float = 1.6, apart: Float = 0.2
        let from, to: V3
        var home = 0                                              // whose washing it is: two in the lane, the others at their windows
        var out: V3?                                              // from the wall, which is `off` behind the arms
        static let off: Float = 0.36
        var side: V3 { simd_normalize(V3(from.z - to.z, 0, to.x - from.x)) }
        /// The washing of a home, piece by piece along both ropes.
        var washing: [Cloth] {
            typealias Piece = (cut: Cloth.Cut, wide: Float, drop: Float, colour: V3, trim: V3?)
            let long = simd_length(to - from), along = (to - from) / long
            let white = V3(0.78, 0.77, 0.73), denim = V3(0.10, 0.16, 0.27), black = V3(0.035, 0.037, 0.045)
            let (front, back): ([Piece], [Piece]) = switch home {
            case 0: ([(.shirt, 0.92, 0.70, white, nil), (.trousers, 0.40, 1.02, denim, nil), (.shirt, 0.62, 0.48, white, [0.46, 0.09, 0.06]), (.socks, 0.40, 0.33, black, [0.30, 0.30, 0.31])],
                     [(.square, 1.28, 1.10, white, nil), (.square, 0.6, 0.86, [0.27, 0.36, 0.38], white)])
            case 1: ([(.trousers, 0.42, 1.04, black, nil), (.shirt, 0.92, 0.72, [0.36, 0.47, 0.62], nil), (.trousers, 0.27, 0.56, [0.36, 0.29, 0.19], nil), (.shirt, 0.58, 0.44, [0.60, 0.42, 0.08], nil)],
                     [(.square, 1.32, 1.08, [0.66, 0.68, 0.72], nil), (.square, 0.5, 0.70, white, [0.20, 0.30, 0.48])])
            case 2: ([(.shirt, 0.90, 0.68, [0.30, 0.10, 0.09], nil), (.trousers, 0.38, 0.94, [0.22, 0.21, 0.19], nil), (.socks, 0.38, 0.33, [0.42, 0.42, 0.42], black)], [(.square, 1.3, 0.62, white, nil)])
            case 3: ([(.shirt, 0.90, 0.70, white, nil), (.shirt, 0.90, 0.70, white, nil)], [(.square, 0.5, 0.84, [0.45, 0.31, 0.16], nil), (.trousers, 0.40, 1.0, black, nil)])
            default: ([(.shirt, 0.54, 0.42, [0.14, 0.33, 0.22], white), (.trousers, 0.26, 0.52, denim, nil), (.shirt, 0.50, 0.40, [0.62, 0.30, 0.33], nil), (.socks, 0.30, 0.20, white, [0.50, 0.16, 0.13])], [(.square, 0.62, 0.88, [0.60, 0.55, 0.42], [0.34, 0.14, 0.10])])
            }
            return [(front, Float(1)), (back, -1)].flatMap { row, sign -> [Cloth] in
                let gap = (long - row.reduce(0) { $0 + $1.wide * $1.cut.room }) / Float(row.count + 1)
                var at = gap
                return row.map { piece in
                    let room = piece.wide * piece.cut.room, a = from + side * sign * Line.apart + along * (at + (room - piece.wide) / 2), b = a + along * piece.wide
                    at += room + gap
                    return Cloth(.laundry, from: a, to: b, drop: piece.drop, colour: piece.colour, trim: piece.trim, cut: piece.cut)
                }
            }
        }
    }

    /// Laundry on its pegs, or an awning on its frame: points on threads, as the cape is made.
    /// The cat parts it by running through; a hard enough pull slips one end off its peg.
    struct Cloth {
        enum Kind: String, CaseIterable {
            case laundry, awning
            var across: Int { self == .laundry ? 12 : 10 }
            var down: Int { self == .laundry ? 9 : 5 }
            var weight: Float { self == .laundry ? 0.35 : 1.4 }   // kg, wet cotton against canvas
            var pegs: Bool { self == .laundry }                   // an awning is sewn to its frame
        }
        /// What a piece of washing is. It hangs and blows as a square of 12 by 9 threads, and only what lies inside its cut is drawn.
        enum Cut {
            case square, shirt, trousers, socks
            /// The threads it is pegged by: a shirt at the shoulders, trousers at the waist, every sock by itself.
            var pegs: [Int] { switch self { case .square: [0, 6, 12]; case .shirt: [3, 9]; case .trousers: [0, 12]; case .socks: [1, 4, 7, 10] } }
            /// The share of its width that it takes up on the rope: the sleeves fall.
            var room: Float { self == .shirt ? 0.84 : 1 }
            /// Where in the square, counted in threads, point `i` of row `j` is drawn.
            func place(_ i: Int, _ j: Int) -> V2 {
                let u = Float(i) / 12, far = abs(u - 0.5), way: Float = i < 6 ? -1 : 1
                switch self {
                case .square: return [Float(i), Float(j)]
                case .shirt: // the neck, two sleeves, and a straight body below the arms
                    let end: Float = [0.47, 0.47, 0.45][min(j, 2)], neck: Float = j == 0 && far < 0.1 ? 0.07 - far * 0.3 : 0
                    return [12 * (far <= 0.25 ? u : 0.5 + way * (j > 2 ? 0.25 : 0.25 + (far - 0.25) * 4 * (end - 0.25))), 9 * (j < 4 ? [neck, 0.1, 0.2, 0.28][j] : 0.28 + 0.12 * Float(j - 3))]
                case .trousers:
                    let t = Float(j - 3) / 6
                    return [12 * (j < 3 ? u : i == 6 ? 0.5 : 0.5 + way * simd_mix(0.07 * t, 0.5 - 0.09 * t, (far * 12 - 1) / 5)), 9 * (j < 4 ? [0, 0.05, 0.18, 0.3][j] : 0.3 + 0.7 * t)]
                case .socks: // the foot hangs to one side
                    return [12 * (Float(i / 3 * 3 + 1) / 12 + Float(i % 3 - 1) * 0.1 + 0.1 * max(0, Float(j) / 9 - 0.5) * 2), Float(j)]
                }
            }
            /// Between the legs, and between one sock and the next.
            func open(_ i: Int, _ j: Int) -> Bool { self == .trousers ? j > 2 && (i == 5 || i == 6) : self == .socks && i % 3 == 2 }
        }
        let kind: Kind, home: [V3], colour: V3, across: Int, down: Int, cut: Cut
        var trim: V3?                                             // woven bands near both ends, the stripes of a shirt, the other pair of socks
        fileprivate(set) var points: [V3], slipped = false
        fileprivate var was: [V3], pinned: [Bool], still: Float = 1
        fileprivate let pinned0: [Bool]
        var awake: Bool { still < 0.6 }
        var middle: V3 { points[points.count / 2] }
        var reach: Float { simd_length(home[home.count - 1] - home[0]) / 2 }
        /// `topLeft` to `topRight` is the line it hangs from; it falls `drop` metres below it.
        init(_ kind: Kind, from a: V3, to b: V3, drop: Float, colour: V3 = [0.85, 0.83, 0.78], trim: V3? = nil, cut: Cut = .square) {
            self.kind = kind; self.colour = colour; self.trim = trim; self.cut = cut; across = kind.across; down = kind.down
            let side = simd_normalize(V3(a.z - b.z, 0, b.x - a.x)), wide = simd_length(b - a)
            let n = kind.across + 1
            home = (0...kind.down).flatMap { j in (0...kind.across).map { i in
                // cotton sags between its pegs and falls in folds
                let u = Float(i) / Float(kind.across), v = Float(j) / Float(kind.down)
                let sag = (cut == .square ? 0.03 * abs(sin(2 * .pi * u)) : 0.014 * sin(.pi * u)) * (1 - 0.6 * v), fold: Float = j == 0 ? 0 : (cut == .square ? 0.035 : 0.016) * (0.3 + 0.7 * v) * sin(5 * .pi * u + drop * 9)
                let out = abs(u - 0.5) - 0.25
                if cut == .shirt, out > 0 { // a sleeve falls from the shoulder, and its end turns with it
                    let arm = (b - a) / wide * (u < 0.5 ? -1 : 1), t = out * 4, hang = simd_normalize(simd_mix(V3(0, -1, 0), arm * -0.64 - [0, 0.77, 0], V3(repeating: t)))
                    return (a + b) / 2 + arm * wide * 0.25 + (arm * 0.77 - [0, 0.64, 0]) * out * wide + hang * drop * v + side * (fold + 0.012 * t)
                }
                return simd_mix(a, b, V3(repeating: u)) + side * fold + [0, -sag - drop * v, 0]
            } }
            points = home; was = home
            pinned = home.indices.map { k in k < n && (!kind.pegs || cut.pegs.contains(k)) }
            pinned0 = pinned
        }
        /// A cloth already laid out, point by point: an awning over its frame, pinned round its edge.
        init(_ kind: Kind, grid: [V3], across: Int, down: Int, pinned: [Bool], colour: V3 = [0.72, 0.5, 0.34]) {
            self.kind = kind; home = grid; points = grid; was = grid
            self.across = across; self.down = down; self.pinned = pinned; pinned0 = pinned; self.colour = colour; cut = .square
        }
        /// What colour it has at point `i` of a row: bands near both ends of a towel, stripes across a shirt, two pairs of socks.
        func colour(_ i: Int, _ row: Int) -> V3 {
            guard let trim else { return colour }
            switch cut {
            case .square: return [1, 2, down - 3, down - 2].contains(row) ? trim : colour
            case .shirt: return row % 2 == 0 ? trim : colour
            case .socks: return i > 5 ? trim : colour
            case .trousers: return colour
            }
        }
        /// Where point `i` of row `j` of the cut is now.
        func drawn(_ i: Int, _ j: Int) -> V3 {
            let at = cut.place(i, j), a = min(Int(at.x), across - 1), b = min(Int(at.y), down - 1), k = b * (across + 1) + a, x = V3(repeating: at.x - Float(a))
            return simd_mix(simd_mix(points[k], points[k + 1], x), simd_mix(points[k + across + 1], points[k + across + 2], x), V3(repeating: at.y - Float(b)))
        }
        /// The triangles of the grid, the same for every cloth of its kind.
        var indices: [UInt32] {
            let n = across + 1
            return (0..<down).flatMap { j in (0..<across).flatMap { i in
                let a = UInt32(j * n + i), b = a + UInt32(n); return [a, b, a + 1, a + 1, b, b + 1]
            } }
        }
        mutating func stir(_ velocity: V3) { for i in points.indices where !pinned[i] { was[i] -= velocity * Loose.step }; still = 0 }
        /// Somebody pegs it up again, whole, when the cat is not there to see.
        mutating func reset() { points = home; was = home; pinned = pinned0; slipped = false; still = 1 }
    }

    // MARK: how they move

    private mutating func moveThing(_ i: Int, _ place: some Footing, _ bodies: [Body]) {
        let h = Loose.step, g: Float = 9.81
        var t = things[i]; defer { things[i] = t }
        if t.broken { t.asleep = true; return }
        // paws and shoes: the thing gives way by its weight against a cat's, and never stops the cat
        for body in bodies {
            let d = V2(t.at.x - body.at.x, t.at.z - body.at.z), l = simd_length(d), near = body.wide + t.reach
            guard l < near, l > 1e-4, abs(body.at.y - t.at.y) < t.kind.height + 0.2 else { continue }
            let n = d / l, closing = simd_dot(V2(t.velocity.x - body.velocity.x, t.velocity.z - body.velocity.z), n)
            if !t.kind.fixed { t.at += V3(n.x, 0, n.y) * (near - l) * 0.6 }
            guard closing < 0 else { continue }
            let share = t.kind.fixed ? 0 : 4 / (4 + t.kind.mass)   // a cat is about 4 kg
            t.velocity += V3(n.x, 0, n.y) * (-closing * share)
            if t.hot <= 0 { t.shove(-closing * share * (t.fallen ? 0.2 : 1), toward: n); t.hot = 0.3 }
            if closing < -0.8 { knocks.append(Knock(material: t.kind.material, at: t.at, speed: -closing, broke: false)) }
        }
        if t.hot > 0 { t.hot -= h }
        if t.asleep { return }
        let floor = place.floor([t.at.x, t.at.z], below: t.at.y + 0.05)
        if t.at.y > floor + 0.02 || t.velocity.y != 0 {   // in the air: off a roof, off a stand
            if t.velocity.y == 0 { t.fellFrom = t.at.y }
            t.velocity.y -= g * h; t.at += t.velocity * h; t.angle = min(t.angle + t.turning * h, 1.5)
            if t.at.y <= floor {
                let hit = -t.velocity.y; t.at.y = floor
                if hit > t.kind.breaks { t.broken = true; t.spilt = true; knocks.append(Knock(material: t.kind.material, at: t.at, speed: hit, broke: true)); return }
                t.velocity.y = hit > 1 ? hit * t.kind.bounce : 0
                if hit > 0.7 { knocks.append(Knock(material: t.kind.material, at: t.at, speed: hit, broke: false)) }
                if t.angle > t.overEdge { t.fallen = true; t.spilt = t.kind.material == .clay || t.kind == .bucket }
            }
            return
        }
        t.at.y = floor
        // sliding: friction eats the speed, by the material; a slope pulls only past its grip
        let e: Float = 0.08
        let slope = V2(place.floor([t.at.x + e, t.at.z], below: t.at.y + 0.05) - place.floor([t.at.x - e, t.at.z], below: t.at.y + 0.05),
                       place.floor([t.at.x, t.at.z + e], below: t.at.y + 0.05) - place.floor([t.at.x, t.at.z - e], below: t.at.y + 0.05)) / (2 * e)
        if simd_length(slope) > t.kind.grip.still, !t.fallen { t.velocity -= V3(slope.x, 0, slope.y) * g * h }
        let flat = V2(t.velocity.x, t.velocity.z), speed = simd_length(flat)
        if speed > 0 {
            let left = max(0, speed - t.kind.grip.sliding * g * h)
            t.velocity.x = flat.x / speed * left; t.velocity.z = flat.y / speed * left
        }
        t.at += V3(t.velocity.x, 0, t.velocity.z) * h
        var foot = t.at + [0, t.reach, 0]
        _ = place.push(&foot, radius: t.reach, step: 0.05)
        if foot.x != t.at.x || foot.z != t.at.z {
            let out = V2(foot.x - t.at.x, foot.z - t.at.z), l = max(simd_length(out), 1e-5), into = simd_dot(flat, out / l)
            t.at.x = foot.x; t.at.z = foot.z
            if into < 0 { t.velocity += V3(out.x / l, 0, out.y / l) * (-into * (1 + t.kind.bounce)); knocks.append(Knock(material: t.kind.material, at: t.at, speed: -into, broke: false)) }
        }
        // rocking on the edge of its foot: gravity pulls it back until its middle is over the edge
        if !t.fallen {
            let r = hypot(t.reach, t.kind.middle)
            t.turning += (g / r) * sin(t.angle - t.overEdge) * h - t.turning * 0.35 * h
            t.angle += t.turning * h
            if t.angle <= 0 {
                if t.turning < -0.9 { knocks.append(Knock(material: t.kind.material, at: t.at, speed: -t.turning * r, broke: false)) }
                t.angle = 0; t.turning = -t.turning * (t.kind.material == .clay ? 0.22 : 0.35)
                if abs(t.turning) < 0.25 { t.turning = 0 }
            }
            if t.angle > 1.35 { t.fallen = true; t.spilt = t.kind.material == .clay || t.kind == .bucket; t.angle = 1.35; t.turning = -t.turning * t.kind.bounce; knocks.append(Knock(material: t.kind.material, at: t.at, speed: abs(t.turning) + 1, broke: false)) }
        } else if t.turning != 0 || t.angle < 1.35 {
            t.turning += g * h * 2; t.angle = min(1.35, t.angle + t.turning * h)
            if t.angle == 1.35 { t.turning = 0 }
        }
        let quiet = simd_length(V2(t.velocity.x, t.velocity.z)) < 0.03 && abs(t.turning) < 0.05
        t.still = quiet ? t.still + h : 0
        if t.still > 0.5 { t.asleep = true; t.velocity = .zero; t.turning = 0 }
    }

    /// Two things meet: they part by their weights, the lighter is shoved, and a hard
    /// enough meeting is heard. A fixed thing never gives.
    private mutating func bump(_ i: Int, _ j: Int) {
        var a = things[i], b = things[j]
        guard !a.broken, !b.broken, abs(a.at.y - b.at.y) < 0.5 else { return }
        let d = V2(b.at.x - a.at.x, b.at.z - a.at.z), l = simd_length(d), near = a.reach + b.reach
        guard l < near, l > 1e-4 else { return }
        let n = d / l, overlap = near - l
        let wa = a.kind.fixed ? 0 : 1 / a.kind.mass, wb = b.kind.fixed ? 0 : 1 / b.kind.mass
        guard wa + wb > 0 else { return }
        a.at -= V3(n.x, 0, n.y) * (overlap * wa / (wa + wb)); b.at += V3(n.x, 0, n.y) * (overlap * wb / (wa + wb))
        let closing = simd_dot(V2(a.velocity.x - b.velocity.x, a.velocity.z - b.velocity.z), n)
        if closing > 0 {
            let push = closing * 0.6
            a.velocity -= V3(n.x, 0, n.y) * (push * wa / (wa + wb)); b.velocity += V3(n.x, 0, n.y) * (push * wb / (wa + wb))
            if !a.kind.fixed { a.asleep = false; a.still = 0 }
            if !b.kind.fixed { b.asleep = false; b.still = 0 }
            if closing > 0.8 {
                if a.kind.mass < b.kind.mass { a.shove(closing * 0.4, toward: V2(-n.x, -n.y)) } else { b.shove(closing * 0.4, toward: n) }
                let light = a.kind.mass < b.kind.mass ? a : b
                knocks.append(Knock(material: light.kind.material, at: light.at, speed: closing, broke: false))
            }
        }
        things[i] = a; things[j] = b
    }
    /// A ball meets a thing: the ball bounces off by the thing's weight, a light thing answers.
    private mutating func bumpBall(_ i: Int, _ j: Int) {
        var ball = balls[i], thing = things[j]
        guard !thing.broken else { return }
        let d = V2(ball.at.x - thing.at.x, ball.at.z - thing.at.z), l = simd_length(d), near = ball.kind.radius + thing.reach
        guard l < near, l > 1e-4, abs(ball.at.y - thing.at.y) < thing.kind.height else { return }
        let n = d / l, closing = simd_dot(V2(ball.velocity.x - thing.velocity.x, ball.velocity.z - thing.velocity.z), n)
        ball.at += V3(n.x, 0, n.y) * (near - l)
        if closing < 0 {
            ball.velocity -= V3(n.x, 0, n.y) * (closing * (1 + ball.kind.bounce * 0.8))
            if !thing.kind.fixed, -closing > 0.8 { thing.shove(-closing * 4 / (4 + thing.kind.mass) * 0.5, toward: V2(-n.x, -n.y)) }
            if -closing > 0.8 { knocks.append(Knock(material: thing.kind.material, at: thing.at, speed: -closing, broke: false)) }
        }
        balls[i] = ball; things[j] = thing
    }

    private mutating func swing(_ i: Int, _ bodies: [Body]) {
        let h = Loose.step, g: Float = 9.81
        var s = hanging[i]; defer { hanging[i] = s }
        for body in bodies {
            let d = s.bob - body.at, l = simd_length(d), near = body.wide + s.kind.reach
            guard l < near, l > 1e-4 else { continue }
            let closing = simd_dot(-body.velocity, d / l)
            if closing < 0, s.hot <= 0 { s.brush(body.velocity * (4 / (4 + s.kind.mass))); s.hot = 0.4; if closing < -1 { knocks.append(Knock(material: s.kind.material, at: s.bob, speed: -closing, broke: false)) } }
        }
        if s.hot > 0 { s.hot -= h }
        if s.asleep { return }
        let w = sqrt(g / s.length), damp = 2 * s.kind.damping * w
        let stir = V2(wind.x, wind.z) * (0.12 / s.kind.mass)   // a sign catches the wind, a jug hardly
        s.speed += (-(g / s.length) * V2(sin(s.swing.x), sin(s.swing.y)) - s.speed * damp + stir / s.length) * h
        s.swing += s.speed * h
        if simd_length(s.swing) < 0.004, simd_length(s.speed) < 0.01 { s.swing = .zero; s.speed = .zero; s.asleep = true }
    }

    private mutating func flutter(_ i: Int, _ bodies: [Body]) {
        let h = Loose.step, g: Float = 9.81
        var c = cloths[i]; defer { cloths[i] = c }
        let n = c.across + 1, moved = c.points
        var pull: Float = 0
        for k in c.points.indices where !c.pinned[k] {
            let v = (c.points[k] - c.was[k]) * 0.985
            c.was[k] = c.points[k]
            let fall: V3 = V3(0, -g, 0) + wind * (1.2 / c.kind.weight)
            c.points[k] += v + fall * (h * h)
        }
        // the cat parts it: points are pushed out of its body, and the cloth never holds it back
        for body in bodies {
            for k in c.points.indices where !c.pinned[k] {
                let d = c.points[k] - body.at, l = simd_length(d), near = body.wide + 0.06
                if l < near, l > 1e-4 { c.points[k] += d / l * (near - l); pull = max(pull, simd_length(body.velocity)) }
            }
        }
        // threads keep their length, a few passes; canvas holds its shape harder than cotton
        for _ in 0..<(c.kind == .awning ? 4 : 3) {
            for j in 0...c.down { for i in 0...c.across {
                let k = j * n + i
                if i < c.across { thread(&c, k, k + 1) }
                if j < c.down { thread(&c, k, k + n) }
            } }
            for k in c.points.indices where c.pinned[k] { c.points[k] = c.home[k] }
        }
        // one end slips off its peg when the cat tears through, and then it hangs from the other
        if c.kind.pegs, !c.slipped, pull > 2.6 {
            let peg = c.cut.pegs.last ?? c.across
            c.slipped = true; c.pinned[peg] = false
            knocks.append(Knock(material: .cloth, at: c.home[peg], speed: pull, broke: false))
        }
        let drift = zip(c.points, moved).map { simd_length($0 - $1) }.max() ?? 0
        c.still = drift < 0.0004 && pull == 0 ? c.still + h : 0
    }
    private func thread(_ c: inout Cloth, _ a: Int, _ b: Int) {
        let rest = simd_length(c.home[a] - c.home[b]), d = c.points[b] - c.points[a], l = max(simd_length(d), 1e-6)
        let fix = d / l * (l - rest) / 2
        if !c.pinned[a] { c.points[a] += fix }
        if !c.pinned[b] { c.points[b] -= fix }
    }
}

// MARK: - Its own test, on flat stone, against the formulas
//
// Run from the linux player's `loose` command (one line there). Each line is a claim of
// docs/realism.md: a pendulum keeps its period and settles, a pot rocks back from a nudge and
// goes over from a shove, a crate slides as far as its friction says, clay breaks from a fall
// of more than about a metre and a half and not from less, laundry parts and slips a peg.

extension Loose {
    private struct Flat: Footing {
        func floor(_ p: V2, below y: Float) -> Float { 0 }
        func push(_ p: inout V3, radius: Float, step: Float) -> Place.Wall? { nil }
    }
    private struct Nobody: Mover {
        var position: V3 = [0, 0, 60], velocity = V3.zero, yaw: Float = 0
        var state = Walker.State.ground, events: [Walker.Event] = []
        func floor(_ p: V2, below y: Float) -> Float { 0 }
    }
    static func selfTest() -> [(name: String, ok: Bool, note: String)] {
        var out: [(String, Bool, String)] = []
        func run(_ loose: inout Loose, _ seconds: Float, hero: some Mover = Nobody()) {
            var t: Float = 0; while t < seconds { loose.update(1 / 60, Flat(), hero: hero); t += 1 / 60 }
        }
        // a hanging jug: period 2 pi sqrt(L/g), quiet again within eight seconds
        var hang = Loose([], hanging: [Hanging(.jug, anchor: [0, 2, 0], length: 0.5)])
        hang.hanging[0].brush([0.8, 0, 0])
        var crossings: [Float] = [], was: Float = 0, t: Float = 0, settled: Float = 0
        while t < 12 {
            hang.update(1 / 60, Flat(), hero: Nobody()); t += 1 / 60
            let s = hang.hanging[0].swing.x
            if was <= 0, s > 0 { crossings.append(t) }
            was = s
            if hang.hanging[0].asleep, settled == 0 { settled = t }
        }
        let period = crossings.count > 2 ? (crossings.last! - crossings[1]) / Float(crossings.count - 2) : 0
        let want = 2 * Float.pi * sqrt(0.5 / 9.81)
        out.append(("a hanging jug keeps its period", abs(period - want) / want < 0.04, "\(period) s against \(want)"))
        out.append(("and settles", settled > 0 && settled < 9, "quiet at \(settled) s"))
        // a pot: a nudge rocks and comes back, a shove takes it over its foot
        for (speed, falls) in [(Float(0.35), false), (Float(1.6), true)] {
            var pot = Loose([], things: [Thing(.pot, [0, 0, 0])])
            pot.things[0].shove(speed, toward: [1, 0]); run(&pot, 4)
            out.append(("a pot \(falls ? "shoved" : "nudged")", pot.things[0].fallen == falls && pot.things[0].asleep,
                        "angle \(pot.things[0].angle), fallen \(pot.things[0].fallen), asleep \(pot.things[0].asleep)"))
        }
        // a crate slides as far as its friction says: v^2 / (2 mu g), and a bucket, being plastic and light, further
        var slid: [Thing.Kind: Float] = [:]
        for kind in [Thing.Kind.crate, .bucket] {
            var box = Loose([], things: [Thing(kind, [0, 0, 0])])
            box.things[0].velocity = [2, 0, 0]; box.things[0].asleep = false; run(&box, 4)
            slid[kind] = box.things[0].at.x
            let want = 4 / (2 * kind.grip.sliding * 9.81)
            out.append(("a \(kind) slides by its friction", abs(box.things[0].at.x - want) / want < 0.15 && box.things[0].asleep,
                        "\(box.things[0].at.x) m against \(want)"))
        }
        out.append(("plastic slides further than wood", (slid[.bucket] ?? 0) > (slid[.crate] ?? 0), "\(slid)"))
        // clay breaks from a fall of two metres, and not from half a metre
        for (drop, breaks) in [(Float(0.5), false), (Float(2), true)] {
            var jug = Loose([], things: [Thing(.jug, [0, drop, 0])])
            jug.things[0].asleep = false; run(&jug, 3)
            out.append(("a jug falls \(drop) m", jug.things[0].broken == breaks, "broken \(jug.things[0].broken)"))
        }
        // laundry parts round the cat, and a fast tear slips one peg; a slow brush does not
        struct Cat: Mover {
            var position: V3, velocity: V3, yaw: Float = 0
            var state = Walker.State.ground, events: [Walker.Event] = []
            func floor(_ p: V2, below y: Float) -> Float { 0 }
        }
        for (speed, slips) in [(Float(1.2), false), (Float(3.4), true)] {
            var wash = Loose([], cloths: [Cloth(.laundry, from: [-0.5, 1.1, 0], to: [0.5, 1.1, 0], drop: 0.7)])
            wash.cloths[0].stir([0, 0, speed * 0.4])
            var cat = Cat(position: [0, 0.35, -0.5], velocity: [0, 0, speed]), parted: Float = 0
            for _ in 0..<90 {
                cat.position += cat.velocity / 60
                wash.update(1 / 60, Flat(), hero: cat)
                parted = max(parted, wash.cloths[0].points.map { abs($0.z) }.max() ?? 0)
            }
            out.append(("laundry at \(speed) m/s", parted > 0.12 && wash.cloths[0].slipped == slips,
                        "parted \(parted) m, peg slipped \(wash.cloths[0].slipped)"))
        }
        // an awning dips under a push and comes back, its frame holding every peg
        // the washing of five homes: each piece hangs free, between the posts, and touches neither the next one nor the ground
        for (home, long) in [(0, Float(2.33)), (1, 2.33), (2, 1.64), (3, 1.64), (4, 1.64)] {
            let line = Line(from: [0, Line.high, 0], to: [long, Line.high, 0], home: home), pieces = line.washing.map { c in (0...c.down).flatMap { j in (0...c.across).filter { !c.cut.open(min($0, c.across - 1), min(j, c.down - 1)) }.map { c.drawn($0, j) } } }
            let ends = pieces.map { p in (row: p[0].z > 0, low: p.map(\.x).min()!, high: p.map(\.x).max()!, foot: p.map(\.y).min()!, top: p.map(\.y).max()!) }
            let close = ends.indices.flatMap { i in ends.indices.filter { $0 > i && ends[i].row == ends[$0].row }.map { max(ends[$0].low - ends[i].high, ends[i].low - ends[$0].high) } }.min()!
            out.append(("washing of home \(home)", close > 0.01 && ends.allSatisfy { $0.low > 0 && $0.high < long && $0.foot > 0.35 && $0.top < Line.high + 0.01 },
                        "\(pieces.count) pieces, the closest two \(close) m apart, the lowest \(ends.map(\.foot).min()!) m over the ground"))
        }
        var shade = Loose([], cloths: [Cloth(.awning, from: [-0.8, 1.4, 0], to: [0.8, 1.4, 0], drop: 0.9)])
        shade.cloths[0].stir([0, -1.5, 0]); run(&shade, 6)
        let home = shade.cloths[0].home, back = zip(shade.cloths[0].points, home).map { simd_length($0 - $1) }.max() ?? 9
        out.append(("an awning settles on its frame", back < 0.08 && !shade.cloths[0].slipped, "furthest point \(back) m from home"))
        return out
    }
}
