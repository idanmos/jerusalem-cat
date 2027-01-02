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
/// Where his cape carried him it finds its own way, since it has none: by the steps on the wall or backwards down the wall itself, and round by the streets.
struct Kitten {
    private enum Way: Equatable { case own, leap(Int), steps, wall, streets }
    private struct Drop {
        let brink: V2, crest, yaw: Float
        var edge: V3, floor: Float
        var over: (from: V3, yaw: Float)?
        /// Keep crossing a crowded landing even when a different cat becomes the closest.
        var traverse: Float?
    }
    /// Where he is, the ground beside or below him, the way there on foot, and into which wall to go up. Without a way it is where he went up himself.
    private struct Aim { let goal: V3, foot: V2, up: V2?; var way: [Paths.Point] = [], down = false; var around: Bool { !way.isEmpty } } // `down`: to the edge of a roof
    private(set) var walker: Walker
    private(set) var pose = CatPose(kitten: true)
    private(set) var found = false, calls = false
    private(set) var clings = false                  // it hangs on a wall by its claws
    private(set) var fetched = 0                     // how often it had to be set down behind the hero. For the tests: never
    private(set) var at = 0                          // the step of the hero that it goes to
    var leads: Bool { switch way { case .own, .leap: true; default: false } } // on his way, for the kitten behind it
    private var way = Way.own, going = false, look = 0, seek = 0, next = 0, missed = -1, held: Float = 0, lost: Float = 0, dares = false // `dares`: a deeper leap, as there is no other way
    private var time = 0.0, off = V3.zero, was = V3.zero, drop: Drop?, aim: Aim?, mark: Paths.Point?, round = false
    /// Last failed destination retried from a fresh search after traffic or a blocked ledge.
    private var retriedGoal: V3?
    private var paths = Paths(), ends: (goal: V3, feet: [(foot: V2, up: V2?)], down: Bool)?, apart: V3?   // while it works out a way, and where he stood when none led to him over this roof
    private var folk: [V3] = []                      // people and street cats, whom it makes way for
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

    /// Rechecks the step under the paws after the last crowd correction.
    /// `cats` are the hero and the kittens before it, `bodies` who else stands about, `until` the step that the kitten before it goes to.
    mutating func follow(_ dt: Float, _ trail: Trail, hero: Walker, cats: [V3], bodies: [(V3, Float)], until: Int) {
        calls = false; clings = false; clock += dt
        at = max(at, trail.first); folk = bodies.map(\.0)
        if case .leap(let end) = way, end < trail.first { way = .own }
        var moving = true
        if !passCrowd(dt, hero: hero) {
            switch way {
            case .own: moving = walk(dt, trail, hero, cats, until: until)
            case .leap(let end): leap(dt, trail, cats, lead: hero.state == .air ? hero.velocity * 0.2 : .zero, until: end)
            case .steps: descend(dt, trail, hero, cats)
            case .wall: if let body = climbDown(dt, cats) { pose.update(dt, body); return }
            case .streets: goRound(dt, trail, hero, cats)
            }
        }
        if walker.state == .ground { // others are solid for it too: they shove it gently, and never off an edge
            let before = walker
            walker.keepOut(of: bodies + cats.map { ($0, 0.1) })
            let d = walker.position - before.position, l = simd_length(d)
            if l > 3 * dt { walker = before; walker.shift(by: d * (3 * dt / l)) }
            if walker.floor([walker.position.x, walker.position.z], below: before.position.y + 0.1) < before.position.y - 0.1 { walker = before }
            yieldSpace(dt, beside: hero.position)
            walker.clearFollowerContact(dt)
            walker.settleFollowerStep(dt)
        }
        let far = simd_length(hero.position - walker.position)
        if let goal = retriedGoal, far < 1 || simd_length(hero.position - goal) > 6 { retriedGoal = nil }
        if far > 3.5, clock > 4 { clock = .random(in: 0...1.5); calls = true; pose.meow() } // wait for me
        if walker.gliding { pose.update(dt, Body(place: walker.place, position: walker.position, velocity: walker.velocity, yaw: walker.yaw, state: .air)); return }
        pose.update(dt, walker, act: .init(glad: true), gaze: moving ? nil : hero.position + [0, 0.25, 0])
    }

    /// Anchor for detecting a ground stall across changes of trail target.
    private var crowdAnchor = V3.zero
    /// Accumulated delay while pinned, then remaining time for the detour.
    private var crowdWait: Float = 0
    /// Temporary clear point outside the wall, valid only on the same level.
    private var bypass: V3?

    /// Walk around a nearby pedestrian or street cat when the trail repeatedly leads into it.
    /// - Parameters:
    ///   - dt: Simulation interval in seconds.
    ///   - hero: Leader at the far end of the trail.
    /// - Returns: Whether this step was spent walking toward a clear side of the obstacle.
    private mutating func passCrowd(_ dt: Float, hero: Walker) -> Bool {
        let p = walker.position
        guard way == .own || way == .streets, walker.state == .ground, !walker.perched, !walker.mounting,
              simd_length(hero.position - p) > 3.2 else {
            crowdWait = 0
            bypass = nil
            return false
        }
        if let goal = bypass {
            let d = V2(goal.x - p.x, goal.z - p.z), distance = simd_length(d)
            crowdWait -= dt
            if distance > 0.12, crowdWait > 0, walker.walks(to: goal, hop: 0.1) {
                var wish = d / distance
                for actor in folk {
                    let away = V2(p.x - actor.x, p.z - actor.z)
                    let gap = simd_length(away)
                    guard gap > 0.01, gap < 0.49, abs(p.y - actor.y) < 0.5 else { continue }
                    let normal = away / gap
                    let sideways = V2(normal.y, -normal.x)
                    let turn = simd_dot(sideways, wish) >= 0 ? sideways : -sideways
                    wish = turn * 0.75 + normal * 0.65
                }
                let ahead = p + V3(wish.x, 0, wish.y) * 0.24
                guard abs(walker.floor([ahead.x, ahead.z], below: p.y + 0.1) - p.y) < 0.1 else {
                    bypass = nil
                    crowdWait = 0
                    return false
                }
                walker.move(dt, wish: wish * min(0.6, distance * 1.6), press: false, held: false)
                return true
            }
            bypass = nil
            crowdWait = 0
        }
        if simd_length(p - crowdAnchor) > 0.3 {
            crowdAnchor = p
            crowdWait = 0
        }
        crowdWait += dt
        guard crowdWait > 0.55 else { return false }
        crowdWait = 0
        guard let body = folk.min(by: { simd_length_squared($0 - p) < simd_length_squared($1 - p) }),
              simd_length(body - p) < 0.65 else { return false }
        let center = V3(body.x, p.y, body.z)
        var clear = p
        guard let wall = walker.place.push(&clear, radius: 0.38, step: Walker.step, cat: true) else { return false }
        let outward = V3(wall.normal.x, 0, wall.normal.y)
        let along = V3(outward.z, 0, -outward.x)
        let choices = [center + outward * 0.75 + along * 0.55, center + outward * 0.75 - along * 0.55]
        for point in choices.sorted(by: { simd_length_squared($0 - hero.position) < simd_length_squared($1 - hero.position) }) {
            if walker.walks(to: point, hop: 0.1), folk.allSatisfy({ simd_length($0 - point) > 0.45 }) {
                bypass = point
                crowdWait = 0.8
                break
            }
        }
        return false
    }

