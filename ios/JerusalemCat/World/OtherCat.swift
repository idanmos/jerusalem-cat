import Foundation
import simd

/// A street cat. It sits, strolls to another corner, looks at the hero, answers a meow, and makes way when the hero comes running.
struct StreetCat {
    private(set) var walker: Walker
    private(set) var pose = CatPose()
    private(set) var calls = false           // it meows in this picture
    private var leisure = Leisure()
    private var goal: V2?, clock: Float = .random(in: 0...4), wait: Float = .random(in: 3...30), answer: Float?, fear: Float = 0

    init(place: Place, at p: V2) { walker = Walker(place: place, at: p, yaw: .random(in: -3...3)) }

    mutating func hear() { answer = .random(in: 0.5...1.1) }

    /// How awake a street cat is at this hour: dawn and dusk are for hunting and
    /// visiting, the night is busy, and the middle of the day is for sleeping it off.
    static func activity(hour: Float) -> Float {
        switch hour { case 5..<8: 1; case 8..<11: 0.7; case 11..<16: 0.3; case 16..<21: 1; case 21..<24: 0.85; default: 0.8 }
    }

    mutating func update(_ dt: Float, hero: Walker, hour: Float = 14.4) {
        let awake = StreetCat.activity(hour: hour)
        let p = V2(walker.position.x, walker.position.z), d = V2(hero.position.x, hero.position.z) - p, near = simd_length(d)
        clock += dt; calls = false; fear = max(0, fear - dt)
        if near < 1.3, hero.speed > 2.5, fear == 0 { fear = 1.1; goal = nil }
        if let t = answer { answer = t - dt; if t - dt < 0 { answer = nil; calls = true; pose.meow(); goal = nil; clock = 0 } }
        var wish = V2.zero
        if fear > 0 { wish = -d / max(near, 0.05) * 0.95 } else if let goal {
            let way = goal - p, far = simd_length(way)
            if far < 0.3 || clock > 14 {
                self.goal = nil
                clock = 0
                wait = .random(in: 15...70) / awake   // midday waits stretch into a nap
            } else {
                wish = way / far * clamp(far, 0.3, 0.52) * (0.55 + 0.45 * awake)
            }
        } else if clock > wait {
            clock = 0
            let place = walker.place, corners = place.streets.filter { let l = simd_length($0 - p); return l > 3 && l < 12 && simd_length($0) < Place.reach - 4 }
            for _ in 0..<4 { if let q = corners.randomElement(), place.open(from: p, to: q, wide: 0.2) { goal = q; break } }
        }
        if wish == .zero, near < 3, near > 0.3, leisure.kind == .sit { walker.settle(dt * 0.25, yaw: atan2(-d.x, -d.y)) }
        walker.move(dt, wish: wish, press: false, held: false)
        pose.update(dt, walker, act: leisure.update(dt, walker), gaze: near < 6 ? hero.position + [0, 0.25, 0] : nil)
    }
}

/// A kitten that has lost its way. It waits and calls; once found it goes in the hero's own steps, up the walls as well.
struct Kitten {
    private(set) var walker: Walker
    private(set) var pose = CatPose(kitten: true)
    private(set) var found = false, calls = false
    private var clock: Float = .random(in: 0...3), at: Double = 0, off = V3.zero

    init(place: Place, at p: V3) { walker = Walker(place: place, on: p, yaw: .random(in: -3...3)) }

    mutating func answer() {
        clock = 0
        pose.meow()
    }

    mutating func wait(_ dt: Float, hero: Walker) {
        clock += dt; calls = false
        let far = simd_length(hero.position - walker.position)
        if clock > 4.5 { clock = .random(in: 0...1.5); if far < 30 { calls = true; pose.meow() } }
        if far < 5 { walker.settle(dt * 0.3, yaw: atan2(walker.position.x - hero.position.x, walker.position.z - hero.position.z)) }
        walker.move(dt, wish: .zero, press: false, held: false)
        pose.update(dt, walker, act: .init(glad: far < 4), gaze: far < 8 ? hero.position + [0, 0.25, 0] : nil)
    }

    mutating func join(_ trail: Trail, behind: Double) {
        found = true
        at = max(trail.start, trail.end - behind)
        off = walker.position - (trail.at(at)?.position ?? walker.position)
        pose.meow()
    }

    mutating func follow(_ dt: Float, _ trail: Trail, behind: Double, hero: Walker) {
        calls = false
        // it stops when the hero stops, but never in the air or on a wall
        var moving = at < trail.end - behind
        if !moving, let here = trail.at(at), here.state != .ground, at < trail.end { moving = true }
        if moving { at = min(trail.end, at + Double(dt) * (trail.end - at > behind + 0.8 ? 1.5 : 1)) }
        at = max(at, trail.start)
        off *= 1 - ease(3, dt)
        if var step = trail.at(at) { step.shift(by: off); if !moving { step.halt() }; walker = step }
        pose.update(dt, walker, act: .init(glad: true), gaze: moving ? nil : hero.position + [0, 0.25, 0])
    }
}

/// Where the hero has been in the last seconds; the time stands still when the hero does.
struct Trail {
    private var steps: [(time: Double, cat: Walker)] = []
    private(set) var end = 0.0
    var start: Double { steps.first?.time ?? 0 }

    mutating func add(_ dt: Float, _ cat: Walker) {
        guard steps.isEmpty || cat.speed > 0.15 || cat.state != .ground else { return }
        end += Double(dt)
        steps.append((end, cat))
        if steps.count > 1200 { steps.removeFirst(400) } // at 120 pictures a second still more than six seconds
    }
    func at(_ time: Double) -> Walker? {
        var a = 0, b = steps.count - 1
        while a < b { let m = (a + b) / 2; if steps[m].time < time { a = m + 1 } else { b = m } }
        return steps.isEmpty ? nil : steps[a].cat
    }
}
