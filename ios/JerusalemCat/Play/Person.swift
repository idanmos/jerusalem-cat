import Foundation
import simd

/// Someone on their way: walks, stops for a moment, notices the cat, and walks on. As Passer in people.js.
struct Person {
    private enum State { case pause, stroll, notice }

    let size: Float
    private(set) var position: V3
    private(set) var yaw: Float
    private(set) var speed: Float = 0
    private(set) var stride: Float = 0      // where in the step the legs are
    private(set) var wave: Float = 0, head: Float = 0
    private(set) var stepped = false
    private let friendly: Bool, phase: Float
    private var state = State.pause, clock: Float = 0, bored: Float = 0, goal = V2.zero

    init(at p: V2, place: Place, size: Float) {
        self.size = size
        position = [p.x, place.ground(p), p.y]
        yaw = .random(in: -3...3); friendly = .random(in: 0...1) < 0.6; phase = .random(in: 0...6); stride = phase
    }

    mutating func update(_ dt: Float, _ place: Place, hero: V3) {
        clock += dt; bored -= dt; stepped = false
        let d = V2(hero.x - position.x, hero.z - position.z), near = simd_length(d), facing = atan2(-d.x, -d.y)
        if state != .notice, bored <= 0, near < 7, abs(hero.y - position.y) < 4 { state = .notice; clock = 0 }
        var top: Float = 0, waving: Float = 0
        switch state {
        case .pause:
            if clock > 1 + phase * 0.5 { clock = 0; if let way = wayOn(place) { goal = way; state = .stroll } }
        case .stroll:
            let way = goal - V2(position.x, position.z), far = simd_length(way)
            yaw += turn(from: yaw, to: atan2(-way.x, -way.y)) * ease(6, dt)
            top = min(1.25, far * 2.4)
            if far < 0.3 || clock > 30 { state = .pause; clock = 0 }
        case .notice:
            yaw += turn(from: yaw, to: facing) * ease(3, dt)
            waving = friendly && clock > 0.5 && clock < 3 ? 1 : 0
            if clock > 3.6 || near > 10 { bored = .random(in: 9...17); state = .pause; clock = 0 }
        }
        speed += (top - speed) * ease(7, dt)
        let next = V2(position.x - sin(yaw) * speed * dt, position.z - cos(yaw) * speed * dt)
        if speed > 0.02 { if place.open(next, wide: 0.3) { position = [next.x, lerp(position.y, place.ground(next), ease(14, dt)), next.y] } else { speed = 0; state = .pause; clock = 0 } }
        let before = (stride / .pi).rounded(.down)
        stride += speed * dt * 4.1 / size
        stepped = speed > 0.4 && (stride / .pi).rounded(.down) > before
        wave += (waving - wave) * ease(6, dt)
        let aside = turn(from: yaw, to: facing)
        head += ((state == .notice ? clamp(aside, -1, 1) : sin(clock * 0.7 + phase) * 0.35) - head) * ease(5, dt)
    }

    /// The longest clear line out of a few guesses.
    private func wayOn(_ place: Place) -> V2? {
        let from = V2(position.x, position.z)
        var best: V2?, most: Float = 2
        for _ in 0..<7 {
            let a = Float.random(in: 0...(2 * .pi)), way = V2(sin(a), cos(a))
            var d: Float = 0
            while d < 22 { let q = from + way * (d + 0.6); if simd_length(q) > Place.reach + 4 || !place.open(q, wide: 0.45) || abs(place.ground(q) - place.ground(from + way * d)) > 0.35 { break }; d += 0.6 }
            if d > most { most = d; best = from + way * d * 0.9 }
        }
        return best
    }
}