    /// When pinned against a wall, sidestep on the same support instead of pushing through the hero.
    /// - Parameters:
    ///   - dt: Simulation step in seconds.
    ///   - hero: World position of the leading cat.
    private mutating func yieldSpace(_ dt: Float, beside hero: V3) {
        let p = walker.position
        let separation = V2(p.x - hero.x, p.z - hero.z)
        let distance = simd_length(separation)
        guard distance < 0.25, abs(p.y - hero.y) < 0.28 else { return }
        let away = distance > 0.001 ? separation / distance : V2(cos(walker.yaw), -sin(walker.yaw))
        let side = V2(-away.y, away.x)
        for axis in [away, away * 0.6 + side * 0.8, away * 0.6 - side * 0.8, side, -side] {
            let offset = axis * min(1.6 * dt, 0.27 - distance)
            let next = p + V3(offset.x, 0, offset.y)
            let floor = walker.floor([next.x, next.z], below: p.y + 0.06)
            guard abs(floor - p.y) < 0.06 else { continue }
            var test = next
            walker.place.push(&test, radius: 0.09, step: Walker.step, cat: true)
            guard simd_length(test - next) < 0.002 else { continue }
            walker.shift(by: next - p)
            break
        }
    }

    /// Close ranks on level streets and leave more room across changes in height.
    /// Along the hero's way as far as there is room beside him. False if it stands.
    private mutating func walk(_ dt: Float, _ trail: Trail, _ hero: Walker, _ cats: [V3], until: Int) -> Bool {
        let speed = min(hero.speed, trail.pace)
        let heightGap = abs(hero.position.y - walker.position.y)
        let gap = 0.5 + speed * lerp(0.05, 0.2, smooth(0.4, 1.2, heightGap))
        let all = cats + folk
        if walker.state == .climb { stand(walker.position, walker.yaw) } // after a leap his press is still in it, and it would climb where he did not
        if walker.state == .ground, trail.free(of: all, by: gap, until: until, after: at - 1) == nil, let back = trail.free(of: all, by: gap, until: min(until, at), after: at - 60),
           simd_length(trail[back].cat.position - hero.position) < simd_length(walker.position - hero.position) - 0.3, walker.walks(to: trail[back].cat.position) { at = back } // the best places are taken
        guard walker.state == .ground, var goal = trail.free(of: all, by: gap, until: until, after: at - 1) else {
            if come(dt, hero, gap) { lost = 0; return true }
            if walker.state == .ground { lost = hero.state == .ground && simd_length(hero.position - walker.position) > 2 ? lost + dt : 0 } // in a hop it goes on counting: under a panel it would hop for ever
            if lost > 0.6 { (way, lost, held, missed) = (.streets, 0, 0, at); return false } // too far or around a corner
            rest(dt, cats, hero); return false
        }
        if goal == at, let end = trail.landing(after: at), trail.far(at, end) || end > at + 1 && room(beside: trail[end].cat.position, all) { goal = end } // he stands where he came down
        if goal > at { // the last of his steps that it can simply walk to, so that it does not run all his circles after him
            if look <= at || look > goal { look = goal }
            if trail[look].cat.state == .ground, walker.walks(to: trail[look].cat.position) { at = look; look = goal } else { look -= max(1, (look - at) / 3) }
        }
        func toward() -> V2 { V2(trail[at].cat.position.x - walker.position.x, trail[at].cat.position.z - walker.position.z) }
        while at < goal, trail[at + 1].cat.state == .ground, simd_length(toward()) < 0.4 { at += 1 }
        let to = toward(), l = simd_length(to), up = trail[at].cat.position.y - walker.position.y
        let ahead = V2(walker.position.x, walker.position.z) + to / max(l, 0.01) * 0.22
        let edge = walker.floor(ahead, below: walker.position.y + 0.5) < walker.position.y - (up < -0.3 ? Trail.deep : 0.3) // it never walks over a high one: there he leapt
        going = at < goal || l > (going ? 0.08 : 0.25)
        if at < goal, abs(up) < 0.3, l < 1.5, let end = trail.landing(after: at) {
            if trail.far(at, end) { // it looks for a way of its own
                let before = held; held += dt
                let here = V2(walker.position.x, walker.position.z), trunk = walker.perched ? walker.place.tree(near: here, reach: 0.3) : nil
                if trunk != nil || walker.position.y < walker.place.ground(here) + 1.5 { // out of a tree backwards
                    if let trunk { walker.move(dt, wish: simd_normalize(trunk.at - here), press: true, held: false) }
                    (way, at, held, lost) = (.streets, end, 0, 0); return true
                }
                if before == 0 || Int(held * 4) > Int(before * 4), findWayDown(trail, end) { return true }
                if held > 0.7 { (way, at, held, lost) = (.streets, end, 0, 0); return true } // and goes over the roof to one
                rest(dt, cats, hero); return false
            }
            if cats.contains(where: { simd_length($0 - trail[at].cat.position) < 0.4 }) { rest(dt, cats, hero); return false }
            if l < (edge || held > 0.3 ? 0.4 : 0.1) { // nose to a wall it comes no nearer than this
                (held, lost) = (0, 0)
                if walker.walks(to: trail[end].cat.position) { at = end; return true } // he came down where one can simply walk
                guard trail.free(of: all, by: 0.45, until: end, after: end - 1) != nil || room(beside: trail[end].cat.position, all) else { rest(dt, cats, hero); return false }
                if let up = trail.climbed(at, end) { // with its own claws
                    (way, at, held, aim, mark) = (.streets, end, 0, Aim(goal: trail[end].cat.position, foot: up.foot, up: up.way), (up.foot, false)); return true
                }
                (way, time, off) = (.leap(end), trail[at].time, walker.position - trail[at].cat.position)
                return true
            }
        } else if l < 0.1, abs(up) < 0.3 { (held, lost) = (0, 0); rest(dt, cats, hero); return false }
        guard going else { rest(dt, cats, hero); return false }
        // it goes as fast as the hero does, and faster the more it is behind; where he leapt or stopped it comes to a stop first
        let stops = at < trail.last && trail[at + 1].cat.state != .ground || at == goal && speed < 0.3
        let pace = stops ? l * 0.9 : at == goal ? speed / Walker.run + (l - 0.25) * 1.2 : l * 1.6
        held = stuck(held, dt)
        guard step(dt, edge ? .zero : to / max(l, 0.01) * clamp(pace, 0.18, 1), level: up < 0.14, cats) else { rest(dt, cats, hero); return false }
        if abs(up) > 0.3 && l < 0.5 || held > 0.8 { search(dt, trail, hero, to, up) }
        return true
    }

    /// Somebody stands where it would come down: is there level floor for one more beside him? On a roof there is, on a crate there is not.
    private func room(beside p: V3, _ others: [V3]) -> Bool {
        (0..<8).contains { let a = Float($0) * .pi / 4, q = V2(p.x + sin(a) * 0.5, p.z + cos(a) * 0.5)
            return abs(walker.floor(q, below: p.y + 0.1) - p.y) < 0.06 && others.allSatisfy { simd_length(V2($0.x, $0.z) - q) > 0.4 || abs($0.y - p.y) > 0.6 }
        }
    }

