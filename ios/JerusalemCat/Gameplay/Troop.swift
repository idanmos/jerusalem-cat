import Foundation
import simd

/// The cat of a course as it is drawn. On a course cats are three and a third times as large as life, so that they are seen well:
/// the same body and the same gaits serve both, and everything here is counted in the metres of a real cat.
struct CourseCat: Mover {
    static let size: Float = 1 / 0.3
    let course: Course
    private(set) var position = V3.zero, velocity = V3.zero, yaw: Float = 0, state = Walker.State.ground, events: [Walker.Event] = []
    private(set) var gliding = false, sits = false, swing: Float = 0
    private var near: [Plat] = [], ground: Float = 0, turned: Float = 0, spin: Float = 0
    let haste: Float = 1.35
    var size: Float { CourseCat.size }

    init(_ course: Course) { self.course = course }

    /// The hero, `slack` metres from where the rules say: a sudden step of the rules is seen as a glide. Its body turns with some weight, a moment after the rules.
    mutating func follow(_ cat: Runner, slack: D3, sitting: Bool, _ dt: Float) {
        let leant = swing, was = yaw
        show(cat.p + slack, velocity: sitting || cat.state == .line || cat.state == .carry ? .zero : cat.v, yaw: cat.face, state: cat.climbing ? .climb : cat.state == .air || cat.state == .carry ? .air : .ground, ground: cat.ground)
        let off = turn(from: was, to: yaw)
        spin += (off * 110 - spin * 19) * min(dt, 1 / 30) // a soft spring, without overshoot
        if dt < 1, cat.state != .line, cat.state != .carry { yaw = was + spin * dt } else { spin = 0 }
        gliding = cat.gliding || cat.state == .carry
        sits = sitting || cat.state == .line
        swing = cat.state == .line ? Float(cat.rope?.swing ?? 0) : abs(leant) < 0.01 ? 0 : leant * 0.85 // out of the basket it straightens in the air
        events = cat.events.compactMap { e in
            switch e {
            case .jump, .bounce: .jump
            case .land(let v, _): .land(Float(v) / CourseCat.size)
            case .glide: .glide
            default: nil
            }
        }
    }
    /// Use a shared visual path for the body, dove and camera, then release on the exact landing step.
    /// - Parameters:
    ///   - slack: Previous visual correction.
    ///   - from: Position before this physics step.
    ///   - cat: Runner after integration.
    ///   - speed: Speed before integration.
    ///   - dt: Step duration in seconds.
    /// - Returns: Offset from the recorded position in course units.
    static func ease(_ slack: D3, from: D3, to cat: Runner, speed: Double, _ dt: Double) -> D3 {
        if cat.events.contains(where: { if case .set = $0 { true } else { false } }) { return .zero }
        let d = cat.p - from, long = hypot3(d.x, d.y, d.z), most = max(speed, hypot3(cat.v.x, cat.v.y, cat.v.z)) * dt + 0.12
        let more = long > most ? d * (1 - most / long) : .zero
        let offset = cat.state == .carry ? cat.rescueOffset : (slack - more) * exp(-dt * 9)
        guard cat.state == .air || cat.state == .carry else { return offset }

        var foot = cat.p + offset
        let start = D3(from.x + slack.x, foot.y, from.z + slack.z)
        let path = foot - start
        let length = hypot(path.x, path.z)
        if length > 0.0001 {
            var reach = length
            if cat.state == .carry && cat.rescueRelease == 0 {
                // Rejoin the arc progressively when the paws clear the parapet.
                reach = min(reach, max(15 * dt, 1.6 * hypot(d.x, d.z)))
            }
            if cat.state == .air || cat.rescueGrip < 1 {
                // Sweep the body ahead of the paws so a missed roof still has a solid side.
                let nose = 0.7
                let sweep = path * (1 + nose / length)
                let limit = CourseCamera.clearFraction(start, sweep, roofs: cat.course.roofs, plats: [])
                if limit < 1 {
                    reach = min(reach, max(0, limit * (length + nose) - nose))
                }
            }
            if reach < length { foot = start + path * (reach / length) }
        }
        // The course can register a fall below the rendered street.
        if !cat.course.open && !cat.course.street && cat.course.water(foot.x, foot.z) == nil {
            foot.y = max(foot.y, cat.course.height(foot.x, foot.z) + 0.08)
        }
        return foot - cat.p
    }
    /// Any other cat of the course: a kitten that waits, or goes along.
    mutating func show(_ p: D3, velocity v: D3, yaw: Double, state: Walker.State, ground: Double, sits: Bool = false, swing: Double = 0) {
        (position, velocity) = (V3(SIMD3<Float>(p)) / CourseCat.size, V3(SIMD3<Float>(v)) / CourseCat.size)
        (self.yaw, self.state, self.sits, self.swing, self.ground) = (Float(yaw), state, sits, Float(swing), Float(ground) / CourseCat.size)
        near = course.plats.filter { $0.kind != .car && abs($0.x - p.x) < $0.halfX + $0.halfZ + 2 && abs($0.z - p.z) < $0.halfX + $0.halfZ + 2 }
    }
    /// turns towards a point, as at the end of the way
    mutating func face(_ q: V3, ease: Float) {
        let d = q / size - position
        turned += turn(from: yaw + turned, to: atan2(-d.x, -d.z)) * ease
        yaw += turned
    }
    /// Keep world-space cloth contacts in the same frame as the rendered skeleton.
    /// - Parameters:
    ///   - cloth: The shoulder cape, including its previous glide state.
    ///   - pose: Skinned pose in course metres.
    ///   - gliding: Whether the flight controls have opened the cape.
    ///   - dt: Elapsed seconds.
    func updateRaceCape(_ cloth: inout Cape, pose: CatPose, gliding: Bool, dt: Float) {
        cloth.update(dt, pose, gliding: gliding, floor: { point in
            let local = point / size
            // The last roof under the paws may now be far above a descending cat.
            let level = floor([local.x, local.z], below: local.y + 0.09)
            return level <= local.y + 0.09 ? level * size : -1e6
        }, push: { point in
            var local = point / size
            course.pushOut(&local)
            let delta = local * size - point
            // A wall crossing must not drag a free vertex through the whole building.
            let distance = simd_length(delta)
            if distance > 0 { point += delta * min(1, 0.24 / distance) }
        })
    }

