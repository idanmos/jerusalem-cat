import Foundation
import simd

/// The whole trip: a call, the climb, the kitten found, and both of them home on the ground.
/// Only a stick and a jump move the cat, at four rates of pictures, slow and quick, with pauses, detours and falls.
/// It cannot prove how the trip feels, that a player finds the way, or that the kitten looks right in a real picture.
func kitten(_ place: Place, _ file: String) throws -> Bool {
    let data = try Data(contentsOf: URL(fileURLWithPath: file).deletingLastPathComponent().appendingPathComponent("Life.json"))
    place.ledges = CourtyardLedges()
    var faults: [String: Int] = [:], runs = 0, homes = 0, times: [Float] = [], waits: [Float] = []
    for hz in [20, 30, 60, 120] { for pace in [Float(0.45), 0.75, 1] { for down in Trip.Down.allCases { for seed in 0..<3 {
        var trip = Trip(try Life(data, place: place), hz: hz, pace: pace, down: down, seed: UInt64(hz * 1000 + Int(pace * 100) * 10 + seed), calls: seed != 2)
        let ended = trip.play()
        runs += 1; if ended { homes += 1; times.append(trip.time) }
        waits.append(trip.longest)
        for (fault, n) in trip.faults { faults[fault, default: 0] += n }
        if !ended || !trip.faults.isEmpty { print("  \(hz) Hz, stick \(pace), \(down), seed \(seed): \(ended ? "home" : "NOT HOME, \(trip.where_)") \(trip.faults.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")) \(trip.note)") }
    } } } }
    waits.sort()
    print("\(homes) of \(runs) trips came home, \(times.min() ?? 0) to \(times.max() ?? 0) s | the cat waited for the kitten \(waits[waits.count / 2]) s in the middle, \(waits.last!) at most | faults \(faults.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))")
    return homes == runs && faults.isEmpty
}

/// One player on one trip.
struct Trip {
    enum Down: CaseIterable { case steps, jump, glide, slip }   // step by step, a leap from the roof, the same with the cape, and off the side of a step
    var life: Life, hero: Walker, time: Float = 0, faults: [String: Int] = [:], note = ""
    let dt: Float, pace: Float, down: Down, calls: Bool
    private var dice: UInt64, still: Float = 0, inside: Float = 0, alone: Float = 0, top: Float = 0, leapt: Float = -60, last: [V3], fetched = [0, 0, 0], heights: [Float] = [0, 0, 0]
    private(set) var longest: Float = 0          // that he waited for the kitten
    private let ledges = CourtyardLedges()

    init(_ life: Life, hz: Int, pace: Float, down: Down, seed: UInt64, calls: Bool) {
        (self.life, dt, self.pace, self.down, self.calls, dice) = (life, 1 / Float(hz), pace, down, calls, seed &* 7919 &+ 13)
        hero = Walker(place: life.kittens[0].walker.place, on: life.start, yaw: 0); last = life.kittens.map(\.walker.position)
    }
    private mutating func roll() -> Float { dice = dice &* 6364136223846793005 &+ 1442695040888963407; return Float((dice >> 33) & 0xffffff) / Float(0xffffff) }
    var where_: String { "cat \(hero.position) \(hero.state), kitten \(kitten.walker.position) \(kitten.walker.state) \(life.courtyard.phase)" }
    private var kitten: Kitten { life.kittens[life.rooftopKitten!] }
    private var here: V2 { [hero.position.x, hero.position.z] }
    private var step: Int? { let q = CourtyardLedges.local(here); return ledges.tops.firstIndex { $0.kind != .roof && $0.covers(q) && abs($0.height - hero.position.y) < 0.12 } }
    private var onRoof: Bool { hero.position.y > 7.7 && hero.state == .ground }

