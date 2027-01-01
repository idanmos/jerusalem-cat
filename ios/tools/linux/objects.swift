import Foundation
import simd

// Every thing in the streets and on the roofs that would carry a cat: up from every side that has room, along it, at rest
// and down again. A player with a thumb and a jump button and no eyes drives the rules of the game, and nothing else.
// Then what is drawn is held against what the rules know: no top that a paw sinks into, no floor in the air, and a cat and a
// kitten that sit there with nothing of them under the surface.
//     play Nahlaot.json objects x          with AT=x,z: only the thing nearest to that place, every step of the cat printed
//                                          with SPOTS=1: where it sits on each, as x,y,z,yaw for a picture
// It cannot prove how it looks and feels on a device, what a person, another cat or a loose thing in the way changes, or that
// a real cat would choose to do it. The drawn place is read on a Mac only.

/// A block of Nahlaot.json, as Place reads it.
struct Shape {
    let p: [V2], top, thick: Float, tilt: V2, carries: Bool, middle, long: V2
    init(_ s: [Float]) {
        (top, thick, tilt, carries) = (s[0], s[1], [s[2], s[3]], s[4] > 0)
        p = stride(from: 5, to: s.count - 1, by: 2).map { [s[$0], s[$0 + 1]] }
        middle = p.reduce(.zero, +) / Float(p.count)
        long = simd_normalize(p.indices.map { [p] in p[($0 + 1) % p.count] - p[$0] }.max { simd_length($0) < simd_length($1) }!)
    }
    func height(_ q: V2) -> Float { top + simd_dot(tilt, q - middle) }
    func far(_ q: V2) -> Float { Place.inside(p, q) ? -Place.nearest(p, q).distance : Place.nearest(p, q).distance }
    var size: V2 { p.reduce(p[0], simd_max) - p.reduce(p[0], simd_min) }
    var plan: Float { abs(p.indices.reduce(Float(0)) { sum, i in let a = p[i], b = p[(i + 1) % p.count]; return sum + a.x * b.y - a.y * b.x }) / 2 }
    static func read(_ file: String) throws -> [Shape] {
        struct Map: Decodable { let blocks: [[Float]]? }
        return (try JSONDecoder().decode(Map.self, from: Data(contentsOf: URL(fileURLWithPath: file))).blocks ?? []).map(Shape.init)
    }
}

/// What is drawn near the player, without leaves and grass: the heights over a point.
struct Drawn {
    private var net = [[Int32]](repeating: [], count: 240 * 240), points: [V3] = []
    private func cell(_ x: Float, _ z: Float) -> Int { max(0, min(239, Int(x * 2 + 120))) * 240 + max(0, min(239, Int(z * 2 + 120))) }
    init?(beside file: String) {
        #if os(macOS)
        let place = URL(fileURLWithPath: file).deletingLastPathComponent().appendingPathComponent("Places/roaming.mesh")
        guard let packed = try? Data(contentsOf: place), let data = try? (packed as NSData).decompressed(using: .zlib) as Data else { return nil }
        data.withUnsafeBytes { raw in
            func u32(_ i: Int) -> Int { Int(raw.loadUnaligned(fromByteOffset: i, as: UInt32.self)) }
            let count = u32(4), first = 8 + count * 64, indices = first + (0..<count).reduce(0) { $0 + u32(36 + $1 * 64) } * 44
            func point(_ i: Int) -> V3 { let b = first + i * 44; return [raw.loadUnaligned(fromByteOffset: b, as: Float.self), raw.loadUnaligned(fromByteOffset: b + 4, as: Float.self), raw.loadUnaligned(fromByteOffset: b + 8, as: Float.self)] }
            for k in 0..<count {
                let h = 8 + k * 64, name = String(decoding: raw[h..<h + 24].prefix { $0 != 0 }, as: UTF8.self)
                guard name.contains(".near."), !["leaf", "grass", "feather", "water"].contains(where: { name.hasPrefix($0) }) else { continue }
                let p0 = u32(h + 24), i0 = u32(h + 32), n = u32(h + 36)
                for t in stride(from: i0, to: i0 + n, by: 3) {
                    let a = point(p0 + u32(indices + t * 4)), b = point(p0 + u32(indices + t * 4 + 4)), c = point(p0 + u32(indices + t * 4 + 8)), up = simd_cross(b - a, c - a)
                    guard abs(up.y) > 0.05 * simd_length(up), simd_length(V2(a.x, a.z)) < 60 else { continue } // what stands upright has no height
                    let low = simd_min(a, simd_min(b, c)), high = simd_max(a, simd_max(b, c)), from = cell(low.x, low.z), to = cell(high.x, high.z)
                    for x in from / 240...to / 240 { for z in from % 240...to % 240 { net[x * 240 + z].append(Int32(points.count)) } }
                    points += [a, b, c]
                }
            }
        }
        #else
        return nil
        #endif
    }
    /// The highest drawn thing over a point that is not above `top`.
    func height(_ p: V2, below top: Float) -> Float {
        var best = -Float.infinity
        for i in net[cell(p.x, p.y)] {
            let a = points[Int(i)], b = points[Int(i) + 1], c = points[Int(i) + 2]
            let d = (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z), u = ((b.z - c.z) * (p.x - c.x) + (c.x - b.x) * (p.y - c.z)) / d, v = ((c.z - a.z) * (p.x - c.x) + (a.x - c.x) * (p.y - c.z)) / d
            if u >= 0, v >= 0, u + v <= 1 { let y = u * a.y + v * b.y + (1 - u - v) * c.y; if y > best, y <= top { best = y } }
        }
        return best
    }
}

