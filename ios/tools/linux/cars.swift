import Foundation
import simd

// What stands at the walls of the roads (`cars` in Nahlaot.json, made by tools/cars.py): up on every top from the street, from both
// ends to the roof on foot, at rest there, down again; beneath it where the rules let a cat; out of every gap behind and between; and nobody
// loses a door.
//     play Nahlaot.json cars x          with AT=x,z: only the one nearest to that place
// It cannot prove how that looks and feels on a device, nor that a car is drawn where the rules have it (cars.py --check does that),
// nor what a person or another cat in the way changes.

/// One body of a car, in the form of `blocks`.
private struct Slab {
    let p: [V2], top, thick: Float, tilt: V2, carries: Bool, middle: V2
    init(_ s: [Float]) {
        (top, thick, tilt, carries) = (s[0], s[1], [s[2], s[3]], s[4] > 0)
        p = stride(from: 5, to: s.count - 1, by: 2).map { [s[$0], s[$0 + 1]] }; middle = p.reduce(.zero, +) / Float(p.count)
    }
    func height(_ q: V2) -> Float { top + simd_dot(tilt, q - middle) }
    func far(_ q: V2) -> Float { let d = Place.nearest(p, q).distance; return Place.inside(p, q) ? -d : d }
}

/// A thumb and a jump button.
private struct Stroller {
    var cat: Walker, air = 0, deep: Float = 0
    private var wait: Float = 0, still: Float = 0, held: Float = 0
    init(_ cat: Walker) { self.cat = cat }
    var at: V2 { [cat.position.x, cat.position.z] }
    mutating func step(_ way: V2, press: Bool = false) {
        let was = at; held = press ? 0.15 : max(0, held - 1 / 60)
        cat.move(1 / 60, wish: way, press: press, held: held > 0, playerStick: way)
        wait -= 1 / 60; still = simd_length(at - was) * 60 < 0.15 ? still + 1 / 60 : 0; air += cat.state == .air && !cat.mounting ? 1 : 0   // a hop up is not a fall
    }
    /// Towards a place; it jumps where it is stopped and where it is told to, or never.
    mutating func go(_ goal: V2, for long: Float, jump: Bool = true, at edge: (V2) -> Bool = { _ in false }, until there: (Walker) -> Bool) -> Bool {
        for _ in 0..<Int(long * 60) {
            if there(cat) { return true }
            let d = goal - at, press = jump && cat.state == .ground && wait <= 0 && (still > 0.12 || edge(at))
            if press { wait = 0.6 }
            step(d / max(simd_length(d), 0.01) * 0.8, press: press)
        }
        return there(cat)
    }
}

