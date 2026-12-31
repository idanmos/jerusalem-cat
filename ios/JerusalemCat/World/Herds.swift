import Foundation
import simd

/// The mountain gazelles of the valley. They graze, lift their heads when the cat comes, and when one runs the whole herd runs with it.
/// The states are those of gazelles.js in the web game. What was not so in nature is mended: both sexes have horns, herds are of 3 to 8 (mothers with their young, males by themselves,
/// or a lone male in his own land), a leap is a throw that falls as everything falls, and towards evening a herd runs just to get warm. Sources: TASKS.md
/// Where the wild animals of a place live: Data/Courses/<number>life.json, by tools/export.js
struct Wild: Decodable {
    struct Pond: Decodable { let y: Double, spots: [[Double]] }
    let herds: [[[Double]]]         // of each herd: where it grazes, and where it runs to
    let ponds: [Pond]               // open water, and places on it
}

struct Herds {
    struct Look { let p: D3, yaw: Double, pitch: Double, size: Float, pose: SIMD4<Float> }

    private(set) var all: [Gazelle] = []
    private(set) var start: D3?             // a herd starts to run here, in this picture
    private var herds: [Herd] = []
    private struct Herd { let meadows: [SIMD2<Double>]; var at = 0, alarm = 0.0, rest: Double }

    private static let kinds: [[Gazelle.Kind]] = [
        [.female, .female, .young, .female, .female, .young, .female], [.male, .male, .male, .male], [.female, .male, .female, .young, .female, .female], [.male], [.female, .young, .female, .female, .young],
    ]

    init(_ life: Wild, _ course: Course) {
        var dice = Dice(state: 77)
        for (k, meadows) in life.herds.enumerated() {
            herds.append(Herd(meadows: meadows.map { SIMD2($0[0], $0[1]) }, rest: 8 + dice.roll() * 25))
            for (i, kind) in Herds.kinds[k % Herds.kinds.count].enumerated() { // each has room for itself, around the middle
                let a = Double(i) * 2.4 + dice.roll() * 0.5, d = 2.1 * Double(i).squareRoot() + dice.roll() * 0.4
                all.append(Gazelle(kind, herd: k, place: [cos(a) * d, sin(a) * d], at: herds[k].meadows[0], course, &dice))
            }
        }
    }

    mutating func update(_ s: Senses, _ course: Course) {
        let hero = s.cat, dt = s.dt
        start = nil
        for k in herds.indices {
            herds[k].alarm = max(0, herds[k].alarm - dt)
            let m = herds[k].meadows[herds[k].at]
            guard herds[k].alarm == 0, hypot(m.x - hero.x, m.y - hero.z) < 110 else { continue }
            herds[k].rest -= dt
            let near = s.catRuns ? all.first { $0.herd == k && hypot3($0.p.x - hero.x, $0.p.y - hero.y, $0.p.z - hero.z) < 11 } : nil
            if let who = near ?? (herds[k].rest <= 0 ? all.first { $0.herd == k } : nil) {
                herds[k].at = (herds[k].at + 1) % herds[k].meadows.count
                (herds[k].alarm, herds[k].rest, start) = (6, 45, who.p)
            }
        }
        for i in all.indices {
            guard let dt = all[i].attention.due(dt, far: s.far(all[i].p)) else { continue }
            let h = herds[all[i].herd]
            all[i].live(s.with(dt), meadow: (h.at, h.meadows[h.at]), alarm: h.alarm, course)
        }
        // two that walk or run side by side keep a body's width between them
        for i in all.indices where all[i].moves {
            for j in all.indices where j != i && all[j].herd == all[i].herd {
                let d = SIMD2(all[i].p.x - all[j].p.x, all[i].p.z - all[j].p.z), l = max(0.01, hypot(d.x, d.y))
                if l < 1.5 { all[i].push(d / l * (1.5 - l) * min(1, dt * 9)) }
            }
        }
    }
}

struct Gazelle {
    enum Kind: String { case male, female, young }
    enum State { case graze, watch, wander, flee }
    static let g = 9.81

    let kind: Kind, herd: Int, place: SIMD2<Double>, size: Double
    var attention = Attention()
    private(set) var up = 0.0                                                        // off the ground, in a leap
    private var mind = Mind(State.graze), legs: Legs, dice: Dice, pitch = 0.0, calm: Double, nerve: Double, meadow = 0, goal = SIMD2<Double>.zero
    private var phase: Double, gait = 0.0, down = 1.0, look = 0.0                    // the legs, the head
    private var rise = 0.0, airtime = 0.0, leap = 0.0, strides = 1.0
    var p: D3 { legs.p }
    var flees: Bool { mind.state == .flee }
    var moves: Bool { legs.speed > 0.05 }

