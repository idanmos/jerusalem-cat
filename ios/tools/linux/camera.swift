import Foundation
import simd

/// Loads the actual street geometry for visibility tests.
/// - Parameters:
///   - place: Street used by the walker and camera.
///   - file: Path to the street JSON.
/// - Returns: Original house outlines and props for the camera stress routes.
/// - Throws: A read or decoding error for the collision map.
func prepareCameraWatch(_ place: Place, _ file: String) throws -> ([Place.House], [[Float]]) {
    struct Map: Decodable { let houses: [Place.House]; let solids: [[Float]]; let blocks: [[Float]]? }
    let map = try JSONDecoder().decode(Map.self, from: Data(contentsOf: URL(fileURLWithPath: file)))
    // what stands on the ground or on a roof, as rounds: place, foot, radius, height. Pots and posts are those that carry no cat
    func round(_ b: [Float]) -> [Float] {
        let p = stride(from: 5, to: b.count - 1, by: 2).map { V2(b[$0], b[$0 + 1]) }, m = p.reduce(.zero, +) / Float(p.count)
        return [m.x, b[0] - b[1], m.y, p.map { simd_length($0 - m) }.max()!, b[1]]
    }
    let blocks = map.blocks ?? [], pots = blocks.filter { $0[4] <= 0 }.map(round).filter { $0[3] < 0.5 }
    let things = blocks.isEmpty ? map.solids : blocks.map(round).filter { $0[4] > 0.25 && $0[3] < 1 }
    Watch.drawn = Insides(URL(fileURLWithPath: file).deletingLastPathComponent().appendingPathComponent("Places/roaming.mesh"))
    place.ledges = CourtyardLedges(); Watch.slim = (Watch.drawn != nil ? [] : blocks.isEmpty ? map.solids.filter { $0.count < 5 } : pots) + place.trees.map { [$0.at.x, $0.base, $0.at.y, $0.trunk] }
    // a crate is a small house to the rules, but it is drawn as a thing and opens up
    Watch.houses = map.houses.filter { h in h.p.contains { simd_length($0 - h.p[0]) > 1 } || Watch.drawn?.opens([h.centre.x, h.top - 0.06, h.centre.y]) != .thing }
    return (map.houses, things)
}