/// The skin of the cat, as it is drawn: every fourth point, with the part of the body it belongs to.
struct Skin {
    private var points: [(at: V3, bones: SIMD4<UInt8>, share: SIMD4<Float>, part: String)] = []
    static let parts = ["front paw": [7, 10], "leg": [5, 6, 8, 9, 11, 12, 13, 15, 16, 17], "hind paw": [14, 18], "rump": [0], "belly": [1, 2, 3], "head": [4, 25, 26], "tail": Array(19...24)]
    init?(beside file: String) {
        guard let raw = try? [UInt8](Data(contentsOf: URL(fileURLWithPath: file).deletingLastPathComponent().appendingPathComponent("cat.body"))) else { return nil }
        func u32(_ i: Int) -> Int { Int(raw[i]) | Int(raw[i + 1]) << 8 | Int(raw[i + 2]) << 16 | Int(raw[i + 3]) << 24 }
        func short(_ i: Int) -> Float { Float(Int16(bitPattern: UInt16(raw[i]) | UInt16(raw[i + 1]) << 8)) / 6000 }
        for i in stride(from: 0, to: u32(8), by: 4) {
            let b = 8 + u32(4) * 8 + i * 32, bones = SIMD4(raw[b + 20], raw[b + 21], raw[b + 22], raw[b + 23]), share = SIMD4<Float>(Float(raw[b + 24]), Float(raw[b + 25]), Float(raw[b + 26]), Float(raw[b + 27]))
            let most = Int(bones[(0..<4).max { share[$0] < share[$1] }!])
            points.append(([short(b), short(b + 2), short(b + 4)], bones, share / max(share.sum(), 1), Skin.parts.first { $0.value.contains(most) }?.key ?? ""))
        }
    }
    func each(_ pose: CatPose, _ body: (V3, String) -> Void) {
        for p in points where p.part != "" {
            var q = V3.zero; for k in 0..<4 where p.share[k] > 0 { q += pose.skin[Int(p.bones[k])].point(p.at) * p.share[k] }
            body(pose.body.point(q), p.part)
        }
    }
}

/// Drives one cat, and writes down what a player would see as a fault.
struct Driver {
    static var trace = false
    var cat: Walker, snaps = 0, worst: (how: String, share: Float) = ("", 0), nose: (deep: Float, at: V3) = (0, .zero), spinning: Float = 0
    private var wait: Float = 0, still: Float = 0, sincePress: Float = 9
    let hz: Float, held: Float
    init(_ cat: Walker, hz: Float = 60, held: Float = 0.15) { self.cat = cat; self.hz = hz; self.held = held }
    var at: V2 { [cat.position.x, cat.position.z] }
    /// How deep a nose is inside something. Over what is no higher than a stair the head is carried: as it is drawn it is 22 to 29 cm up at a walk.
    static func nose(_ cat: Walker) -> Float {
        let p = cat.position + V3(-sin(cat.yaw), 0, -cos(cat.yaw)) * 0.29
        return cat.place.blocked(p + [0, Walker.step + 0.01, 0]) ? cat.place.depth(p + [0, 0.16, 0]) : 0
    }

