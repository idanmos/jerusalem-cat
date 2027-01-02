import Foundation
import simd

/// The birds of a course: the white dove that leads the way and brings the cat back after a fall, and the pigeons on the roofs.
/// They move by the rules and numbers of animals.js, dove.js and life.js of the web game. First written by Gemini. How they look is in tools/birds.mjs.
struct Birds {
    /// Where a bird is and which of its shapes is seen. A wing is one shape for both sides, the left one mirrored.
    struct Look { var body = matrix_identity_float4x4, legs: float4x4?, wing: String? }

    private(set) var dove = Dove(), pigeons: [Pigeon] = []
    private var alarms: [Double] = []      // for each flock, the seconds since one of it took fright
    private(set) var fright: D3?           // a flock takes off here, in this picture

    /// Four flocks of five, always on the same roofs: far from the start, and not on the house at the end
    init(_ course: Course, number: Int) {
        var dice = Dice(state: UInt64(number) &* 977 &+ 5)
        let roofs = course.plats.enumerated().filter { $0 > 3 && $1.kind == .roof && !$1.side && $1 !== course.goal }.map(\.element)
        guard !roofs.isEmpty else { return }
        for k in 0..<4 {
            let q = roofs[Int((Double(k) + 0.4 + dice.roll() * 0.4) / 4 * Double(roofs.count))], side = dice.roll() < 0.5 ? 1.0 : -1
            alarms.append(0)
            var spots: [(x: Double, z: Double)] = []
            for _ in 0..<60 where spots.count < 5 { // each has room for itself
                let x = side * (0.45 + dice.roll() * 0.47) * q.halfX, z = (dice.roll() - 0.5) * q.halfZ * 1.3
                if spots.allSatisfy({ hypot($0.x - x, $0.z - z) > Pigeon.room }) { spots.append((x, z)) }
            }
            for (x, z) in spots {
                let at = q.world(x, z)
                pigeons.append(Pigeon(home: [at.x, q.y + q.slope * z, at.z], yaw: dice.roll() * 6, coat: Int(dice.roll() * 3), flock: k))
            }
        }
    }

    /// Lead fast jumps and turn back toward the route as the cat passes a kitten.
    /// - Parameters:
    ///   - dt: Elapsed simulation seconds.
    ///   - time: Course clock for the wing and hovering cycles.
    ///   - hero: Runner providing velocity, path and rescue state.
    ///   - cat: Visible position including landing correction.
    ///   - kitten: Nearby uncollected kitten to point out.
    mutating func update(_ dt: Double, time: Double, hero: Runner, at cat: D3, kitten: D3?) {
        // Estimate a quarter second of forward travel. Lateral input must not swing the guide.
        let scarf = cat + [sin(hero.face) * 0.3, 0, cos(hero.face) * 0.3]
        let steps = max(1, Int((dt * 60).rounded(.up))) // its spring is stiff: one long picture would throw it past the cat
        let forward = hero.along(hero.s + 9.5) - hero.along(hero.s)
        let length = max(0.1, hypot(forward.x, forward.z))
        let speed = max(0, (hero.v.x * forward.x + hero.v.z * forward.z) / length)
        let lead = min(6, speed * 0.25)
        var waypoint = hero.along(hero.s + 9.5 + lead)
        if let kitten {
            let offset = kitten - cat
            let ahead = (offset.x * forward.x + offset.z * forward.z) / length
            let weight = clamp((ahead - lead + 2) / 4)
            waypoint += (kitten - waypoint) * (weight * weight * (3 - 2 * weight))
        }
        // Start climbing on takeoff before the hero crosses the flight path.
        waypoint.y = max(waypoint.y, cat.y + max(0, hero.v.y) * 0.18)
        for _ in 0..<steps {
            dove.update(dt / Double(steps), time: time, hero: scarf, carries: hero.state == .carry, way: waypoint)
        }
        if hero.state == .carry {
            dove.grip(scarf + [0, 1.2 * hero.rescueRelease, 0], weight: hero.rescueGrip)
        }
        fright = nil
        for i in alarms.indices { alarms[i] = max(0, alarms[i] - dt) }
        for i in pigeons.indices {
            let k = pigeons[i].flock
            if pigeons[i].update(dt, time: time, hero: cat, alarm: alarms[k]) { alarms[k] = Pigeon.alarm; fright = pigeons[i].p }
        }
    }

