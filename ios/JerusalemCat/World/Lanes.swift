import Foundation
import simd

/// The ways on foot between the doors of a place. For a door it knows how far every open square metre is from it, so that whoever wants to get there goes downhill.
/// The idea of a net of ways with doors is Gemini's (Dec 30); this is a smaller one, made from the doors that are really in the walls.
final class Lanes {
    struct Door { let at: V2, yaw: Float }        // the step before it, and where one looks who comes out
    let doors: [Door]
    private let wide: Int, deep: Int, west: Int, north: Int, open: [Bool]   // the net covers the whole place, market and all
    private var far: [[Float]] = []               // for each door

    init(_ place: Place) {
        let b = place.bounds
        let west = Int(b[0].rounded(.down)) - 4, north = Int(b[2].rounded(.down)) - 4
        let wide = Int(b[1].rounded(.up)) + 4 - west + 1, deep = Int(b[3].rounded(.up)) + 4 - north + 1
        self.west = west; self.north = north; self.wide = wide; self.deep = deep
        open = (0..<wide * deep).map { i in place.open(V2(Float(i % wide + west), Float(i / wide + north)), wide: 0.42) }
        // doors stay Nahlaot's even in the joined world: a far map per market door would cost tens of MB at load
        doors = place.doors.map { Door(at: [$0[0], $0[1]], yaw: $0[2] + .pi) }.filter { d in simd_length(d.at) < Place.reach - 2 && place.open(d.at, wide: 0.3) }
        far = doors.map { map(to: $0.at) }
    }

    private func cell(_ p: V2) -> Int? { let x = Int(p.x.rounded()) - west, z = Int(p.y.rounded()) - north; return x >= 0 && z >= 0 && x < wide && z < deep ? z * wide + x : nil }
    private func point(_ i: Int) -> V2 { V2(Float(i % wide + west), Float(i / wide + north)) }
    private func beside(_ i: Int) -> [(Int, Float)] {
        let x = i % wide, z = i / wide
        return [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)].compactMap { a, b in
            guard x + a >= 0, x + a < wide, z + b >= 0, z + b < deep, open[i + b * wide + a], a == 0 || b == 0 || open[i + a] && open[i + b * wide] else { return nil }
            return (i + b * wide + a, a == 0 || b == 0 ? 1 : 1.414)
        }
    }

    private func map(to at: V2) -> [Float] {
        var d = [Float](repeating: .infinity, count: wide * deep), edge: [Int] = []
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
