import Foundation
import simd

/// Behind the cat, turning after it without hurry, closer where a house is in the way. It looks to both sides for the free one, glides in and never jumps. The player chooses from how far it looks.
struct FollowCamera {
    enum View: String, Codable, CaseIterable {
        case close, middle, far
        var next: View { switch self { case .close: .middle; case .middle: .far; case .far: .close } }
        /// how far behind a cat that stands and one that runs, in metres
        var back: (stands: Float, runs: Float) { switch self { case .close: (1.45, 2.05); case .middle: (2.3, 2.9); case .far: (3.6, 4.3) } }
        /// how steeply it looks down
        var pitch: Float { switch self { case .close: 0.2; case .middle: 0.25; case .far: 0.33 } }
    }
    /// Manual orbit is the default. Obstacle clearance stays active in either mode.
    var autoTurn = false
    /// Changing the distance explicitly also resets the pitch.
    var view: View { didSet { held = 0; settling = 1.2 } }
    private(set) var position = V3.zero
    private(set) var target = V3.zero
    private(set) var yaw: Float
    private var pitch: Float
    private var settling: Float = 0    // seconds in which a newly chosen view is taken up, also when the cat stands
    private var height: Float, rising: Float = 0
    private var distance: Float, closing: Float = 0, turning: Float = 0 // how far behind the cat, and how fast that and the direction change
    private var side: Float = 0        // where it turns out of a tight place; kept until there is room again
    private var trail: [V3] = [], after = -1, pace: Float = 0 // the way the cat went, and where on it and how fast the eye follows round a corner
    private var past: Float = 1        // on which side it goes round a post
    private var lag: Float = 0         // how much higher than it wants a roof still holds the eye
    private var above: Float = 1       // how much air there is over the cat
    private var over: Float = 0        // how much higher it stands to see over something low
    private var lost: Float = 0        // how long a wall has hidden the cat
    private var covered = false        // something low hides it, and to rise does not help
    /// Finish a clearance turn started edge-on to the wall unless a drag takes over.
    private var clearingFacade = false
    private var held: Float = 0        // after a finger has turned it, it waits a moment
    private var lead = V2.zero
    private var ahead = V3.zero, step: Float = 0, down = false, steps: Float = 0 // on the steps up the wall it also shows the next one
    private var aim: Float = 0         // how far above `height` it looks: up with a jump, so that the cat stays in the picture
    /// where it feels for room beside the way it looks
    private static let feelers: [Float] = [-1.5, -1.1, -0.75, -0.5, -0.3, -0.15, 0, 0.15, 0.3, 0.5, 0.75, 1.1, 1.5]

    init(behind walker: Walker, _ view: View = .middle, turned: Float = 0) { self.view = view; pitch = view.pitch; distance = 0; yaw = walker.yaw + turned; height = walker.position.y; update(0, walker) }

    /// Takes immediate control from the follow camera.
    /// - Parameter d: Horizontal and vertical drag displacement in points.
    mutating func drag(_ d: V2) {
        guard d != .zero else { return }
        clearingFacade = false
        turning = 0
        settling = 0
        yaw -= d.x * 0.006
        pitch = clamp(pitch + d.y * 0.004, -0.12, 0.9)
        held = 1.6 // seconds that the view stays where the finger left it
    }