    /// One picture on its own legs. It does not hop onto a thing where somebody sits. `level`: his step is no higher.
    private mutating func step(_ dt: Float, _ wish: V2, press: Bool = false, level: Bool = false, _ cats: [V3]) -> Bool {
        let before = walker, ahead = wish / max(simd_length(wish), 0.12), here = V2(walker.position.x, walker.position.z)
        walker.move(dt, wish: wish, press: press, held: false)
        if level, walker.mounting, !before.mounting, [here, here + ahead * 0.25].contains(where: { walker.place.lid($0, over: before.position.y + 0.1) < before.position.y + 1.2 }) { // under a panel it creeps on
            walker = before; walker.move(dt, wish: ahead * 0.12, press: false, held: false)
        }
        guard walker.mounting, cats.contains(where: { $0.y > before.position.y + 0.15 && simd_length(V2($0.x - before.position.x, $0.z - before.position.z)) < 1.2 }) else { return true }
        walker = before
        return false
    }

    /// On its own legs at just this height, with nothing in them that he had pressed.
    private mutating func stand(_ p: V3, _ yaw: Float) { walker = Walker(place: walker.place, on: p, yaw: yaw); walker.shift(by: [0, p.y - walker.position.y, 0]) }

    /// Counts how long it does not get on: against a wall or a body its legs run on the spot, and it trembles there.
    private mutating func stuck(_ t: Float, _ dt: Float) -> Float {
        guard simd_length(walker.position - was) > 0.12 else { return t + dt }
        was = walker.position; return 0
    }

    /// No step of his is left to go to, because he stands there: straight to him, until it is beside him.
    private mutating func come(_ dt: Float, _ hero: Walker, _ gap: Float) -> Bool {
        let d = V2(hero.position.x - walker.position.x, hero.position.z - walker.position.z), l = simd_length(d)
        guard l > gap + 0.2, hero.state == .ground, walker.walks(to: hero.position) else { return false }
        walker.move(dt, wish: d / l * clamp((l - gap) * 1.2, 0.18, 1), press: false, held: false)
        return true
    }

    /// The way is lost: something moved, or it fell off. It goes where the hero passed nearest to it, or finds the steps.
    private mutating func search(_ dt: Float, _ trail: Trail, _ hero: Walker, _ to: V2, _ up: Float) {
        lost += dt
        if up < -0.3, walker.place.ledges?.leadsDown(from: walker.position) == true { (way, next, lost, held) = (.steps, at, 0, 0); return }
        if simd_length(to) < 0.5, abs(up) < 0.3, lost < 1 { walker.shift(by: V3(to.x, 0, to.y) * ease(4, dt)); return }
        for _ in 0..<10 {
            seek = seek - 3 < trail.first || seek > trail.last ? trail.last : seek - 3
            if trail[seek].cat.state == .ground, walker.walks(to: trail[seek].cat.position) { (at, lost, held) = (seek, 0, 0); return }
        }
        if lost > 1 { (way, lost, held, missed) = (.streets, 0, 0, at) }
    }
    /// Rebuild the route once per destination before resorting to hidden recovery.
    private mutating func fetch(_ trail: Trail, _ hero: Walker) {
        guard lost > 8 || paths.shut.count > 4 else { return }
        if retriedGoal == nil {
            retriedGoal = hero.position
            (aim, mark, ends, apart) = (nil, nil, nil, nil)
            (held, lost, way) = (0, 0, .streets)
            paths.reopen()
            return
        }
        guard let i = trail.hidden(from: hero) else { return }
        retriedGoal = nil
        walker = Walker(place: walker.place, on: trail[i].cat.position, yaw: trail[i].cat.yaw)
        (way, at, lost, held) = (.own, i, 0, 0); paths.reopen(); fetched += 1
    }

    private mutating func face(_ hero: Walker, _ dt: Float) {
        let before = walker
        walker.settle(dt * 0.3, yaw: atan2(walker.position.x - hero.position.x, walker.position.z - hero.position.z))
        if walker.floor([walker.position.x, walker.position.z], below: before.position.y + 0.1) < before.position.y - 0.1 { walker = before } // a wall behind it would turn it off the edge
    }

    /// It stands and looks at the hero, and takes a quiet step aside when somebody comes, if there is floor for it.
    /// Avoid a new drop while resting without rewinding a fall already in progress.
    private mutating func rest(_ dt: Float, _ cats: [V3], _ hero: Walker) {
        walker.releaseUnsupportedGround()
        var aside = V2.zero
        let y = walker.position.y, here = V2(walker.position.x, walker.position.z), lead = V3(hero.velocity.x, 0, hero.velocity.z) * 0.2, all = cats + folk
        func room(_ p: V2) -> Bool { // not into the next one
            all.allSatisfy { let l = simd_length(V2($0.x, $0.z) - p); return l > 0.34 || abs($0.y - y) > 0.5 || l > simd_length(V2($0.x, $0.z) - here) }
        }
        look: for (i, cat) in all.enumerated() {
            let body = i == 0 ? cat + lead : cat, d = V2(walker.position.x - body.x, walker.position.z - body.z), l = simd_length(d)
            guard l < (i < cats.count ? 0.42 : 0.5), abs(body.y - y) < (i == 0 && hero.state == .air ? 1.3 : 0.35) else { continue }
            let away = atan2(l > 0.02 ? d.x : cos(walker.yaw), l > 0.02 ? d.y : -sin(walker.yaw))
            for deep: Float in [0.06, 1.3] { for bend: Float in [0, 0.8, -0.8, 1.6, -1.6, 2.4, -2.4] { // and off a crate or a garden wall, if there is no room for two on it
                let to = V2(sin(away + bend), cos(away + bend)), p = here + to * 0.24, floor = walker.floor(p, below: y + 0.1)
                if abs(floor - y) < deep, walker.clear([p.x, floor + 0.14, p.y]), room(p) { aside = to * 0.32; break look }
            } }
        }
        let before = walker
        walker.move(dt, wish: aside, press: false, held: false)
        if walker.mounting { walker = before; walker.move(dt, wish: .zero, press: false, held: false) } // aside, never up
        if before.state == .ground, before.floor(here, below: y + 0.1) >= y - 0.14,
           walker.floor([walker.position.x, walker.position.z], below: y + 0.1) < y - 1.3 { walker = before; walker.halt() } // nor off a roof by its own swing
        if aside == .zero, walker.speed < 0.2 { face(hero, dt) }
    }

    // MARK: leaps, and ways down

