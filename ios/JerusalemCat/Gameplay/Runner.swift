import Foundation

/// The cat on a course: run, jump, glide, climb, slide, bounce, and ride in baskets and on trains. The same rules as sim.js of the web game,
/// step by step and in the same order, so that both can be compared (tools/record.js). Nothing is drawn here.
final class Runner {
    /// What is asked of the cat in one step. `x` and `z` are a direction in the world, no longer than 1.
    struct Wish {
        var x = 0.0, z = 0.0, speed = 1.0, pace = 1.0
        var ahead: SIMD2<Double>?                 // crossing over, the cat still looks this way
        var jump = false, press = false, dive = false
        var auto = true, hand = false             // runs by itself along the way; led by a thumb or by tilting
    }
    enum Event {
        case jump(Int), land(Double, Plat), glide, soar, bounce(Plat), stone(Plat), line(Rope), fling(Rope), ring, boost, wind, clink(Double), train(Train), splash(Double), fall, lift, set
        /// the names of the web game
        var name: String { String(describing: self).components(separatedBy: "(")[0] }
    }
    enum State { case ground, air, line, carry }

    static let hang = 2.35                        // the basket hangs this far below the rope
    private let run = 8.5, leap = 7.6, rise = 13.0, cut = 18.0, drop = 17.0, body = 0.34, early = 0.25
    /// Ground contact belongs to one runner because platforms carry mutable state.
    private let earth = Plat(.real, x: 0, y: 0, z: 0, halfX: 1e6, halfZ: 1e6)

    /// Full courses allow the cape to slow a fall. Sprints use ordinary jumps and dove rescue.
    enum Flight { case cape, rescueOnly }
    /// Selected when the race begins and retained through every rescue.
    var flight = Flight.cape
    let course: Course
    private(set) var p = D3.zero, v = D3.zero, face = 0.0, state = State.air
    private(set) var on: Plat?, rope: Rope?
    private(set) var s = 0.0, off = 0.0, time = 0.0, falls = 0, boost = 0.0, gliding = false, climbing = false
    private(set) var gather = 0.0, ground = 0.0      // how far a long run has gathered speed, from 0 to 1; how high the last floor was
    private(set) var ladder: Plat?, blocked: Plat?   // the cat stands before something, and waits for the player's jump
    var events: [Event] = []
    private var safe = D3.zero, home: (car: Plat, x: Double, z: Double)?, from = D3.zero, carried = 0.0
    private var coyote = 0.0, buffer = 0.0, soar = false, glide = 0.0, cool = 0.0, wind: SIMD2<Double>?, segment = 0, far = -1.0, held = 0.0, low = 0.0, lost = 0.0
    private var up: Plat?, spring: Plat?, over: Plat?, lastStone: Plat?, small = false, leapt = false, pressed = false, wasGliding = false
    private var rest = 0.0, combo = 0, ropeAt = 0.0, ropeSpeed = 0.0, slack = D3.zero

    init(_ course: Course) {
        self.course = course
        let q = course.plats[0]
        p = [q.x + q.s * 4, q.y, q.z + q.c * 4]
        (face, safe, ground) = (q.yaw, p, q.y)
    }

    /// the car under the cat: it may stand on it, or on something the car carries
    var car: Plat? { state == .ground ? on?.car : nil }
    private var flat: Double { hypot(v.x, v.z) }

    // MARK: a step

