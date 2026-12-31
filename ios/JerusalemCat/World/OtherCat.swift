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

/// A kitten that has lost its way. It waits and calls. Once found it goes after the hero on its own legs, and hops and climbs where the hero did.
/// From a height it finds its own way down, since it has no cape: by the steps on the wall, or backwards down the wall itself.
struct Kitten {
    private enum Way { case own, leap(Int), steps, wall }
    private struct Drop { let from, edge: V3, floor, crest, yaw, turn: Float }
    private(set) var walker: Walker
    private(set) var pose = CatPose(kitten: true)
    private(set) var found = false, calls = false
    private(set) var clings = false                  // it hangs on a wall by its claws
    private(set) var fetched = 0                     // how often it had to be set down behind the hero. For the tests: never
    private(set) var at = 0                          // the step of the hero that it goes to
    private var way = Way.own, going = false, look = 0, seek = 0, next = 0, held: Float = 0, lost: Float = 0
    private var time = 0.0, off = V3.zero, drop: Drop?
    private var clock: Float = .random(in: 0...3)

    init(place: Place, at p: V3) { walker = Walker(place: place, on: p, yaw: .random(in: -3...3)) }

    mutating func answer() {
        clock = 0
        pose.meow()
    }

    mutating func wait(_ dt: Float, hero: Walker) {
        clock += dt; calls = false
        let far = simd_length(hero.position - walker.position)
        if clock > 4.5 { clock = .random(in: 0...1.5); if far < 30 { calls = true; pose.meow() } }
        if far < 5 { face(hero, dt) }
        walker.move(dt, wish: .zero, press: false, held: false)
        pose.update(dt, walker, act: .init(glad: far < 4), gaze: far < 8 ? hero.position + [0, 0.25, 0] : nil)
    }

    mutating func join(_ trail: Trail) {
        found = true
        at = trail.last; seek = at
        pose.meow()
    }

    /// `cats` are the hero and the kittens before it, `bodies` who else stands about, `until` the step that the kitten before it goes to.
    mutating func follow(_ dt: Float, _ trail: Trail, hero: Walker, cats: [V3], bodies: [(V3, Float)], until: Int) {
        calls = false; clings = false; clock += dt
        at = max(at, trail.first)
        var moving = true
        switch way {
        case .own: moving = walk(dt, trail, hero, cats, until: until)
        case .leap(let end): leap(dt, trail, cats, lead: hero.state == .air ? hero.velocity * 0.2 : .zero, until: end)
        case .steps: descend(dt, trail, hero, cats)
        case .wall: if let body = climbDown(dt, cats) { pose.update(dt, body); return }
        }
        if walker.state == .ground { // others are solid for it too: they shove it gently, and never off an edge
            let before = walker
            walker.keepOut(of: bodies + cats.map { ($0, 0.1) })
            let d = walker.position - before.position, l = simd_length(d)
            if l > 3 * dt { walker = before; walker.shift(by: d * (3 * dt / l)) }
            if walker.floor([walker.position.x, walker.position.z], below: before.position.y + 0.1) < before.position.y - 0.1 { walker = before }
        }
        let far = simd_length(hero.position - walker.position)
        if far > 3.5, clock > 4 { clock = .random(in: 0...1.5); calls = true; pose.meow() } // wait for me
        pose.update(dt, walker, act: .init(glad: true), gaze: moving ? nil : hero.position + [0, 0.25, 0])
    }