    /// Just as the hero did, and in the same time, but where he glided it falls. If somebody came to where it lands, it lands beside him.
    private mutating func leap(_ dt: Float, _ trail: Trail, _ cats: [V3], lead: V3, until end: Int) {
        time += Double(dt) * (trail[at].cat.gliding ? 1.4 : 1)
        while at < end, trail[at].time < time { at += 1 }
        let a = trail[max(at - 1, trail.first)], b = trail[at], there = time >= b.time
        let p = there ? b.cat.position : simd_mix(a.cat.position, b.cat.position, V3(repeating: clamp(Float((time - a.time) / max(b.time - a.time, 1e-4)))))
        off *= 1 - ease(7, dt)
        let goal = trail[end].cat.position + off
        for (i, cat) in cats.enumerated() where b.cat.state != .climb && simd_length(cat + (i == 0 ? lead : .zero) - goal) < 0.45 { // but not through the leaves of a tree
            let d = V2(goal.x - cat.x, goal.z - cat.z), l = simd_length(d), to = l > 0.02 ? d / l : V2(cos(walker.yaw), -sin(walker.yaw))
            func free(_ p: V3, _ way: V2) -> Bool { walker.clear([p.x + way.x * 0.3, p.y + 0.14, p.z + way.y * 0.3]) }
            if let way = [to, V2(-to.y, to.x), V2(to.y, -to.x)].first(where: { abs(walker.floor(V2(goal.x, goal.z) + $0 * 0.16, below: goal.y + 0.1) - goal.y) < 0.06 && free(goal, $0) && free(walker.position, $0) }) {
                off += V3(way.x, 0, way.y) * dt * 3
            }
        }
        if simd_length(off) > 0.02 { // beside his way there may be a wall or a pot: back toward it
            off *= [Float(1), 0.7, 0.4].first { let at = p + off * $0; var free = at; walker.place.push(&free, radius: 0.1, step: 0.1, cat: true); return simd_length(free - at) < 0.002 } ?? 0
        }
        let went = V2(p.x + off.x - walker.position.x, p.z + off.z - walker.position.z), jerk = simd_length(went) - 7 * dt
        if jerk > 0 { let back = went / simd_length(went) * jerk; off -= V3(back.x, 0, back.y) } // where a wall let go of him all at once it stays gentle
        walker = there ? b.cat : a.cat
        walker.shift(by: p - walker.position + off)
        guard at == end, there else { return }
        way = .own
        var next = walker; next.move(dt, wish: .zero, press: false, held: false)
        if next.state != .ground || next.crouch != nil { stand(walker.position, walker.yaw) } // he had pressed for his next jump already
        let ahead = walker.position + walker.velocity * 0.12 // on a sill or the rim of a roof it stops at once
        if walker.floor([ahead.x, ahead.z], below: walker.position.y + 0.1) < walker.position.y - 0.2 { walker.halt() }
    }

