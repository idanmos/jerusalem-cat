import Foundation
import simd

/// How the loose things are drawn: one that is pushed falls the way it was pushed and lies on its side on the ground, and a cord that swings stays on its arm.
/// It cannot see the shapes themselves: tools/check-models.py holds them to the outlines used here.
func models(_ place: Place, _ file: String) throws -> Bool {
    var good = true
    func check(_ name: String, _ worst: Float, below limit: Float, _ unit: String) { good = good && worst < limit; print("\(worst < limit ? "PASS" : "FAIL") \(name): \(String(format: "%.2f", worst)) \(unit)") }
    let round = (0..<24).map { Float($0) / 24 * 2 * .pi }
    for kind in Loose.Thing.Kind.allCases where !kind.fixed {
        let o = kind.outline
        func ring(_ size: V2, _ up: Float) -> [V3] { o.round ? round.map { [size.x * cos($0), up, size.x * sin($0)] } : [[size.x, up, size.y], [-size.x, up, size.y], [size.x, up, -size.y], [-size.x, up, -size.y]] }
        let foot = ring(o.foot, 0), wide = ring(o.wide, o.up)
        var astray: Float = 0, off: Float = 0, held = 9
        for yaw in [0, -0.6, 1.57, 2.1] as [Float] { for a in round { for angle in stride(from: Float(0), through: 1.35, by: 0.135) {
            var thing = Loose.Thing(kind, .zero, yaw: yaw); (thing.lean, thing.angle) = ([cos(a), sin(a)], angle)
            let (at, turned) = thing.shown, high = (foot + wide).map { (at + turned.act($0)).y }, top = turned.act([0, 1, 0])
            off = max(off, abs(high.min()!))
            if angle > 0.1 { astray = max(astray, acos(min(1, simd_dot(simd_normalize(V2(top.x, top.z)), thing.lean)))) }
            if angle > 1.34 { held = min(held, high.filter { $0 < 0.004 }.count) }
        } } }
        check("a \(kind.rawValue) falls the way it is pushed" + (o.round ? "" : ", on its nearest side"), astray * 57.3, below: o.round ? 1 : 46, "degrees off")
        check("a \(kind.rawValue) keeps to the ground as it tips", off * 100, below: 0.3, "cm off")
        check("a \(kind.rawValue) lies still", o.round ? 2 - Float(held) : 4 - Float(held), below: 0.5, "points short of resting")
    }
    var loose: Float = 0
    for swing in [V2(0.3, 0), V2(0, 0.3), V2(-0.25, 0.2), V2(0.5, -0.4)] { for yaw in [0, 1.57, -0.8] as [Float] {
        var hung = Loose.Hanging(.jug, anchor: [1, 2, 3], length: 0.55, yaw: yaw); hung.swing = swing
        loose = max(loose, simd_length(hung.shown.at + hung.shown.turned.act([0, hung.length, 0]) - hung.anchor))
    } }
    check("a cord that swings ends at its arm", loose * 100, below: 0.1, "cm off")
    return good
}

