import Foundation
import simd

/// The birds of the lakes in Gazelle Valley: ferruginous ducks, which breed there, and coots. They swim about, dive for food, and when the cat comes too near they run away over the water, wings beating.
struct WaterBirds {
    private(set) var all: [WaterBird] = []
    private(set) var fright: D3?       // one flees here, in this picture

    init(_ wild: Wild) {
        var dice = Dice(state: 4711)
        for (k, pond) in wild.ponds.enumerated() where pond.spots.count > 3 {
            let coots = pond.spots.count > 20 ? 4 : 0, pairs = pond.spots.count > 20 ? 2 : 1 // coots live on the main lake, ducks on every pond
            for i in 0..<coots + pairs * 2 {
                let kind: WaterBird.Kind = i < coots ? .coot : i % 2 == 0 ? .drake : .hen
                all.append(WaterBird(kind, pond: k, pond.spots, y: pond.y, at: Int(dice.roll() * Double(pond.spots.count)), &dice))
            }
        }
    }
    mutating func update(_ s: Senses, _ course: Course) {
        fright = nil
        for i in all.indices {
            guard let dt = all[i].attention.due(s.dt, far: s.far(all[i].p)) else { continue }
            if all[i].live(s.with(dt), course) { fright = all[i].p }
        }
    }
}

struct WaterBird {
    enum Kind: String { case drake, hen, coot }
    enum State { case swim, rest, dive, flee }
    struct Look { let body: float4x4, head: float4x4, wing: Double?, seen: Bool } // wing: how high the wings are, or nil when they are folded

    let kind: Kind, pond: Int
    var attention = Attention()
    private var mind: Mind<State>, legs: Legs, dice: Dice, goal: SIMD2<Double>, spots: [[Double]], level: Double, until: Double
    private var deep = 0.0, pitch = 0.0, beat = 0.0, bob = 0.0, look = 0.0, roll = 0.0, wasYaw = 0.0
    var p: D3 { legs.p }

    init(_ kind: Kind, pond: Int, _ spots: [[Double]], y: Double, at i: Int, _ from: inout Dice) {
        dice = Dice(state: UInt64(from.roll() * 1e9) + 1)
        (self.kind, self.pond, self.spots, level) = (kind, pond, spots, y)
        goal = [spots[i][0], spots[i][1]]
        legs = Legs([goal.x, y, goal.y], yaw: dice.roll() * 6); wasYaw = legs.yaw
        (mind, until) = (Mind(.rest), dice.roll() * 6)
    }

    /// Answers whether it starts to flee
    mutating func live(_ s: Senses, _ course: Course) -> Bool {
        let dt = s.dt, near = s.far(p), was = p
        mind.pass(dt)
        var fled = false, under = 0.0, tip = 0.0
        if mind.state != .flee, mind.state != .dive, near < 6, s.catRuns || near < 3 {
            // away from the cat, to the furthest place of its own water
            goal = far(from: s.cat); mind.enter(.flee); fled = true
        }
        switch mind.state {
        case .rest: // it looks around, or tidies its feathers
            legs.halt(dt, grip: 0.8)
            if mind.clock > until { goal = place(); mind.enter(.swim) }
        case .swim:
            let there = legs.walk(to: goal, top: near < 14 ? 0.8 : 0.4, push: 0.5, brake: 0.6, turns: 1.3, dt)
            if there || mind.clock > 25 { until = 2 + dice.roll() * 8; mind.enter(dice.roll() < 0.55 && near > 9 ? .dive : .rest); if mind.state == .dive { until = 4 + dice.roll() * 5; goal = place() } }
        case .dive: // both kinds dive for food: a small jump, head down, and up again a few metres on
            let t = mind.clock
            if t < 0.45 { tip = -1.1 * sin(t / 0.45 * .pi / 2); under = t < 0.2 ? -0.05 * sin(t / 0.2 * .pi) : (t - 0.2) * 1.4 }
            else if t < until { under = 0.6; tip = -0.3; _ = legs.walk(to: goal, top: 0.7, push: 1, brake: 1, turns: 2, dt) }
            else if t > until + 0.3 { until = 1 + dice.roll() * 4; mind.enter(.rest) }
        case .flee:
            let there = legs.walk(to: goal, top: kind == .coot ? 4.2 : 5, push: 7, brake: 3, turns: 5, dt)
            if there || mind.clock > 6 { until = 3; mind.enter(.rest) }
        }
        if course.water(p.x, p.z) == nil { legs.p = was; goal = place(); if mind.state == .flee { goal = far(from: s.cat) } } // the shore, or a stone of the way
        let runs = mind.state == .flee && legs.speed > 1.6
        beat = runs ? beat + dt * 2 * .pi * 7 : 0
        deep += (under - deep) * ease(under > deep ? 14 : 7, dt)
        pitch += ((runs ? 0.32 : tip) - pitch) * ease(12, dt)
        // it leans into its turns a little, and the water rocks it gently, each by its own place
        let yawRate = dt > 0 ? Legs.short(legs.yaw - wasYaw) / dt : 0; wasYaw = legs.yaw
        roll += (clamp(-yawRate * 0.10, -0.16, 0.16) + sin(s.time * 1.25 + p.x * 0.7 + p.z) * 0.018 * (kind == .coot ? 0.5 : 1) - roll) * ease(3, dt)
        bob += dt * legs.speed * 2 * .pi / 0.22 // a coot nods with every stroke of its feet
        look += ((near < 14 && abs(legs.aside(s.cat)) < 2 ? clamp(legs.aside(s.cat), -1.2, 1.2) : mind.state == .rest ? sin(mind.clock * 0.9) * 0.8 : 0) - look) * ease(4, dt)
        legs.p.y = level - deep + (runs ? 0.07 + 0.02 * sin(beat) : 0.008 * sin(s.time * 1.7 + p.x * 0.7 + p.z))
        return fled
    }
    private mutating func place() -> SIMD2<Double> { // somewhere not far on the same water
        for _ in 0..<12 { let q = spots[Int(dice.roll() * Double(spots.count))]; if hypot(q[0] - p.x, q[1] - p.z) < 14 { return [q[0], q[1]] } }
        return [p.x, p.z]
    }
    private func far(from q: D3) -> SIMD2<Double> {
        let best = spots.filter { hypot($0[0] - p.x, $0[1] - p.z) < 26 }.max { hypot($0[0] - q.x, $0[1] - q.z) < hypot($1[0] - q.x, $1[1] - q.z) } ?? spots[0]
        return [best[0], best[1]]
    }

    var seen: Look {
        let turn = simd_quatf(angle: Float(legs.yaw), axis: [0, 1, 0]) * simd_quatf(angle: Float(pitch), axis: [1, 0, 0]) * simd_quatf(angle: Float(roll), axis: [0, 0, 1]), body = float4x4(turn, at: V3(SIMD3<Float>(p)))
        let nod = kind == .coot && mind.state != .dive ? Float(sin(bob)) * 0.016 * Float(min(1, legs.speed * 4)) : 0
        let head = body * float4x4(simd_quatf(angle: Float(-0.6 * roll), axis: [0, 0, 1]) * simd_quatf(angle: Float(look), axis: [0, 1, 0]), at: WaterBird.neck + [0, 0, nod])   // the head counter-rolls, so the gaze stays level
        return Look(body: body, head: head, wing: mind.state == .flee && legs.speed > 1.6 ? sin(beat) : nil, seen: deep < 0.3)
    }
    static let neck = V3(0, 0.075, -0.11) // as in tools/waterbirds.py
}