    func step(_ dt: Double, _ wish: Wish) {
        let q = car
        rail(dt, q)
        move(dt, wish)
        // on a train the cat's speed is counted from the car, so a train that starts or stops never throws it
        let n = car
        if q?.train !== n?.train {
            for (c, k) in [(q, 1.0), (n, -1.0)] { if let c, let t = c.train { let u = t.speed * k; v.x -= c.s * u; v.z -= c.c * u } }
            if let t = n?.train, !t.met { t.met = true; events.append(.train(t)) }
        }
        // a jump from a train keeps the train's speed
        if let n, let t = n.train { wind = [-n.s * t.speed, -n.c * t.speed] } else if state != .air { wind = nil }
    }
    private func rail(_ dt: Double, _ q: Plat?) {
        if let home { safe = spot(home.car, home.x, home.z) }
        for t in course.trains { let rides = q?.train === t; if let r = t.step(dt, rider: rides ? p : nil, on: rides ? q : nil), rides { p = r } }
    }
    private func spot(_ q: Plat, _ x: Double, _ z: Double) -> D3 { let w = q.world(x, z); return [w.x, q.top(x, z), w.z] }

    /// Advances movement and lets the dove recover a missed long crossing in a sprint.
    /// - Parameters:
    ///   - dt: Physics interval in seconds.
    ///   - wish: Current jump and steering input.
    private func move(_ dt: Double, _ wish: Wish) {
        time += dt; cool = max(0, cool - dt); boost = max(0, boost - dt)
        let press = wish.press || wish.jump && !pressed
        pressed = wish.jump
        buffer = press ? early : max(0, buffer - dt)
        if state == .carry { carry(dt); track(); return }
        if state == .line { gather = 0; ride(dt, wish); track(); return }

        // the stick is analogue: a small push is a slow walk
        var m = hypot(wish.x, wish.z)
        let wx = m > 0 ? wish.x / m : 0, wz = m > 0 ? wish.z / m : 0
        do { let q = clamp((m - 0.1) / 0.86); m = q * (0.35 + 0.65 * q) }
        gather = clamp(gather + (m > 0.9 && flat > run * 0.8 ? dt / 1.1 * (state == .air ? 0 : 1) : -dt * 2.5))
        let top = (boost > 0 ? 13.2 : run + gather * 1.6) * m * wish.pace * wish.speed * (small ? 0.6 : 1), ground = state == .ground

        // run
        let pull: Double
        if wish.hand { pull = ground ? (m > 0 ? 17 : 18) : (m > 0 ? 20 : 3) } else if wish.auto && m > 0 { pull = ground ? 75 : 48 } else { pull = ground ? (m > 0 ? 42 : 36) : (m > 0 ? 21 : 4) }
        var tx = wx * top, tz = wz * top
        if !ground, let wind { tx += wind.x; tz += wind.y }
        if ground, let q = on, q.kind == .slide { tx = -q.s * 12.5 + wx * 3; tz = -q.c * 12.5 + wz * 3 }
        let dx = tx - v.x, dz = tz - v.z, dl = hypot(dx, dz), a = min(1, pull * dt / (dl == 0 ? 1 : dl))
        v.x += dx * a; v.z += dz * a
        let speed = flat
        if wish.auto, m > 0, v.x * wx + v.z * wz < speed * 0.6 { face = Self.turn(face, atan2(-wx, -wz), 9 * dt) } // it looks where it is going, also when a wall throws it back
        else if speed > 0.6 { let h = wish.ahead ?? .zero; face = Self.turn(face, atan2(-v.x - h.x * 7, -v.z - h.y * 7), (ground ? 10 : 6) * dt) }

        jump(dt, press: press, ground: ground)
        if state != .air || wish.dive { soar = false }
        climbing = false; ladder = nil; blocked = nil

        // gravity and glide
        if state == .air {
            gliding = false
            if flight == .cape && (wish.jump && buffer == 0 || soar) && v.y < -1.2 && glide > 0 {
                if !wasGliding { events.append(.glide) }
                gliding = true; glide -= dt; v.y = lerp(v.y, -1.6, min(1, dt * 7))
            } else { v.y -= (v.y > 0 ? (wish.jump ? rise : cut) : drop) * dt }
            if wish.dive { v.y = min(v.y, -15) }
            wasGliding = gliding; v.y = max(v.y, -24)
            assist(dt, m)
        } else { gliding = false }
        let old = p.y
        p += v * dt
        keep(dt)
        collide(old, dt, wish, m, wx, wz)
        zones(dt)
        let wet = course.water(p.x, p.z)
        if wet.map({ p.y < $0 - 0.05 }) ?? false || p.y < floor() {
            events.append(wet.map { .splash($0) } ?? .fall)
            // A long gap can leave the last checkpoint several roofs behind.
            // Keep the fall penalty and never place the cat directly on a moving train.
            if flight == .rescueOnly, home == nil, hypot(safe.x - p.x, safe.z - p.z) > 16,
               let landing = onward(), hypot(landing.x - p.x, landing.z - p.z) < 14,
               course.plats.contains(where: { roof in
                   guard roof.kind == .roof, !roof.side, roof.train == nil else { return false }
                   let local = roof.local(landing.x, landing.z)
                   return abs(local.x) < roof.halfX && abs(local.z) < roof.halfZ && abs(roof.y - landing.y) < 0.1
               }) {
                safe = landing
            }
            falls += 1; lifted(); gliding = false
        }
        track()
    }