/// The view behind the cat: never thrown close, never in a wall, and the cat always in it.
/// It cannot prove how it feels in the hand, nor that what stands in the way is drawn as open: `opened` only says the same as the shader, for what is drawn of a surface that opens. Pictures and the phone do.
func camera(_ place: Place, _ file: String) throws -> Bool {
    let living = try Data(contentsOf: URL(fileURLWithPath: file).deletingLastPathComponent().appendingPathComponent("Life.json"))
    let (houses, things) = try prepareCameraWatch(place, file)
    var walks: [Watch] = []
    var seed: UInt64 = 7
    func random() -> Float { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Float((seed >> 33) & 0xffffff) / Float(0xffffff) }
    func world(_ thumb: V2, _ yaw: Float) -> V2 { let s = sin(yaw), c = cos(yaw); return V2(thumb.x * c + thumb.y * s, thumb.y * c - thumb.x * s) } // as Roaming turns it

    /// Goes from point to point, a little like a hand would: always towards the next one
    func along(_ way: [V2], hz: Int, pace: Float, view: FollowCamera.View, _ watch: inout Watch) {
        guard let first = way.first, way.count > 1 else { return }
        let d = way[1] - first, dt = 1 / Float(hz)
        var cat = Walker(place: place, at: first, yaw: atan2(-d.x, -d.y)), eye = FollowCamera(behind: cat, view), next = 1, t: Float = 0
        watch.begin()
        while next < way.count, t < Float(way.count) * 6 {
            let to = way[next] - V2(cat.position.x, cat.position.z), far = simd_length(to)
            if far < 0.35 { next += 1; continue }
            cat.move(dt, wish: to / far * pace, press: false, held: false, playerStick: to / far * pace)
            eye.update(dt, cat); watch.see(eye, cat, dt); t += dt
        }
    }
    let heart: Float = 40, seeds = ProcessInfo.processInfo.environment["SEEDS"].flatMap(Int.init) ?? 1 // SEEDS=8: six hours of play by lot, five minutes of work
    func often<T>(_ starts: [T]) -> [T] { Array(repeating: starts, count: seeds).flatMap { $0 } }
    func corners(_ off: Float) -> [[V2]] {
        houses.flatMap { h in h.p.indices.compactMap { i -> [V2]? in
            let n = h.p.count, a = h.p[(i + n - 1) % n], b = h.p[i], c = h.p[(i + 1) % n]
            guard simd_length(b) < heart, simd_length(b - a) > 1.5, simd_length(c - b) > 1.5 else { return nil }
            func out(_ p: V2, _ q: V2) -> V2 { let e = simd_normalize(q - p), n = V2(e.y, -e.x); return Place.inside(h.p, (p + q) / 2 + n * 0.05) ? -n : n }
            let e = simd_normalize(b - a), f = simd_normalize(c - b), u = out(a, b), v = out(b, c)
            guard simd_dot(u, f) < -0.3 else { return nil } // a corner one goes round, not one one goes into
            let way = [b - e * 3.5 + u * off, b + e * off * 0.6 + u * off, b + v * off - f * off * 0.6, b + f * 3.5 + v * off]
            return zip(way, way.dropFirst()).allSatisfy { place.open($0, wide: 0.16) && place.open(from: $0, to: $1, wide: 0.16) } ? way : nil
        } }
    }

    // a player who wanders: the thumb mostly ahead, sometimes aside, back or at rest
    for (hz, view) in [(60, .middle), (60, .close), (60, .far), (30, .middle), (120, .middle)] as [(Int, FollowCamera.View)] {
        var watch = Watch("streets \(hz) \(view)", view); seed = 7
        for start in often(place.streets.filter({ simd_length($0) < heart }).enumerated().filter({ $0.offset % 6 == 0 }).map(\.element)) {
            var cat = Walker(place: place, at: start, yaw: random() * 6.28), eye = FollowCamera(behind: cat, view), thumb = V2.zero, left: Float = 0
            watch.begin()
            for _ in 0..<hz * 25 {
                left -= 1 / Float(hz)
                if left <= 0 {
                    let what = random(), a = what < 0.65 ? (random() - 0.5) * 2 : what < 0.85 ? (random() < 0.5 ? -1.6 : 1.6) : random() * 6.28
                    thumb = what > 0.95 ? .zero : V2(sin(a), -cos(a)) * (0.4 + 0.6 * random()); left = 0.4 + random() * 1.8
                }
                let wish = world(thumb, eye.yaw)
                cat.move(1 / Float(hz), wish: wish, press: random() < 1.2 / Float(hz) * 0.5, held: false, playerStick: thumb)
                let clock = DispatchTime.now().uptimeNanoseconds; eye.update(1 / Float(hz), cat); watch.spent += Double(DispatchTime.now().uptimeNanoseconds - clock) / 1e9
                watch.see(eye, cat, 1 / Float(hz))
            }
        }
        walks.append(watch)
    }
    // from door to door through the lanes, at a run and at a walk
    do {
        let lanes = Lanes(place); var watch = Watch("lanes", .middle)
        for k in 0..<min(16, lanes.doors.count) {
            let from = lanes.doors[k].at, to = (k * 7 + 5) % lanes.doors.count; var way = [from], p = from
            guard to != k, lanes.length(from: from, to: to) < 90 else { continue }
            for _ in 0..<40 { guard let q = lanes.ahead(from: p, to: to, place), simd_length(q - p) > 0.4 else { break }; way.append(q); p = q }
            along(way, hz: 60, pace: k % 2 == 0 ? 1 : 0.5, view: .middle, &watch)
        }
        walks.append(watch)
    }
    // the very first moments: a jump at once, off in any direction or not at all, and a finger that turns the view meanwhile. A cabinet hangs on the wall there
    for view in FollowCamera.View.allCases {
        var watch = Watch("the start \(view)", view)
        for hand in [0, 0.5, -0.5, 1, -1, 9] as [Float] { for k in 0..<16 {
            let a = Float(k) * .pi / 8, wish = hand == 9 ? .zero : V2(sin(a), cos(a)), stroke = V2((hand == 9 ? a - .pi : hand * .pi) / 0.006 / 40, 0)
            var cat = Walker(place: place, on: [-4, -0.094, 6], yaw: 0), eye = FollowCamera(behind: cat, view); watch.begin()
            for i in 0..<60 * 4 { let go = i < 160 ? wish : .zero; cat.move(1 / 60, wish: go, press: i == 0, held: false, playerStick: go); eye.drag(i < 40 ? stroke : .zero); eye.update(1 / 60, cat); watch.see(eye, cat, 1 / 60, finger: i < 40) }
        } }
        walks.append(watch)
    }
    // round every corner of every house, close to the wall and in the middle of the lane
    for (off, view) in [(0.3, .middle), (1, .middle), (0.4, .close), (0.6, .far)] as [(Float, FollowCamera.View)] {
        var watch = Watch("corners \(off) m \(view)", view)
        for way in corners(off) { for pace in [1, 0.45] as [Float] { along(way, hz: 60, pace: pace, view: view, &watch); along(way.reversed(), hz: 60, pace: pace, view: view, &watch) } }
        walks.append(watch)
    }
    // past everything that stands in the street
    do {
        var watch = Watch("posts", .middle)
        for s in things where simd_length(V2(s[0], s[2])) < heart && abs(s[1] - place.ground([s[0], s[2]])) < 0.4 {
            for k in 0..<4 {
                let a = Float(k) * .pi / 2 + 0.3, go = V2(sin(a), cos(a)), side = V2(go.y, -go.x), at = V2(s[0], s[2]) + side * (s[3] + 0.24), way = [at - go * 3, at + go * 3.5]
                if place.open(way[0], wide: 0.16), place.open(from: way[0], to: way[1], wide: 0.16) { along(way, hz: 60, pace: 1, view: .middle, &watch) }
            }
        }
        walks.append(watch)
    }
    // beneath what hangs low, a water tank on its feet, and out again on the other side
    do {
        var watch = Watch("beneath", .middle)
        for s in things where s[3] > 0.4 && simd_length(V2(s[0], s[2])) < heart {
            let floor = place.floor([s[0], s[2]], below: s[1]); guard (0.27...0.6).contains(s[1] - floor) else { continue }
            for k in 0..<8 {
                let a = Float(k) * .pi / 4, go = V2(sin(a), cos(a)), from = V2(s[0], s[2]) - go * 2
                guard abs(place.floor(from, below: s[1]) - floor) < 0.05, !place.blocked([from.x, floor + 0.2, from.y]) else { continue }
                var cat = Walker(place: place, on: [from.x, floor + 0.05, from.y], yaw: atan2(-go.x, -go.y)), eye = FollowCamera(behind: cat); watch.begin()
                for _ in 0..<150 { cat.move(1 / 60, wish: go * 0.6, press: false, held: false, playerStick: go * 0.6); eye.update(1 / 60, cat); watch.see(eye, cat, 1 / 60) }
            }
        }
        walks.append(watch)
    }
    // round the old well, away from it and back to it
    do {
        var watch = Watch("the well", .middle); let well = V2(9.025, -36.025)
        for far in [1.3, 1.9, 2.4] as [Float] { for way in [1, -1] as [Float] {
            along((0...20).map { let a = Float($0) * .pi / 8 * way; return well + V2(sin(a), cos(a)) * far }, hz: 60, pace: far < 1.5 ? 0.5 : 0.9, view: .middle, &watch)
        } }
        for k in 0..<12 {
            let a = Float(k) * .pi / 6, off = V2(sin(a), cos(a)), at = well + off * 1.95
            guard place.open(at, wide: 0.16) else { continue }
            for facing in 0..<4 { // stands by it, then walks away
                let yaw = a + Float(facing) * .pi / 2; var cat = Walker(place: place, at: at, yaw: yaw), eye = FollowCamera(behind: cat); watch.begin()
                for i in 0..<150 { let wish = i < 60 ? .zero : V2(-sin(yaw), -cos(yaw)) * 0.7; cat.move(1 / 60, wish: wish, press: false, held: false, playerStick: wish); eye.update(1 / 60, cat); watch.see(eye, cat, 1 / 60) }
            }
        }
        walks.append(watch)
    }
    // up the wall from the bench to the roof, and down again
    for hz in [30, 60, 120] {
        let landings = place.ledges!.tops.map { CourtyardLedges.center($0) }, street = landings[0] + V3(CourtyardLedges.out.x, 0, CourtyardLedges.out.y) * 0.73
        var watch = Watch("steps \(hz)", .middle), cat = Walker(place: place, at: V2(street.x, street.z), yaw: 0), eye = FollowCamera(behind: cat); watch.begin()
        for (i, goal) in (landings + Array(landings.dropLast().reversed())).enumerated() {
            let aim = simd_normalize(V2(goal.x - cat.position.x, goal.z - cat.position.z))
            for frame in 0..<hz * 3 / 2 { cat.move(1 / Float(hz), wish: frame < hz ? aim : .zero, press: i > 0 && frame == 0, held: false, playerStick: aim); eye.update(1 / Float(hz), cat); watch.see(eye, cat, 1 / Float(hz)) }
        }
        walks.append(watch)
    }
    // over the roofs, and down from them
    do {
        var watch = Watch("roofs", .middle); seed = 11
        for h in often(houses) where h.tris.isEmpty && simd_length(h.centre) < heart && Place.inside(h.p, h.centre) {
            var cat = Walker(place: place, on: [h.centre.x, h.top + 0.1, h.centre.y], yaw: random() * 6.28); guard cat.position.y > h.top - 0.5 else { continue }
            var eye = FollowCamera(behind: cat), thumb = V2.zero; watch.begin()
            for i in 0..<60 * 12 {
                if i % 50 == 0 { let a = (random() - 0.5) * 4; thumb = random() < 0.12 ? .zero : V2(sin(a), -cos(a)) * (0.4 + 0.6 * random()) }
                cat.move(1 / 60, wish: world(thumb, eye.yaw), press: random() < 0.01, held: true, playerStick: thumb); eye.update(1 / 60, cat); watch.see(eye, cat, 1 / 60)
            }
        }
        walks.append(watch)
    }
    // among the people, the cats and the things
    do {
        var watch = Watch("people", .middle); seed = 5
        for round in 0..<4 * seeds {
            var life = try Life(living, place: place), cat = Walker(place: place, on: life.start, yaw: 0), eye = FollowCamera(behind: cat), thumb = V2.zero; watch.begin()
            for i in 0..<60 * 75 {
                if i % 70 == 0 { // now and then it goes to the nearest one and sits down there
                    let p = V2(cat.position.x, cat.position.z), near = life.people.filter(\.isOut).map { V2($0.position.x, $0.position.z) }.min { simd_length($0 - p) < simd_length($1 - p) }
                    if (i / 70 + round) % 3 == 0, let near, simd_length(near - p) > 1 { let d = simd_normalize(near - p); thumb = world(d * 0.8, -eye.yaw) } else { let a = (random() - 0.5) * 3; thumb = (i / 70) % 4 == 1 ? .zero : V2(sin(a), -cos(a)) * (0.4 + 0.6 * random()) }
                }
                life.update(1 / 60, hero: &cat, wish: world(thumb, eye.yaw), press: false, held: false, stick: thumb)
                eye.update(1 / 60, cat); watch.see(eye, cat, 1 / 60, life)
            }
        }
        walks.append(watch)
    }
    // a finger that turns the view, at once and by as much as it moves, beside walls and in the open, at rest and at a run
    var late = 0, turned = 0
    do {
        var watch = Watch("a finger", .middle); seed = 3
        for start in often(place.streets.filter({ simd_length($0) < heart }).enumerated().filter({ $0.offset % 5 == 0 }).map(\.element)) {
            var cat = Walker(place: place, at: start, yaw: random() * 6.28), eye = FollowCamera(behind: cat); watch.begin()
            for i in 0..<60 * 12 {
                let stroke = i % 120 < 40 ? V2(sin(Float(i % 120) / 40 * .pi) * 14 * (i / 120 % 2 == 0 ? 1 : -1), 0) : .zero, wish = i / 240 % 2 == 0 ? .zero : V2(sin(Float(i) / 90), cos(Float(i) / 90))
                cat.move(1 / 60, wish: wish, press: false, held: false, playerStick: wish)
                let before = eye.yaw; eye.drag(stroke); let asked = turn(from: before, to: eye.yaw); eye.update(1 / 60, cat); watch.see(eye, cat, 1 / 60, finger: true)
                if abs(stroke.x) > 2 { turned += 1; if turn(from: before, to: eye.yaw) * asked < asked * asked * 0.5 { late += 1 } }
            }
        }
        walks.append(watch)
    }
    for i in walks.indices { walks[i].begin() }
    if let to = ProcessInfo.processInfo.environment["TRACE"] { try Watch.paths.sorted { $0.0 > $1.0 }.map(\.1).joined(separator: "\n\n").write(toFile: to, atomically: true, encoding: .utf8) }
    walks.forEach { $0.say() }
    var all = walks[0]; walks.dropFirst().forEach { all.add($0) }
    all.say()
    print("a finger turned it in \(turned) pictures, held back by a wall in \(late)")
    var good = true
    func must(_ holds: Bool, _ what: String) { if !holds { good = false; print("NOT SO: \(what)") } }
    let wide = seeds > 1 // in hours of play by lot what happens once in an hour shows too
    must(all.inside + all.under <= (wide ? all.pictures / 100_000 : 0), "the eye is never inside anything nor under the floor")
    must(Watch.drawn.map { $0.within([-6.67, 0.83, 6.21]) && !$0.within([-6.3, 0.83, 6.21]) } ?? false, "it is known when the eye is inside the cabinet by the start")
    must(all.swallowed < all.pictures / 10000, "nor inside what is only drawn: a cabinet or flowers on a wall")
    must(all.near > (wide ? 0.3 : 0.45) && all.close < all.seconds * 0.01, "it hardly ever comes nearer than 0.9 m, and never nearer than 0.45 m")
    must(all.behind < 6, "nor is it ever left 6 m behind on the map")
    must(all.most < 9, "nor 9 m in all when the cat falls from a high house: what is further off does not open up, World.letOpen")
    must(all.quick < 10 && all.thrown < all.pictures / 4000, "it glides in: 999 pictures of 1000 under 10 m/s, and it is only faster when a falling cat jumps up again")
    must(all.jolt < 10, "its pace changes gently")
    must(Float(all.cuts) <= all.seconds / 2500, "it finds back to the cat by itself, and seldom has to stand behind it anew")
    must(all.hidden < all.seconds * 0.004 && all.longest < (wide ? 1 : 0.6), "a house hides the cat for moments only")
    must(all.out < all.seconds * 0.004, "the whole cat is in the picture")
    must(all.before < all.seconds * 0.002 && all.stood < 0.25, "whoever comes between fades in time")
    must(late < turned / 10, "a finger turns it at once")
    for w in walks where w.name.hasPrefix("steps") { must(w.hidden == 0 && w.near > 2, "\(w.name): on the way up it stands back and sees the cat") }
    return good
}

