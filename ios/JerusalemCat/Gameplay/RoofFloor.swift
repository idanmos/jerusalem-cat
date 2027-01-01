import Foundation
import simd

/// The roofs of a course for the things that roll on them, in the cat's own measure (CourseCat.size). The low walls around a roof keep them in.
/// They never touch the rules: the cat pushes them, and they never stop the cat.
struct RoofFloor: Footing {
    private struct Roof { let plat: Plat, walled: Bool }
    private var cells: [SIMD2<Int32>: [Roof]] = [:]        // the roofs over each piece of eight metres
    private static func cell(_ x: Double, _ z: Double) -> SIMD2<Int32> { [Int32((x / 8).rounded(.down)), Int32((z / 8).rounded(.down))] }
    private static let k = Double(CourseCat.size), rim = 0.28

    init(_ course: Course) {
        for q in course.plats where q.train == nil && q.kind != .dome {
            let far = hypot(q.halfX, q.halfZ), a = Self.cell(q.x - far, q.z - far), b = Self.cell(q.x + far, q.z + far)
            for x in a.x...b.x { for z in a.y...b.y { cells[[x, z], default: []].append(Roof(plat: q, walled: q.kind == .roof && !q.side)) } }
        }
    }

    /// The highest top under a point, and which roof it is.
    private func under(_ p: V2, below y: Float) -> (top: Float, roof: Roof, x: Double, z: Double)? {
        var best: (top: Float, roof: Roof, x: Double, z: Double)?
        for r in cells[Self.cell(Double(p.x) * Self.k, Double(p.y) * Self.k)] ?? [] {
            let q = r.plat, l = q.local(Double(p.x) * Self.k, Double(p.y) * Self.k)
            guard abs(l.x) < q.halfX, abs(l.z) < q.halfZ else { continue }
            let top = Float(q.top(l.x, l.z) / Self.k)
            if top <= y, top > best?.top ?? -1e6 { best = (top, r, l.x, l.z) }
        }
        return best
    }
    func floor(_ p: V2, below y: Float) -> Float { under(p, below: y)?.top ?? -1e6 }

    func push(_ p: inout V3, radius: Float, step: Float) -> Place.Wall? {
        guard let u = under([p.x, p.z], below: p.y + radius), u.roof.walled, p.y < u.top + 0.12 else { return nil }
        let q = u.roof.plat, r = Double(radius) * Self.k + Self.rim, x = clamp(u.x, min(0, r - q.halfX), max(0, q.halfX - r)), z = clamp(u.z, min(0, r - q.halfZ), max(0, q.halfZ - r))
        guard x != u.x || z != u.z else { return nil }
        let w = q.world(x, z); p.x = Float(w.x / Self.k); p.z = Float(w.z / Self.k)
        return nil
    }

    /// A few oranges on some of the roofs, and a football on others, near the way. The same in every visit.
    static func things(_ course: Course, number: Int) -> Loose {
        var dice = Dice(state: UInt64(number) &* 613 &+ 11), balls: [Loose.Ball] = []
        let frames: Set = number == 0 || number == 11 ? [6, 10, 14, 17, 28, 32] : [] // the open roof over the lanes of the market: only beams, a ball would hang in the air
        let wide = course.plats.enumerated().filter { $0 > 2 && !frames.contains($0) && $1.kind == .roof && !$1.side && $1 !== course.goal && $1.train == nil && $1.halfZ > 2.8 && $1.halfX > 2.5 && $1.slope == 0 }.map(\.element)
        for (i, q) in wide.enumerated() where i % 3 == 1 {
            let ball = i % 2 == 0, lane = course.items.filter { $0.kind == .pom && $0.rope == nil && abs($0.at.y - q.y) < 2 }.map { q.local($0.at.x, $0.at.z) }.filter { abs($0.x) < q.halfX - 1 && abs($0.z) < q.halfZ - 1 }
            let (x0, z0) = lane.isEmpty ? (0, 0) : lane[lane.count / 2]     // where the cat runs: among the pomegranates
            for _ in 0..<(ball ? 1 : 4) {
                let x = x0 + (dice.roll() - 0.5) * 1.3, z = z0 + (dice.roll() - 0.5) * 1.8, w = q.world(x, z)
                guard abs(x) < q.halfX - 0.7, abs(z) < q.halfZ - 0.7, !course.zones.contains(where: { hypot($0.at.x - w.x, $0.at.z - w.z) < 1.4 + max($0.radius, max($0.halfX, $0.halfZ)) }) else { continue }
                balls.append(.init(ball ? .football : .orange, [Float(w.x / k), Float(q.top(x, z) / k), Float(w.z / k)]))
            }
        }
        return Loose(balls)
    }
}