    /// Buffers takeoff and accepts a second press for cape flight only on full courses.
    /// - Parameters:
    ///   - dt: Physics interval in seconds.
    ///   - press: New jump input.
    ///   - ground: Whether the runner has support.
    private func jump(_ dt: Double, press: Bool, ground: Bool) {
        coyote = ground ? 0.13 : max(0, coyote - dt)
        if ground { rest += dt; up = nil; small = false; leapt = false; spring = on?.kind == .tramp ? on : nil }
        if buffer > 0, let q = ladder { up = q; leapt = true; buffer = 0; events.append(.jump(1)) }
        else if buffer > 0, coyote > 0, let q = spring { spring = nil; v.y = 12.2; leave(); events.append(.bounce(q)) }
        // from a standstill in front of something low: a hop just over it, which does not carry the cat off the far edge
        else if buffer > 0, let q = blocked { v.y = (2 * rise * (q.y - p.y + 0.3)).squareRoot(); small = true; leave(); events.append(.jump(1)) }
        // three jumps in a row, each right after landing: the third is a little higher
        else if buffer > 0, coyote > 0 {
            over = hurdle() ? on : nil
            combo = rest < 0.24 && flat > 4 ? combo % 3 + 1 : 1
            v.y = leap * [1, 1, 1.02, 1.07][combo]; rest = 0; leave(); events.append(.jump(combo))
        }
        else if flight == .cape, press, state == .air, !landing() { soar = true; events.append(.soar) } // a second press, in the air: glide from here on
    }
    private func leave() { leapt = true; buffer = 0; coyote = 0; state = .air; on = nil; glide = course.glide }

    /// Will the cat touch a roof in a moment, so that a press means the next jump? The fall is followed step by step.
    private func landing() -> Bool {
        if v.y > -1 { return false }
        var t = early / 6
        while t < early + 0.001 {
            let low = p.y + v.y * t - (gliding ? 0 : drop * t * t / 2), x = p.x + v.x * t, z = p.z + v.z * t
            for q in course.plats { let l = q.local(x, z); if abs(l.x) > q.halfX || abs(l.z) > q.halfZ { continue }; let y = q.top(l.x, l.z); if y < p.y + 0.3 && low < y { return true } }
            t += early / 6
        }
        return false
    }
    /// Is there something to jump over right ahead? Such a jump often ends in the gap behind it, so it is helped to the next roof, or held back.
    private func hurdle() -> Bool {
        let l = flat == 0 ? 1 : flat
        return course.plats.contains { q in
            let x = q.x - p.x, z = q.z - p.z, f = (x * v.x + z * v.z) / l
            return q.kind == .crate && q.train == nil && abs(q.y - p.y - 0.8) < 0.6 && f > 0 && f < q.halfZ + 5.5 && abs(x * v.z - z * v.x) / l < q.halfX + 0.3
        }
    }