/// What is drawn along the streets. The rules know nothing of a cabinet, a flower box or an iron arm on a wall
struct Insides {
    /// How a surface opens up before the cat, as the numbers of `opens` in Surfaces.metal
    enum Way { case stays, thing, bark }
    private var cells: [SIMD2<Int32>: [(V3, V3, V3, Way)]] = [:]
    init?(_ file: URL) {
        #if canImport(Darwin)
        guard let packed = try? Data(contentsOf: file), let data = try? (packed as NSData).decompressed(using: .zlib) as Data else { return nil }
        data.withUnsafeBytes { raw in // as Pack in Rendering/World.swift reads it
            func number(_ at: Int) -> Int { Int(raw.loadUnaligned(fromByteOffset: at, as: UInt32.self)) }
            let count = number(4), points = 8 + count * 64, indices = points + (0..<count).reduce(0) { $0 + number(36 + $1 * 64) } * 44
            for h in (0..<count).map({ 8 + $0 * 64 }) {
                let name = String(decoding: raw[h..<h + 24].prefix { $0 != 0 }, as: UTF8.self), from = number(h + 24), first = number(h + 32)
                guard name.contains(".near."), ["metal", "plain", "prop", "plume", "wood", "plaster", "bark"].contains(String(name.prefix { $0 != "." })) else { continue }
                let opens: Way = ["metal", "plain", "prop", "plume"].contains(String(name.prefix { $0 != "." })) ? .thing : name.hasPrefix("bark") ? .bark : .stays
                for t in stride(from: 0, to: number(h + 36), by: 3) {
                    let p = (0..<3).map { k in let at = points + (from + number(indices + (first + t + k) * 4)) * 44; return V3(raw.loadUnaligned(fromByteOffset: at, as: Float.self), raw.loadUnaligned(fromByteOffset: at + 4, as: Float.self), raw.loadUnaligned(fromByteOffset: at + 8, as: Float.self)) }
                    let low = simd_min(p[0], simd_min(p[1], p[2])), high = simd_max(p[0], simd_max(p[1], p[2])); guard simd_length(V2(low.x, low.z)) < 60, high.x - low.x < 12, high.z - low.z < 12 else { continue }
                    for x in Int32(low.x.rounded(.down))...Int32(high.x.rounded(.down)) { for z in Int32(low.z.rounded(.down))...Int32(high.z.rounded(.down)) { cells[[x, z], default: []].append((p[0], p[1], p[2], opens)) } }
                }
            }
        }
        #else
        return nil
        #endif
    }
    /// From inside a thing one sees the backs of its sides, whichever way one looks. Not those that are so near to the eye that they are not drawn
    func holds(_ e: V3) -> Bool { sides(e).count { $0.back && $0.far > ($0.opens == .bark ? 0.7 : $0.opens == .thing ? 0.29 : 0) } >= 4 }
    /// The same of all its sides, drawn or not
    func within(_ e: V3) -> Bool { sides(e).count { $0.back } >= 4 }
    /// How what is at this point opens up: as the side that is nearest to it
    func opens(_ q: V3) -> Way { sides(q).min { $0.far < $1.far }?.opens ?? .stays }
    /// The first side from a point in six directions
    private func sides(_ e: V3) -> [(far: Float, back: Bool, opens: Way)] {
        let x = Int32(e.x.rounded(.down)), z = Int32(e.z.rounded(.down)), reach: Float = 0.7
        let near = (-1...1).flatMap { i in (-1...1).flatMap { j in (cells[[x + Int32(i), z + Int32(j)]] ?? []).filter { min($0.0.y, $0.1.y, $0.2.y) < e.y + reach && max($0.0.y, $0.1.y, $0.2.y) > e.y - reach } } }
        guard near.count > 3 else { return [] }
        return ([[1, 0.03, 0.05], [-1, 0.04, -0.03], [0.05, 1, 0.03], [0.03, -1, 0.04], [0.04, 0.03, 1], [-0.03, 0.05, -1]] as [V3]).compactMap { way in
            var first = reach, back = false, opens = Way.stays
            for (a, b, c, soft) in near {
                let u = b - a, v = c - a, h = simd_cross(way, v), k = simd_dot(u, h); guard abs(k) > 1e-7 else { continue }
                let s = e - a, m = simd_dot(s, h) / k, q = simd_cross(s, u), n = simd_dot(way, q) / k, t = simd_dot(v, q) / k
                if m >= 0, n >= 0, m + n <= 1, t > 0, t < first { first = t; back = simd_dot(simd_cross(u, v), way) > 0; opens = soft }
            }
            return first < reach ? (first, back, opens) : nil
        }
    }
}