    /// Along the hero's way as far as there is room beside him. False if it stands.
    private mutating func walk(_ dt: Float, _ trail: Trail, _ hero: Walker, _ cats: [V3], until: Int) -> Bool {
        let gap = 0.5 + hero.speed * 0.2
        guard walker.state == .ground, let goal = trail.free(of: cats, by: gap, until: until, after: at - 1) ?? short(trail, hero, cats, gap, until) else { rest(dt, cats, hero); return false }
        at = min(at, goal)
        if goal > at { // the last of his steps that it can simply walk to, so that it does not run all his circles after him
            if look <= at || look > goal { look = goal }
            if trail[look].cat.state == .ground, walker.reaches(trail[look].cat.position) { at = look; look = goal } else { look -= max(1, (look - at) / 3) }
        }
        func toward() -> V2 { V2(trail[at].cat.position.x - walker.position.x, trail[at].cat.position.z - walker.position.z) }
        while at < goal, trail[at + 1].cat.state == .ground, simd_length(toward()) < 0.4 { at += 1 }
        let to = toward(), l = simd_length(to), up = trail[at].cat.position.y - walker.position.y
        let ahead = V2(walker.position.x, walker.position.z) + to / max(l, 0.01) * 0.22
        let edge = walker.floor(ahead, below: walker.position.y + 0.3) < walker.position.y - (up < -0.3 ? 1.3 : 0.3) // it never walks over a high one: there he leapt
        going = at < goal || l > (going ? 0.08 : 0.25)
        if at < goal, abs(up) < 0.3, l < 1.5, let end = trail.landing(after: at) {
            if walker.position.y - trail[end].cat.position.y > 2.2, held < 3 { // it looks for a way down until he has walked on a little; the leap itself only if there is none
                let was = held; held += dt
                if was == 0 || Int(held * 4) > Int(was * 4), findWayDown(trail, end) { return true }
                rest(dt, cats, hero); return false
            }
            if cats.contains(where: { simd_length($0 - trail[at].cat.position) < 0.4 }) { rest(dt, cats, hero); return false }
            if l < (edge ? 0.4 : 0.1) {
                (held, lost) = (0, 0)
                guard trail.free(of: cats, by: 0.45, until: end, after: end - 1) != nil else { rest(dt, cats, hero); return false }
                (way, time, off) = (.leap(end), trail[at].time, walker.position - trail[at].cat.position)
                return true
            }
        } else if l < 0.1, abs(up) < 0.3 { (held, lost) = (0, 0); rest(dt, cats, hero); return false }
        guard going else { rest(dt, cats, hero); return false }
        // it goes as fast as the hero does, and faster the more it is behind; where he leapt or stopped it comes to a stop first
        let stops = at < trail.last && trail[at + 1].cat.state != .ground || at == goal && hero.speed < 0.3
        let pace = stops ? l * 0.9 : at == goal ? hero.speed / Walker.run + (l - 0.25) * 1.2 : l * 1.6
        walker.move(dt, wish: edge ? .zero : to / max(l, 0.01) * clamp(pace, 0.18, 1), press: false, held: false)
        held = walker.speed < 0.15 ? held + dt : max(0, held - dt)
        if abs(up) > 0.3 && l < 0.5 || held > 0.8 { search(dt, trail, hero, to, up) }
        return true
    }

    /// The hero stands just where it was going: the last place short of him that it can walk to.
    private func short(_ trail: Trail, _ hero: Walker, _ cats: [V3], _ gap: Float, _ until: Int) -> Int? {
        guard simd_length(hero.position - walker.position) > 1.2, let i = trail.free(of: cats, by: gap, until: until, after: -1), walker.reaches(trail[i].cat.position) else { return nil }
        return i
    }

    /// The way is lost: something moved, or it fell off. It goes where the hero passed nearest to it, or finds the steps.
    private mutating func search(_ dt: Float, _ trail: Trail, _ hero: Walker, _ to: V2, _ up: Float) {
        lost += dt
        if up < -0.3, walker.place.ledges?.leadsDown(from: walker.position) == true { (way, next, lost, held) = (.steps, at, 0, 0); return }
        if simd_length(to) < 0.5, abs(up) < 0.3 { walker.shift(by: V3(to.x, 0, to.y) * ease(4, dt)); return }
        for _ in 0..<10 {
            seek = seek - 3 < trail.first || seek > trail.last ? trail.last : seek - 3
            if trail[seek].cat.state == .ground, walker.reaches(trail[seek].cat.position) { (at, lost, held) = (seek, 0, 0); return }
        }
        if lost > 8, let i = trail.hidden(from: hero) { // the last resort, and never before his eyes
            walker = Walker(place: walker.place, on: trail[i].cat.position, yaw: trail[i].cat.yaw)
            (at, lost, held) = (i, 0, 0); fetched += 1
        }
    }

    private mutating func face(_ hero: Walker, _ dt: Float) { walker.settle(dt * 0.3, yaw: atan2(walker.position.x - hero.position.x, walker.position.z - hero.position.z)) }