    // MARK: the edge of the way, and falling off it

    /// the cat slows down softly towards the edge, and does not go over it
    private func keep(_ dt: Double) {
        guard let ahead = course.outside(p.x + v.x * 0.12, p.z + v.z * 0.12) else { return }
        func brake(_ o: (d: Double, x: Double, z: Double), _ k: Double) { let n = v.x * o.x + v.z * o.z; if n > 0 { v.x -= o.x * n * k; v.z -= o.z * n * k } }
        brake(ahead, min(1, dt * 14))
        if let o = course.outside(p.x, p.z) { let k = min(o.d, max(0.06, o.d * min(1, dt * 20))); p.x -= o.x * k; p.z -= o.z * k; brake(o, 1) }
    }
    private func floor() -> Double { min(course.way[max(0, segment - 1)].p.y, course.way[min(course.way.count - 1, segment + 2)].p.y, safe.y) - 7 }
    private func lifted() { state = .carry; carried = 0; from = p }
    /// Blend the dove onto the scarf during the first fifth of the rescue.
    var rescueGrip: Double {
        let t = clamp(carried * 5)
        return state == .carry ? t * t * (3 - 2 * t) : 0
    }

    /// The dove lifts away as the paws approach the last step of the descent.
    var rescueRelease: Double {
        let t = clamp((carried - 0.8) * 5)
        return state == .carry ? t * t * (3 - 2 * t) : 0
    }

    /// Visual correction for deep recoveries. Lift clear of the edge before crossing the roof.
    /// The collision trace, moving landing point and rescue clock stay authoritative.
    var rescueOffset: D3 {
        guard state == .carry else { return .zero }
        let rise = safe.y - from.y
        guard rise > 0 else { return .zero }
        let t = clamp(carried)
        let original = t * t * (3 - 2 * t)
        let height = clamp(t / 0.43)
        let delay = 0.20 * clamp(rise / 7)
        let across = clamp((t - delay) / (1 - delay))
        let shift = across * across * (3 - 2 * across) - original
        let lift = height * height * (3 - 2 * height) - original
        let clearance = min(0.65, rise * 0.1) * sin(t * .pi)
        return [(safe.x - from.x) * shift, rise * lift + clearance, (safe.z - from.z) * shift]
    }

    /// the dove carries the cat back
    private func carry(_ dt: Double) {
        for l in course.ropes { l.at = 0; l.swing = 0; l.swingSpeed = 0 }
        carried += dt / 0.7
        let t = clamp(carried), e = t * t * (3 - 2 * t)
        p = [lerp(from.x, safe.x, e), lerp(from.y, safe.y, e) + sin(t * .pi) * 2.4, lerp(from.z, safe.z, e)]
        if t >= 1 { state = .air; v = .zero; p = safe; events.append(.set) }
    }

    // MARK: roofs and walls

    /// how fast steps come up under a cat that runs over them: they catch it also while it still rises
    private func climbs(_ q: Plat) -> Double { q.kind == .steps ? max(0, q.slope * (v.x * q.s + v.z * q.c)) : 0 }