    /// Down the steps of the wall, one by one. It looks before each hop, and makes room for a hero who comes up.
    private mutating func descend(_ dt: Float, _ trail: Trail, _ hero: Walker, _ cats: [V3]) {
        guard walker.state == .ground, let ledges = walker.place.ledges else { walker.move(dt, wish: .zero, press: false, held: false, playerStick: .zero); held = 0; return }
        held += dt
        let p = V2(walker.position.x, walker.position.z), on = ledges.index(at: walker.position)
        if on == nil, walker.position.y < 1 { onAgain(); return }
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

    /// The roof under the tank or the panel on which somebody stands.
    private func roof(under p: V3) -> V3 {
        var roof = p
        for _ in 0..<4 { // a tank has a stand, and the stand may be on a shed
            let y = walker.floor([p.x, p.z], below: roof.y - 0.2)
            if y > walker.place.ground([p.x, p.z]) + 1.5, p.y - y < 2.2 { roof.y = y } else { break }
        }
        for k in 0..<8 { // its rim is a hand higher
            let d = V3(sin(Float(k) * .pi / 4), 0, cos(Float(k) * .pi / 4)), near = [Float(0.45), 0.9].map { walker.floor([p.x + d.x * $0, p.z + d.z * $0], below: roof.y - 0.1) }
            if roof.y - near[0] > 0.2, roof.y - near[0] < 0.7, abs(near[0] - near[1]) < 0.05 { return [p.x + d.x * 0.45, near[0], p.z + d.z * 0.45] }
        }
        return roof
    }
    /// From a garden wall, a flower box or a car it simply leaps into the street, and from a little higher where there is no other way.
    private func leapsDown(_ deep: Float) -> Bool {
        let p = walker.position, place = walker.place
        return p.y < place.ground([p.x, p.z]) + deep && (0..<16).contains { // the roof of a car is wider
            let q = V2(p.x, p.z) + V2(sin(Float($0) * .pi / 4), cos(Float($0) * .pi / 4)) * ($0 < 8 ? 0.6 : 1.3)
            return walker.floor(q, below: p.y + 0.1) < place.ground(q) + 0.5 && place.open(q, wide: 0.13)
        }
    }
    /// Rotate the 15-degree wall probes independently of randomized meow timing.
    private var wallScan = 0
    /// Origin and direction of a failed roof approach until the kitten clears the obstruction.
    private var blockedApproach: (origin: V3, direction: V2)?
    /// Angular offset for this pass, in radians.
    private var turned: Float { Float(wallScan) * .pi / 36 }

    /// Selects a clear descent, avoiding a repeatedly blocked direction.
    /// - Parameters:
    ///   - trail: The leader's recent route.
    ///   - end: Destination step.
    /// - Returns: Whether a supported route was found.
    private mutating func findWayDown(_ trail: Trail, _ end: Int) -> Bool {
        let place = walker.place, here = roof(under: walker.position), goal = trail[end].cat.position
        func street(_ p: V3) -> Bool { p.y < place.ground([p.x, p.z]) + 0.5 && place.open([p.x, p.z], wide: 0.12) }
        func on(_ way: Way, from foot: V3, _ stage: Bool) -> Bool { // from its foot it walks on after him, goes round by the streets, or down the next wall
            let cat = Walker(place: place, on: foot, yaw: 0)
            let i = stride(from: end, through: min(trail.last, end + 120), by: 6).first { trail[$0].cat.state == .ground && cat.walks(to: trail[$0].cat.position) }
            guard i != nil || street(foot) || stage && foot.y < here.y - 1 && place.walls(round: foot, turned: turned, by: { _ in 0 }).contains(where: { street($0.foot) }) else { return false }
            (self.way, next, round, time, held, lost, aim) = (way, i ?? end, i == nil, 0, 0, 0, nil); return true
        }
        if place.ledges?.leadsDown(from: walker.position) == true, on(.steps, from: CourtyardLedges.foot, false) { return true }
        func slit(_ p: V2) -> Bool { (0..<8).filter { let a = Float($0) * .pi / 4; return place.open(from: p, to: p + V2(sin(a), cos(a)) * 1.2, wide: 0.13) }.count < 3 } // between a wall and a parked car nothing leads on
        let walls = place.walls(round: here, turned: turned, by: { simd_length($0 - V2(here.x, here.z)) + simd_length($0 - V2(goal.x, goal.z)) * 0.5 + (slit($0) ? 20 : 0) })
        for stage in [false, true] { for (foot, wall) in walls { // onto a lower roof only if none leads all the way
            // A cornice can catch the centre ray but leave both forepaws over a long drop.
            // Require room for the release and first stride before committing to a high landing.
            let base = V2(foot.x, foot.z)
            if foot.y > place.ground(base) + Trail.deep {
                let side = V2(-wall.normal.y, wall.normal.x)
                let release = base + wall.normal * 0.20
                guard [release, release + side * 0.12, release - side * 0.12, release + wall.normal * 0.18]
                    .allSatisfy({ abs(walker.floor($0, below: foot.y + Walker.step) - foot.y) <= Walker.step })
                else { continue }
            }
            let brink = V2(foot.x, foot.z) - wall.normal * 0.6, top = walker.floor(brink, below: here.y + 0.3), way = brink - V2(here.x, here.z), l = simd_length(way)
            if let blockedApproach, simd_length(blockedApproach.origin - walker.position) < 1,
               simd_dot(way, blockedApproach.direction) > 0.6 * l { continue }
            var cat = walker
            if here.y < walker.position.y { // first it hops off the tank it stands on
                guard let off = stride(from: Float(0.2), to: min(l, 2), by: 0.1).first(where: { place.depth([here.x + way.x / l * $0, here.y + 0.2, here.z + way.y / l * $0]) <= 0 }) else { continue }
                cat = Walker(place: place, on: [here.x + way.x / l * (off + 0.2), here.y, here.z + way.y / l * (off + 0.2)], yaw: 0)
            }
            guard abs(wall.top - top) < 0.8, l < 1 || cat.walks(to: [brink.x, top, brink.y], hop: 0.6), on(.wall, from: foot, stage) else { continue }
            drop = Drop(brink: brink, crest: max(top, wall.top) + 0.1, yaw: atan2(wall.normal.x, wall.normal.y), edge: [foot.x, top - 0.3, foot.z], floor: foot.y)
            return true
        } }
        return false
    }

    /// Approaches the edge and backs down the wall. Remembers blocked approaches.
    /// - Parameters:
    ///   - dt: Simulation interval in seconds.
    ///   - cats: Other cats near the landing.
    /// - Returns: The climbing pose, or nil while supported.
    private mutating func climbDown(_ dt: Float, _ cats: [V3]) -> Body? {
        guard let d = drop else { way = .own; return nil }
        guard let over = d.over else {
            let to = d.brink - V2(walker.position.x, walker.position.z), l = simd_length(to)
            held = stuck(held, dt)
            if walker.state == .ground, l < 0.12 || held > 1 && l < 1 { drop!.over = (walker.position, walker.yaw); time = 0 }
            else if held > 1 && l >= 1 || walker.state != .ground && walker.position.y < d.edge.y - 0.5 {
                if held > 1, l >= 1 { blockedApproach = (walker.position, to / l) }
                drop = nil
                (way, held) = (.streets, 0)
            }
            else { walker.move(dt, wish: l < 0.12 ? .zero : to / l * clamp(l, 0.25, 0.8), press: false, held: false) }
            return nil
        }
        time += Double(dt)
        let long = 0.6 + 0.2 * simd_length(d.edge - over.from), t = clamp(Float(time) / long), before = walker.position
        let yaw = over.yaw + turn(from: over.yaw, to: d.yaw) * smooth(0, 0.8, t)
        var p = simd_mix(over.from, d.edge, V3(repeating: smooth(0.15, 0.9, t)))
        p.y = t < 0.5 ? lerp(over.from.y, d.crest, smooth(0, 0.5, t)) : lerp(d.crest, d.edge.y, smooth(0.5, 1, t))
        if t == 1 {
            // somebody right below: it holds on, draws itself up, and goes sideways along the wall
            let below = cats.filter { simd_length(V2($0.x - p.x, $0.z - p.z)) < 0.45 && before.y > $0.y - 0.2 && before.y - $0.y < 0.8 }.min { $0.y > $1.y }
            p.y = max(d.floor, min(before.y, d.edge.y) + (below.map { before.y - $0.y < 0.6 ? 1.2 : 0 } ?? -2.2) * dt)
            if let below {
                let along = V3(cos(yaw), 0, -sin(yaw)), wall = V3(-sin(yaw), 0, -cos(yaw)), side: Float = d.traverse ?? (simd_dot(p - below, along) < 0 ? -1 : 1)
                for s in [side, -side] { // where the wall goes on, and there is a floor to come down to
                    let q = p + along * s * 0.6 * dt, floor = walker.place.walkingFloor([q.x, q.z], below: q.y)
                    if stride(from: q.y, to: floor + 0.2, by: -0.25).allSatisfy({ walker.place.solid([q.x + wall.x * 0.25, $0, q.z + wall.z * 0.25]) }), walker.place.depth(q) < 0.02, walker.place.depth([q.x, floor + 0.12, q.z]) < 0.02, abs(floor - d.floor) < 0.5 {
                        p = q
                        drop?.traverse = s
                        drop?.edge = [q.x, d.edge.y, q.z]
                        drop?.floor = floor
                        break
                    }
                }
            }
            if p.y < d.floor + 0.6 { // the last bit it lets go of the wall, and steps out between the pots before it
                let back = V3(sin(yaw), 0, cos(yaw)), far = [Float(0.2), 0.35, 0.5].first { walker.place.open([p.x + back.x * $0, p.z + back.z * $0], wide: 0.2) } ?? 0.2
                p += back * far * smooth(0.6, 0, p.y - d.floor)
            }
            if p.y < d.floor + 0.02 {
                // The wall foot can end on a narrow ledge. Verify the actual landing after stepping outward.
                let floor = walker.floor([p.x, p.z], below: d.floor + 0.10)
                if floor < d.floor - 0.14 {
                    p.x = d.edge.x
                    p.z = d.edge.z
                }
                let support = walker.floor([p.x, p.z], below: d.floor + 0.10)
                if support < d.floor - 0.14 {
                    drop?.floor = support
                } else {
                    stand([p.x, support, p.z], yaw)
                    drop = nil
                    blockedApproach = nil
                    onAgain()
                    return nil
                }
            }
        }
        stand(p, yaw); clings = true
        return Body(place: walker.place, position: p, velocity: (p - before) / max(dt, 1e-4), yaw: yaw, state: t < 1 ? .air : .climb)
    }
    private mutating func onAgain() { (way, at, held) = (round ? .streets : .own, next, 0) }

    /// Scans successive wall angles for a clear route to the lead cat.
    /// - Parameters:
    ///   - dt: Simulation interval in seconds.
    ///   - trail: Recent path of the lead cat.
    ///   - hero: Current leader.
    ///   - cats: Positions of other cats to avoid.
    private mutating func goRound(_ dt: Float, _ trail: Trail, _ hero: Walker, _ cats: [V3]) {
        let place = walker.place, here = V2(walker.position.x, walker.position.z)
        func holds(_ wish: V2) -> Bool { walker.wall.map { $0.top - walker.position.y > 0.5 && simd_dot($0.normal, wish) < -0.4 * simd_length(wish) } ?? false }
        guard walker.state == .ground else {
            var wish = V2.zero, near = false
            if let mark, mark.over {
                wish = simd_normalize(mark.at - here) * 0.8
                if walker.state == .climb, let wall = walker.wall, wall.top > (paths.roof ?? place.ground(here)) + 2 { wish = wall.normal } // not the garden wall it meant, but the house beside it: it lets go
            } else if let aim, let up = aim.up {
                wish = up; near = simd_length(aim.foot - here) < 1
                if walker.state == .air, walker.position.y > aim.goal.y - 0.5 { // over the edge it makes for where there is a roof under it, and for the place where he stood
                    let d = V2(aim.goal.x, aim.goal.z) - here
                    let roof = (0..<8).map { V2(sin(Float($0) * .pi / 4), cos(Float($0) * .pi / 4)) }.filter { walker.floor(here + $0 * 0.35, below: walker.position.y + 0.3) > aim.goal.y - 0.7 }.reduce(.zero, +)
                    wish = simd_length(roof) > 0.5 ? simd_normalize(roof) * 0.8 : d / max(1, simd_length(d))
                }
            }
            walker.move(dt, wish: wish, press: near && simd_length(wish) > 0.25 && holds(wish), held: false); return // in the air its claws take hold of that wall when it touches it
        }
        if let a = aim, a.up != nil, walker.position.y > a.goal.y - 0.7 { (aim, apart, held) = (nil, nil, 0) } // it is up, on another roof than before
        func straight(_ q: V2) -> Bool { paths.roof != nil ? walker.walks(to: [q.x, walker.position.y, q.y]) : place.passes(here, q) }
        if aim?.around == true, aim!.way.count > 1, case let (on, l) = (aim!.way[1], simd_length(aim!.way[0].at - here)), l < (aim!.way[0].over ? 0.3 : 0.15) || l < 0.45 && !aim!.way[0].over && !on.over && straight(on.at) { // not while the leaf of a gate is between
            aim!.way.removeFirst(); (mark, lost) = (on, 0)
        }
        held -= dt
        if held <= 0 { // three looks a second
            held = 0.33
            wallScan = (wallScan + 1) % 3
            // from any later step of his that it can walk to it goes after him as before
            if let i = (Array(stride(from: trail.last, through: max(at, trail.last - 900), by: -6)) + [at]).first(where: { $0 != missed && trail[$0].cat.state == .ground && walker.walks(to: trail[$0].cat.position, hop: 0.45, far: 12) }) {
                (way, at, aim, ends, apart, held, lost) = (.own, i, nil, nil, nil, 0, 0); paths.reopen(); return
            }
            let stand = trail[trail.stand(until: trail.last)].cat.position, level = roof(under: walker.position).y
            dares = level > place.ground(here) + 1.5 && (dares || lost > 3)
            let high = level > place.ground(here) + 1.5 && !leapsDown(dares ? 3.2 : Trail.deep)
            let over = high && apart.map { simd_length($0 - stand) > 1.5 } ?? true, with = over && abs(roof(under: stand).y - level) < 0.5 // he is on this roof too
            let climb = over && !with ? trail.climb(from: level, after: at) : nil, goal = climb?.top ?? stand // or he went up from it
            let walls = high && over && !with && climb == nil ? place.walls(round: roof(under: stand), turned: turned, by: { simd_length($0 - here) }).filter { abs($0.foot.y - level) < 0.4 } : [] // or his house stands beside it
            let up = climb.map { [($0.foot, $0.way)] } ?? walls.map { (V2($0.foot.x, $0.foot.z), -$0.wall.normal) }, off = high && !with && up.isEmpty
            if let m = mark, aim?.around == true, lost > 2 { paths.close(m.at); aim = nil }
            if high != (paths.roof != nil) { ends = nil; if aim?.around == true { aim = nil } }
            if off, aim.map({ $0.around || lost > 1.2 }) ?? true, findWayDown(trail, at) { return }
            if let a = aim, a.around ? simd_length(a.goal - goal) < 1.5 : goal.y > a.goal.y - 1.5 && lost < 1.5 {} else if ends == nil { // while he runs on it goes the old way until it knows the new one
                if aim?.around == false { aim = nil }
                ends = (goal, !up.isEmpty ? up : high ? with ? [([goal.x, goal.z], nil)] : brinks(toward: goal) : feet(below: goal), off)
                paths.begin(at: here, to: ends!.feet.map(\.foot), near: [goal.x, goal.z], roof: high ? level : nil, place)
            }
            if var a = aim, a.around { // as far along the way as it goes straight on
                if !a.way[0].over, let on = a.way.indices.prefix(12).prefix(while: { !a.way[$0].over }).last(where: { straight(a.way[$0].at) }) { a.way.removeFirst(on) }
                (aim, mark) = (a, a.way[0])
            }
        }
        if let (goal, feet, down) = ends, let best = paths.find(dt, place) {
            ends = nil
            if let best { lost = 0; aim = Aim(goal: goal, foot: best.foot, up: feet.first { $0.foot == best.foot }!.up, way: best.way, down: down); mark = best.way[0] }
            else if paths.roof != nil, !down { apart = trail[trail.stand(until: trail.last)].cat.position }
        }
        guard let aim, let mark else { lost += dt; fetch(trail, hero); rest(dt, cats, hero); return }
        let foot = simd_length(aim.foot - here), there = aim.way.count < 2 && (foot < (aim.up == nil ? 0.25 : 0.4) || lost > 0.3 && foot < 0.7), d = mark.at - here, l = simd_length(d) // a low wall before it: it jumps from there
        lost = there && aim.up == nil && !aim.down ? 0 : there || mark.over ? lost + dt : stuck(lost, dt) // below the bench he stands on it is where it wants to be
        if l < 1, cats.contains(where: { simd_length(V2($0.x, $0.z) - mark.at) < 0.45 && abs($0.y - walker.position.y) < 0.6 }) { lost = 0; rest(dt, cats, hero); return } // he stands there himself
        var wish = there ? .zero : d / max(l, 0.01) * clamp(l, 0.3, 0.85), leaps = mark.over && walker.wall != nil
        if there, let up = aim.up { // nose to the wall, just where he went up
            let along = V2(-up.y, up.x), side = simd_dot(aim.foot - here, along)
            wish = up * 0.5 + along * clamp(side * 3, -0.5, 0.5)
            leaps = holds(up) && abs(side) < 0.1 || lost > 0.4 || place.tree(near: here, reach: 0.4) != nil
        }
        if !step(dt, wish, press: leaps, cats) { rest(dt, cats, hero) }
        fetch(trail, hero)
    }

    /// The free ground beside him, or the walls below him that are free all the way up.
    private func feet(below goal: V3) -> [(foot: V2, up: V2?)] {
        let place = walker.place, on = V2(goal.x, goal.z)
        if goal.y < place.ground(on) + 1.5 { return [(on, nil)] }
        return place.walls(round: roof(under: goal), turned: turned, by: { simd_length($0 - on) }).filter { $0.foot.y < place.ground([$0.foot.x, $0.foot.z]) + 0.5 }.map { ([$0.foot.x, $0.foot.z], -$0.wall.normal) }
    }

    /// The edges of this roof from which a wall leads down into the street.
    private func brinks(toward goal: V3) -> [(foot: V2, up: V2?)] {
        let place = walker.place
        return place.walls(round: roof(under: walker.position), turned: turned, by: { simd_length($0 - V2(goal.x, goal.z)) }).filter { $0.foot.y < place.ground([$0.foot.x, $0.foot.z]) + 0.5 }
            .map { (V2($0.foot.x, $0.foot.z) - $0.wall.normal * 0.6, nil) }
    }

    /// What the pose sees where its walker was not made for it.
    private struct Body: Mover {
        let place: Place, position, velocity: V3, yaw: Float, state: Walker.State
        var events: [Walker.Event] { [] }
        func floor(_ p: V2, below y: Float) -> Float { place.walkingFloor(p, below: y) }
        func clear(_ p: V3) -> Bool { place.depth(p) <= 0.01 }
    }
}

/// The way on foot to one of some places, over the open ground, through gates and over garden walls, or over a roof round its tanks and panels. Worked out a little in every picture, only while a kitten has lost his way.
private struct Paths {
    typealias Point = (at: V2, over: Bool)               // `over`: a low wall is before it
    /// Half-metre cells with a two-metre margin for roof exits.
    private var columns = 0, rows = 0
    /// World coordinates of the first cell, shared by the quarter-metre clearance cache.
    private var origin = V2.zero
    private static let ways = [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)]
    private var known: [Int8] = []                       // on quarter metres: 0 not looked up yet, 1 open, 2 not
    private var cost: [UInt16] = [], back: [Int32] = [], fringe: [[Int32]] = [], level = 0, looked = 0   // four to a metre, and what is left to go in a straight line
    private var goals: [(k: Int, at: V2)] = [], near = V2.zero
    private(set) var shut: Set<Int> = []                 // where it did not get on, until it is with him again
    private var start: Int?, poor: Set<Int> = []         // where the way begins, and from where none led on
    private(set) var roof: Float?                        // how high the roof is; none in the street