    init(_ kind: Kind, herd: Int, place: SIMD2<Double>, at m: SIMD2<Double>, _ course: Course, _ from: inout Dice) {
        dice = Dice(state: UInt64(from.roll() * 1e9) + 1)
        (self.kind, self.herd, self.place) = (kind, herd, place)
        size = (kind == .male ? 0.95 : kind == .female ? 0.87 : 0.68) * (0.97 + dice.roll() * 0.06) // about 60 cm to the shoulder: a judgement from their weight, 16 to 29 kg
        let q = m + place
        legs = Legs([q.x, course.height(q.x, q.y), q.y], yaw: dice.roll() * 6)
        (calm, nerve, phase) = (2 + dice.roll() * 7, 0.1 + dice.roll() * 0.6, dice.roll() * 6)
    }

    mutating func live(_ s: Senses, meadow m: (Int, SIMD2<Double>), alarm: Double, _ course: Course) {
        let dt = s.dt, near = s.far(p), home = m.1 + place
        func ease(_ rate: Double) -> Double { 1 - exp(-rate * dt) }
        mind.pass(dt)
        if !flees, meadow != m.0, alarm < 6 - nerve { mind.enter(.flee); meadow = m.0 }
        var low = 0.0
        switch mind.state {
        case .graze:
            low = 1; halt(dt)
            if near < 24 { mind.enter(.watch) }
            else if mind.clock > calm { let a = dice.roll() * 2 * .pi; goal = home + SIMD2(sin(a), cos(a)) * 2.4; mind.enter(.wander) }
        case .watch: // head up, eyes on the cat
            halt(dt)
            if near < 16 { legs.turn(to: legs.facing(s.cat), by: 1.2 * dt) }
            if near > 28 || mind.clock > 7 && near > 15 { calm = 2 + dice.roll() * 7; mind.enter(.graze) }
        case .wander:
            low = 0.6
            if near < 20 { mind.enter(.watch) }
            else if legs.walk(to: goal, top: 0.8, push: 2, brake: 14, turns: 2.5, dt) || mind.clock > 9 { calm = 3 + dice.roll() * 7; mind.enter(.graze) }
        case .flee:
            if legs.walk(to: home, top: 12.5 - nerve * 3, push: 9, brake: 14, turns: 4, dt), up == 0 { mind.enter(.watch) }
            jump(dt)
        }
        let speed = legs.speed, aside = legs.aside(s.cat)
        down += (low - down) * ease(mind.state == .graze ? 2.5 : 7)
        look += ((mind.state == .watch && abs(aside) < 2.2 ? clamp(aside, -1.6, 1.6) : 0) - look) * ease(5)
        gait += ((speed < 2.2 ? min(1, speed / 0.6) : 1 + min(1, (speed - 2.2) / 3)) - gait) * ease(12)
        let long = lerp(6.4, 1.6, clamp(gait - 1)) / size // so that a foot on the ground stays where it is
        phase = (phase + speed * dt * long * (up > 0 ? 0.35 : 1)).truncatingRemainder(dividingBy: 2 * .pi)
        let half = 0.35 * size, ax = sin(legs.yaw) * half, az = cos(legs.yaw) * half
        let slope = atan2(course.height(p.x - ax, p.z - az) - course.height(p.x + ax, p.z + az), 2 * half)
        legs.p.y = course.height(p.x, p.z) + up
        pitch += (slope * 0.7 + (up > 0 ? rise * 0.05 : 0) - pitch) * ease(10)
    }

    /// In flight a gazelle leaves the ground every few strides, and now and then goes straight up. It is thrown up, and falls.
    private mutating func jump(_ dt: Double) {
        if airtime > 0 {
            up += rise * dt - Gazelle.g * dt * dt / 2; rise -= Gazelle.g * dt
            leap = clamp(rise / (airtime * Gazelle.g / 2), -1, 1)
            if up <= 0 { (up, rise, airtime, strides) = (0, 0, 0, 1 + (dice.roll() * 3).rounded(.down)) }
        } else {
            leap *= exp(-14 * dt); strides -= legs.speed * dt / 3.2
            if strides <= 0, legs.speed > 6 { rise = dice.roll() < 0.3 ? 4.1 : 2.6; airtime = 2 * rise / Gazelle.g; up = 0.001 }
        }
    }
    private mutating func halt(_ dt: Double) { legs.halt(dt); leap *= exp(-14 * dt) }
    mutating func push(_ d: SIMD2<Double>) { legs.p.x += d.x; legs.p.z += d.y }

    var seen: Herds.Look { .init(p: p, yaw: legs.yaw, pitch: pitch, size: Float(size), pose: [Float(phase), Float(gait), Float(leap), Float((down * 511).rounded(.down) * 8 + look + 4)]) }
}