    private func collide(_ old: Double, _ dt: Double, _ wish: Wish, _ m: Double, _ wx: Double, _ wz: Double) {
        var best: Plat?, by = -1e9
        let was = state
        for q in course.plats {
            if abs(p.x - q.x) > 12 + q.halfZ || abs(p.z - q.z) > 12 + q.halfZ { continue }
            var l = q.local(p.x, p.z)
            if abs(l.x) < q.halfX + 0.18, abs(l.z) < q.halfZ + 0.18 {
                let t = q.top(l.x, clamp(l.z, -q.halfZ, q.halfZ))
                if t < -1e8 { continue }
                let step = q.kind == .dome ? 0.9 : was == .ground ? 0.5 : 0.25
                if p.y <= t + (was == .ground && v.y <= 0 ? 0.3 : 0), max(old, p.y) >= t - step, v.y <= 0.01 + (q.kind == .dome && was == .ground ? 1 : 0) + climbs(q) { if t > by { by = t; best = q }; continue }
            }
            if q.thin || q.kind == .dome || q.kind == .deck { continue }
            // walls
            let t = q.top(l.x, clamp(l.z, -q.halfZ, q.halfZ)) - q.dip
            if p.y > t - 0.12 || p.y + 0.6 < q.bottom { continue }
            let hx = q.halfX + body, hz = q.halfZ + body
            if abs(l.x) >= hx || abs(l.z) >= hz { continue }
            var nx = 0.0, nz = 0.0
            if hx - abs(l.x) < hz - abs(l.z) { nx = Self.sign(l.x); l.x = nx * hx } else { nz = Self.sign(l.z); l.z = nz * hz }
            (p.x, p.z) = q.world(l.x, l.z)
            let ax = nx * q.c + nz * q.s, az = -nx * q.s + nz * q.c, into = -(wx * ax + wz * az) * m, vn = v.x * ax + v.z * az
            if vn < 0 { v.x -= vn * ax; v.z -= vn * az }
            if into <= 0.3 { continue }
            // a wall never lifts the cat: it waits there until the player jumps, or goes round
            let need = t - p.y
            if q.climb, nz > 0, up === q {
                climbing = true; v.y = need < 0.7 ? 6.5 : 5.6; v.x *= 0.5; v.z *= 0.5; state = .air; on = nil; glide = 0
                face = Self.turn(face, atan2(ax, az), 16 * dt)
            } else if need < 0.3 { p.y = t + 0.01; v.y = max(v.y, 0) } // a kerb
            else if leapt, need < 1 { let w = (2 * drop * (need + 0.25)).squareRoot(); if v.y < w { v.y = w * 0.92 }; state = .air; on = nil } // the front paws have the edge already
            else if was == .ground { if q.climb, nz > 0 { ladder = q }; if q.climb && nz > 0 || need < 2 || on?.kind == .tramp { blocked = q } }
        }
        // at the end of the way the cat stops in front of the house, however far it jumped
        let goal = course.goal
        if let stop = goal.stop, p.y > goal.y - 1 {
            let l = goal.local(p.x, p.z)
            if abs(l.x) < goal.halfX + 1, l.z < stop, l.z > -goal.halfZ - 1 { p.x += (stop - l.z) * goal.s; p.z += (stop - l.z) * goal.c; let vn = v.x * goal.s + v.z * goal.c; if vn < 0 { v.x -= vn * goal.s; v.z -= vn * goal.c } }
        }
        // battlements keep the cat on the wall walk
        for q in course.plats where q.guarded {
            let l = q.local(p.x, p.z), e = q.halfX - 0.12, y = q.top(l.x, l.z)
            if abs(l.z) < q.halfZ, abs(l.x) > e, abs(l.x) < q.halfX + 0.7, p.y > y - 0.2, p.y < y + 0.8 {
                let d = clamp(l.x, -e, e) - l.x
                p.x += d * q.c; p.z -= d * q.s
                let vn = v.x * q.c - v.z * q.s
                if vn * d < 0 { v.x -= vn * q.c; v.z += vn * q.s }
            }
        }
        // the real roofs around the way hold the cat too
        if best == nil, v.y <= 0 {
            for r in course.roofs {
                if p.y > r.y + 0.02 || max(old, p.y) < r.y - 0.3 || hypot(p.x - r.outline.middle.x, p.z - r.outline.middle.y) > r.outline.radius || r.y < by || !Course.inside(r.outline.corners, p.x, p.z) { continue }
                by = r.y; best = r.plat
            }
        }
        // in the open country so does the ground itself
        if best == nil, v.y <= 0, course.open || course.street, course.water(p.x, p.z) == nil { let y = course.height(p.x, p.z); if p.y <= y + (was == .ground ? 0.35 : 0.02) { by = y; best = earth } }
        // an awning just missed still catches the cat, and then holds it just as far out
        if best == nil, was == .air ? v.y < -1 : on?.kind == .tramp && v.y <= 0 {
            for q in course.plats where q.kind == .tramp && p.y < q.y + 0.02 && p.y > q.y - 0.6 { let l = q.local(p.x, p.z); if abs(l.x) < q.halfX + 0.6, abs(l.z) < q.halfZ + 0.6 { best = q; by = q.y } }
        }
        if wish.auto, astray(dt, m) { return }
        lost = on?.kind == .real ? lost + dt : best != nil && best!.kind != .real ? 0 : lost
        if lost > (course.street ? 3 : 1.6) { lost = 0; events.append(.lift); lifted(); return }
        if let q = best, v.y <= 1 + climbs(q) { stand(q, by, was, wish) }
        else if state == .ground { state = .air; on = nil; glide = course.glide }
    }