    fileprivate static func place(_ p: D3, yaw: Double, pitch: Double, roll: Double = 0, size: Float) -> float4x4 {
        let turn = simd_quatf(angle: Float(yaw), axis: [0, 1, 0]) * simd_quatf(angle: Float(pitch), axis: [1, 0, 0]) * simd_quatf(angle: Float(roll), axis: [0, 0, 1])
        var m = float4x4(turn) * float4x4(diagonal: [size, size, size, 1])
        m.columns.3 = SIMD4(V3(SIMD3<Float>(p)), 1)
        return m
    }
}

struct Dove {
    static let size: Float = 0.62, hold = D3(0, 1.5, 0), strengths = [0.12, 0.6, 1.1], stages = 16 // as in tools/birds.mjs
    private(set) var p = D3.zero, carries = false
    private var v = D3.zero, yaw = 0.0, pitch = 0.1, bank = 0.0, climb = 0.0, beat = 1.0, phase = 0.0, here = false

    /// Match the claws to the moving scarf and release without carrying spring velocity into flight.
    /// - Parameters:
    ///   - scarf: Visible attachment point in course units.
    ///   - weight: Blend from free flight to contact.
    mutating func grip(_ scarf: D3, weight: Double) {
        p += (scarf + Self.hold - p) * weight
        v *= 1 - weight
    }

    /// Follow the guide target with a damped spring. Keep the faster rescue response independent.
    /// - Parameters:
    ///   - dt: Integration step in seconds.
    ///   - t: Course clock.
    ///   - hero: Scarf attachment point.
    ///   - carries: Whether the dove is lifting the hero.
    ///   - way: Anticipated route or kitten position.
    mutating func update(_ dt: Double, time t: Double, hero: D3, carries: Bool, way: D3) {
        self.carries = carries
        let goal = carries ? hero + Dove.hold : way + [sin(t * 0.8) * 1.7, 2.9 + sin(t * 1.3) * 0.35, cos(t * 0.8) * 1.2], d = goal - p
        if !here || hypot3(d.x, d.y, d.z) > 45 { (p, v, here) = (goal, .zero, true) }
        else { v += d * (dt * (carries ? 160 : 20)); v *= exp(-dt * (carries ? 15 : 6.5)); p += v * dt }
        let speed = hypot(v.x, v.z), to = speed > 0.6 ? atan2(-v.x, -v.z) : yaw, spin = clamp(atan2(sin(to - yaw), cos(to - yaw)) * 5, -3.4, 3.4)
        yaw += spin * dt
        bank = lerp(bank, clamp(spin * 0.24, -0.7, 0.7), ease(6, dt))
        climb = lerp(climb, v.y, ease(4, dt))
        beat = lerp(beat, carries ? 1.15 : climb < -0.4 && speed > 4 ? 0.12 : clamp(0.55 + climb * 0.12 + (speed < 3 ? 0.45 : 0), 0.4, 1.1), ease(5, dt))
        pitch = lerp(pitch, clamp(climb * 0.05 + (speed < 3 ? 0.42 : 0.06), -0.35, 0.6), ease(5, dt))
        phase = (phase + dt * (carries ? 34 : 25)).truncatingRemainder(dividingBy: 2 * .pi)
    }

    var look: Birds.Look {
        let strength = Dove.strengths.indices.min { abs(Dove.strengths[$0] - beat) < abs(Dove.strengths[$1] - beat) }!, stage = Int((phase / (2 * .pi) * Double(Dove.stages)).rounded()) % Dove.stages
        let rise = -(cos(phase) - 0.2) * 0.075 * beat * Double(Dove.size) // the body goes up as the wings go down
        return .init(body: Birds.place(p + [0, rise, 0], yaw: yaw, pitch: pitch, roll: bank, size: Dove.size), wing: "beat.\(strength).\(stage)")
    }
}

