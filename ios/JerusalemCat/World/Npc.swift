import Foundation
import simd

/// What everything that lives here shares. Nothing is scenery and nothing runs in a loop: each has a mind of its own (what it is busy with, and since when), legs that take it somewhere,
/// and senses, by which it notices the cat and answers as the real one would. Plain Swift, tested on Linux.

/// What it can know in one step of time
struct Senses {
    let dt: Double, time: Double, cat: D3, catRuns: Bool
    /// on the ground, without height
    func far(_ p: D3) -> Double { hypot(cat.x - p.x, cat.z - p.z) }
    func with(_ dt: Double) -> Senses { Senses(dt: dt, time: time, cat: cat, catRuns: catRuns) }
}

/// What it is busy with
struct Mind<State: Equatable> {
    private(set) var state: State, clock = 0.0
    init(_ state: State) { self.state = state }
    mutating func enter(_ s: State) { (state, clock) = (s, 0) }
    mutating func pass(_ dt: Double) { clock += dt }
}

/// Where it stands, where it looks and how fast it goes. Yaw 0 looks along -z, as with everyone in the game.
struct Legs {
    var p: D3, yaw: Double
    private(set) var speed = 0.0
    init(_ p: D3, yaw: Double) { (self.p, self.yaw) = (p, yaw) }

    func facing(_ q: D3) -> Double { atan2(p.x - q.x, p.z - q.z) }
    /// how far it would have to turn to look there
    func aside(_ q: D3) -> Double { Legs.short(facing(q) - yaw) }
    static func short(_ a: Double) -> Double { atan2(sin(a), cos(a)) }

    mutating func turn(to a: Double, by most: Double) { yaw += clamp(Legs.short(a - yaw), -most, most) }
    mutating func halt(_ dt: Double, grip: Double = 9) { speed *= exp(-grip * dt); if speed < 0.02 { speed = 0 }; step(dt) }
    /// One step towards a place: `push` is how hard it speeds up, `brake` how hard it stops, both in m/s2, and it slows down in time. Answers whether it is there.
    mutating func walk(to q: SIMD2<Double>, top: Double, push: Double, brake: Double, turns: Double, _ dt: Double) -> Bool {
        let dx = q.x - p.x, dz = q.y - p.z, d = hypot(dx, dz)
        let wish = min(top, (brake * d).squareRoot(), max(0.4, d * 4))
        speed += clamp(wish - speed, -brake * dt, push * dt)
        if d > 0.05 { turn(to: atan2(-dx, -dz), by: turns * dt) }
        step(dt)
        return d < 0.35
    }
    private mutating func step(_ dt: Double) { p.x -= sin(yaw) * speed * dt; p.z -= cos(yaw) * speed * dt }
}

/// How often it thinks. Close by in every picture; out of sight every eighth, with all the time that passed since; far away not at all.
struct Attention {
    private var saved = 0.0, count = 0
    mutating func due(_ dt: Double, far: Double) -> Double? {
        if far > 300 { return nil }
        saved += dt; count += 1
        guard far < 140 || count % 8 == 0 else { return nil }
        defer { saved = 0 }
        return saved
    }
}