    private func stand(_ q: Plat, _ y: Double, _ was: State, _ wish: Wish) {
        if was == .air, v.y < -3 { events.append(.land(-v.y, q)) }
        p.y = y; ground = y; v.y = 0; state = .ground; on = q; glide = course.glide
        if q.kind == .stone, lastStone !== q { lastStone = q; events.append(.stone(q)) }
        if q.kind != .stone { lastStone = nil }
        // where to come back to after a fall
        if q.kind == .roof || q.kind == .stone {
            let l = q.local(p.x, p.z), k = min(1.1, q.halfX * 0.6), w = q.world(clamp(l.x, -q.halfX + k, q.halfX - k), clamp(l.z + (wish.auto ? 3.2 : 0), -q.halfZ + k, q.halfZ - k))
            home = nil; safe = [w.x, q.y, w.z]
        }
        if q.kind == .car { home = (q, 0, clamp(q.local(p.x, p.z).z, -q.halfZ + 1, q.halfZ - 1)) }
    }

    /// A cat that runs by itself never wanders: when it is under the way or beside it, or held up, the dove sets it down further on.
    private func astray(_ dt: Double, _ m: Double) -> Bool {
        let under = on?.kind == .real && home == nil && (p.y < along(s).y - 1 || off > 4.5)
        if s > far + 0.4 || climbing || blocked != nil || m < 0.1 || car != nil || on?.side == true || course.zones.contains(where: \.inside) { far = s; held = 0 } else { held += dt }
        low = under ? low + dt : 0
        if low < 0.2, held < 1.8 { return false }
        low = 0; held = 0; safe = onward() ?? safe
        events.append(.lift); lifted()
        return true
    }
    /// the next place on the way with room to land and run
    private func onward() -> D3? {
        func firm(_ q: D3) -> Bool {
            course.plats.contains { o in
                if o.kind == .crate || o.kind == .dome || o.side { return false }
                let l = o.local(q.x, q.z)
                return abs(l.x) < o.halfX && abs(l.z) < o.halfZ && abs(o.y + o.slope * l.z - q.y) < 0.6
            }
        }
        var t = s + 1
        while t < min(s + 40, course.long) { let a = along(t); if firm(a), firm(along(t + 3)) { return a }; t += 1 }
        return nil
    }