/// The courts that tools/court.py closes: a cat gets up on every wall from the street, walks along it to both ends and gets down again, people and cats
/// come through every gate, and every door is still reached on foot without anybody walking through a wall.
/// It needs the bodies that tools/solids.py measures. It cannot tell what a wall looks like, or whether walls stand there in the real street.
func courts(_ place: Place, _ file: String) throws -> Bool {
    var good = true
    func check(_ name: String, _ ok: Bool, _ what: String = "") { good = good && ok; print(ok ? "PASS" : "FAIL", name, what) }
    // along the top: from, to, and how far to the right hand the cat walks, past a railing
    let runs: [(String, V2, V2, Float)] = [
        ("lane, north", [-0.87, -20.3], [-0.91, -18.3], 0), ("lane, middle", [-0.94, -15.7], [-0.99, -12.95], 0), ("lane, railing", [-1.0, -11.85], [-1.03, -10.45], -0.09), ("lane, south", [-1.09, -6.6], [-1.15, -3.4], 0),
        ("north court", [-0.3, -20.85], [6.1, -20.85], 0), ("between the courts", [-0.45, -12.4], [6.65, -12.4], 0), ("south court", [-0.6, -2.85], [7.25, -2.85], 0),
        ("corner, west", [-12.25, 13.34], [-11.4, 13.29], 0), ("corner, east", [-8.6, 13.13], [-7.8, 13.08], 0), ("corner, lane", [-7.24, 12.5], [-7.24, 9.6], 0),
        ("garden, west", [8.55, 6.3], [8.55, 7.3], 0), ("garden, gate", [8.55, 9.75], [8.55, 10.3], 0), ("garden, south", [9.1, 10.76], [11.7, 10.55], 0), ("garden, railing", [15.3, 10.27], [12.7, 10.48], -0.09), ("garden, corner", [16.4, 10.19], [18.9, 9.99], 0), ("garden, east", [19.45, 9.4], [19.45, 5.75], 0),
        ("mouth, north", [24.62, -12.8], [24.62, -9.5], 0), ("mouth, south", [24.62, -6.5], [24.62, -3.3], 0), ("mouth, house", [25.2, -2.75], [26.3, -2.75], 0)]
    var low: Float = 9, high: Float = 0, uneven: Float = 0, shut = true, climbed = 0, faults: [String] = []
    for (name, a, b, aside) in runs {
        let way = simd_normalize(b - a), side = V2(-way.y, way.x), long = simd_length(b - a), line = { (t: Float) in a + way * (long * t) + side * aside }
        func top(_ p: V2) -> Float { place.floor(p, below: place.ground(p) + 1.45) }
        let tops = (0...40).map { top(line(Float($0) / 40)) }, over = zip(tops, 0...40).map { $0 - place.ground(line(Float($1) / 40)) }
        low = min(low, over.min()!); high = max(high, over.max()!); uneven = max(uneven, zip(tops, tops.dropFirst()).map { abs($0 - $1) }.max()!)
        if ProcessInfo.processInfo.environment["RUNS"] != nil { Driver.trace = ProcessInfo.processInfo.environment["RUNS"] == name; print(name, String(format: "%.2f to %.2f over the ground, tops %.3f to %.3f", over.min()!, over.max()!, tops.min()!, tops.max()!)) }
        shut = shut && (0...40).allSatisfy { !place.open(line(Float($0) / 40), wide: 0.1) }
        for hz in [30, 60, 120] as [Float] { for out in aside == 0 ? [side, -side] : [-side] {
            let foot = line(0.5) + out * 0.75; guard place.open(foot, wide: 0.16) else { continue }
            var cat = Driver(Walker(place: place, at: foot, yaw: atan2(out.x, out.y)), hz: hz)
            let on: (Walker) -> Bool = { $0.state == .ground && !$0.mounting && abs($0.position.y - top([$0.position.x, $0.position.z])) < 0.03 && $0.position.y > tops[20] - 0.15 }
            guard cat.go(line(0.5), over: tops[20], for: 4, until: { on($0) && simd_length(V2($0.position.x, $0.position.z) - line(0.5)) < 0.12 }) else { faults.append("\(name) at \(Int(hz)): not up, at \(cat.at)"); continue }
            for end in [line(0.03), line(0.97)] { for _ in 0..<Int(hz * 0.6) { cat.step(.zero) }; if !cat.go(end, over: nil, thumb: 0.6, for: 14, until: { on($0) && simd_length(V2($0.position.x, $0.position.z) - end) < 0.12 }) { faults.append("\(name) at \(Int(hz)): stopped at \(cat.at) on the way to \(end)") } }
            if !cat.go(cat.at + out * 1.2, over: nil, for: 3, until: { $0.state == .ground && $0.position.y - $0.place.ground([$0.position.x, $0.position.z]) < 0.03 }) { faults.append("\(name) at \(Int(hz)): not down, at \(cat.cat.position)") }
            if cat.snaps > 0, hz <= 60 { faults.append("\(name) at \(Int(hz)): \(cat.snaps) jerks") } // at 120 the nose is pushed off a thing by as much a step as at 60, that is a rule of the Walker and not of the walls
            climbed += 1
        } }
    }
    Driver.trace = false; faults.prefix(12).forEach { print("  ", $0) }
    check("a wall is what a cat jumps on", low > 0.55 && high < 1.2, String(format: "%.2f to %.2f m over the ground", low, high)); check("its top is level, but for a small step where the ground falls", uneven < 0.08, String(format: "%.1f cm", uneven * 100))
    check("nobody stands in a wall", shut); check("up, along and down again", faults.isEmpty && climbed > 60, "\(climbed) times, \(faults.count) faults")
    // from wall to wall over the pillars, there and back: a stair, never a jump
    let corners: [(String, [V2])] = [
        ("lane to north court", [[-0.89, -19.5], [-0.86, -20.85], [0.6, -20.85]]), ("north gate", [[-0.9, -18.8], [-0.91, -17.7]]), ("north gate, far side", [[-0.95, -15.2], [-0.94, -16.3]]), ("lane to the wall between the courts", [[-0.99, -13.6], [-1.0, -12.4], [0.5, -12.4]]),
        ("south gate", [[-1.04, -9.45], [-1.06, -8.85]]), ("south gate, far side", [[-1.11, -5.9], [-1.09, -7.15]]), ("lane to south court", [[-1.14, -4], [-1.16, -2.85], [0.3, -2.85]]),
        ("corner gate", [[-11.9, 13.32], [-10.85, 13.26]]), ("corner gate, far side", [[-8, 13.09], [-9.15, 13.16]]), ("round the corner", [[-8.3, 13.11], [-7.24, 13.05], [-7.24, 11.9]]),
        ("garden gate", [[8.55, 6.8], [8.55, 7.84]]), ("round the garden", [[8.55, 9.24], [8.55, 10.8], [9.9, 10.69], [12.26, 10.51]]), ("garden, far corner", [[15.74, 10.24], [17, 10.14], [19.45, 9.95], [19.45, 8.7]]),
        ("mouth to the house", [[24.62, -11.9], [24.62, -13.45]]), ("mouth, gate", [[24.62, -10], [24.62, -8.95]]), ("mouth, far side", [[24.62, -7.05], [24.62, -2.75], [25.9, -2.75]])]
    var stairs = 0, tripped: [String] = []
    for (name, there) in corners { for way in [there, there.reversed()] { for hz in [30, 60, 120] as [Float] {
        let first = way[0], top = place.floor(first, below: place.ground(first) + 1.45), to = way[1] - first
        var cat = Driver(Walker(place: place, on: [first.x, top, first.y], yaw: atan2(-to.x, -to.y)), hz: hz), lowest = top - place.ground(first)
        Driver.trace = ProcessInfo.processInfo.environment["RUNS"] == name && hz == 60
        for p in way.dropFirst() {
            var t: Float = 0; while t < 9, simd_length(p - cat.at) > 0.1 { cat.step((p - cat.at) / max(simd_length(p - cat.at), 0.01) * 0.6); t += 1 / hz; lowest = min(lowest, cat.cat.position.y - place.ground(cat.at)) }
            for _ in 0..<Int(hz * 0.5) { cat.step(.zero); lowest = min(lowest, cat.cat.position.y - place.ground(cat.at)) } // it stops before it turns a corner
            if t >= 9 { tripped.append("\(name) at \(Int(hz)): stopped at \(cat.at) on the way to \(p)"); break }
        }
        if lowest < 0.8 || cat.snaps > 0 && hz <= 60 { tripped.append("\(name) at \(Int(hz)): \(cat.snaps) jerks, lowest \(lowest)") }; stairs += 1
    } } }
    tripped.prefix(12).forEach { print("  ", $0) }; check("from wall to wall over the pillars without a jump", tripped.isEmpty, "\(stairs) walks, \(tripped.count) faults")
    // the gates: outside, inside, and a point in the gap that is left when a leaf stands ajar
    let gates: [(String, V2, V2, V2?)] = [("north court", [-2.4, -17], [0.8, -17], [-0.95, -16.62]), ("south court", [-2.6, -8], [0.9, -8], nil), ("corner", [-10, 15], [-10, 11.4], nil), ("garden", [7.2, 8.55], [10.2, 8.55], [8.55, 8.9]), ("mouth", [23, -8], [26.6, -8], nil)]
    for (name, a, b, gap) in gates {
        if gap == nil { check("people pass the gate, \(name)", place.open(from: a, to: b, wide: 0.42)) }
        var through = true
        for (from, to) in [(a, b), (b, a)] { for hz in [30, 60, 120] as [Float] {
            var cat = Driver(Walker(place: place, at: from, yaw: 0), hz: hz)
            for p in [gap, to].compactMap({ $0 }) { through = cat.go(p, over: nil, for: 6, until: { simd_length(V2($0.position.x, $0.position.z) - p) < 0.2 && $0.position.y - $0.place.ground(p) < 0.1 }) && through }
            through = through && cat.snaps == 0
        } }
        check("a cat passes the gate, \(name)", through)
    }
    // people: every door reaches the same doors as before the walls, in a way that never comes nearer than an arm to a wall
    let lanes = Lanes(place), near = lanes.doors.indices.filter { simd_length(lanes.doors[$0].at) < 38 }
    var pairs = 0, apart = 0, through = 0, lost = 0, longest: Float = 0
    for i in near { for j in near where i != j {
        var p = lanes.doors[i].at; let far = lanes.length(from: p, to: j), goal = lanes.doors[j].at
        guard far < .infinity else { apart += 1; continue }
        pairs += 1; longest = max(longest, far); var steps = 0
        while simd_length(goal - p) > 0.4, steps < 900, let q = lanes.ahead(from: p, to: j, place) { p += simd_normalize(q - p) * min(0.25, simd_length(q - p) + 0.01); steps += 1; if !place.open(p, wide: 0.15) { through += 1 } }
        if simd_length(goal - p) > 0.4 { lost += 1 }
    } }
    check("every door is reached", apart == 0 && lost == 0, "\(near.count) doors, \(pairs) ways, \(apart) without a way, \(lost) lost on it, the longest \(Int(longest)) m"); check("nobody walks through a wall", through == 0, "\(through) steps")
    for home in [V2(6.5, -7.5), [6.69, -4.49], [-11.35, 9.11], [26.43, -12.61], [30.1, -12.11], [33.15, -3.35]] { if !lanes.doors.contains(where: { simd_length($0.at - home) < 0.05 }) { check("the door behind the gate at \(home) is used", false) } }
    // the cat of the opening: nothing may stand on its doorstep, or it hangs in the air over a pot
    var cat = Walker(place: place, on: Life.doorstep.at, yaw: Life.doorstep.yaw); let sat = cat.position; var slid: Float = 0
    for _ in 0..<240 { cat.move(1 / 60, wish: .zero, press: false, held: false); slid = max(slid, simd_length(cat.position - sat)) }
    check("the doorstep of the opening is free for the cat", abs(sat.y - Life.doorstep.at.y) < 0.02 && slid < 0.02, String(format: "it sits %.1f cm over the step and moves %.1f cm", (sat.y - Life.doorstep.at.y) * 100, slid * 100))
    // the lane of the real map between its houses and the new walls
    let widths = stride(from: Float(-20), through: -3.5, by: 0.5).map { z -> Float in
        let mid = V2(-3.1 - 0.4 * (z + 25) / 22, z); func room(_ d: Float) -> Float { var r: Float = 0; while r < 9, place.open(mid + [d * r, 0], wide: 0.05) { r += 0.05 }; return r }
        return room(1) + room(-1)
    }.sorted()
    check("the lane is as wide as a lane", widths[0] > 2.2 && widths[widths.count / 2] < 5, String(format: "%.1f to %.1f m, the middle one %.1f", widths[0], widths.last!, widths[widths.count / 2]))
    return good
}