/// What the eye does in a walk, and where it is at its worst.
struct Watch {
    nonisolated(unsafe) static var drawn: Insides?
    nonisolated(unsafe) static var houses: [Place.House] = [], slim: [[Float]] = [] // `slim`: pots, posts and trunks, which open up when they stand in the way
    var name: String, view: FollowCamera.View
    var pictures = 0, seconds: Float = 0
    var speeds: [Float] = []                       // towards the cat, m/s
    var away: Float = 0, sweep: [Float] = []       // from the cat; and in any direction beside it
    var jolts: [Float] = []                        // how much that changes from one picture to the next
    var swings: [Float] = []                       // how fast it turns, degrees a second
    var near: Float = 99, close: Float = 0, most: Float = 0, behind: Float = 0 // nearest to the cat; seconds nearer than 0.9 m; furthest from it, and that on the map
    var hidden: Float = 0, longest: Float = 0, now: Float = 0 // seconds in which most of the cat is behind something
    var out: Float = 0, inside = 0, under = 0, swallowed = 0 // seconds with a part of the cat outside the picture; pictures from inside something, from under the floor, from inside what is only drawn
    var before: Float = 0, stood: Float = 0, since: Float = 0 // seconds with somebody solid between, the longest, and now
    var cuts = 0                                   // how often it stood behind the cat anew, in one picture
    var spent = 0.0                                // seconds of the processor
    private var faded: [Float] = []                // how far each person has, as PeopleBodies draws them
    var worst: [(Float, String)] = [], hides: [(Float, String)] = []
    private var last: (rel: V3, far: Float, yaw: Float, speed: V3)?