    /// Generous jumps: a landing that would fall just short of a roof is carried a little further ahead, never to the side.
    private func assist(_ dt: Double, _ m: Double) {
        if v.y > 3 || climbing { return }
        let speed = flat
        if speed < 3 { return }
        let fx = v.x / speed, fz = v.z / speed, g = gliding ? 0 : drop
        var bd = over != nil ? 3.8 : 1.5, bx = 0.0, bz = 0.0
        for q in course.plats {
            if q.kind == .dome || q.kind == .crate || p.y < q.y - 0.1 || hypot(p.x - q.x, p.z - q.z) > q.halfX + q.halfZ + 9 { continue }
            let h = p.y - q.y, t = g > 0 ? (v.y + max(0, v.y * v.y + 2 * g * h).squareRoot()) / g : min(1.2, h / 1.7), w = (q.train?.speed ?? 0) * t
            let l = q.local(p.x + v.x * t + q.s * w, p.z + v.z * t + q.c * w), e = q === over ? 1.2 : 0.35
            let ox = l.x - clamp(l.x, -q.halfX + 0.35, q.halfX - 0.35), oz = l.z - clamp(l.z, -q.halfZ + e, q.halfZ - e), d = hypot(ox, oz) + (e > 1 && oz != 0 ? 0.9 : 0)
            if d < 0.01 { return }
            if d < bd {
                let ax = -(ox * q.c + oz * q.s), az = -(-ox * q.s + oz * q.c)
                if q === over || ax * v.x + az * v.z > -0.5 * d * speed || m < 0.1 { bd = d; let k = 1 / max(t, 0.18); bx = ax * k; bz = az * k }
            }
        }
        let k = clamp(bx * fx + bz * fz, -2.5, over != nil ? 4 : 3) * min(1, dt * 9)
        v.x += fx * k; v.z += fz * k
    }

    // MARK: the basket

    /// It hangs below the rope, rolls down it, and swings to the side the player leans.
    private func ride(_ dt: Double, _ wish: Wish) {
        guard let l = rope else { return }
        let fx = (l.b.x - l.a.x) / l.length, fz = (l.b.z - l.a.z) / l.length, lean = clamp(-wish.x * fz + wish.z * fx, -1, 1)
        ropeSpeed = lerp(ropeSpeed, 11.5, dt * 1.3); ropeAt = min(1, ropeAt + ropeSpeed * dt / l.length); l.at = ropeAt; l.wait = 0.7
        l.swingSpeed += (lean * 9.5 - l.swing * 13 - l.swingSpeed * 2.1) * dt; l.swing = clamp(l.swing + l.swingSpeed * dt, -0.85, 0.85)
        l.bobSpeed += (-l.bob * 150 - l.bobSpeed * 9) * dt; l.bob += l.bobSpeed * dt
        let q = l.point(ropeAt), aside = sin(l.swing) * Self.hang
        slack *= exp(-dt * 6)
        p = [q.x - fz * aside + slack.x, q.y + l.bob + Self.hang * (1 - cos(l.swing)) + slack.y, q.z + fx * aside + slack.z]
        face = Self.turn(face, atan2(-fx, -fz), 12 * dt)
        let hop = buffer > 0
        leapt = hop
        if hop || ropeAt >= 1 {
            let w = l.swingSpeed * Self.hang * 0.35, g = hop ? 8 : 6.6
            buffer = 0; state = .air; on = nil; cool = 0.6
            v = [fx * g - fz * w * 0.6, hop ? leap : 2.2, fz * g + fx * w * 0.6]
            glide = course.glide; l.bobSpeed = 2
            events.append(hop ? .jump(1) : .fling(l))
        }
    }