    mutating func step(_ way: V2, press: Bool = false) {
        let was = cat.position, before = cat.speed, yaw = cat.yaw, hopping = cat.mounting
        sincePress = press ? 0 : sincePress + 1 / hz
        cat.move(1 / hz, wish: way, press: press, held: sincePress < held, playerStick: way)
        let d = cat.position - was, flat = simd_length(V2(d.x, d.z)); wait -= 1 / hz
        still = flat * hz < 0.15 ? still + 1 / hz : 0
        if cat.state == .ground, cat.speed > 0.8, flat * hz < cat.speed * 0.1 { spinning += 1 / hz } // legs that run on the spot
        if Driver.trace { print(press ? "PRESS" : "", cat.state, cat.mounting ? "hop" : "", cat.position, "speed", cat.speed, "yaw", cat.yaw, cat.events) }
        if hopping || cat.mounting { return }
        let aside = flat - max(cat.speed, before) / hz, up = d.y - max(cat.velocity.y, 0) / hz
        for (how, much, most) in [("aside", aside, Float(0.08)), ("up", up, 0.12), ("round", abs(turn(from: yaw, to: cat.yaw)), 0.3)] where much > most * 60 / hz { snaps += 1; if much / most > worst.share { worst = ("\(how) \(much) at \(cat.position)", much / most) } }
        if cat.state == .ground { let deep = Driver.nose(cat); if deep > nose.deep { nose = (deep, cat.position) } }
    }
    /// Walks towards a place, and jumps when it is stopped or close and has to go higher, or whenever it is stopped.
    mutating func go(_ goal: V2, over top: Float?, thumb: Float = 1, for long: Float, until there: (Walker) -> Bool) -> Bool {
        var t: Float = 0
        while t < long {
            if there(cat) { return true }
            let d = goal - at, l = simd_length(d), press = cat.state == .ground && wait <= 0 && (still > (top == nil ? 0.25 : 0.6) || top.map { $0 - cat.position.y > 0.14 && (still > 0.1 || l < 0.6) } ?? false)
            if press { wait = 0.6 }
            step(d / max(l, 0.01) * thumb, press: press); t += 1 / hz
        }
        return there(cat)
    }
}