func cars(_ place: Place, _ file: String) throws -> Bool {
    struct Map: Decodable { let cars, blocks: [[Float]]? }
    let data = try Data(contentsOf: URL(fileURLWithPath: file)), map = try JSONDecoder().decode(Map.self, from: data), all = (map.cars ?? []).map(Slab.init)
    guard !all.isEmpty, let blocks = map.blocks, all.count == blocks.filter({ (map.cars ?? []).contains($0) }).count else { print("no cars, or solids.py has not run after cars.py"); return false }
    // bodies that overlap are one car
    var kin = Array(all.indices), fails: [String] = []
    func root(_ i: Int) -> Int { kin[i] == i ? i : root(kin[i]) }
    for i in all.indices { for j in 0..<i where (all[i].p + [all[i].middle]).contains(where: { all[j].far($0) < 0.02 }) || (all[j].p + [all[j].middle]).contains(where: { all[i].far($0) < 0.02 }) { kin[root(i)] = root(j) } }
    var row = Dictionary(grouping: all.indices, by: root).values.map { $0.map { all[$0] } }.sorted { ($0[0].middle.x, $0[0].middle.y) < ($1[0].middle.x, $1[0].middle.y) }
    if let at = ProcessInfo.processInfo.environment["AT"]?.split(separator: ",").compactMap({ Float($0) }), at.count == 2 { row = [row.min { simd_length($0[0].middle - [at[0], at[1]]) < simd_length($1[0].middle - [at[0], at[1]]) }!] }
    func off(_ q: V2) -> Float { all.map { $0.far(q) }.min()! }        // how far from the nearest car
    /// The cat stands here on the street with nothing pushing it.
    func fits(_ q: V2) -> Bool {
        var p = V3(q.x, place.ground(q), q.y); let was = p; place.push(&p, radius: Walker.radius, step: Walker.step)
        return simd_length(p - was) < 0.004 && place.walkingFloor(q, below: p.y + Walker.step) < p.y + 0.06
    }

    for car in row {
        let mid = car[0].middle, name = String(format: "%.1f, %.1f", mid.x, mid.y), tops = car.filter(\.carries).sorted { $0.height($0.middle) > $1.height($1.middle) }
        guard simd_length(mid) < Place.reach - 2 else { print("\(name): out of reach, only seen"); continue }
        func on(_ s: Slab, _ c: Walker) -> Bool { let q = V2(c.position.x, c.position.z); return c.state == .ground && !c.mounting && s.far(q) < 0.03 && abs(s.height(q) - c.position.y) < 0.03 }
        // ---- up on every top, from wherever there is room beside the car
        let corners = car.flatMap(\.p), long = corners.flatMap { a in corners.map { $0 - a } }.max { simd_length($0) < simd_length($1) }!, F = simd_normalize(long), L = V2(-F.y, F.x)
        let ends = corners.map { simd_dot($0 - mid, F) }, sides = corners.map { simd_dot($0 - mid, L) }
        var starts: [V2] = []
        for u in stride(from: ends.min()! - 0.7, through: ends.max()! + 0.7, by: 0.35) { for w in [sides.min()! - 0.6, sides.max()! + 0.6] { let q = mid + F * u + L * w; if fits(q), off(q) > 0.2 { starts.append(q) } } }
        var reached = 0, steps = 0, lost: [String] = []
        let edge = { (q: V2) in off(q) > 0 && off(q) < 0.3 }              // a player jumps at the side of a car, also once a cat can duck beneath it
        for s in tops {
            let from = starts.sorted { simd_length($0 - s.middle) < simd_length($1 - s.middle) }.prefix(4)
            let ok = from.contains { q in var d = Stroller(Walker(place: place, at: q, yaw: 0)); return d.go(s.middle, for: 6, at: edge) { on(s, $0) } }
            // or from the seat to the box behind it
            let over = ok || tops.contains { low in low.top < s.top - 0.1 && from.contains { q in
                var d = Stroller(Walker(place: place, at: q, yaw: 0)); guard d.go(low.middle, for: 6, at: edge, until: { on(low, $0) }) else { return false }
                for _ in 0..<30 { d.step(.zero) }; return d.go(s.middle, for: 6) { on(s, $0) }
            } }
            if over { reached += 1; if !ok { steps += 1 } } else { lost.append(String(format: "%.2f at %.2f, %.2f", s.top, s.middle.x, s.middle.y)) }
        }
        if !lost.isEmpty { fails.append("\(name): not reached: \(lost.joined(separator: "; "))") }
        // ---- from the lowest top before and behind to the highest, in three lines, on foot where it is not too steep; every frame in the air counts
        var walk = "", rest: Walker?
        if let peak = tops.first, let high = tops.filter({ $0.top > peak.top - 0.15 }).min(by: { $0.far($0.middle) < $1.far($1.middle) }), let low = tops.last, let q = starts.min(by: { simd_length($0 - low.middle) < simd_length($1 - low.middle) }) {
            let other = tops.last { simd_dot($0.middle - high.middle, low.middle - high.middle) < 0 }, ahead = simd_normalize(high.middle - low.middle + V2(1e-4, 0)), aside = V2(-ahead.y, ahead.x)
            var d = Stroller(Walker(place: place, at: q, yaw: 0)), lines = 0, foot = 0, airs = 0
            for begin in [low, other].compactMap({ $0 }) where begin.top < high.top { for w in [Float(-0.3), 0.3, 0] {
                let a = begin.middle + aside * w, b = high.middle + aside * w * 0.8; guard begin.far(a) < -0.05, high.far(b) < -0.05, let q = starts.min(by: { simd_length($0 - a) < simd_length($1 - a) }) else { continue }
                var e = Stroller(Walker(place: place, at: q, yaw: 0)); guard e.go(a, for: 6, at: edge, until: { on(begin, $0) }) else { continue }
                lines += 1; for _ in 0..<40 { e.step(.zero) }; e.air = 0
                if e.go(b, for: 5, jump: false, until: { on(high, $0) }) { foot += 1; airs += e.air } else if !e.go(b, for: 5, until: { on(high, $0) }) { fails.append("\(name): from \(a) not up to \(high.top), it is at \(e.cat.position)") }
                if begin.middle == low.middle { d = e }
            } }
            walk = "\(foot) of \(lines) lines up to its roof on foot, \(airs) frames in the air"; if airs > 0 { fails.append("\(name): \(airs) frames in the air on foot") }
            if lines == 0, !d.go(high.middle, for: 6, at: edge, until: { on(high, $0) }) { fails.append("\(name): not up to \(high.top)") }
            for _ in 0..<60 { d.step(.zero) }
            let was = d.cat.position; for _ in 0..<300 { d.step(.zero) }
            if d.cat.state != .ground || simd_length(d.cat.position - was) > 0.005 { fails.append("\(name): no rest on the roof, it slid \(simd_length(d.cat.position - was)) m") } else { rest = d.cat }
        }
        // ---- down to every side that has room, and 40 thumbs without a plan on and round the car, who then want to leave
        var down = 0, tries = 0, caught = 0
        if let rest {
            for q in starts { tries += 1; var d = Stroller(rest); if d.go(q, for: 6, until: { simd_length(V2($0.position.x, $0.position.z) - q) < 0.3 && $0.state == .ground }) { down += 1 } else { fails.append("\(name): not down to \(q), it is at \(d.cat.position)") } }
            for seed in 1...40 {
                var luck = UInt64(seed) &* 0x9E3779B97F4A7C15, d = Stroller(rest); func chance() -> Float { luck = luck &* 6364136223846793005 &+ 1442695040888963407; return Float(luck >> 40) / Float(1 << 24) }
                var way = V2.zero
                for t in 0..<900 {
                    if t % 24 == 0 { let a = chance() * 2 * .pi, back = mid - d.at; way = simd_length(back) > 3.2 ? simd_normalize(back) : V2(cos(a), sin(a)) * (chance() < 0.2 ? 0 : 1) }
                    d.step(way, press: t % 24 == 0 && chance() < 0.3)
                    if !d.cat.position.x.isFinite { fails.append("\(name): lost with thumb \(seed)"); break }
                }
                // out: along the wall one way or the other, or over the car, then to the street
                let out = starts.max { off($0) < off($1) }!, free = [out, mid + F * 4 + (out - mid) * 0.4, mid - F * 4 + (out - mid) * 0.4].contains { goal in var e = d; return e.go(goal, for: 8) { off([$0.position.x, $0.position.z]) > 0.5 } }
                if !free { caught += 1; fails.append("\(name): thumb \(seed) is caught at \(d.cat.position)") }
            }
        }
        // ---- beneath it: in on foot from every side that has room, and out again. A back higher than its floor stays out
        var beneath = ""
        if let floor = car.filter({ !$0.carries && $0.far($0.middle) < -0.5 }).map({ $0.height($0.middle) - $0.thick - place.ground($0.middle) }).min() {
            var under = 0
            for q in starts {
                var d = Stroller(Walker(place: place, at: q, yaw: 0)); let along = simd_dot(q - mid, F)
                guard d.go(mid + F * along * 0.6, for: 6, jump: false, until: { let p = V2($0.position.x, $0.position.z); return off(p) < -0.3 && $0.position.y < place.ground(p) + 0.05 }) else { continue }
                under += 1
                let ways = starts.sorted { simd_length($0 - q) > simd_length($1 - q) }      // the far end first; a wheel may stand in that line
                if !ways.contains(where: { goal in var e = d; return e.go(goal, for: 8, jump: false) { off([$0.position.x, $0.position.z]) > 0.15 } }) { fails.append("\(name): caught beneath it at \(d.cat.position), in from \(q)") }
            }
            beneath = under > 0 ? "; beneath it from \(under) of \(starts.count) sides and out again" : String(format: "; not beneath it: its floor is %.3f over the street, the back of the cat %.2f", floor, Place.tall)
            if under == 0, Place.tall < floor { fails.append("\(name): nobody gets beneath it, though there is room") }
        }
        print("\(name): \(reached) of \(tops.count) tops reached from the street\(steps > 0 ? ", \(steps) of them over a lower one" : ""), \(walk); down on \(down) of \(tries) sides; \(caught) of 40 caught\(beneath)")
    }

    // ---- every place beside a car where a cat fits is joined to the street, in steps of 5 cm
    var spots: Set<SIMD2<Int32>> = [], open: Set<SIMD2<Int32>> = [], edge: [SIMD2<Int32>] = []
    func point(_ c: SIMD2<Int32>) -> V2 { V2(Float(c.x), Float(c.y)) * 0.05 }
    for car in row where simd_length(car[0].middle) < Place.reach - 2 {
        let c = SIMD2<Int32>(Int32(car[0].middle.x / 0.05), Int32(car[0].middle.y / 0.05))
        for x in c.x - 64...c.x + 64 { for z in c.y - 64...c.y + 64 { let k = SIMD2(x, z), q = point(k); if off(q) < 0.9, fits(q) { spots.insert(k); if off(q) > 0.7 { open.insert(k); edge.append(k) } } } }
    }
    while let c = edge.popLast() { for d in [SIMD2<Int32>(1, 0), SIMD2(-1, 0), SIMD2(0, 1), SIMD2(0, -1)] where spots.contains(c &+ d) && !open.contains(c &+ d) { open.insert(c &+ d); edge.append(c &+ d) } }
    let shut = spots.subtracting(open), pockets = shut.filter { c in !shut.contains(c &+ SIMD2(1, 0)) && !shut.contains(c &+ SIMD2(0, 1)) }
    print("\(spots.count) places of 5 cm round the cars where a cat fits, \(shut.count) of them have no way out on foot\(shut.isEmpty ? "" : ", like \(pockets.prefix(3).map(point))")")
    if shut.count > 8 { fails.append("\(shut.count) places beside a car that a cat cannot walk out of") }

    // ---- the people: with the cars and without them
    var bare = try JSONSerialization.jsonObject(with: data) as! [String: Any]; let mine = Set(map.cars!); bare["blocks"] = blocks.filter { !mine.contains($0) }
    let empty = try Place(try JSONSerialization.data(withJSONObject: bare)), now = Lanes(place), before = Lanes(empty)
    var detour: Float = 0, cut = 0, pairs = 0
    if now.doors.count != before.doors.count { fails.append("\(before.doors.count - now.doors.count) doors are shut") } else {
        for a in now.doors.indices { for b in now.doors.indices where a != b { let l = before.length(from: before.doors[a].at, to: b); if l.isFinite { pairs += 1; let n = now.length(from: now.doors[a].at, to: b); if n.isFinite { detour = max(detour, n - l) } else { cut += 1 } } } }
        if cut > 0 { fails.append("\(cut) ways from door to door are cut") }
    }
    print("\(now.doors.count) doors, \(pairs) ways between them, \(cut) cut, the longest detour \(detour) m")
    let life = URL(fileURLWithPath: file).deletingLastPathComponent().appendingPathComponent("Life.json")
    for (what, streets) in [("with", place), ("without", empty)] {        // six times ten minutes: where they begin and where they want to go is chance
        var reached: [Int] = [], near: Float = 9, cat: Float = 9
        for _ in 0..<6 {
            var living = try Life(Data(contentsOf: life), place: streets), hero = Walker(place: streets, on: living.start, yaw: 0)
            for _ in 0..<(30 * 60 * 10) {
                living.update(1 / 30, hero: &hero, wish: .zero, press: false, held: false)
                for p in living.people where p.isOut { near = min(near, off([p.position.x, p.position.z])) }
                for c in living.cats where c.walker.position.y < streets.ground([c.walker.position.x, c.walker.position.z]) + 0.1 { cat = min(cat, off([c.walker.position.x, c.walker.position.z])) }
            }
            reached.append(living.people.reduce(0) { $0 + $1.arrived })
        }
        print("ten minutes \(what) the cars, six times: \(reached) doors reached, nobody nearer to a car than \(near) m, no street cat nearer than \(cat) m")
        if what == "with", near < 0.2 { fails.append("somebody walks through a car: \(near) m") }
    }
    print(fails.isEmpty ? "no faults" : "\(fails.count) faults:\n    " + fails.joined(separator: "\n    "))
    return fails.isEmpty
}