    /// One picture, with what the thumbs ask, and every rule the kitten must keep.
    mutating func frame(_ stick: V2, jump: Bool = false, held: Bool = false) {
        life.update(dt, hero: &hero, wish: stick, press: jump, held: held)
        life.tickCourtyard(dt)
        time += dt
        still = hero.speed < 0.1 && hero.state == .ground ? still + dt : 0
        if hero.state == .ground { if top - hero.position.y > 2.2 { leapt = time }; top = hero.position.y } else { top = max(top, hero.position.y) }
        for (i, k) in life.kittens.enumerated() {
            let c = k.walker, p = V2(c.position.x, c.position.z), was = last[i]; last[i] = c.position
            func fault(_ name: String) { faults[name, default: 0] += 1; if note.isEmpty { note = "| first: \(name) at \(time) s, \(c.position), cat \(hero.position)" } }
            guard c.position.x.isFinite, c.position.y.isFinite, c.position.z.isFinite else { fault("not a number"); continue }
            guard k.found else { continue }
            if c.place.depth(c.position + [0, 0.12, 0]) > 0.05 { fault("in a wall") }
            let went = c.position - was, flat = simd_length(V2(went.x, went.z))
            if k.clings {
                var near = c.position
                if went.y < 0, flat < 0.001, c.place.push(&near, radius: 0.2, step: 0) == nil { fault("clings to nothing") }
            } else if c.state == .ground {
                if c.position.y - c.place.walkingFloor(p, below: c.position.y + 0.1) > 0.08 { fault("walks on air") }
                if c.place.walkingFloor(p, below: c.position.y + 0.3) - c.position.y > 0.06 { fault("sunk") }
            } else if c.gliding { fault("glides without a cape") }
            if c.state == .air || k.clings { heights[i] = k.clings ? c.position.y : max(heights[i], c.position.y) } else { if heights[i] - c.position.y > 2.6 { fault("fell far") }; heights[i] = c.position.y }
            if flat > 8 * dt + 0.1 || abs(went.y) > 17 * dt + 0.06 { fault("thrown") } // the edge of a slab nudges whoever drops along it by up to 9 cm
            if k.fetched > fetched[i] { fetched[i] = k.fetched; fault("lost") }
            let apart = simd_length(V2(hero.position.x, hero.position.z) - p)
            inside = i == life.rooftopKitten ? (apart < 0.22 && abs(hero.position.y - c.position.y) < 0.25 ? inside + dt : 0) : inside
            if inside > 0.35 { fault("inside the cat") }
            guard i == life.rooftopKitten else { continue }
            // he stands and waits: a few seconds, or as long as his glide and eight steps take a kitten
            if still == 0 || simd_length(c.position - hero.position) < 2.7 && c.state == .ground && !k.clings { alone = 0 } else { alone += dt; longest = max(longest, alone) }
            if alone > 5, time - leapt > 20 { fault("left behind"); alone = -60 }
        }
    }

    /// Waits as a person does, now and then, and looks around.
    private mutating func pause(_ most: Float) { let long = roll() * most * (1.6 - pace); var t: Float = 0; while t < long { frame(.zero); t += dt } }

    /// Walks a way worked out over the open ground, a little crooked.
    private mutating func walk(to goal: V2, near: Float = 0.35, for most: Float = 60) -> Bool {
        var way = hero.place.route(from: here, to: goal), t: Float = 0, sway: Float = 0, slow: Float = 0
        while t < most {
            t += dt; sway += (roll() - 0.5) * dt * 6; sway *= 1 - dt
            guard let next = way.first ?? Optional(goal) else { return false }
            let d = next - here, l = simd_length(d)
            if simd_length(goal - here) < near { return true }
            if l < 0.4, !way.isEmpty { way.removeFirst(); continue }
            let a = atan2(d.x, d.y) + sway * 0.4
            frame(V2(sin(a), cos(a)) * pace, jump: slow > 1.5 && Int(slow / dt) % 60 == 0)
            slow = hero.speed < 0.25 ? slow + dt : 0
            if slow > 3 { way = hero.place.route(from: here, to: goal); slow = 0 }
        }
        return simd_length(goal - here) < near
    }

    /// From one step to the next: the stick at it, or no stick at all, and a tap.
    private mutating func hop(to top: CourtyardLedges.Top) -> Bool {
        let c = CourtyardLedges.center(top), aim = V2(c.x, c.z)
        for tries in 0..<4 {
            let d = simd_normalize(aim - here), still = step != nil && tries == 0 && roll() < 0.4
            for i in 0..<max(1, Int(0.12 / dt)) { frame(still ? .zero : d * max(0.4, pace), jump: i == 0, held: true) }
            var t: Float = 0
            while hero.state != .ground, t < 2 { frame(still ? .zero : d * max(0.4, pace)); t += dt }
            frame(.zero)
            if hero.state == .ground, abs(hero.position.y - top.height) < 0.12, simd_length(aim - here) < 0.75 { return true }
            for _ in 0..<Int(0.4 / dt) { frame(.zero) }
            if step == nil, !onRoof { return false }
        }
        return false
    }

    private mutating func climb() -> Bool {
        for _ in 0..<6 {
            if step == nil, !onRoof {
                let b = CourtyardLedges.center(ledges.tops[0]) + V3(CourtyardLedges.out.x, 0, CourtyardLedges.out.y) * 0.85
                guard walk(to: [b.x, b.z], near: 0.25) else { continue }
                pause(1)
                guard hop(to: ledges.tops[0]) else { continue }
            }
            while let i = step { pause(1.2); if !hop(to: ledges.tops[i + 1]) { break } }
            if onRoof { return true }
        }
        return onRoof
    }