/// On its roof it stands, walks and pecks. When the cat comes near, the whole flock flies up, one a moment after the other, and comes home when it is quiet.
struct Pigeon {
    enum State { case peck, fly, home }
    static let alarm = 1.2, room = 1.25, size: Float = 0.5, hip: Float = 0.264, stages = 10
    let home: D3, coat: Int, flock: Int
    private(set) var p: D3, state = State.peck
    private var v = D3.zero, yaw: Double, pitch = 0.0, bank = 0.0, clock = 0.0, phase: Double, seed: Double, nerve: Double

    init(home: D3, yaw: Double, coat: Int, flock: Int) {
        (self.home, self.yaw, self.coat, self.flock, p) = (home, yaw, coat, flock, home)
        seed = abs(home.x * 7.3 + home.z * 3.1).truncatingRemainder(dividingBy: 6)
        (nerve, phase) = (seed / 6 * 0.35, seed)
    }

    /// Answers whether it is the first of its flock to take fright.
    mutating func update(_ dt: Double, time: Double, hero: D3, alarm: Double) -> Bool {
        let t = time + seed, near = hypot(hero.x - p.x, hero.z - p.z), quiet = hypot(hero.x - home.x, hero.z - home.z) > 13
        clock += dt
        switch state {
        case .peck:
            let mood = sin(t * 1.3), off = p - home
            pitch = lerp(pitch, mood > 0.6 ? -0.85 * abs(sin(t * 7)) : 0, ease(16, dt))
            if mood < -0.7, hypot3(off.x, off.y, off.z) < (Pigeon.room - 0.65) / 2 { p += [-sin(yaw) * dt * 0.4, 0, -cos(yaw) * dt * 0.4] }
            else if mood > 0.97 { yaw += dt * 2 }
            if alarm > 0, alarm < Pigeon.alarm - nerve {
                let away = 2.5 / max(near, 0.1)
                v = [(p.x - hero.x) * away, 4.4, (p.z - hero.z) * away]
                (state, clock) = (.fly, 0)
            }
            return alarm <= 0 && near < 5.2 && abs(p.y - hero.y) < 5
        case .fly:
            v.y += dt * (clock < 2.5 ? 1.4 : -1.2)
            let a = atan2(v.x, v.z) + dt * 0.7, s = min(11, hypot(v.x, v.z) + dt * 4)
            v = [sin(a) * s, v.y, cos(a) * s]
            if clock > 7 { if quiet { state = .home }; clock = 0 }
        case .home:
            let d = home - p, far = hypot3(d.x, d.y, d.z)
            if far < 0.25 { (p, v, state, clock) = (home, .zero, .peck, 0); return false }
            v += (d * (min(9, 1 + far * 0.9) / far) - v) * ease(2.5, dt)
            if far < 9, !quiet { v.y = 4; (state, clock) = (.fly, 0) }
        }
        p += v * dt
        phase = (phase + dt * 34).truncatingRemainder(dividingBy: 2 * .pi)
        let to = atan2(-v.x, -v.z), spin = atan2(sin(to - yaw), cos(to - yaw))
        yaw += spin * ease(9, dt)
        bank = lerp(bank, clamp(spin * 2, -0.6, 0.6), ease(6, dt))
        pitch = lerp(pitch, clamp(v.y * 0.13 + (hypot(v.x, v.z) < 3 ? 0.35 : 0), -0.3, 0.7), ease(8, dt)) // up on its tail when it starts and when it lands
        return false
    }

    var look: Birds.Look {
        guard state == .peck else { return .init(body: Birds.place(p + [0, 0.13, 0], yaw: yaw, pitch: pitch, roll: bank, size: Pigeon.size), wing: "flap.\(coat).\(Int((phase / (2 * .pi) * Double(Pigeon.stages)).rounded()) % Pigeon.stages)") }
        let hip = p + [0, Double(Pigeon.hip * Pigeon.size), 0]
        return .init(body: Birds.place(hip, yaw: yaw, pitch: pitch, size: Pigeon.size), legs: Birds.place(hip, yaw: yaw, pitch: 0, size: Pigeon.size))
    }
}
