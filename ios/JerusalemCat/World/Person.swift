import Foundation
import simd

/// Somebody of the neighbourhood, who has somewhere to go: from door to door, a word with a neighbour on the way, a look at the cat.
/// Going in and coming out happen where the cat is not beside the door. Whoever has met the cat before sees it from further away, and waves sooner.
struct Person {
    enum State { case home, walk, stand, notice, talk }

    let size: Float
    private(set) var position: V3
    private(set) var yaw: Float
    private(set) var speed: Float = 0
    private(set) var stride: Float = 0      // where in the step the legs are
    private(set) var wave: Float = 0, head: Float = 0
    private(set) var stepped = false
    private(set) var state = State.stand
    private(set) var met = 0                // how often the cat came to them
    private(set) var arrived = 0            // how many doors they have reached
    private let friendly: Bool, phase: Float, pace: Float
    private var clock: Float = 0, wait: Float, bored: Float = 0, chatty: Float
    private var door: Int?, partner: V3?, stuck: Float = 0
    private var aim: V2?, looked: Float = 0 // where the way leads now; looked up three times a second

    var isOut: Bool { state != .home }
    var figure: Figure { Figure(position: position, yaw: yaw, size: size, stride: stride, speed: speed, wave: wave, head: head, isOut: isOut) }
    var canTalk: Bool { (state == .walk || state == .stand) && chatty <= 0 }

    init(at p: V2, place: Place, size: Float, met: Int = 0) {
        self.size = size; self.met = met
        position = [p.x, place.ground(p), p.y]
        yaw = .random(in: -3...3); friendly = .random(in: 0...1) < 0.6; phase = .random(in: 0...6); stride = phase
        pace = .random(in: 1.0...1.35)      // metres a second: people walk at 1.2 to 1.4, older ones slower
        wait = .random(in: 0.5...4); chatty = .random(in: 5...20)
    }

    private mutating func enter(_ s: State, for time: Float = 0) { state = s; clock = 0; wait = time }

    /// How much of the neighbourhood is out at this hour: quiet deep night, the morning
    /// going out, a full afternoon and evening, thinning after ten. Solar time.
    static func outShare(hour: Float) -> Float {
        switch hour { case 5..<7: 0.35; case 7..<10: 0.8; case 10..<17: 1; case 17..<22: 0.9; case 22..<24: 0.45; default: 0.15 }
    }
    /// Checks the segment from the resident's eyes to the cat's head.
    /// - Parameters:
    ///   - hero: Cat's foot position.
    ///   - place: Solid geometry, with the camera's see-through fence rules.
    /// - Returns: Whether the line of sight is clear at the sampling resolution.
    private func canSee(_ hero: V3, in place: Place) -> Bool {
        let eye = position + V3(0, 1.52 * size, 0)
        let ray = hero + V3(0, 0.18, 0) - eye
        let steps = max(1, Int(ceil(simd_length(ray) / 0.14)))
        for i in 1..<steps {
            if place.blocked(eye + ray * (Float(i) / Float(steps)), eye: true) { return false }
        }
        return true
    }