    func floor(_ p: V2, below y: Float) -> Float {
        let x = Double(p.x * size), z = Double(p.y * size), top = Double(y * size)
        var best = -1e9
        for q in near { let l = q.local(x, z); if abs(l.x) < q.halfX, abs(l.z) < q.halfZ { let t = q.top(l.x, l.z); if t < top, t > best { best = t } } }
        return best > -1e8 ? Float(best) / size : ground
    }
}

/// The thumb on the stick. A quick thumb is followed with a little weight, and a small push is a small step.
struct Thumb {
    private var at = V2.zero
    mutating func push(_ hand: V2, _ dt: Double) -> Pilot.Push {
        // the stick was already shaped once (Stick.shaped: dead zone and curve);
        // shaping again here left a quarter of the travel dead and half a push crawling.
        // Only weight remains: quick to answer, quicker to let go.
        let rate = hypot(hand.x, hand.y) > hypot(at.x, at.y) ? 12.0 : 20.0
        at += (hand - at) * Float(1 - exp(-dt * rate))
        return Thumb.shape(at)
    }
    static func shape(_ v: V2) -> Pilot.Push { .init(side: Double(v.x), ahead: Double(-v.y)) }
}

/// The three kittens: each waits where it was lost and calls. Once found it goes in the hero's steps, sits around a hero that rests, and rides along in the basket.
final class Kit {
    let item: Course.Item, number: Int
    private(set) var cat: CourseCat, pose = CatPose(kitten: true)
    private(set) var calls = false                      // it calls in this picture
    private var p: D3, yaw: Double, rank: Int?, seated = false, next: Double
    private static let seat = [(0.0, -0.5, 0.0), (-0.36, 0.3, 0.7), (0.36, 0.3, -0.7)], circle = [1.9, -1.9, 2.75]

    init(_ item: Course.Item, course: Course) {
        (self.item, number, p, next) = (item, item.number, item.at, 2 + Double(item.number))
        yaw = course.plats.min { hypot($0.x - item.at.x, $0.z - item.at.z) < hypot($1.x - item.at.x, $1.z - item.at.z) }.map { $0.yaw + .pi * 0.85 } ?? 0
        cat = CourseCat(course)
    }

    func join(_ rank: Int) { self.rank = rank }