extension RoofFloor {
    /// What hangs and what tips on a course, beside the way and sometimes across it: pots and jugs
    /// on the roofs, a loose crate where the way's own crates are not, laundry on a line the cat
    /// parts as it runs, a sign or a lamp swinging by the lane, and the awnings as cloth on their
    /// frames. All in the cat's own measure, as the balls are. None of it touches the rules: it
    /// answers the cat and never blocks it, so the recordings stay as they are.
    static func dressing(_ course: Course, number: Int) -> Loose {
        var dice = Dice(state: UInt64(number) &* 977 &+ 31)
        var things: [Loose.Thing] = [], hanging: [Loose.Hanging] = [], cloths: [Loose.Cloth] = []
        let frames: Set = number == 0 || number == 11 ? [6, 10, 14, 17, 28, 32] : []
        let wide = course.plats.enumerated().filter { $0 > 2 && !frames.contains($0) && $1.kind == .roof && !$1.side && $1 !== course.goal && $1.train == nil && $1.halfZ > 2.8 && $1.halfX > 2.5 && $1.slope == 0 }.map(\.element)
        let wash: [V3] = [[0.85, 0.83, 0.78], [0.55, 0.65, 0.8], [0.8, 0.6, 0.55], [0.65, 0.75, 0.6]]
        for (i, q) in wide.enumerated() {
            let lane = course.items.filter { $0.kind == .pom && $0.rope == nil && abs($0.at.y - q.y) < 2 }.map { q.local($0.at.x, $0.at.z) }.filter { abs($0.x) < q.halfX - 1 && abs($0.z) < q.halfZ - 1 }
            let (x0, z0) = lane.isEmpty ? (0, 0) : lane[lane.count / 2]
            func at(_ x: Double, _ z: Double, _ up: Double = 0) -> V3? {
                guard abs(x) < q.halfX - 0.8, abs(z) < q.halfZ - 0.8 else { return nil }
                let w = q.world(x, z)
                guard !course.zones.contains(where: { hypot($0.at.x - w.x, $0.at.z - w.z) < 1.2 }) else { return nil }
                return [Float(w.x / k), Float((q.top(x, z) + up) / k), Float(w.z / k)]
            }
            let side: Double = i % 2 == 0 ? 1 : -1
            switch i % 3 {
            case 0: if let p = at(x0 + side * 2.3, z0 + (dice.roll() - 0.5) * 2) { things.append(.init(i % 6 == 0 ? .jug : .pot, p, yaw: Float(dice.roll() * 6.28))) }
            case 1: if let p = at(x0 - side * 2.5, z0 + (dice.roll() - 0.5) * 2) { things.append(.init(.crate, p, yaw: Float(q.yaw) + Float(dice.roll() - 0.5) * 0.4)) }
            default: if let p = at(x0 + side * 2.2, z0 - 1.5) { things.append(.init(.bucket, p)) }
            }
            if i % 5 == 2, let a = at(x0 - 2.4, z0, 2.1), let b = at(x0 + 2.4, z0, 2.1) {
                cloths.append(.init(.laundry, from: a, to: b, drop: 0.42, colour: wash[i / 5 % wash.count]))
            }
            if i % 4 == 3, let p = at(x0 + side * 2.0, z0 + 1.2, 3.1) {
                hanging.append(.init([Loose.Hanging.Kind.sign, .lamp, .jug][i / 4 % 3], anchor: p, length: 0.5, yaw: Float(q.yaw)))
            }
        }
        // the awnings themselves, as cloth pinned round their frames; the throw is the rules', unchanged
        let canvas: [V3] = [[0.62, 0.52, 0.38], [0.55, 0.42, 0.32], [0.60, 0.44, 0.34], [0.58, 0.46, 0.42], [0.44, 0.48, 0.52]] // faded canvas against the stone, never neon
        for (n, q) in course.plats.filter({ $0.kind == .tramp }).enumerated() {
            let across = 10, down = 6
            var grid: [V3] = [], pinned: [Bool] = []
            for j in 0...down { for i in 0...across {
                let x = -q.halfX + 2 * q.halfX * Double(i) / Double(across), z = -q.halfZ + 2 * q.halfZ * Double(j) / Double(down)
                let w = q.world(x, z)
                let sag = 0.22 * sin(.pi * Double(i) / Double(across)) * sin(.pi * Double(j) / Double(down)) + 0.03 * sin(Double(i) * 2.1) * sin(.pi * Double(j) / Double(down)) // cloth hangs, it is not a board
                grid.append([Float(w.x / k), Float((q.y + q.slope * z - sag) / k), Float(w.z / k)])
                pinned.append(i == 0 || j == 0 || i == across || j == down)
            } }
            cloths.append(.init(.awning, grid: grid, across: across, down: down, pinned: pinned, colour: canvas[n % canvas.count]))
        }
        return Loose([], things: things, hanging: hanging, cloths: cloths)
    }
}

