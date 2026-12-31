import Foundation
import simd

/// The big animals of the Biblical Zoo, each kind in its own yard. They eat, walk over to somewhere else, and lift their heads to look at the cat that runs by.
/// Big bodies turn slowly. Flamingos stand in the shallow water. The yards are those of the web game: Data/Courses/10yards.json
struct Beasts {
    enum Kind: String, Decodable { case elephant, giraffe, zebra, rhino, flamingo, gazelle }
    struct Yard: Decodable { let kind: Kind, x, z, r: Double, n: Int }
    enum State { case eat, stroll, look }

    struct Beast {
        let kind: Kind, yard: Yard, size: Double
        fileprivate(set) var legs: Legs, mind = Mind(State.eat), attention = Attention()
        fileprivate var dice: Dice, patience: Double, seen = 0.0, goal = SIMD2<Double>.zero, phase: Double, gait = 0.0, down = 1.0, look = 0.0, up = 0.0
        var seenAs: Herds.Look { .init(p: legs.p, yaw: legs.yaw, pitch: 0, size: Float(size), pose: [Float(phase), Float(gait), kind == .elephant ? Float(up) : 0, Float((down * 511).rounded(.down) * 8 + look + 4)]) }
    }
    private(set) var all: [Beast] = []

    init(_ yards: [Yard], _ course: Course) {
        var dice = Dice(state: 41)
        for yard in yards {
            for _ in 0..<yard.n {
                let spots = (0..<14).compactMap { _ in Beasts.spot(yard, course, &dice) }
                guard let q = spots.first(where: { q in !all.contains { hypot($0.legs.p.x - q.x, $0.legs.p.z - q.y) < Beasts.room(yard.kind) } }) ?? spots.first else { continue }
                let own = yard.kind == .gazelle ? 0.87 : 1, young = dice.roll() < 0.2, size = own * (young ? 0.62 : 0.93 + dice.roll() * 0.12)
                all.append(Beast(kind: yard.kind, yard: yard, size: size, legs: Legs([q.x, Beasts.floor(q, yard.kind, course), q.y], yaw: dice.roll() * 6),
                                 dice: Dice(state: UInt64(dice.roll() * 1e9) + 1), patience: 2 + dice.roll() * 9, phase: dice.roll() * 6))
            }
        }
    }

    /// Whether this kind can stand there: flamingos wade near the shore, the others keep dry
    private static func holds(_ q: SIMD2<Double>, _ yard: Yard, _ course: Course) -> Bool {
        guard hypot(q.x - yard.x, q.y - yard.z) < yard.r - 1.6, course.height(q.x, q.y) > -90 else { return false }
        let wet = course.water(q.x, q.y) != nil
        guard yard.kind == .flamingo else { return !wet }
        let shore = [SIMD2(3.0, 0), [-3, 0], [0, 3], [0, -3]].contains { course.water(q.x + $0.x, q.y + $0.y) == nil }
        return wet && shore
    }
    private static func floor(_ q: SIMD2<Double>, _ kind: Kind, _ course: Course) -> Double {
        let ground = course.height(q.x, q.y)
        return kind == .flamingo ? max(ground, (course.water(q.x, q.y) ?? -99) - 0.3) : ground
    }
    private static func spot(_ yard: Yard, _ course: Course, _ dice: inout Dice) -> SIMD2<Double>? {
        for _ in 0..<80 {
            let a = dice.roll() * 2 * .pi, d = dice.roll().squareRoot() * yard.r, q = SIMD2(yard.x + sin(a) * d, yard.z + cos(a) * d)
            if holds(q, yard, course) { return q }
        }
        return nil
    }
    private static func room(_ kind: Kind) -> Double { switch kind { case .elephant: 3.2; case .giraffe: 2.4; case .rhino: 2.8; case .zebra: 1.7; default: 0.75 } }
    private static let pace: [Kind: (top: Double, stride: Double, turns: Double)] = [ // metres a second, how fast the legs go for a metre, and how fast it can turn
        .elephant: (0.9, 2.2, 0.5), .giraffe: (1.2, 1.9, 0.6), .zebra: (1.1, 4.6, 1.4), .rhino: (0.8, 4.2, 0.7), .flamingo: (0.45, 7.5, 1.6), .gazelle: (0.8, 6.4, 2.2)]

    mutating func update(_ s: Senses, _ course: Course) {
        for i in all.indices {
            guard let dt = all[i].attention.due(s.dt, far: s.far(all[i].legs.p)) else { continue }
            live(&all[i], s, dt, course)
        }
        for i in all.indices where all[i].legs.speed > 0.05 {    // room for each body
            let room = Beasts.room(all[i].kind)
            for j in all.indices where j != i && all[j].yard.x == all[i].yard.x {
                let d = SIMD2(all[i].legs.p.x - all[j].legs.p.x, all[i].legs.p.z - all[j].legs.p.z), l = max(0.01, hypot(d.x, d.y))
                if l < room { let off = d / l * min(room - l, s.dt * 0.8); all[i].legs.p.x += off.x; all[i].legs.p.z += off.y }
            }
        }
    }

    private func live(_ b: inout Beast, _ s: Senses, _ dt: Double, _ course: Course) {
        func ease(_ rate: Double) -> Double { 1 - exp(-rate * dt) }
        let near = s.far(b.legs.p), pace = Beasts.pace[b.kind]!, aside = b.legs.aside(s.cat)
        b.mind.pass(dt); b.seen -= dt
        var low = 0.0
        switch b.mind.state {
        case .eat:
            low = 1; b.legs.halt(dt)
            if b.seen <= 0, s.catRuns, near < b.yard.r + 14 { b.mind.enter(.look) }
            else if b.mind.clock > b.patience, let q = Beasts.spot(b.yard, course, &b.dice) { b.goal = q; b.mind.enter(.stroll) }
        case .stroll:
            low = 0.12
            let was = b.legs.p
            if b.legs.walk(to: b.goal, top: pace.top * b.size.squareRoot(), push: 0.8, brake: 2, turns: pace.turns, dt) || b.mind.clock > 16 { b.patience = 3 + b.dice.roll() * 9; b.mind.enter(.eat) }
            if !Beasts.holds([b.legs.p.x, b.legs.p.z], b.yard, course) { b.legs.p = was; b.patience = 1 + b.dice.roll() * 4; b.mind.enter(.eat) }
        case .look:
            b.legs.halt(dt)
            if abs(aside) > 0.9 { b.legs.turn(to: b.legs.facing(s.cat), by: pace.turns * 0.8 * dt) }
            if b.mind.clock > 5 || near > b.yard.r + 24 { b.seen = 7 + b.dice.roll() * 6; b.mind.enter(.eat) }
        }
        let looks = b.mind.state == .look
        b.down += (low - b.down) * ease(1.8)
        b.look += ((looks && abs(aside) < 1.7 ? aside : 0) - b.look) * ease(2.5)
        b.up += ((looks ? 1 : 0) - b.up) * ease(1.7)
        b.gait += (min(1, b.legs.speed / (pace.top * 0.5)) - b.gait) * ease(6)
        b.phase = (b.phase + b.legs.speed * dt * pace.stride / b.size).truncatingRemainder(dividingBy: 2 * .pi)
        b.legs.p.y += (Beasts.floor([b.legs.p.x, b.legs.p.z], b.kind, course) - b.legs.p.y) * ease(12)
    }
}