    /// `view`: which way the camera looks. `home`: the hero has come home
    func update(_ dt: Double, hero: Runner, trail: Steps, view: Double, home: Bool) {
        calls = false
        let was = p
        guard let rank else {
            next -= dt
            if hypot(hero.p.x - p.x, hero.p.z - p.z) < 26, next < 0 { next = 4; calls = true }
            cat.show(p, velocity: .zero, yaw: yaw, state: .ground, ground: p.y, sits: true)
            let head = hero.p + D3(0, 0.6, 0)
            pose.update(Float(dt), cat, gaze: hypot(hero.p.x - p.x, hero.p.z - p.z) < 14 ? V3(SIMD3<Float>(head)) / CourseCat.size : nil)
            return
        }
        if hero.state == .line {
            let (x, z, turn) = Self.seat[rank % 3], s = sin(hero.face), c = cos(hero.face), swing = hero.rope?.swing ?? 0
            let goal = hero.p + D3(x * c + z * s, 0.1 - x * sin(swing) * 0.5, -x * s + z * c)
            p += (goal - p) * (seated ? 1 : 1 - exp(-dt * 9))
            if hypot3(p.x - goal.x, p.y - goal.y, p.z - goal.z) < 0.25 { seated = true }
            yaw = Runner.turn(yaw, hero.face + turn, dt * 9)
            cat.show(p, velocity: .zero, yaw: yaw, state: .ground, ground: p.y, sits: true, swing: swing)
        } else {
            seated = false
            var step = trail.spot((rank + 1) * 10)
            if trail.rest > 0.12 || home { // a place in the circle around the hero, on the same roof
                let a = home ? hero.face + .pi - Self.circle[rank % 3] : view + Self.circle[rank % 3], q = hero.on ?? hero.course.goal
                let l = q.local(hero.p.x + sin(a) * 1.15, hero.p.z + cos(a) * 1.15), w = q.world(clamp(l.x, -q.halfX + 0.3, q.halfX - 0.3), clamp(l.z, -q.halfZ + 0.3, q.halfZ - 0.3))
                step = Steps.Step(p: [w.x, hero.p.y, w.z], air: false)
            }
            // walk the hero's trail at a kitten's pace, never lerp across a corner through a wall:
            // the farther behind, the faster, but capped, so turns are taken on the trail itself
            let toStep = step.p - p, dist = hypot3(toStep.x, toStep.y, toStep.z)
            if dist > 0.001 { p += toStep * min(1, dt * min(13, 2.2 + dist * 2.6) / dist) }
            var out = V3(SIMD3<Float>(p)) / CourseCat.size; hero.course.pushOut(&out); p = D3(SIMD3<Double>(out * CourseCat.size)) // never through a wall corner either
            let away = D3(p.x - hero.p.x, 0, p.z - hero.p.z), gap = hypot(away.x, away.z) // never through the hero: keep a body's room
            if gap < 0.7, gap > 0.001, abs(p.y - hero.p.y) < 1 { p += away * ((0.7 - gap) / gap) }
            let v = (p - was) / max(dt, 0.001), speed = hypot(v.x, v.z)
            if speed > 0.5 { yaw = Runner.turn(yaw, atan2(-v.x, -v.z), dt * 10) } else if home { yaw = Runner.turn(yaw, hero.face, dt * 4) }
            cat.show(p, velocity: speed < 0.3 ? .zero : v, yaw: yaw, state: step.air ? .air : .ground, ground: step.p.y, sits: speed < 0.3 && !step.air)
        }
        pose.update(Float(dt), cat)
    }
}

/// Where the hero has been: a place for every 12 centimetres, the newest first.
struct Steps {
    struct Step { var p: D3, air: Bool }
    private var steps: [Step] = []
    private(set) var rest = 0.0                          // how long the hero has stood still

    mutating func update(_ dt: Double, _ hero: Runner) {
        if let last = steps.first, hypot3(last.p.x - hero.p.x, last.p.y - hero.p.y, last.p.z - hero.p.z) <= 0.12 {} else {
            steps.insert(Step(p: hero.p, air: hero.state == .air || hero.state == .carry), at: 0)
            if steps.count > 60 { steps.removeLast() }
        }
        rest = hero.state == .ground && hero.on != nil && hypot(hero.v.x, hero.v.z) < 1 ? rest + dt : 0
    }
    func spot(_ i: Int) -> Step { steps.isEmpty ? Step(p: .zero, air: false) : steps[min(i, steps.count - 1)] }
    mutating func forget() { steps.removeAll() }   // after a fall the trail is across the course; kittens must not streak along it
}