    /// Advances movement and checks visibility at intervals while watching the cat.
    /// - Parameters:
    ///   - dt: Elapsed seconds.
    ///   - place: Street geometry.
    ///   - lanes: Pedestrian routes.
    ///   - hero: Cat's foot position.
    ///   - others: Other pedestrians to avoid.
    ///   - hour: Local solar hour.
    ///   - out: Whether this resident should come outside.
    mutating func update(_ dt: Float, _ place: Place, _ lanes: Lanes, hero: V3, others: [V3], hour: Float = 14.4, out: Bool = true) {
        clock += dt; bored -= dt; chatty -= dt; stepped = false
        let here = V2(position.x, position.z), cat = V2(hero.x, hero.z) - here, near = simd_length(cat), facing = atan2(-cat.x, -cat.y)
        let knows = met > 1, sees: Float = knows ? 10 : 7
        if state == .walk || state == .stand, bored <= 0, near < sees, abs(hero.y - position.y) < 4 {
            bored = 0.16
            if canSee(hero, in: place) {
                enter(.notice)
                if near < 5 { met += 1 }
            }
        }
        var top: Float = 0, waving: Float = 0, look = sin(clock * 0.7 + phase) * 0.35
        switch state {
        case .home:                                              // behind the door, for a while
            speed = 0; wave = 0
            if out, clock > wait, near > 12, let door, !others.contains(where: { simd_length(V2($0.x, $0.z) - lanes.doors[door].at) < 1.2 }) { let d = lanes.doors[door]; position = [d.at.x, place.ground(d.at), d.at.y]; yaw = d.yaw; self.door = nil; enter(.stand, for: 1.2) }
            return
        case .stand:
            if clock > wait { choose(lanes, from: here); enter(.walk) }
        case .walk:
            looked -= dt
            if looked <= 0 { looked = 0.33; aim = door.flatMap { lanes.ahead(from: here, to: $0, place) } }
            guard let door, let goal = aim else { self.door = nil; enter(.stand, for: 2); break }
            var way = goal - here
            let far = simd_length(way)
            if simd_length(lanes.doors[door].at - here) < 0.45 {  // there: in, unless the cat stands beside it
                arrived += 1
                if near > 12 { enter(.home, for: .random(in: 8...40) / max(0.15, Person.outShare(hour: hour))) } else { self.door = nil; enter(.stand, for: .random(in: 3...7)) }
                break
            }
            way /= max(far, 1e-3)
            for o in others {                                    // a step aside for whoever comes the other way
                let d = here - V2(o.x, o.z), l = simd_length(d)
                guard l > 0.05, l < 1.6 else { continue }
                let aside = V2(-way.y, way.x) * 0.6, off: V2 = d / l + aside
                way += off * ((1.6 - l) * 1.7)
            }
            yaw += turn(from: yaw, to: atan2(-way.x, -way.y)) * ease(6, dt)
            top = pace * (near < 1.1 && simd_dot(cat, way) > 0 ? 0.25 : 1)
            stuck = speed < 0.15 ? stuck + dt : 0
            if stuck > 1.5 { stuck = 0; self.door = nil; enter(.stand, for: 1) }
        case .notice:
            if bored <= 0 {
                bored = 0.16
                guard near <= sees + 3, abs(hero.y - position.y) < 4, canSee(hero, in: place) else {
                    bored = 1
                    enter(door == nil ? .stand : .walk, for: 1)
                    break
                }
            }
            yaw += turn(from: yaw, to: facing) * ease(3, dt)
            look = clamp(turn(from: yaw, to: facing), -1, 1)
            let from: Float = knows ? 0.2 : 0.6
            waving = (friendly || knows) && clock > from && clock < from + 2.4 ? 1 : 0
            if clock > 3.6 || near > sees + 3 { bored = .random(in: 9...17); enter(door == nil ? .stand : .walk, for: 1) }
        case .talk:
            if let p = partner { yaw += turn(from: yaw, to: atan2(position.x - p.x, position.z - p.z)) * ease(4, dt) }
            look = sin(clock * 2.1 + phase) * 0.16
            waving = clock < 1.1 && friendly ? 0.8 : 0
            if clock > wait { chatty = .random(in: 25...60); partner = nil; enter(door == nil ? .stand : .walk, for: 0.5) }
        }
        speed += (top - speed) * ease(7, dt)
        let next = V2(position.x - sin(yaw) * speed * dt, position.z - cos(yaw) * speed * dt)
        // nobody walks into another: a step that brings them closer than two shoulders is not taken
        let free = !others.contains { let o = V2($0.x, $0.z), l = simd_length(next - o); return l < 0.6 && l < simd_length(here - o) }
        if speed > 0.02 { if free && place.open(next, wide: 0.27) { position = [next.x, lerp(position.y, place.ground(next), ease(14, dt)), next.y] } else { speed *= 0.5; yaw += dt * 2 } }
        let before = (stride / .pi).rounded(.down)
        stride += speed * dt * 4.1 / size
        stepped = speed > 0.4 && (stride / .pi).rounded(.down) > before
        wave += (waving - wave) * ease(6, dt)
        head += (look - head) * ease(5, dt)
    }

    /// Stops for a word with somebody.
    mutating func talk(to p: V3, for time: Float) { partner = p; enter(.talk, for: time) }

    /// Another door, neither the nearest nor the furthest.
    private mutating func choose(_ lanes: Lanes, from here: V2) {
        looked = 0
        door = lanes.doors.indices.shuffled().prefix(6).filter { let l = lanes.length(from: here, to: $0); return l > 9 && l < 70 }.first
    }
}