    /// It stands and looks at the hero, and takes a quiet step aside when somebody comes, if there is floor for it.
    private mutating func rest(_ dt: Float, _ cats: [V3], _ hero: Walker) {
        var aside = V2.zero
        let y = walker.position.y, lead = V3(hero.velocity.x, 0, hero.velocity.z) * 0.2
        look: for (i, cat) in cats.enumerated() {
            let body = i == 0 ? cat + lead : cat, d = V2(walker.position.x - body.x, walker.position.z - body.z), l = simd_length(d)
            guard l < 0.42, abs(body.y - y) < (i == 0 && hero.state == .air ? 1.3 : 0.35) else { continue }
            let away = atan2(l > 0.02 ? d.x : cos(walker.yaw), l > 0.02 ? d.y : -sin(walker.yaw))
            for bend: Float in [0, 0.8, -0.8, 1.6, -1.6] {
                let to = V2(sin(away + bend), cos(away + bend)), p = V2(walker.position.x, walker.position.z) + to * 0.24
                if abs(walker.floor(p, below: y + 0.1) - y) < 0.06, walker.clear([p.x, y + 0.14, p.y]) { aside = to * 0.32; break look }
            }
        }
        walker.move(dt, wish: aside, press: false, held: false)
        if aside == .zero, walker.speed < 0.2 { face(hero, dt) }
    }

    // MARK: leaps, and ways down

    /// Just as the hero did, and in the same time. If somebody came to where it lands, it lands beside him.
    private mutating func leap(_ dt: Float, _ trail: Trail, _ cats: [V3], lead: V3, until end: Int) {
        time += Double(dt)
        while at < end, trail[at].time < time { at += 1 }
        let a = trail[max(at - 1, trail.first)], b = trail[at], there = time >= b.time
        let p = there ? b.cat.position : simd_mix(a.cat.position, b.cat.position, V3(repeating: clamp(Float((time - a.time) / max(b.time - a.time, 1e-4)))))
        off *= 1 - ease(7, dt)
        let goal = trail[end].cat.position + off
        for (i, cat) in cats.enumerated() where simd_length(cat + (i == 0 ? lead : .zero) - goal) < 0.45 {
            let d = V2(goal.x - cat.x, goal.z - cat.z), l = simd_length(d), to = l > 0.02 ? d / l : V2(cos(walker.yaw), -sin(walker.yaw))
            if abs(walker.floor(V2(goal.x, goal.z) + to * 0.16, below: goal.y + 0.1) - goal.y) < 0.06 { off += V3(to.x, 0, to.y) * dt * 3 }
        }
        walker = there ? b.cat : a.cat
        walker.shift(by: p - walker.position + off)
        if at == end, there { way = .own }
    }

    /// Down the steps of the wall, one by one. It looks before each hop, and makes room for a hero who comes up.
    private mutating func descend(_ dt: Float, _ trail: Trail, _ hero: Walker, _ cats: [V3]) {
        guard walker.state == .ground, let ledges = walker.place.ledges else { walker.move(dt, wish: .zero, press: false, held: false, playerStick: .zero); held = 0; return }
        held += dt
        let p = V2(walker.position.x, walker.position.z), on = ledges.index(at: walker.position)
        if on == nil, walker.position.y < 1 { (way, at, held) = (.own, next, 0); return }
        if hero.position.y > 0.3, ledges.leadsDown(from: hero.position) { (way, held) = (.own, 0); at = trail.stand(until: trail.last); return }
        var to = V2.zero, hop = false
        if on == 0 { to = CourtyardLedges.out * 0.4 } else {
            let next = CourtyardLedges.center(ledges.tops[on.map { $0 - 1 } ?? ledges.tops.count - 2]), roof = CourtyardLedges.center(ledges.tops[ledges.tops.count - 1])
            to = V2(next.x, next.z) - p; to = to / simd_length(to) * 0.5
            let edge = V2(roof.x, roof.z) - p, l = simd_length(edge)
            if on == nil, l > 0.2 { to = edge / l * clamp(l, 0.25, 0.9) }
            else if held < 0.25 || cats.contains(where: { simd_length($0 - next) < 0.5 }) { to = .zero }
            else { hop = ledges.landing(from: walker.position, aim: simd_normalize(to), press: true, standing: false, place: walker.place) != nil }
        }
        walker.move(dt, wish: to, press: hop, held: false, playerStick: to)
        if hop { held = 0 }
    }