    /// Excludes a blocked point in world metres from retries.
    mutating func close(_ p: V2) { shut.insert(Int(((p.y - origin.y) * 2).rounded()) * columns + Int(((p.x - origin.x) * 2).rounded())) }
    mutating func reopen() { (shut, poor) = ([], []) }
    /// Converts a route index to metres.
    /// - Parameter k: Index in the half-metre grid.
    /// - Returns: World position on the horizontal plane.
    private func point(_ k: Int) -> V2 { origin + V2(Float(k % columns), Float(k / columns)) / 2 }
    /// Caches clearance on the current floor at a world position.
    private mutating func open(_ p: V2, _ place: Place) -> Bool {
        let x = Int(((p.x - origin.x) * 4).rounded()), z = Int(((p.y - origin.y) * 4).rounded()), i = z * 2 * columns + x
        guard x >= 0, x < 2 * columns, known.indices.contains(i) else { return false }
        if known[i] == 0 { looked += 1; known[i] = (roof.map { fits(p, $0, place) } ?? place.open(p, wide: 0.13)) && place.edge(p).room > 1 ? 1 : 2 }
        return known[i] == 1
    }
    private func fits(_ p: V2, _ roof: Float, _ place: Place) -> Bool {
        let y = place.walkingFloor(p, below: roof + 0.3), body = V3(p.x, y, p.y); var free = body
        guard abs(y - roof) < 0.25, place.lid(p, over: y + 0.05) > y + 0.3 else { return false }
        place.push(&free, radius: 0.13, step: 0.3, cat: true)
        return simd_length(free - body) < 0.002
    }
    /// Finds the nearest open goal cell for a world position.
    private mutating func nearest(_ p: V2, _ place: Place) -> Int? {
        let x = Int(((p.x - origin.x) * 2).rounded()), z = Int(((p.y - origin.y) * 2).rounded())
        var best: Int?
        for dz in -2...2 { for dx in -2...2 {
            let k = (z + dz) * columns + x + dx
            if cost.indices.contains(k), best.map({ simd_length(point(k) - p) < simd_length(point($0) - p) }) ?? true, open(point(k), place) { best = k }
        } }
        return best
    }
    /// Where the way begins: not behind the chair or the car beside which it stands.
    private mutating func beginning(_ p: V2, _ place: Place) -> Int? {
        let x = Int(((p.x - origin.x) * 2).rounded()), z = Int(((p.y - origin.y) * 2).rounded())
        let all = (-8...8).flatMap { dz in (-8...8).map { (z + dz) * columns + x + $0 } }.filter { cost.indices.contains($0) && !shut.contains($0) && !poor.contains($0) }
            .sorted { simd_length_squared(point($0) - p) < simd_length_squared(point($1) - p) }
        return all.first { open(point($0), place) && (roof != nil || place.open(from: p, to: point($0), wide: 0.1)) } ?? all.first { open(point($0), place) }
    }
    /// Queues a cheaper path to a cell and records its predecessor.
    private mutating func put(_ k: Int, _ c: Int, from: Int) {
        guard c < cost[k], !shut.contains(k) else { return }
        cost[k] = UInt16(c); back[k] = Int32(from)
        let to = max(level, c + Int(simd_length(point(k) - near) * 4))
        while fringe.count <= to { fringe.append([]) }
        fringe[to].append(Int32(k))
    }