func objects(_ place: Place, _ file: String) throws -> Bool {
    let shapes = try Shape.read(file), tops = shapes.filter { $0.carries && simd_length($0.middle) < Place.reach - 1.5 }
    guard !tops.isEmpty else { print("no blocks in", file); return false }
    var fails: [String] = []
    // tops that touch, no more than a stair apart, are one thing: a sill, the recess behind it and the box of flowers on it
    var kin = Array(tops.indices)
    func root(_ i: Int) -> Int { kin[i] == i ? i : root(kin[i]) }
    func touch(_ a: Shape, _ b: Shape) -> Bool { (a.p + [a.middle]).contains { b.far($0) < 0.12 && abs(a.height($0) - b.height($0)) < Walker.step } }
    for i in tops.indices { for j in 0..<i where simd_length(tops[i].middle - tops[j].middle) < 4 && (touch(tops[i], tops[j]) || touch(tops[j], tops[i])) { kin[root(i)] = root(j) } }
    var things = Dictionary(grouping: tops.indices, by: root).values.map { $0.map { tops[$0] }.sorted { $0.plan > $1.plan } }.sorted { ($0[0].middle.x, $0[0].middle.y) < ($1[0].middle.x, $1[0].middle.y) }
    if let at = ProcessInfo.processInfo.environment["AT"]?.split(separator: ",").compactMap({ Float($0) }), at.count == 2 {
        let near = things.min { a, b in a.map { $0.far([at[0], at[1]]) }.min()! < b.map { $0.far([at[0], at[1]]) }.min()! }!
        things = [near]; Driver.trace = true; for s in near { print("top", s.top, "thick", s.thick, "tilt", s.tilt, s.p) }
    }

    // ---- a top is a body, or lies on one: nobody stands inside a pot, or comes up through a seat. Lower than a stair one steps onto it, higher than a leap nobody gets to it from below. A recess is open from 15 cm beneath its floor
    let bare = shapes.filter { s in
        let m = s.middle, y = s.top - 0.06, up = s.top - place.floor(m, below: y)
        return s.thick == 0 && up > Walker.step && up < Walker.leap && !place.solid([m.x, y - 0.1, m.y]) && !shapes.contains { $0.thick > 0 && $0.far(m) < 0 && $0.height(m) > s.top - 0.08 && $0.height(m) - $0.thick < y }
    }
    print("\(shapes.filter { $0.thick == 0 }.count) of \(shapes.count) tops have no thickness of their own, \(bare.count) of them lie on nothing")
    for s in bare { fails.append(String(format: "a top that lies on nothing: %.2f, %.2f top %.2f", s.middle.x, s.middle.y, s.top)) }

    // ---- driven
    var reached = 0, high = 0, shut = 0, lawns = 0, tries = 0, up = 0, leaving = 0, left = 0, walks = 0, walked = 0, snaps = 0, worst: (how: String, share: Float) = ("", 0), nose: (deep: Float, at: V3) = (0, .zero), noses = 0, spinning: Float = 0, rests: [(String, Walker)] = [], tries_: [(Walker, V2)] = []
    for thing in things {
        func under(_ q: V2) -> Shape? { thing.filter { $0.far(q) < 0.02 }.max { $0.height(q) < $1.height(q) } }
        func on(_ c: Walker) -> Bool { c.state == .ground && !c.mounting && thing.contains { $0.far([c.position.x, c.position.z]) < 0.02 && abs($0.height([c.position.x, c.position.z]) - c.position.y) < 0.05 } }
        func count(_ d: Driver) { snaps += d.snaps; if d.worst.share > worst.share { worst = d.worst }; if d.nose.deep > nose.deep { nose = d.nose }; noses += d.nose.deep > 0.06 ? 1 : 0; spinning = max(spinning, d.spinning); if d.nose.deep > 0.06 { print("nose", d.nose) }; if d.snaps > 0 { print("snaps", d.snaps, d.worst.how) } }
        let main = thing[0], name = String(format: "%.1f, %.1f (%.2f x %.2f, ", main.middle.x, main.middle.y, main.size.x, main.size.y)
        var low: Float = 99, starts: [(out: V2, cat: Walker, goal: V2, top: Float)] = [], ups: [(out: V2, from: V2)] = []
        for s in thing { for i in s.p.indices {
            let a = s.p[i], b = s.p[(i + 1) % s.p.count], l = simd_length(b - a); guard l > 0.12 else { continue }
            var out = V2(b.y - a.y, a.x - b.x) / l; if simd_dot(out, a - s.middle) < 0 { out = -out }
            for t: Float in l > 0.7 ? [0.2, 0.5, 0.8] : [0.5] {
                let edge = a + (b - a) * t; if thing.contains(where: { $0.far(edge + out * 0.08) < 0 }) { continue }
                for far: Float in [0.55, 0.9] { // where a cat would stand before it: on the street, on a roof, on something lower
                    let q = edge + out * far; if thing.contains(where: { $0.far(q) < 0.1 }) { continue }
                    let c = Walker(place: place, on: [q.x, s.height(edge) - 0.6, q.y], yaw: atan2(out.x, out.y)); var p = c.position
                    place.push(&p, radius: Walker.radius, step: Walker.step)
                    let goal = edge * 0.7 + s.middle * 0.3, top = under(goal)?.height(goal) ?? s.height(goal)
                    guard simd_length(p - c.position) < 0.02, place.lid(q, over: p.y) > p.y + 0.3, place.carries(q, at: p.y), top - p.y > 0.03, Driver.nose(c) < 0.02 else { continue }
                    low = min(low, top - p.y); if top - p.y < Walker.leap { starts.append((out, c, goal, top)) }; break
                }
            }
        } }
        if low < 0.05, min(main.size.x, main.size.y) > 1 { lawns += 1; continue } // no step up at all: ground
        if starts.isEmpty { if low < 99 { high += 1 } else { shut += 1 }; continue }
        var rest: Walker?
        for s in starts {
            if Driver.trace { print("from", s.cat.position, "to", s.goal, s.top) }
            var d = Driver(s.cat); tries += 1; tries_ += [(s.cat, -s.out), (s.cat, s.out)]
            guard d.go(s.goal, over: s.top, for: 5, until: on) else { count(d); continue }
            up += 1
            if rest == nil { for _ in 0..<150 { d.step(.zero) }; if on(d.cat) { rest = d.cat } }
            count(d); ups.append((s.out, [s.cat.position.x, s.cat.position.z]))
        }
        let about = name + String(format: "%.2f m up)", low)
        guard !ups.isEmpty else { fails.append("not reached from \(starts.count) places beside it: \(about)"); continue }
        guard let rest else { fails.append("reached, but no rest there: \(about)"); continue }
        reached += 1; rests.append((about, rest))
        if ProcessInfo.processInfo.environment["SPOTS"] != nil { print(String(format: "spot %.3f,%.3f,%.3f,%.2f  ", rest.position.x, rest.position.y, rest.position.z, rest.yaw) + about) }
        // along it, to one end and to the other: it stays on
        let at = V2(rest.position.x, rest.position.z), room = thing.first { $0.far(at) < 0.02 } ?? main
        for way in [room.long, -room.long] {
            let far = stride(from: Float(0), through: 6, by: 0.05).prefix { under(at + way * ($0 + 0.2)) != nil }.last ?? 0
            guard far > 0.15 else { continue }
            walks += 1; var d = Driver(rest), off = false
            for _ in 0..<240 where !off { let to = at + way * far - d.at; if simd_dot(to, way) < 0.03 { break }; d.step(simd_normalize(to) * 0.6); off = d.cat.position.y < rest.position.y - 0.3 && !on(d.cat) }
            count(d); if off { fails.append("falls off as it walks along: \(about)") } else { walked += 1 }
        }
        for (out, from) in ups { // and down on every side, to where it came from
            leaving += 1; var d = Driver(rest)
            let gone = d.go(from, over: nil, for: 5) { c in thing.allSatisfy { $0.far([c.position.x, c.position.z]) > 0.1 } }
            count(d); if gone { left += 1 } else { fails.append("cannot leave towards \(out): \(about)") }
        }
    }
    print("\(things.count) things carry a cat: up on \(reached) of the \(things.count - high - shut - lawns) that it can get at. \(lawns) are lawns, no higher than 5 cm. \(high) are more than \(Walker.leap) m over all that is beside them, \(shut) have no room beside them")
    print("from \(up) of \(tries) places beside them, along \(walked) of \(walks), down again on \(left) of \(leaving) sides. \(snaps) snaps\(snaps > 0 ? ", the worst " + worst.how : ""), the nose at most \(nose.deep) m inside something, at \(nose.at), over 6 cm on \(noses) ways, at most \(spinning) s of running on the spot")

    // ---- beneath: what stands high enough over the ground or a roof, from one side to the other, without a jump
    var gaps = 0, through = 0, shutters: [String] = []
    for s in shapes where s.thick > 0 && min(s.size.x, s.size.y) > 0.25 && simd_length(s.middle) < Place.reach - 1.5 {
        let under = s.top - s.thick, base = place.walkingFloor(s.middle, below: under - 0.02); guard under - base > Place.tall, under - base < 0.8 else { continue }
        for way in [s.long, V2(-s.long.y, s.long.x)] {
            let half = s.p.map { abs(simd_dot($0 - s.middle, way)) }.max()!, ends = [s.middle - way * (half + 0.45), s.middle + way * (half + 0.45)].map { Walker(place: place, on: [$0.x, base + 0.1, $0.y], yaw: atan2(-way.x, -way.y)) }
            guard ends.allSatisfy({ var p = $0.position; place.push(&p, radius: Walker.radius, step: Walker.step); return simd_length(p - $0.position) < 0.02 && abs(p.y - base) < 0.2 }) else { continue }
            gaps += 1; var d = Driver(ends[0]); let to = ends[1].position
            for _ in 0..<240 where simd_dot(V2(to.x, to.z) - d.at, way) > 0.05 { d.step(simd_normalize(V2(to.x, to.z) + way * 0.3 - d.at) * 0.7) }
            snaps += d.snaps; if d.nose.deep > nose.deep { nose = d.nose }
            if simd_dot(V2(to.x, to.z) - d.at, way) < 0.06, abs(d.cat.position.y - base) < 0.2 { through += 1 } else { shutters.append(String(format: "%.1f, %.1f (%.2f m of air)", s.middle.x, s.middle.y, under - base)) }
        }
    }
    print("beneath \(through) of \(gaps) ways under something. Its legs or its sides are in the way: \(shutters.joined(separator: "; "))")

    // ---- a full water tank in the street: solid from every side, and a top to stand on
    let life = try Life(Data(contentsOf: URL(fileURLWithPath: file).deletingLastPathComponent().appendingPathComponent("Life.json")), place: place)
    place.setSupports(life.loose.things)
    for tank in life.loose.things where tank.kind.fixed {
        var stops = 0, tops = 0, sides = 0
        for k in 0..<8 {
            let a = Float(k) * .pi / 4, out = V2(sin(a), cos(a)), from = V2(tank.at.x, tank.at.z) + out * 1.3; guard place.open(from, wide: 0.15) else { continue }
            sides += 1; var d = Driver(Walker(place: place, at: from, yaw: a)), near: Float = 9
            for _ in 0..<150 { d.step(-out * 0.5); if !d.cat.mounting, d.cat.position.y < tank.at.y + 0.6 { near = min(near, simd_length(d.at - V2(tank.at.x, tank.at.z))) } }
            if near > tank.reach + 0.1 { stops += 1 }
            d = Driver(Walker(place: place, at: from, yaw: a)); if d.go([tank.at.x, tank.at.z], over: tank.at.y + tank.kind.height, for: 4, until: { $0.state == .ground && !$0.mounting && $0.position.y > tank.at.y + 0.8 }) { tops += 1 }
            snaps += d.snaps
        }
        print("the water tank is solid on \(stops) of \(sides) sides, and it gets onto it from \(tops)"); if stops < sides || tops < sides { fails.append("the water tank") }
    }
    place.setSupports([])

    // ---- the jump button glows when a jump would land on something: held against the real cat, at three paces and with three presses
    var asked = 0, yes = 0, wrong = [Int](repeating: 0, count: 9), spent = 0.0
    for (cat, way) in tries_ {
        let from = Date(), says = cat.reaches(way); spent -= from.timeIntervalSinceNow; asked += 1; yes += says ? 1 : 0
        for (i, hz) in [Float(30), 60, 120].enumerated() { for (j, held) in [Float(0.02), 0.15, 4].enumerated() {
            var d = Driver(cat, hz: hz, held: held), low = cat.position.y, left = false, does = false
            for n in 0..<Int(4 * hz) {
                d.step(way, press: n == 0)
                if d.cat.state == .climb { does = true; break }
                let under = d.cat.floor(d.at, below: d.cat.position.y + 0.1), y = d.cat.position.y; low = min(low, under)
                if d.cat.state == .air { left = true } else if left { does = place.carries(d.at, at: y) && y > place.ground(d.at) + 0.14 && (y > cat.position.y + 0.14 || low < min(y, cat.position.y) - Walker.step); break } else if Float(n) > 0.3 * hz { break }
            }
            if does != says { wrong[i * 3 + j] += 1 }
        } }
    }
    print("the glow of the jump button: asked \(asked) times, yes \(yes), \(String(format: "%.2f", spent / Double(max(asked, 1)) * 1000)) ms each. The real jump differs at 30, 60 and 120 Hz with a tap, a press and held: \(wrong)")
    if wrong[4] > 0 { fails.append("the glow of the jump button says something else than the jump does, \(wrong[4]) times") }

    // ---- what carries nobody: a pot, a gas bottle, a post. It slips off, gently: put down on it, whichever way it faces with its whole
    // body in the air, and when it came there by itself, at a run or with a jump from every side that is free, and the thumb lets go
    var pots = 0, stays = 0, runs = 0, sticks = 0, grooves = 0, astride = 0
    for s in shapes where !s.carries && s.tilt == .zero && s.plan > 0.01 && simd_length(s.middle) < Place.reach - 1.5 {
        guard abs(place.walkingFloor(s.middle, below: s.top + 0.02) - s.top) < 0.02, !place.carries(s.middle, at: s.top) else { continue }
        func off(_ d: inout Driver) -> Bool {
            for _ in 0..<150 { d.step(.zero) }; if d.snaps > 0 { return false }; if place.carries(d.at, at: d.cat.position.y) { return true }
            let y = d.cat.position.y, way = V2(-sin(d.cat.yaw), -cos(d.cat.yaw)) // its front and its hind paws on what carries, a rail or a low pot between them
            if [way, -way].allSatisfy({ end in [Float(0.12), 0.2].contains { let p = d.at + end * $0, floor = place.walkingFloor(p, below: y + 0.1); return floor > y - 0.1 && place.carries(p, at: floor) } }) { astride += 1; return true }
            guard place.slip(d.at, at: y, facing: way) == nil else { return false }; grooves += 1; return true
        }
        func say(_ d: Driver) -> String { String(format: "%@: %.2f, %.2f top %.2f, %.2f x %.2f, now at %.2f, %.2f, %.2f", d.snaps > 0 ? "snaps off, " + d.worst.how : "does not slip off", s.middle.x, s.middle.y, s.top, s.size.x, s.size.y, d.at.x, d.at.y, d.cat.position.y) }
        func room(_ yaw: Float) -> Bool { [Float(-0.2), 0, 0.21].allSatisfy { var p = V3(s.middle.x - sin(yaw) * $0, s.top, s.middle.y - cos(yaw) * $0); let was = p; place.push(&p, radius: 0.09, step: Walker.step, cat: true); return simd_length(p - was) < 0.02 } }
        if let yaw = (0..<16).map({ 1 + Float($0) * .pi / 8 }).first(where: room) { pots += 1; var d = Driver(Walker(place: place, on: [s.middle.x, s.top, s.middle.y], yaw: yaw)); if !off(&d) { stays += 1; fails.append(say(d)) } }
        for k in 0..<8 {
            let a = Float(k) * .pi / 4, out = V2(sin(a), cos(a)), far = s.p.map { simd_dot($0 - s.middle, out) }.max()! + 0.7, q = s.middle + out * far, c = Walker(place: place, on: [q.x, s.top - 0.3, q.y], yaw: a); var p = c.position
            place.push(&p, radius: Walker.radius, step: Walker.step); guard simd_length(p - c.position) < 0.02, s.top - p.y < Walker.leap else { continue }
            runs += 1; var d = Driver(c); _ = d.go(s.middle, over: s.top, for: 1.5) { s.far([$0.position.x, $0.position.z]) < 0 && abs($0.position.y - s.top) < 0.03 }
            if !off(&d) { sticks += 1; if sticks < 20 { fails.append("came from \(k * 45) degrees, " + say(d)) } }
        }
    }
    print("put down on \(pots) that carry nobody, it slips off \(pots - stays). It runs or jumps at them from \(runs) places and lets go: \(sticks) times it stays there, \(grooves) times it stands in a groove between two things, \(astride) times astride a rail or a low pot")
    if snaps > 0 { fails.append("\(snaps) snaps") }; if spinning > 0.5 { fails.append("it runs on the spot for \(spinning) s") }; if nose.deep > 0.06 { fails.append("its nose is \(nose.deep) m inside something, at \(nose.at)") }

    // ---- drawn
    guard let drawn = Drawn(beside: file) else { print("the drawn place is not beside the file: heights not compared"); return fails.isEmpty }
    // over the whole place, every 10 cm: where a paw would sink into something drawn, and where the floor hangs in the air
    var known: Float = 0, sinks: [SIMD2<Int32>: (area: Float, deep: Float, at: V3)] = [:], hangs = sinks
    let tile: Float = 0.1
    for x in stride(from: -Place.reach, through: Place.reach, by: tile) { for z in stride(from: -Place.reach, through: Place.reach, by: tile) where simd_length(V2(x, z)) < Place.reach - 1 {
        let q = V2(x, z), street = place.ground(q); var y = place.floor(q, below: 99)
        var above = Float.infinity
        while y > street + 0.02 { // every floor over this point, from the highest down
            defer { above = y; let next = place.floor(q, below: y - 0.05); y = next < y - 0.01 ? next : street } // tiles are found from under them too
            var free = V3(x, y, z); place.push(&free, radius: 0.03, step: Walker.step, cat: true)
            guard above - y > Place.tall, simd_length(V2(free.x - x, free.z - z)) < 0.01, place.lid(q, over: y) > y + Place.tall, place.carries(q, at: y) else { continue }
            known += tile * tile
            let over = drawn.height(q, below: y + Walker.step) - y, key = SIMD2(Int32((x / 1.5).rounded()), Int32((z / 1.5).rounded()))
            if over > 0.02 { let s = sinks[key] ?? (0, 0, .zero); sinks[key] = (s.area + tile * tile, max(s.deep, over), over > s.deep ? [x, y, z] : s.at) }
            if over < -0.02 { let s = hangs[key] ?? (0, 0, .zero); hangs[key] = (s.area + tile * tile, max(s.deep, min(-over, 9)), -over > s.deep ? [x, y, z] : s.at) }
        }
    } }
    func list(_ what: String, _ all: [SIMD2<Int32>: (area: Float, deep: Float, at: V3)]) {
        print(what + String(format: ": %.2f m2 of %.0f m2 to stand on above the street. The worst:", all.values.reduce(0) { $0 + $1.area }, known))
        for s in all.values.sorted(by: { $0.area > $1.area }).prefix(10) { print(String(format: "    %.2f m2, up to %.1f cm, at %.1f, %.1f, %.2f m high", s.area, s.deep * 100, s.at.x, s.at.z, s.at.y)) }
    }
    list("drawn more than 2 cm over the floor of the rules", sinks); list("drawn more than 2 cm under it", hangs)

    // ---- at rest: the drawn cat and the drawn kitten, against the drawn thing
    guard let skin = Skin(beside: file) else { print("no cat.body beside the file: the sitting cat not checked"); return fails.isEmpty }
    for kitten in [false, true] {
        var deep: [String: Float] = [:], air = 0, sunk: [(Float, String)] = []
        /// How far a point is inside what is drawn: down from its top or in from its side, whichever is less.
        func inside(_ p: V3, _ top: Float) -> Float {
            let down = drawn.height([p.x, p.z], below: top) - p.y; guard down > 0.01, down < 0.3 else { return down < 0.3 ? down : 0 }
            return [Float(0.01), 0.02, 0.03, 0.05].first { r in (0..<8).contains { drawn.height(V2(p.x, p.z) + V2(sin(Float($0) * .pi / 4), cos(Float($0) * .pi / 4)) * r, below: top) < p.y + 0.005 } }.map { min($0, down) } ?? down
        }
        for (name, rest) in rests {
            var cat = rest, pose = CatPose(kitten: kitten), lowest: [String: (y: Float, gap: Float)] = [:], most: (Float, String) = (0, "")
            for _ in 0..<420 { cat.move(1 / 60, wish: .zero, press: false, held: false, playerStick: .zero); pose.update(1 / 60, cat) }
            skin.each(pose) { p, part in
                let over = inside(p, cat.position.y + 0.12)
                if over > most.0 { most = (over, part) }
                deep[part] = max(deep[part] ?? 0, over)
                if part.hasSuffix("paw") { let side = part + (simd_dot(V2(p.x - cat.position.x, p.z - cat.position.z), V2(cos(cat.yaw), -sin(cat.yaw))) > 0 ? " right" : " left"); if p.y < lowest[side]?.y ?? 99 { lowest[side] = (p.y, -over) } }
            }
            if most.0 > 0.02 { sunk.append((most.0, "\(most.1) \(String(format: "%.1f", most.0 * 100)) cm at \(name)")) }
            if lowest.values.contains(where: { $0.gap > 0.03 }) { air += 1 }
        }
        print("\(kitten ? "a kitten" : "the cat") sits on \(rests.count): more than 2 cm of it under what is drawn on \(sunk.count), a paw more than 3 cm in the air on \(air). The deepest, in cm:", deep.sorted { $0.value > $1.value }.map { "\($0.key) \(($0.value * 1000).rounded() / 10)" }.joined(separator: ", "))
        for s in sunk.sorted(by: { $0.0 > $1.0 }).prefix(10) { print("    \(s.1)") }
    }
    print(fails.isEmpty ? "nothing fails" : "\(fails.count) fail:"); for f in fails { print("   ", f) }
    return fails.isEmpty
}
