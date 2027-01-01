import Foundation
import simd

/// The floors that hang on the houses (tools/balconies.py), and before them four of plain blocks that nobody draws, from a shelf to a floor of 1.4 m, so that the rule is asked even where no balcony is.
/// A cat that climbs beneath one goes round it or stays on the ground, is never inside of it, and every press there is answered. Put down on one it rests, walks to both ends, jumps off over the rail,
/// and gets up to the roof from it, if no roof of its own is over it. And there is a way onto it: up a stair, from something beside it, out of the climb next to it, or off the roof.
/// It cannot prove how a balcony looks, nor that a player finds the way up.
func balconies(_ place: Place, _ file: String) throws -> Bool {
    struct Map: Decodable { let houses: [Place.House] }
    let data = try Data(contentsOf: URL(fileURLWithPath: file)), houses = try JSONDecoder().decode(Map.self, from: data).houses, drawn = try Shape.read(file)
    var fails: [String] = [], ways: [String: Int] = [:]
    func narrow(_ s: Shape) -> Float { let n = V2(-s.long.y, s.long.x), d = s.p.map { simd_dot($0, n) }; return d.max()! - d.min()! }
    func flat(_ c: Walker) -> V2 { [c.position.x, c.position.z] }

    func ask(_ place: Place, _ s: Shape, _ tops: [Shape]) {
        let name = String(format: "%.1f, %.1f, %.2f m up", s.middle.x, s.middle.y, s.top - place.ground(s.middle)), failed = fails.count
        let house = houses.filter { $0.full > s.top + 1 }.min { Place.nearest($0.p, s.middle).distance < Place.nearest($1.p, s.middle).distance }!, near = Place.nearest(house.p, s.middle), out = (s.middle - near.point) / near.distance, along = V2(-out.y, out.x), half = s.p.map { abs(simd_dot($0 - s.middle, along)) }.max()!
        func on(_ c: Walker) -> Bool { c.state == .ground && !c.mounting && abs(c.position.y - s.top) < 0.05 && s.far(flat(c)) < 0.02 }
        func fail(_ what: String) { fails.append("\(what): \(name)") }
        // from beneath, at nine places along the wall, the outer ones a little past its ends
        var deep: Float = 0, high: Float = 0, climbs = 0, dead = 0
        for k in -4...4 {
            let from = near.point + along * (half * Float(k) / 3.6) + out * 0.7; guard place.open(from, wide: 0.15) else { continue }
            var cat = Walker(place: place, at: from, yaw: atan2(out.x, out.y)), pressed = 0, waits = -1
            for _ in 0..<60 * 8 {
                let press = cat.wall != nil && cat.state == .ground && pressed < 3; if press { pressed += 1; waits = 0 }
                cat.move(1 / 60, wish: -out, press: press, held: true, playerStick: -out); if waits >= 0 { waits += 1 }
                if cat.state != .ground { waits = -1 } else if waits == 8 { dead += 1 } // an answer within an eighth of a second
                if cat.state == .climb, abs(cat.position.y + 0.13 - s.top) < 1.5 { deep = max(deep, place.depth(cat.position + [0, 0.13, 0])) }
                if cat.position.y > s.top + 0.5 { climbs += 1; break }
            }
            if cat.position.y <= s.top + 0.5 { high = max(high, cat.position.y - place.ground(from)) }
        }
        if deep > 0.05 { fail("a climber is \(deep) m inside of something") }; if dead > 0 { fail("\(dead) presses under it are not answered") }
        // at rest on it, to both ends, off over the rail, and up the wall behind it
        var d = Driver(Walker(place: place, on: [s.middle.x, s.top, s.middle.y], yaw: atan2(-along.x, -along.y))); for _ in 0..<150 { d.step(.zero) }
        guard on(d.cat) else { fail("no rest on it, now at \(d.cat.position)"); return }
        let rest = d.cat; var ends: [Float] = [], left = 0, found: [String] = []
        for way in [along, -along] { d = Driver(rest); for _ in 0..<240 { d.step(way * 0.6) }; ends.append(simd_dot(d.at - s.middle, way)) }
        for share: Float in [-0.6, 0, 0.6] {
            Driver.trace = ProcessInfo.processInfo.environment["AT"].map { a in let q = a.split(separator: ",").compactMap { Float($0) }; return simd_length(s.middle - V2(q[0], q[1])) < 1 } ?? false; if Driver.trace { print("---- share", share) }; defer { Driver.trace = false }
            let goal = s.middle + along * half * share; d = Driver(rest); _ = d.go(goal, over: nil, for: 3) { simd_length(flat($0) - goal) < 0.15 }
            if d.go(near.point + along * half * share + out * 3, over: nil, for: 5, until: { s.far(flat($0)) > 0.3 }) { left += 1 }; if d.snaps > 0 { fail("\(d.snaps) snaps, \(d.worst.how)") }
        }
        if left < 3 { fail("does not get off over the rail, \(left) of 3") }
        let covered = place.lid(s.middle, over: s.top + 0.5) < house.top
        d = Driver(rest); if !covered, !d.go(s.middle - out * 3, over: nil, for: 8, until: { $0.position.y > house.top - 0.1 && $0.state == .ground }) { fail("does not get up to the roof from it, now at \(d.cat.position)") }
        // ways onto it. On foot, if steps lead down from it
        var steps = [s]; while let next = tops.first(where: { t in let a = steps.last!; return t.top < a.top - 0.05 && t.top > a.top - 0.26 && simd_length(t.middle - a.middle) < 4 && (t.p + [t.middle]).contains { a.far($0) < 0.12 } }) { steps.append(next) }
        if steps.count > 4, let foot = steps.last, foot.top - place.ground(foot.middle) < 0.4 {
            let goals = steps.dropLast().reversed().map(\.middle)
            for k in 0..<12 where !found.contains("the stair") {
                let a = Float(k) * .pi / 6, from = foot.middle + V2(sin(a), cos(a)) * 0.9; guard place.open(from, wide: 0.15), foot.far(from) > 0.15 else { continue }
                d = Driver(Walker(place: place, at: from, yaw: a)); var at = 0; _ = d.go(foot.middle, over: nil, for: 3) { foot.far(flat($0)) < 0 && $0.position.y > foot.top - 0.05 }
                for _ in 0..<60 * 20 where at < goals.count && !on(d.cat) { let to = goals[at] - d.at; if simd_length(to) < 0.16 { at += 1 } else { d.step(simd_normalize(to) * 0.7) } }
                if on(d.cat) { found.append("the stair") }
            }
            if !found.contains("the stair") { fail("the stair does not lead up") }
        }
        // out of the climb beside it
        for side: Float in [-1, 1] { for aside: Float in [0.3, 0.45, 0.6] { for over: Float in [1.3, 1.7, 2.1] where !found.contains("the climb") {
            let beside = near.point + along * side * (half + aside); guard place.open(beside + out * 0.5, wide: 0.15) else { continue }
            d = Driver(Walker(place: place, at: beside + out * 0.5, yaw: atan2(out.x, out.y)), held: 4); guard d.go(beside - out, over: nil, for: 6, until: { $0.state == .climb && $0.position.y > s.top + over }) else { continue }
            d.step(simd_normalize(-along * side - out * 0.1), press: true); if d.go(s.middle, over: nil, for: 2.5, until: on) { found.append("the climb") }
        } } }
        // from something lower beside it, straight or by way of a box on its rail
        for t in tops where !found.contains("a hop") && t.top < s.top && t.top > s.top - 2.9 && t.top > place.ground(t.middle) + 0.9 && s.far(t.middle) > 0 && s.far(t.middle) < 2.2 {
            let c = Walker(place: place, on: [t.middle.x, t.top, t.middle.y], yaw: atan2((t.middle - s.middle).x, (t.middle - s.middle).y)); guard abs(c.position.y - t.height(flat(c))) < 0.1 else { continue }
            for aim in [s.middle] + tops.filter({ $0.top > s.top + 0.5 && $0.top < t.top + Walker.leap && s.far($0.middle) < 0.4 }).map(\.middle) where !found.contains("a hop") {
                d = Driver(c); var gone = false
                for _ in 0..<300 where !on(d.cat) {
                    let boxed = gone && d.cat.state == .ground && d.cat.position.y > s.top + 0.5, to = simd_normalize((boxed ? s.middle : aim) - d.at), edge = d.cat.state == .ground && t.far(d.at + to * 0.12) > 0
                    d.step(to, press: edge && !gone || boxed); gone = gone || edge
                }
                if on(d.cat) { found.append("a hop") }
            }
        }
        // off the roof, close to the wall
        for share: Float in [-0.5, 0, 0.5] where !found.contains("the roof") {
            let q = near.point + along * half * share - out * 0.6; d = Driver(Walker(place: place, on: [q.x, house.top, q.y], yaw: atan2(-out.x, -out.y))); guard d.cat.position.y > s.top + 1 else { continue }
            for _ in 0..<300 where !on(d.cat) { let far = simd_dot(d.at - near.point, out), over = far < 0.1; d.step(over ? out * 0.5 : out * max(-1, min(1, (0.4 - far) * 4)), press: over && far > -0.45 && d.cat.state == .ground) }
            if on(d.cat) { found.append("the roof") }
        }
        for f in found { ways[f, default: 0] += 1 }; if found.isEmpty { fail("no way onto it") }
        print(fails.count == failed ? "ok  " : "BAD ", name, String(format: "%.1f x %.1f m%@, house %.1f m. %d climbs went round it, the others ended %.2f m up, %.3f m deep in something. To the ends %.2f and %.2f.", half * 2, narrow(s), covered ? ", covered" : "", house.top - place.ground(s.middle), climbs, high, deep, ends[0], ends[1]), "Onto it:", found.joined(separator: ", "))
    }

    // of plain blocks: a floor 4.2 m up on the long wall north of the start, its rails, and a box of flowers outside
    let spot = V2(-5.9, -1.5), house = houses.filter { $0.full > 6 }.min { Place.nearest($0.p, spot).distance < Place.nearest($1.p, spot).distance }!, foot = Place.nearest(house.p, spot).point, out = simd_normalize(spot - foot), along = V2(-out.y, out.x), up = place.ground(spot) + 4.2
    for deep: Float in [0.45, 0.7, 0.95, 1.4] {
        func block(_ a: Float, _ b: Float, _ c: Float, _ d: Float, _ top: Float, _ thick: Float, _ on: Float) -> [Float] { [top, thick, 0, 0, on] + [(a, c), (b, c), (b, d), (a, d)].flatMap { let q = foot + along * $0.0 + out * $0.1; return [q.x, q.y] } }
        let blocks = [block(-1.2, 1.2, 0, deep, up, 0.14, 1), block(-1.2, 1.2, deep, deep + 0.034, up + 1, 1.05, 0), block(-1.2, -1.166, 0.01, deep, up + 1, 1.05, 0), block(1.166, 1.2, 0.01, deep, up + 1, 1.05, 0), block(-1.1, -0.2, deep + 0.04, deep + 0.22, up + 1, 0.17, 1)]
        var map = try JSONSerialization.jsonObject(with: data) as! [String: Any]; map["blocks"] = (map["blocks"] as? [Any] ?? []) + blocks
        ask(try Place(JSONSerialization.data(withJSONObject: map)), Shape(blocks[0]), (drawn + blocks.map(Shape.init)).filter(\.carries))
    }
    let tops = drawn.filter(\.carries), floors = tops.filter { s in s.tilt == .zero && narrow(s) > 0.5 && s.plan > 0.8 && s.thick < 0.6 && s.top - s.thick - place.ground(s.middle) > 2.2 && simd_length(s.middle) < Place.reach && houses.contains { h in h.full > s.top + 1 && s.p.contains { Place.nearest(h.p, $0).distance < 0.06 } } }
    for s in floors { ask(place, s, tops) }
    print("4 floors of plain blocks, \(floors.count) on the houses, ways onto them: \(ways.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))"); for f in fails { print("   ", f) }
    return fails.isEmpty
}