    /// Builds a route grid covering the active place, including the market and its approaches.
    mutating func begin(at p: V2, to feet: [V2], near: V2, roof: Float?, _ place: Place) {
        let bounds = place.bounds
        origin = V2(bounds[0], bounds[2]) - 2
        columns = Int(ceil((bounds[1] - origin.x + 2) * 2))
        rows = Int(ceil((bounds[3] - origin.y + 2) * 2))
        let n = columns * rows
        if known.isEmpty || roof.map({ abs($0 - (self.roof ?? -9)) > 0.05 }) ?? (self.roof != nil) { known = Array(repeating: 0, count: 4 * n); shut = [] }
        self.roof = roof
        cost = Array(repeating: .max, count: n); back = Array(repeating: -1, count: n)
        (self.near, fringe, level) = (near, [], 0)
        goals = feet.compactMap { foot in nearest(foot, place).map { ($0, foot) } }
        start = beginning(p, place)
        if let start { put(start, 0, from: -1) }
    }

    /// Nil while it is still being worked out; none if no way leads to any. The same work in a second at any rate of pictures.
    mutating func find(_ dt: Float, _ place: Place) -> (foot: V2, way: [Point])?? {
        looked = 0
        let most = Int(40_000 * dt); var steps = 0
        while looked < most, steps < most * 2 {
            guard level < fringe.count else {
                if roof == nil, let start { if poor.count > 12 { poor = [] }; poor.insert(start) }
                return .some(nil)
            }
            guard let k = fringe[level].popLast().map(Int.init) else { level += 1; continue }
            let p = point(k), x = k % columns, z = k / columns, c = Int(cost[k])
            guard max(level, c + Int(simd_length(p - near) * 4)) == level else { continue }   // it was reached by a shorter way meanwhile
            steps += 1
            if let goal = goals.first(where: { $0.k == k }) {
                var way: [Point] = [(goal.at, false)], k = k
                while back[k] >= 0 { let b = Int(back[k]), q = point(k); way.append((q, simd_length(point(b) - q) > 0.8)); k = b }
                return .some((goal.at, way.reversed()))
            }
            for (dx, dz) in Paths.ways where x + dx * 3 >= 0 && x + dx * 3 < columns && z + dz * 3 >= 0 && z + dz * 3 < rows {
                let d = V2(Float(dx), Float(dz)) / 2, straight = dx == 0 || dz == 0, on = dz * columns + dx
                if open(p + d / 2, place), open(p + d, place) { put(k + on, c + (straight ? 2 : 3), from: k) }
                else if straight, let far = (2...3).first(where: { open(p + d * Float($0), place) }), low(p, p + d * Float(far), place) { put(k + on * far, c + far * 2 + 14, from: k) }
            }
        }
        return nil
    }
    /// Nothing but a wall that a cat jumps onto is between the two.
    private mutating func low(_ a: V2, _ b: V2, _ place: Place) -> Bool {
        let y = roof ?? max(place.ground(a), place.ground(b)), n = Int(simd_length(b - a) / 0.04)
        func at(_ i: Int) -> V2 { a + (b - a) * (Float(i) / Float(n)) }
        looked += 4
        if [n / 2, n / 3, n * 2 / 3].contains(where: { place.blocked([at($0).x, y + 1.7, at($0).y]) }) { return false }
        looked += 40
        var high = y
        for i in 1..<n {
            let q = at(i), top = place.walkingFloor(q, below: y + 1.6)
            if place.blocked([q.x, y + 1.7, q.y]) || top > y + 0.3 && !place.carries(q, at: top) { return false }
            high = max(high, top)
        }
        guard high > y + 0.3 else { return false }
        looked += 160
        return stride(from: 0, through: n, by: 3).allSatisfy { // and no railing stands on it
            let body = V3(at($0).x, high + 0.05, at($0).y); var free = body
            place.push(&free, radius: 0.13, step: 0.1, cat: true)
            return simd_length(free - body) < 0.002
        }
    }
}

