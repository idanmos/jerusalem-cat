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