    init(_ name: String, _ view: FollowCamera.View) { self.name = name; self.view = view }
    private var path: [String] = [], blind: Float = 0
    nonisolated(unsafe) static var paths: [(Float, String)] = [] // walks in which it was hidden longest, for a drawing from above
    mutating func begin() {
        if now > 0.3, let last { hides.append((now, String(format: "HIDDEN %.2f s at the end of ", now) + name + " eye beside the cat by \(last.rel)")) }
        if blind > 0.15 { Watch.paths.append((blind, path.joined(separator: "\n"))) }
        last = nil; now = 0; path = []; blind = 0; since = 0; faded = []
    }

    mutating func see(_ eye: FollowCamera, _ cat: Walker, _ dt: Float, _ life: Life? = nil, finger: Bool = false) {
        let place = cat.place, e = eye.position, middle = cat.position + [0, 0.22, 0], rel = e - cat.position, far = simd_length(e - middle), gaze = atan2(e.x - eye.target.x, e.z - eye.target.z)
        pictures += 1; seconds += dt; near = min(near, far); most = max(most, far); behind = max(behind, simd_length(V2(e.x - cat.position.x, e.z - cat.position.z))); if far < 0.9 { close += dt }
        let here = String(format: "%@ cat %.1f %.1f %.1f yaw %.2f %@ far %.2f eye %.2f %.2f %.2f", name, cat.position.x, cat.position.y, cat.position.z, cat.yaw, "\(cat.state)", far, e.x, e.y, e.z)
        if let was = last, simd_length(rel - was.rel) > 40 * dt { cuts += 1; hides.append((97, "CUT " + here)); last = nil }
        if let last {
            let speed = (rel - last.rel) / dt, closing = (last.far - far) / dt
            speeds.append(max(0, closing)); away = max(away, -closing); sweep.append(simd_length(speed)); jolts.append(simd_length(speed - last.speed)); if !finger { swings.append(abs(turn(from: last.yaw, to: gaze)) / dt * 180 / .pi) }
            if closing > 4 { worst.append((closing, here + String(format: " was %.2f", last.far))) }
            self.last = (rel, far, gaze, speed)
        } else { last = (rel, far, gaze, .zero) }
        let rim = Watch.houses.contains { $0.rim > 0 && e.y > $0.top && e.y < $0.full && Place.inside($0.p, [e.x, e.z]) && Place.nearest($0.p, [e.x, e.z]).distance < 0.2 }
        if far < 0.7, near == far { hides.append((90 - far, "NEAR " + here)); if let i = hides.lastIndex(where: { $0.1.hasPrefix("NEAR") && $0.0 < 90 - far }) { hides.remove(at: i) } }
        if place.blocked(e, eye: true) || rim { inside += 1; if inside < 4 { hides.append((99, "INSIDE " + here)) } }
        if Watch.drawn?.holds(e) == true { swallowed += 1; if swallowed < 4 { hides.append((97, "SWALLOWED " + here)) } }
        if e.y < place.floor([e.x, e.z], below: e.y + 0.25, eye: true) + 0.05 { under += 1; if under < 4 { hides.append((98, "UNDER " + here)) } }
        // the cat's head, its middle and its rump, at the back and at the legs: seen from the eye? A rail or a low crate hides one row of them only
        let nose = V3(-sin(cat.yaw), 0, -cos(cat.yaw)), body = [cat.position + nose * 0.2 + [0, 0.26, 0], middle, cat.position - nose * 0.2 + [0, 0.2, 0]]
        let covered = [0, 0.14].map { low in body.map { $0 - [0, low, 0] }.count { p in
            let d = p - e, l = simd_length(d), n = Int(l / 0.05); guard n > 3 else { return false }
            return (1..<n - 1).contains { let q = e + d * (Float($0) / Float(n)); return place.blocked(q, eye: true) && !opened(q, eye, simd_length(e - cat.position - [0, 0.2, 0])) }
        } }.min()!
        if covered >= 2 { hidden += dt; now += dt; if now > longest { longest = now }; } else { if now > 0.1 { hides.append((now, String(format: "HIDDEN %.2f s until ", now) + here)) }; now = 0 }
        blind = max(blind, now); path.append("\(name.replacingOccurrences(of: " ", with: "_")) \(cat.position.x) \(cat.position.z) \(cat.position.y) \(e.x) \(e.z) \(e.y) \(covered)")
        let ahead = simd_normalize(eye.target - e), right = simd_normalize(simd_cross(ahead, [0, 1, 0])), up = simd_cross(right, ahead), tall = tan(Float(31) * .pi / 180)
        if body.contains(where: { let v = $0 - e, z = simd_dot(v, ahead); return z < 0.05 || abs(simd_dot(v, right)) > z * tall * 0.46 || abs(simd_dot(v, up)) > z * tall }) { out += dt }
        if let life {
            func crosses(_ p: V3, _ r: Float, _ high: Float) -> Bool {
                let a = V2(e.x, e.z), b = V2(middle.x, middle.z), d = b - a, q = V2(p.x, p.z), t = clamp(simd_dot(q - a, d) / max(simd_dot(d, d), 1e-4)), y = e.y + (middle.y - e.y) * t
                return t < 0.94 && simd_length(a + d * t - q) < r && y > p.y && y < p.y + high
            }
            let people = life.people.map(\.figure); if faded.isEmpty { faded = people.map { FollowCamera.hides($0.position, tall: 1.75 * $0.size, from: e, cat: cat.position) } }
            for (i, p) in people.enumerated() { faded[i] += (FollowCamera.hides(p.position, tall: 1.75 * p.size, from: e, cat: cat.position) - faded[i]) * ease(9, dt) }
            let someone = zip(people, faded).contains { $0.isOut && $1 < 0.6 && crosses($0.position, 0.22, 1.75 * $0.size) } || (life.cats.map(\.walker.position) + life.kittens.map(\.walker.position)).contains { crosses($0, 0.14, 0.3) }
            if someone { before += dt; since += dt; if since > stood { stood = since; if since > 0.2 { hides.append((since, String(format: "SOMEONE %.2f s before ", since) + here)) } } } else { since = 0 }
        }
    }
    /// Has a pot, a post or a trunk opened up there? As `opens` in Surfaces.metal; that it is drawn so, only a picture shows
    private func opened(_ q: V3, _ eye: FollowCamera, _ far: Float) -> Bool {
        let trunk = Watch.slim.contains { simd_length(V2($0[0] - q.x, $0[2] - q.z)) < $0[3] + 0.01 && abs(q.y - $0[1]) < 1.5 }, house = Watch.houses.contains { $0.top > q.y && Place.inside($0.p, [q.x, q.z]) }
        let way: Insides.Way = trunk ? .thing : house ? .stays : Watch.drawn?.opens(q) ?? .stays; guard way != .stays else { return false }
        let (wide, near, low): (Float, Float, Float) = way == .bark ? (0.35, 1.2, 100) : (0.24, 0.5, 0.46)
        let v = q - eye.position, ahead = simd_normalize(eye.target - eye.position), right = simd_normalize(simd_cross(ahead, [0, 1, 0])), up = simd_cross(right, ahead), z = max(simd_dot(v, ahead), 0.01)
        let beside = V2(simd_dot(v, right), simd_dot(v, up)) / z * far, l = simd_length(v)
        return smooth(near * 0.583, near, l) * max(max(smooth(far - 0.15, far + 0.05, l), smooth(low * 0.7, low, -beside.y)), smooth(wide, wide * 2, simd_length(beside))) < 0.5
    }
    mutating func add(_ o: Watch) {
        name = "everything"; pictures += o.pictures; seconds += o.seconds; speeds += o.speeds; away = max(away, o.away); sweep += o.sweep; jolts += o.jolts; swings += o.swings; near = min(near, o.near); close += o.close; most = max(most, o.most); behind = max(behind, o.behind)
        hidden += o.hidden; longest = max(longest, o.longest); out += o.out; inside += o.inside; under += o.under; swallowed += o.swallowed; cuts += o.cuts; before += o.before; stood = max(stood, o.stood); spent += o.spent; worst += o.worst; hides += o.hides
    }
    private func top(_ v: [Float], _ part: Double = 0.999) -> Float { v.isEmpty ? 0 : v.sorted()[min(v.count - 1, Int(Double(v.count) * part))] }
    var quick: Float { top(speeds) }
    var jolt: Float { top(jolts) }
    var thrown: Int { speeds.count { $0 > 12 } }
    func say() {
        func share(_ s: Float) -> Float { s / max(seconds, 1e-3) * 100 }
        print(name.padding(toLength: 22, withPad: " ", startingAt: 0), String(format: "%5.0f s | closer: %6.1f m/s at most, 1 in 1000 %5.1f, throws %4d | away %4.1f | beside it 1 in 1000 %5.1f | jolt 1 in 1000 %5.1f most %6.1f | turns %4.0f | nearest %.2f m, furthest %.1f (%.1f on the map), under 0.9 m %4.1f %% | hidden %5.2f %%, longest %.2f s | out %4.2f %% | inside %d under %d swallowed %d cuts %d | someone between %.2f %%, longest %.2f s | %.0f us",
            seconds, speeds.max() ?? 0, quick, thrown, away, top(sweep), jolt, jolts.max() ?? 0, top(swings), near, most, behind, share(close), share(hidden), longest, share(out), inside, under, swallowed, cuts, share(before), stood, spent / Double(max(pictures, 1)) * 1e6))
        if name == "everything" || ProcessInfo.processInfo.environment["TELL"] != nil {
            for w in worst.sorted(by: { $0.0 > $1.0 }).prefix(12) { print(String(format: "   %.1f m/s ", w.0) + w.1) }
            for h in hides.sorted(by: { $0.0 > $1.0 }).prefix(ProcessInfo.processInfo.environment["TELL"].flatMap(Int.init) ?? 12) { print("   " + h.1) }
        }
    }
}