private extension Place {
    /// A straight way for a small cat: not through the leaf of a gate either, which is thinner than a step.
    func passes(_ a: V2, _ b: V2) -> Bool {
        let n = max(1, Int((simd_length(b - a) / 0.2).rounded(.up)))
        return (1...n).allSatisfy { open(a + (b - a) * (Float($0) / Float(n)), wide: 0.13) }
    }
    /// Search below steep tiled ridges for a continuous wall with a clear landing.
    func walls(round roof: V3, turned: Float, by cost: (V2) -> Float) -> [(foot: V3, wall: Wall)] {
        let round = [.zero] + (0..<8).map { V3(sin(Float($0) * .pi / 4), 0, cos(Float($0) * .pi / 4)) * 0.6 } // from its rim too, and below tiles the walls end at the eaves
        guard let inside = stride(from: Float(0.6), through: 6, by: 0.6).lazy.compactMap({ down in round.lazy.map { roof + $0 - [0, down, 0] }.first { self.solid($0) } }).first else { return [] }
        return (0..<24).compactMap { k -> (V3, Wall)? in
            let a = Float(k) * .pi / 12 + turned, d = V3(sin(a), 0, cos(a))
            var p = inside
            for _ in 0..<64 where solid(p) { p += d * 0.25 }
            for _ in 0..<5 where !solid(p - d * 0.05) { p -= d * 0.05 }
            guard !solid(p), let wall = push(&p, radius: 0.13, step: 0), wall.top < roof.y + 0.6, edge([p.x, p.z]).room > 1 else { return nil }
            let floor = walkingFloor([p.x, p.z], below: p.y)
            let foot = V3(p.x + wall.normal.x * 0.2, floor + 0.12, p.z + wall.normal.y * 0.2)
            let q = V2(p.x, p.z) - wall.normal * 0.16 // and no window on the way, whose recess holds no claws
            return depth(foot) < 0.01 && stride(from: floor + 0.25, to: min(roof.y, wall.top) - 0.2, by: 0.25).allSatisfy { depth([p.x, $0, p.z]) < 0.02 && solid([q.x, $0, q.y]) } ? ([p.x, floor, p.z], wall) : nil
        }.map { ($0, cost([$0.0.x, $0.0.z])) }.sorted { $0.1 < $1.1 }.map(\.0)
    }
}

private extension Walker {
    /// Could it simply walk there: a straight way with no wall, drop or high step, and room for the body?
    func walks(to: V3, hop: Float = 0.26, far: Float = 14) -> Bool {
        let d = V2(to.x - position.x, to.z - position.z), l = simd_length(d)
        guard l < far, abs(to.y - position.y) < 0.3 + l * 0.6 else { return false }
        let n = max(1, Int(l / 0.2)), side = l > 0.01 ? V2(-d.y, d.x) / l * 0.15 : .zero
        var y = position.y
        for i in 1...n {
            let p = V2(position.x, position.z) + d * (Float(i) / Float(n)), next = floor(p, below: y + hop + 0.02)
            guard abs(next - y) < hop else { return false }
            for q in [p, p + side, p - side] where abs(floor(q, below: next + 1.3) - next) > hop { return false }
            let body = V3(p.x, next, p.y); var free = body
            place.push(&free, radius: 0.13, step: 0.3, cat: true) // the leaf of a gate is too thin for a few points
            if simd_length(free - body) > 0.002 { return false }
            y = next
        }
        return abs(y - to.y) < hop - 0.06
    }
}

/// Where the hero went: every hand's breadth on the ground, and every moment of a leap or a climb.
struct Trail {
    struct Step { let time: Double, cat: Walker }
    static let deep: Float = 2.2                     // as far down as a kitten leaps
    private var steps: [Step] = [], clock = 0.0, before: Step?
    private(set) var first = 0                       // steps are numbered from the start of the visit; the oldest are forgotten
    private(set) var pace: Float = 0                 // how fast he really gets on: against a wall his legs run on the spot
    var last: Int { first + steps.count - 1 }
    var here: V3? { before?.cat.position }           // where the hero is
    subscript(i: Int) -> Step { steps[i - first] }

    mutating func add(_ dt: Float, _ cat: Walker) {
        clock += Double(dt)
        let step = Step(time: clock, cat: cat)
        if let before, dt > 0 { pace += (simd_length(cat.position - before.cat.position) / dt - pace) * ease(8, dt) }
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
    /// A leap too deep or too wide for a kitten, such as only his cape could make.
    func far(_ i: Int, _ end: Int) -> Bool {
        let d = self[i].cat.position - self[end].cat.position
        return d.y > Trail.deep || simd_length(V2(d.x, d.z)) > 5 || (i...end).contains { let y = self[$0].cat.position.y; return y > self[end].cat.position.y + 2.6 || y < self[i].cat.position.y - Trail.deep }
    }
    /// If he went up a wall or a trunk to get there: where he took hold of it, and which way it is.
    func climbed(_ i: Int, _ end: Int) -> (foot: V2, way: V2)? {
        guard let top = (i..<end).last(where: { self[$0].cat.state == .climb }), self[end].cat.position.y > self[i].cat.position.y + 1, abs(self[top].cat.position.y - self[end].cat.position.y) < 1.5 else { return nil }
        // A kitten can join mid-climb, or the circular buffer can evict the takeoff.
        guard let start = (i...top).last(where: { self[$0].cat.state != .climb }) else { return nil }
        let foot = self[start + 1].cat.position, yaw = self[top].cat.yaw
        return (V2(foot.x, foot.z), V2(-sin(yaw), -cos(yaw)))
    }
    /// His last way up from a roof as high as this.
    func climb(from y: Float, after: Int) -> (top: V3, foot: V2, way: V2)? {
        for i in stride(from: last - 1, through: max(after, last - 900), by: -1) where self[i].cat.state == .ground && self[i + 1].cat.state != .ground && abs(self[i].cat.position.y - y) < 0.5 {
            if let end = landing(after: i), let up = climbed(i, end) { return (self[end].cat.position, up.foot, up.way) }
        }
        return nil
    }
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