    mutating func play() -> Bool {
        if calls { pause(2); _ = life.press(hero); pause(2) }
        guard climb() else { note += " never got up"; return false }
        let k = kitten.walker.position
        var t: Float = 0
        while !kitten.found, t < 20 { let d = V2(k.x, k.z) - here; frame(d / max(0.01, simd_length(d)) * pace); t += dt }
        guard kitten.found else { note += " never met the kitten"; return false }
        pause(6)                                                 // a moment together, still on the roof
        if roll() < 0.5 { _ = walkRoof(to: [11 + roll() * 6, -3 - roll() * 8]); pause(3) }
        guard comeDown() else { note += " never got down"; return false }
        pause(5)
        if roll() < 0.4 { _ = walk(to: V2(-1 + roll() * 4, -10 - roll() * 8)); pause(4) }
        guard walk(to: [life.start.x, life.start.z], near: 1.2) else { note += " never got back"; return false }
        t = 0
        while life.courtyard.phase != .home, t < 6 { frame(.zero); t += dt }
        for _ in 0..<Int(5 / dt) { frame(.zero) }
        return life.courtyard.phase == .home
    }

    private mutating func walkRoof(to goal: V2) -> Bool {
        var t: Float = 0
        while simd_length(goal - here) > 0.4, t < 12, onRoof { let d = goal - here; frame(d / simd_length(d) * pace); t += dt }
        return simd_length(goal - here) <= 0.4
    }

    private mutating func comeDown() -> Bool {
        let roof = ledges.tops[8], inner = CourtyardLedges.center(roof)
        let out = CourtyardLedges.out
        switch down {
        case .steps, .slip:
            for _ in 0..<4 {
                if onRoof { guard walkRoof(to: [inner.x, inner.z]) else { return false }; pause(1); if !hop(to: ledges.tops[7]) { continue } }
                let leave = down == .slip ? 2 + Int(roll() * 4) : 0
                while let i = step, i > leave { pause(1.2); if !hop(to: ledges.tops[i - 1]) { break } }
                if let i = step, i <= max(leave, 0) { for _ in 0..<Int(1.2 / dt) { frame(out * max(0.5, pace)) } }
                if hero.position.y < 0.5 { break }
            }
        case .jump, .glide:
            let from = CourtyardLedges.point(4 + roll() * 12, -2.5, 0)
            guard walkRoof(to: [from.x, from.z]) else { return false }
            pause(2)
            for i in 0..<Int(0.7 / dt) { frame(out, jump: i == Int(0.38 / dt), held: down == .glide) }
        }
        var t: Float = 0
        while hero.state != .ground, t < 12 { frame(out * 0.6, held: down == .glide); t += dt }
        for _ in 0..<Int(0.5 / dt) { frame(.zero) }
        return hero.state == .ground && hero.position.y < 1
    }
}

extension Place {
    /// A way over the open ground, in half metres, as a person's eye finds it.
    func route(from a: V2, to b: V2) -> [V2] {
        let cell: Float = 0.5
        func key(_ p: V2) -> SIMD2<Int32> { [Int32((p.x / cell).rounded()), Int32((p.y / cell).rounded())] }
        func point(_ k: SIMD2<Int32>) -> V2 { [Float(k.x) * cell, Float(k.y) * cell] }
        let from = key(a), to = key(b)
        var cost: [SIMD2<Int32>: Float] = [from: 0], back: [SIMD2<Int32>: SIMD2<Int32>] = [:], open: [(Float, SIMD2<Int32>)] = [(0, from)], done = Set<SIMD2<Int32>>()
        while !open.isEmpty, done.count < 30000 {
            let i = open.indices.min { open[$0].0 < open[$1].0 }!, k = open.remove(at: i).1
            if k == to { break }
            if !done.insert(k).inserted { continue }
            for x: Int32 in -1...1 { for y: Int32 in -1...1 where x != 0 || y != 0 {
                let n = k &+ [x, y], p = point(n)
                guard !done.contains(n), n == to || self.open(p, wide: 0.24) else { continue }
                let c = cost[k]! + simd_length(V2(Float(x), Float(y))) * cell
                if c < cost[n] ?? .infinity { cost[n] = c; back[n] = k; open.append((c + simd_length(p - b), n)) }
            } }
        }
        guard back[to] != nil else { return [b] }
        var way = [b], k = to
        while let p = back[k], p != from { way.append(point(p)); k = p }
        return way.reversed()
    }
}