    private func zones(_ dt: Double) {
        for l in course.ropes {
            if state != .line || rope !== l { l.bobSpeed += (-l.bob * 150 - l.bobSpeed * 9) * dt; l.bob += l.bobSpeed * dt }
            l.wait -= dt
            if l.wait < 0 { l.at = max(0, l.at - dt * (state == .carry ? 60 : 12) / l.length) }
            l.swingSpeed += (-l.swing * 13 - l.swingSpeed * 1.6) * dt; l.swing += l.swingSpeed * dt
            if cool > 0 { continue }
            let ax = l.b.x - l.a.x, az = l.b.z - l.a.z, d = p - l.point(l.at), al = (d.x * ax + d.z * az) / l.length
            if l.at < 0.8, abs(al) < 1.15, abs(d.x * az - d.z * ax) / l.length < 2.6, d.y < 3.4, d.y > -1.6, al > -0.75 || state == .air, v.x * ax + v.z * az > -1 {
                state = .line; on = nil; rope = l; ropeAt = l.at; slack = d; ropeSpeed = max(3.5, flat * 0.6)
                l.swingSpeed += clamp((-d.x * az + d.z * ax) / l.length, -1, 1); l.bobSpeed = -2.6; gliding = false
                events.append(.line(l))
                return
            }
        }
        for f in course.zones {
            let dx = p.x - f.at.x, dz = p.z - f.at.z, d = hypot(dx, dz)
            switch f.kind {
            case "carpet":
                let c = cos(f.yaw), s = sin(f.yaw)
                if state == .ground, abs(p.y - f.at.y) < 0.6, abs(dx * c - dz * s) < f.halfX, abs(dx * s + dz * c) < f.halfZ { if boost < 0.8 { events.append(.boost) }; boost = 1.5 }
            case "ring":
                if f.rest > 0 { f.rest -= dt } else if d < 2.4, abs(p.y + 0.5 - f.at.y) < 3 {
                    let h = flat == 0 ? 1 : flat, k = max(h, 9.6) / h
                    v = [v.x * k, leap, v.z * k]; state = .air; on = nil; glide = course.glide; f.rest = 1.2; events.append(.ring)
                }
            case "jar", "solid":
                let r = f.radius + 0.26
                if d < r, p.y > f.at.y - 0.3, p.y < f.at.y + 0.75 {
                    let nx = dx / (d == 0 ? 1 : d), nz = dz / (d == 0 ? 1 : d), vn = -(v.x * nx + v.z * nz)
                    p.x = f.at.x + nx * r; p.z = f.at.z + nz * r
                    if vn > 0 { v.x += nx * vn; v.z += nz * vn; if f.kind == "jar", vn > 1.2, f.hot <= 0 { f.hot = 0.35; f.tilt -= [nx * min(vn, 9) * 0.55, nz * min(vn, 9) * 0.55]; events.append(.clink(vn)) } }
                }
                if f.hot > 0 { f.hot -= dt }
            case "wind":
                if d < 2.7, p.y > f.at.y - 3, p.y < f.at.y + f.high {
                    v.y = min(11, v.y + 48 * dt); gather = 0; state = .air; on = nil; glide = course.glide
                    if !f.inside { events.append(.wind) }
                    f.inside = true
                } else { f.inside = false }
            default: break
            }
        }
    }

    // MARK: where on the way

    private func track() {
        let r = course.way
        var b = 1e9
        var i = max(0, segment - 3)
        while i < min(r.count - 1, segment + 4) { // it goes on for as long as the way comes closer
            let a = r[i].p, x = r[i + 1].p.x - a.x, z = r[i + 1].p.z - a.z, l = x * x + z * z, t = clamp(((p.x - a.x) * x + (p.z - a.z) * z) / (l == 0 ? 1 : l)), d = hypot(p.x - a.x - x * t, p.z - a.z - z * t)
            if d < b { b = d; segment = i; s = lerp(r[i].s, r[i + 1].s, t) }
            i += 1
        }
        off = b
    }
    /// the point of the way at `s` metres
    func along(_ s: Double) -> D3 {
        let r = course.way
        var i = segment
        while i < r.count - 2, r[i + 1].s < s { i += 1 }
        while i > 0, r[i].s > s { i -= 1 }
        let l = r[i + 1].s - r[i].s, t = min(1, (s - r[i].s) / (l == 0 ? 1 : l))
        return r[i].p + (r[i + 1].p - r[i].p) * t
    }

    private static func sign(_ v: Double) -> Double { v > 0 ? 1 : v < 0 ? -1 : 0 }
    static func turn(_ a: Double, _ b: Double, _ k: Double) -> Double {
        var d = (b - a).truncatingRemainder(dividingBy: 2 * .pi)
        if d > .pi { d -= 2 * .pi } else if d < -.pi { d += 2 * .pi }
        return a + d * min(1, k)
    }
}