    /// The steps if they are near, or else a wall below the edge that the hero leapt from: free all the way, and from its foot one can walk on after him.
    private mutating func findWayDown(_ trail: Trail, _ end: Int) -> Bool {
        let place = walker.place, edge = trail[at].cat.position, goal = trail[end].cat.position
        func on(_ way: Way, from foot: V3) -> Bool {
            let foot = Walker(place: place, on: foot, yaw: 0)
            guard let i = stride(from: end, through: min(trail.last, end + 120), by: 6).first(where: { trail[$0].cat.state == .ground && foot.reaches(trail[$0].cat.position) }) else { return false }
            (self.way, next, time, held, lost) = (way, i, 0, 0, 0); return true
        }
        if place.ledges?.leadsDown(from: walker.position) == true, on(.steps, from: CourtyardLedges.foot) { return true }
        var d = V2(goal.x - edge.x, goal.z - edge.z); d = simd_length(d) > 0.05 ? simd_normalize(d) : V2(-sin(walker.yaw), -cos(walker.yaw))
        for aside: Float in [0, 0.5, -0.5, 1, -1, 1.5, -1.5] {
            var p = edge + V3(-d.y, 0, d.x) * aside; p.y = edge.y - 0.6
            for _ in 0..<40 where place.solid(p) { p += V3(d.x, 0, d.y) * 0.05 }
            guard !place.solid(p), let wall = place.push(&p, radius: 0.13, step: 0) else { continue }
            let floor = place.walkingFloor([p.x, p.z], below: p.y), yaw = atan2(wall.normal.x, wall.normal.y)
            guard stride(from: floor + 0.25, to: edge.y - 0.2, by: 0.25).allSatisfy({ place.depth([p.x, $0, p.z]) < 0.02 }), on(.wall, from: [p.x, floor, p.z]) else { continue }
            drop = Drop(from: walker.position, edge: [p.x, edge.y - 0.3, p.z], floor: floor, crest: max(edge.y, wall.top) + 0.1, yaw: walker.yaw, turn: turn(from: walker.yaw, to: yaw))
            return true
        }
        return false
    }

    /// Over the edge and down backwards, with its claws, as cats come down a trunk. Nil on the ground.
    private mutating func climbDown(_ dt: Float, _ cats: [V3]) -> Clinging? {
        guard let d = drop else { way = .own; return nil }
        time += Double(dt)
        let t = clamp(Float(time) / 0.8), yaw = d.yaw + d.turn * smooth(0, 0.8, t), before = walker.position
        var p = simd_mix(d.from, d.edge, V3(repeating: smooth(0.15, 0.9, t)))
        p.y = t < 0.5 ? lerp(d.from.y, d.crest, smooth(0, 0.5, t)) : lerp(d.crest, d.edge.y, smooth(0.5, 1, t))
        if t == 1 {
            let taken = cats.contains { simd_length(V2($0.x - p.x, $0.z - p.z)) < 0.45 && before.y > $0.y && before.y - $0.y < 0.8 }
            p.y = max(d.floor, min(before.y, d.edge.y) - (taken ? 0 : 2.2 * dt))
            p += V3(sin(yaw), 0, cos(yaw)) * 0.2 * smooth(0.6, 0, p.y - d.floor) // the last bit it lets go of the wall
            if p.y < d.floor + 0.02 { walker = Walker(place: walker.place, on: [p.x, d.floor, p.z], yaw: yaw); (way, drop, at) = (.own, nil, next); return nil }
        }
        walker = Walker(place: walker.place, on: p, yaw: yaw)
        walker.shift(by: [0, p.y - walker.position.y, 0]); clings = true
        return Clinging(place: walker.place, position: p, velocity: (p - before) / max(dt, 1e-4), yaw: yaw, state: t < 1 ? .air : .climb)
    }
    private struct Clinging: Mover {
        let place: Place, position, velocity: V3, yaw: Float, state: Walker.State
        var events: [Walker.Event] { [] }
        func floor(_ p: V2, below y: Float) -> Float { place.walkingFloor(p, below: y) }
        func clear(_ p: V3) -> Bool { place.depth(p) <= 0.01 }
    }
}

