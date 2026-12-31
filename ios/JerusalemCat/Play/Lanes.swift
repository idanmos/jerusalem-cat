import Foundation
import simd

/// The ways on foot between the doors of a place. For a door it knows how far every open square metre is from it, so that whoever wants to get there goes downhill.
/// The idea of a net of ways with doors is Gemini's (Dec 30); this is a smaller one, made from the doors that are really in the walls.
final class Lanes {
    struct Door { let at: V2, yaw: Float }        // the step before it, and where one looks who comes out
    let doors: [Door]
    private let side: Int, half: Int, open: [Bool]
    private var far: [[Float]] = []               // for each door

    init(_ place: Place) {
        let half = Int(Place.reach) + 4, side = half * 2 + 1
        (self.half, self.side) = (half, side)
        let open = (0..<side * side).map { i in place.open(V2(Float(i % side - half), Float(i / side - half)), wide: 0.42) }
        self.open = open
        doors = place.doors.map { Door(at: [$0[0], $0[1]], yaw: $0[2] + .pi) }.filter { d in simd_length(d.at) < Place.reach - 2 && place.open(d.at, wide: 0.3) }
        far = doors.map { map(to: $0.at) }
    }

    private func cell(_ p: V2) -> Int? { let x = Int(p.x.rounded()) + half, z = Int(p.y.rounded()) + half; return x >= 0 && z >= 0 && x < side && z < side ? z * side + x : nil }
    private func point(_ i: Int) -> V2 { V2(Float(i % side - half), Float(i / side - half)) }
    private func beside(_ i: Int) -> [(Int, Float)] {
        let x = i % side, z = i / side
        return [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)].compactMap { a, b in
            guard x + a >= 0, x + a < side, z + b >= 0, z + b < side, open[i + b * side + a], a == 0 || b == 0 || open[i + a] && open[i + b * side] else { return nil }
            return (i + b * side + a, a == 0 || b == 0 ? 1 : 1.414)
        }
    }

    private func map(to at: V2) -> [Float] {
        var d = [Float](repeating: .infinity, count: side * side), edge: [Int] = []
        for a in -1...1 { for b in -1...1 { if let c = cell(at + V2(Float(a), Float(b))), open[c] { d[c] = simd_length(point(c) - at); edge.append(c) } } }
        while !edge.isEmpty {                     // ring after ring; a square may be reached again by a shorter way
            var next: [Int] = []
            for i in edge { for (j, l) in beside(i) where d[i] + l < d[j] - 1e-3 { d[j] = d[i] + l; next.append(j) } }
            edge = next
        }
        return d
    }

    /// How long the way is; infinite when there is none.
    func length(from p: V2, to door: Int) -> Float {
        let d = far[door]
        return near(p).map { d[$0] }.min() ?? .infinity
    }

    /// The furthest point on the way to a door that can be reached in a straight line.
    func ahead(from p: V2, to door: Int, _ place: Place) -> V2? {
        let d = far[door], goal = doors[door].at
        if simd_length(goal - p) < 7, place.open(from: p, to: goal, wide: 0.3) { return goal }
        guard var i = near(p).filter({ place.open(from: p, to: point($0), wide: 0.28) }).min(by: { d[$0] < d[$1] }) ?? near(p).min(by: { d[$0] < d[$1] }), d[i] < .infinity else { return nil }
        var best = point(i)
        for _ in 0..<8 {
            guard let (j, _) = beside(i).min(by: { d[$0.0] < d[$1.0] }), d[j] < d[i], place.open(from: p, to: point(j), wide: 0.4) else { break }
            i = j; best = point(j)
        }
        return best
    }
    private func near(_ p: V2) -> [Int] { (-1...1).flatMap { a in (-1...1).compactMap { b in cell(p + V2(Float(a), Float(b))) } }.filter { open[$0] } }
}