    /// Follows the cat while keeping manual orbit independent of landing direction.
    /// Resolves nearby support surfaces again after a sideways collision correction.
    /// - Parameters:
    ///   - dt: Elapsed simulation time in seconds.
    ///   - cat: Current player pose and surroundings.
    mutating func update(_ dt: Float, _ cat: Walker) {
        // It does not find back: it stands behind the cat anew, on the side with the most room
        if lost > 0.5 { let automatic = autoTurn; self = ([0, 0.75, -0.75, 1.5, -1.5, 2.3, -2.3, 3.1] as [Float]).map { FollowCamera(behind: cat, view, turned: $0) }.max { $0.distance < $1.distance }!; autoTurn = automatic; return }
        let place = cat.place, fresh = distance == 0
        let ledge = place.ledges?.surface(V2(cat.position.x, cat.position.z))
        let onFacade = ledge.map { abs($0.height - cat.position.y) < 0.10 } ?? false
        if onFacade, let ledge, ledge.height != step { down = ledge.height < step; step = ledge.height }
        steps = onFacade ? 0.9 : max(0, steps - dt) // a jump from one step to the next is still on the steps
        let onSteps = steps > 0
        let next = onFacade ? place.ledges?.next(from: cat.position, down: down).map { CourtyardLedges.center($0) - cat.position } : nil
        if onFacade || !onSteps { ahead += ((next ?? .zero) * 0.45 - ahead) * ease(2.5, dt) }
        let p = cat.position + ahead, wide: Float = cat.state == .climb ? max(2.2, view.back.stands) : onSteps ? max(3.7, view.back.stands) : lerp(view.back.stands, view.back.runs, autoTurn ? clamp(cat.speed / Walker.run) : 0.5) + (cat.gliding ? 0.6 : 0)
        // from the cat itself to where the eye would be, so that the edge of a roof is seen coming in a fall
        let low = p.y + 0.34, high = max(height, cat.position.y) + ahead.y + 0.34, foot = cat.position.y + Place.tall
        // what the look meets; a fence is nothing, one sees through it.
        // Beneath what hangs the cat passes. Where the eye can too, beneath an arch or an awning, it takes the same way; where it cannot, beneath a water tank on its feet, that is no wall: the tank opens up in the picture
        func blocked(_ q: V3) -> Bool { place.blocked(q, eye: true) }
        func under(_ q: V3, _ tall: Float) -> Bool { q.y > foot + tall && !blocked([q.x, foot + tall, q.z]) }
        func blocks(_ q: V3) -> Bool { blocked(q) && (!under(q, 0) || under(q, 0.3)) }
        func room(_ yaw: Float, soon: V3 = .zero) -> Float {
            let way = V3(sin(yaw) * cos(pitch), sin(pitch) + (high - low) / wide, cos(yaw) * cos(pitch)), from = V3(p.x, low, p.z) + soon
            func shut(_ t: Float) -> Bool { onSteps ? place.solid(from + way * t) : blocks(from + way * t) } // the slabs of the steps are thin
            var t: Float = 0.2
            while t < wide + 0.2 { if shut(t) { for h in [0.06, 0.03, 0.015] as [Float] { t += shut(t - h) ? -h : 0 }; return max(0, t - 0.2) }; t += 0.12 }
            return wide
        }
        let seen = FollowCamera.feelers.map { room(yaw + $0) }, n = seen.count, mid = n / 2
        // a post is no wall: what is free on both sides of it is free
        let rooms = seen.indices.map { i in i < 2 || i > n - 3 ? seen[i] : max(seen[i], min(max(seen[i - 1], seen[i - 2]), max(seen[i + 1], seen[i + 2]))) }
        // a corner is felt before it is there
        var free = rooms.indices.reduce(wide) { min($0, rooms[$1] + abs(FollowCamera.feelers[$1]) * 2.2) }
        // and where the cat will be in a moment
        let soon = V3(cat.velocity.x, 0, cat.velocity.z) * 0.22
        if !onSteps, simd_length(soon) > 0.2, !blocked([p.x + soon.x, low, p.z + soon.z]) { free = min(free, max(room(yaw - 0.12, soon: soon), room(yaw + 0.12, soon: soon)) + 0.3) }
        held = max(0, held - dt); settling = max(0, settling - dt)
        var want: Float = 0
        let needsRoom = free < min(1.2, wide * 0.6) || covered
        // Edge-on views put the eye against the facade as the cat ascends.
        // Keep manual headings inside the clear arc, including after a drag expires.
        let out = CourtyardLedges.out
        let facadeTurn = onSteps ? turn(from: yaw, to: atan2(out.x, out.y)) : 0
        if !onSteps || autoTurn || held > 0 {
            clearingFacade = false
        } else if abs(facadeTurn) > 0.55 {
            clearingFacade = true
        }
        let alignFacade = autoTurn || clearingFacade
        let idle = cat.state == .ground && cat.speed < 0.03
        let keepHeading = onSteps ? !alignFacade : !needsRoom && (!autoTurn || idle)
        if keepHeading {
            turning = 0
            if settling > 0 { pitch += (view.pitch - pitch) * ease(5, dt) }
        } else if held <= 0 && onSteps {
            want = clamp(facadeTurn * 2.6, -1.65, 1.65)
            pitch += (0.13 - pitch) * ease(4, dt)
        } else if held <= 0 {
            let d = turn(from: yaw, to: cat.yaw), moves = autoTurn ? clamp(cat.speed / 3) : 0
            // more air on one side: that way, a little while the cat runs, and more the less there is behind it
            let more = zip([0.15, 0.2, 0.25, 0.2, 0.12, 0.08] as [Float], 1...6).reduce(Float(0)) { $0 + $1.0 * (rooms[mid + $1.1] - rooms[mid - $1.1]) / wide }
            let tight = max(smooth(0.8, 0.35, free / wide), seen[mid] < distance ? 0.35 : 0, covered ? 0.8 : 0)
            if tight == 0 { side = 0 } else if side == 0 || more * side < -0.2 { side = more < 0 ? -1 : 1 }
            want = sin(d) * (abs(d) > 2.7 ? 0.2 : 1) * moves * 1.7 * (1 - tight * 0.6) + more * moves * 1.2 + side * tight * 2
            if autoTurn { pitch += ((cat.state == .climb ? -0.1 : view.pitch) - pitch) * (settling > 0 ? ease(5, dt) : ease(0.8, dt) * clamp(cat.speed + (cat.state == .climb ? 3 : 0))) }
        }
        turning += (want - turning) * ease(5, dt)
        yaw += turning * dt
        glide(&height, &rising, to: cat.position.y, 0.3, dt)
        if fresh { distance = max(0.05, free) }
        let before = distance
        glide(&distance, &closing, to: free, free < distance ? 0.2 : settling > 0 ? 0.45 : 0.75, dt)
        lead += (V2(cat.velocity.x, cat.velocity.z) * (autoTurn ? 0.09 : 0.035) - lead) * ease(3, dt)
        aim += ((cat.position.y - height) * 0.6 - aim) * ease(10, dt)
        // without room behind the cat it rises and looks down at it
        var air: Float = 0.2
        while air < 1.15, !blocked([p.x, low + air + 0.15, p.z]) { air += 0.1 }
        above += (air - above) * (fresh ? 1 : ease(8, dt))
        let eye = height + 0.34 + ahead.y, rise = lerp(above, sin(pitch) * distance, smooth(0, 0.6, distance / wide)) + over
        // something low between the two, a bench or the low wall of a roof: it looks over it
        func hides(_ more: Float) -> Bool {
            let from = cat.position + [0, 0.16, 0], to = V3(p.x + sin(yaw) * cos(pitch) * distance, eye + rise - over + more, p.z + cos(yaw) * cos(pitch) * distance)
            let n = max(8, Int(simd_length(to - from) / 0.1))
            return (1..<n).contains { blocked(from + (to - from) * (Float($0) / Float(n))) }
        }
        let lift: Float = onSteps || !hides(0) ? 0 : !hides(0.5) ? 0.5 : !hides(1.1) ? 1.1 : 0
        covered = !onSteps && lift == 0 && hides(0)
        over += (lift - over) * ease(lift > over ? 5 : 2, dt)
        let goal = V3(p.x + sin(yaw) * cos(pitch) * distance, eye + rise, p.z + cos(yaw) * cos(pitch) * distance)
        // The eye is a small body: it goes round a post, slides along a wall, stands on a roof, and is never in anything
        func passes(_ a: V3, _ b: V3) -> Bool { // a way as wide as the eye
            let n = max(2, Int(simd_length(b - a) / 0.06)), side = V3(a.z - b.z, 0, b.x - a.x) * (0.1 / max(0.1, simd_length(b - a)))
            return !(0...n).contains { let at = a + (b - a) * (Float($0) / Float(n)); return blocked(at) || blocked(at + side) || blocked(at - side) }
        }
        if trail.isEmpty || simd_length(trail[trail.count - 1] - cat.position) > 0.46 { trail.append(cat.position + [0, 0.36, 0]); if trail.count > 60 { trail.removeFirst(); if after > 0 { after -= 1 } } }
        lag -= clamp(lag * ease(6, dt), -2.5 * dt, 6 * dt) // down after the cat at once, up again without hurry
        var q = goal + [0, lag, 0]; let was = position
        // a corner comes between, or will in a moment, or something has held it back: after the cat, the way it went
        let body = cat.position + [0, 0.28, 0], then = body + V3(cat.velocity.x, 0, cat.velocity.z) * 0.15
        func wall(_ a: V3, _ b: V3) -> Bool { // a house, something as thick as the well, or a broad thing that hangs; not a post
            let n = max(2, Int(simd_length(b - a) / 0.1)), side = V3(a.z - b.z, 0, b.x - a.x) * (0.25 / max(0.1, simd_length(b - a))); var deep = 0
            for i in 0...max(0, n - 4) {
                let at = a + (b - a) * (Float(i) / Float(n)); deep = blocks(at) ? deep + 1 : 0
                if deep > 3 || deep > 0 && (place.solid(at) || under(at, 0.3) && blocks(at + side) && blocks(at - side)) { return true }
            }
            return false
        }
        var shut = !fresh && !onSteps && wall(was, body)
        let left = settling <= 0 && simd_length(V2(was.x - p.x, was.z - p.z)) > wide + 0.9
        if !fresh, !onSteps, simd_length(was - body) > 0.75, left || wall(q, body) || !blocked(then) && wall(q, then) {
            if after < 0 { after = trail.indices.last { passes(was, trail[$0]) } ?? trail.count - 1; pace = min(pace, cat.speed + 4) }
            while after < trail.count - 1, simd_length(trail[after] - was) < 0.3 || passes(was, trail[after + 1]) { after += 1 }
            pace = min(simd_length(cat.velocity) + 4, 9, pace + 60 * dt)
            // straight there, or round a post on the way
            let there = trail[after], aside = V3(was.z - there.z, 0, there.x - was.x) * (0.45 / max(0.1, simd_length(there - was)))
            let round = passes(was, there) ? 0 : [past, -past].first { passes(was, was + aside * $0) && passes(was + aside * $0, there) }
            let gone = simd_length(V2(was.x - p.x, was.z - p.z)) > wide + 2.5
            if let round, !gone {
                if round != 0 { past = round; pace = min(pace, 4) }
                let way = round == 0 ? there - was : aside * round
                q = was + way * min(1, pace * dt / max(simd_length(way), 0.01))
                q.y = clamp(q.y, was.y + (min(0, cat.velocity.y) - 1.5) * dt, was.y + (max(0, cat.velocity.y) + 1.5) * dt) // the way is for the ground, the height takes its time
            } else { q = was + [0, 4 * dt, 0]; shut = shut || gone || was.y > cat.position.y + 3.5 } // it cannot follow there: up, until it sees over
        } else { after = -1; pace = simd_length(q - was) / max(dt, 0.001) }
        lost = shut ? lost + dt : 0
        if !fresh { q.y = clamp(q.y, was.y - 8 * dt, was.y + 8 * dt) } // softly down after a long fall
        if !fresh, place.solid(q), !blocked(q) { q.y = max(q.y, was.y + 4 * dt) } // over a roof it rises above its low wall
        // a cat that jumps up at it does not reach it
        if !onSteps { q.y = max(q.y, cat.position.y + 0.22 + sqrt(max(0, 0.45 - simd_length_squared(V2(q.x - cat.position.x, q.z - cat.position.z))))) }
        // what it meets from beneath or from above, an awning or the roof of a car, stops it there; only from the side does a thing push it off
        if !fresh {
            let lid = ([[0, 0], [0.12, 0], [-0.12, 0], [0, 0.12], [0, -0.12]] as [V2]).map { place.lid([q.x + $0.x, q.z + $0.y], over: was.y + Place.tall - 0.08, eye: true) }.min()!
            q.y = min(max(q.y, place.floor([q.x, q.z], below: was.y, eye: true) + 0.12), lid - Place.tall - 0.01)
        }
        if !fresh { var more = q; place.push(eye: &more, radius: 0.4); q += (more - q) * ease(9, dt) } // gently off a wall
        // and quickly by as much as what hangs on the wall of a house, a cabinet or a box of flowers: the rules know nothing of those
        var clear = q
        if let wall = place.push(eye: &clear, radius: 0.3) { q += V3(wall.normal.x, 0, wall.normal.y) * max(0, simd_dot(V2(clear.x - q.x, clear.z - q.z), wall.normal)) * (fresh ? 1 : ease(25, dt)) }
        place.push(eye: &q, radius: 0.12)
        // Approach a raised edge over several frames before the final clearance check.
        if !fresh, dt > 0 {
            let travel = V2(q.x - was.x, q.z - was.z)
            let speed = simd_length(travel) / dt
            if speed > 0.5 {
                let probe = V2(q.x, q.z) + travel * (min(0.07, 0.45 / speed) / dt)
                let surface = place.floor(probe, below: q.y + 0.25, eye: true)
                if surface > q.y - 0.05 {
                    let rise = min(surface + 0.12 - q.y, 5 * dt)
                    if !blocked(q + [0, rise, 0]) { q.y += rise }
                }
            }
        }
        // A sideways push can move the lens under the near edge of a market counter.
        // Include the same vertical band used to check lens clearance on the street.
        q.y = max(q.y, place.floor([q.x, q.z], below: (fresh ? q.y : max(was.y, q.y)) + 0.25, eye: true) + 0.12)
        // Vertical clearance can put the lens inside a second obstacle. Keep the
        // last clear point along the actual frame displacement in that case.
        if !fresh && blocked(q) && !blocked(was) {
            var safe = was, obstacle = q
            for _ in 0..<7 {
                let middle = (safe + obstacle) * 0.5
                if blocked(middle) { obstacle = middle } else { safe = middle }
            }
            q = safe
        }
        // where a wall has put it, there it is: nothing pulls it back
        let off = V2(q.x - p.x, q.z - p.z)
        if simd_length(off) > 0.15 { yaw += turn(from: yaw, to: atan2(off.x, off.y)) }
        let far = max(0.05, simd_length(off) / cos(pitch)); if abs(far - distance) > 0.01, dt > 0 { closing = clamp((far - before) / dt, -6, 6) }
        distance = far; lag = q.y - goal.y; position = q
        let past = clamp(distance / wide, 0.2, 1) // it looks a little past the cat, and from close by at the cat itself
        target = [p.x + (lead.x - sin(yaw) * 0.35) * past, height + 0.27 + aim + ahead.y, p.z + (lead.y - cos(yaw) * 0.35) * past]
    }

    /// How much somebody who stands there is in the way of the eye: 0 not at all, 1 altogether. Also who stands at the eye itself
    static func hides(_ at: V3, tall: Float, from eye: V3, cat: V3) -> Float {
        let way = V2(cat.x - eye.x, cat.z - eye.z), long = max(simd_length(way), 0.01), f = way / long, o = V2(at.x - eye.x, at.z - eye.z)
        let along = simd_dot(o, f), y = lerp(eye.y, cat.y + 0.25, clamp(along / long)) // how high the look passes there
        let between = smooth(0.75, 0.45, abs(o.x * f.y - o.y * f.x)) * smooth(-0.4, 0, along) * smooth(long - 0.1, long - 0.35, along)
        return max(between, smooth(0.9, 0.5, simd_length(o))) * smooth(at.y + tall + 0.4, at.y + tall + 0.15, y) * smooth(at.y - 0.6, at.y - 0.3, y)
    }

    /// Goes after something without a jump in its pace
    private func glide(_ v: inout Float, _ pace: inout Float, to: Float, _ time: Float, _ dt: Float) {
        let k = 2 / time, x = v - to, j = (pace + k * x) * dt, e = exp(-k * dt)
        v = to + (x + j) * e; pace = (pace - k * j) * e
    }
}