private extension Walker {
    /// Could it simply walk there: a straight way with no wall, drop or high step, and room for the body?
    func reaches(_ to: V3) -> Bool {
        let d = V2(to.x - position.x, to.z - position.z), l = simd_length(d)
        guard l < 14, abs(to.y - position.y) < 0.3 + l * 0.6 else { return false }
        let n = max(1, Int(l / 0.2)), side = l > 0.01 ? V2(-d.y, d.x) / l * 0.15 : .zero
        var y = position.y
        for i in 1...n {
            let p = V2(position.x, position.z) + d * (Float(i) / Float(n)), next = floor(p, below: y + 0.28)
            guard abs(next - y) < 0.26 else { return false }
            for q in [p, p + side, p - side] where abs(floor(q, below: next + 1.3) - next) > 0.26 || place.depth([q.x, next + 0.3, q.y]) > 0 { return false }
            y = next
        }
        return abs(y - to.y) < 0.2
    }
}

/// Where the hero went: every hand's breadth on the ground, and every moment of a leap or a climb.
struct Trail {
    struct Step { let time: Double, cat: Walker }
    private var steps: [Step] = [], clock = 0.0, before: Step?
    private(set) var first = 0                       // steps are numbered from the start of the visit; the oldest are forgotten
    var last: Int { first + steps.count - 1 }
    subscript(i: Int) -> Step { steps[i - first] }

    mutating func add(_ dt: Float, _ cat: Walker) {
        clock += Double(dt)
        let step = Step(time: clock, cat: cat)
        defer { before = step }
        if let last = steps.last, last.cat.state == .ground {
            if cat.state == .ground, simd_length(cat.position - last.cat.position) < 0.08 { return }
            if cat.state != .ground, let before, before.time > last.time { steps.append(before) } // just where he leapt from
        }
        steps.append(step)
        if steps.count > 4000 { steps.removeFirst(1000); first += 1000 }
    }

    /// The last step on firm ground, no later than `until`, with room beside all these cats.
    func free(of cats: [V3], by gap: Float, until: Int, after: Int) -> Int? {
        var i = min(until, last)
        while i > after, i >= first {
            let cat = self[i].cat
            if cat.state == .ground, cats.allSatisfy({ simd_length($0 - cat.position) >= gap }) { return i }
            i -= 1
        }
        return nil
    }
    /// Where the leap that begins after a step comes down; nil while the hero is still in the air.
    func landing(after i: Int) -> Int? { i < last ? (i + 1...last).first { self[$0].cat.state == .ground } : nil }
    /// The last step on firm ground.
    func stand(until: Int) -> Int { (first...until).last { self[$0].cat.state == .ground } ?? first }
    /// A step not far behind the hero that he cannot see from where he is.
    func hidden(from hero: Walker) -> Int? {
        let p = V2(hero.position.x, hero.position.z)
        return (first...last).last {
            let c = self[$0].cat, q = V2(c.position.x, c.position.z)
            return c.state == .ground && abs(c.position.y - hero.position.y) < 1.5 && simd_length(q - p) > 4 && !hero.place.open(from: p, to: q, wide: 0.02)
        }
    }
}

extension CourtyardLedges {
    /// The ground before the bench.
    static var foot: V3 { point(0.78, 1.3, 0.3) }
    /// The step a cat stands on.
    func index(at p: V3) -> Int? { let q = Self.local(V2(p.x, p.z)); return tops.firstIndex { $0.kind != .roof && $0.covers(q) && abs($0.height - p.y) < 0.1 } }
    /// Can a small cat get down from here by the steps: it stands on one of them, or on their roof not far from the last.
    func leadsDown(from p: V3) -> Bool {
        let q = Self.local(V2(p.x, p.z)), roof = tops[tops.count - 1]
        return index(at: p) != nil || abs(p.y - roof.height) < 0.5 && q.y < 0.1 && q.y > -9 && abs(q.x - roof.along) < 9
    }
}