extension Loose {
    /// The same, first in the free roaming, round the court where the football and the oranges lie:
    /// a pot and a crate by the wall, a bucket, a jug and a lamp on iron arms, washing on two lines by the walls and under three windows.
    /// Life adds these to the balls it already makes; Things draws them from the same shapes file.
    static func roamingDressing(_ place: Place) -> (things: [Thing], hanging: [Hanging], lines: [Line]) {
        func ground(_ p: V2, _ up: Float = 0) -> V3? { place.open(p, wide: 0.18) ? [p.x, place.ground(p) + up, p.y] : nil }
        var things: [Thing] = [], hanging: [Hanging] = [], lines: [Line] = []
        if let p = ground([-6.15, 2.2]) { things.append(.init(.pot, p, yaw: 0.7)) }
        if let p = ground([-6.6, 7.7]) { things.append(.init(.crate, p, yaw: 0.3)) }
        if let p = ground([-3.4, -8.1]) { things.append(.init(.bucket, p)) }
        if let p = ground([-0.4, -10.2]) { things.append(.init(.jug, p, yaw: 2.1)) }
        if let p = ground([-5.6, 7.4]) { things.append(.init(.chair, p, yaw: -0.6)) }
        if let p = ground([-4.74, -14.32]) { things.append(.init(.chair, p, yaw: 1.57)) }
        if let p = ground([3.8, -6.2]) { things.append(.init(.tank, p)) }
        // on the flat roofs: two chairs at the table of tools/roofs.py, and what was left up there
        for (kind, p, yaw) in [(Thing.Kind.chair, V3(16.0, 7.8, 3.3), Float(-1.1)), (.chair, V3(17.5, 7.8, 4.5), 2.6), (.bucket, V3(-25.9, 10.8, 10.2), 0), (.crate, V3(-20.1, 6, -33.6), 0.4)] {
            let y = place.floor([p.x, p.z], below: p.y + 0.3)
            if abs(y - p.y) < 0.1 { things.append(.init(kind, [p.x, y, p.z], yaw: yaw)) }
        }
        for (kind, by, up, length) in [(Hanging.Kind.jug, V2(-5, -10), Float(1.35), Float(0.55)), (.lamp, V2(-4.7, -11.4), 2.3, 0.45)] {
            guard let wall = place.wall(near: by), let p = ground(wall + simd_normalize(by - wall) * 0.42, up) else { continue }
            var hung = Hanging(kind, anchor: p, length: length)
            hung.wall = [wall.x, p.y, wall.y]
            hanging.append(hung)
        }
        for (a, b) in [(V2(-5.55, -5.3), V2(-4.2, -3.4)), (V2(-6.3, 9.9), V2(-3.9, 10.2))] {
            if let a = ground(a, Line.high), let b = ground(b, Line.high) { lines.append(.init(from: a, to: b, home: lines.count)) }
        }
        // under three upper windows: where the window is, the way out of its wall, and how high its sill
        for (window, out, sill) in [(V2(-6.09, -5.07), V2(1, 0.08), Float(5.01)), (V2(15.45, 17.27), V2(-0.99, 0.11), 4.75), (V2(-24.95, -8.78), V2(-0.99, -0.11), 5.47)] {
            guard let wall = place.wall(near: window + out) else { continue }
            let at = wall + out * Line.off, side = V2(out.y, -out.x) * 0.82
            lines.append(.init(from: [at.x - side.x, sill - 0.2, at.y - side.y], to: [at.x + side.x, sill - 0.2, at.y + side.y], home: lines.count, out: [out.x, 0, out.y]))
        }
        return (things, hanging, lines)
    }
}
