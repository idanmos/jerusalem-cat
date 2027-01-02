import Foundation
import simd

/// Local coordinates on the western facade of the kitten's house. Dimensions
/// in metres. These additions are gameplay scenery, not a surveyed elevation.
struct CourtyardLedges {
    enum Kind { case bench, sill, canopy, condenser, roof }
    struct Top {
        let kind: Kind
        let along, height, depth, width, thickness: Float
        init(_ kind: Kind, _ along: Float, _ height: Float, _ depth: Float, _ width: Float, _ thickness: Float) {
            self.kind = kind
            self.along = along
            self.height = height
            self.depth = depth
            self.width = width
            self.thickness = thickness
        }
        var offset: Float { kind == .roof ? -0.72 : depth / 2 }
        func covers(_ local: V2) -> Bool {
            abs(local.x - along) <= width / 2 && abs(local.y - offset) <= depth / 2
        }
    }
    static let origin = V2(8.1, 6)
    static let along = simd_normalize(V2(-1.7, -27.1))
    static let out = V2(along.y, -along.x)
    static func local(_ p: V2) -> V2 {
        let d = p - origin
        return V2(simd_dot(d, along), simd_dot(d, out))
    }
    static func point(_ u: Float, _ depth: Float, _ y: Float) -> V3 {
        let p = origin + along * u + out * depth
        return [p.x, y, p.y]
    }
    static func center(_ t: Top) -> V3 { point(t.along, t.offset, t.height) }

    /// Wall sconce in local metres. The geometry generator reads this anchor too.
    static let lantern = point(0.54, 0.24, 1.79)

    let tops = [
        Top(.bench,     0.78, 0.37, 0.84, 1.34, 0.52),
        Top(.sill,      2.00, 1.34, 0.82, 0.92, 0.16),
        Top(.canopy,    3.20, 2.38, 1.12, 1.26, 0.10),
        Top(.condenser, 4.48, 3.42, 0.84, 1.00, 0.58),
        Top(.sill,      5.66, 4.48, 0.88, 0.94, 0.16),
        Top(.canopy,    6.94, 5.50, 1.16, 1.34, 0.10),
        Top(.sill,      8.26, 6.55, 0.84, 1.12, 0.16),
        Top(.canopy,    9.58, 7.52, 1.10, 1.32, 0.10),
        // A query point only. The original roof supplies its own floor.
        Top(.roof,      9.58, 7.821, 0.86, 1.32, 0)
    ]

    func surface(_ p: V2) -> Top? {
        guard p.x > 5, p.x < 10, p.y > -5, p.y < 7 else { return nil }
        let q = Self.local(p)
        return tops.first { $0.kind != .roof && $0.covers(q) }
    }

    /// The step the next jump leads to: the bench from the yard, and on the way down from the roof its parapet.
    func next(from p: V3, down: Bool) -> Top? {
        let q = Self.local(V2(p.x, p.z)), roof = tops[tops.count - 1]
        func near(_ t: Top) -> Bool { simd_length(q - V2(t.along, t.offset)) < 13 }
        if p.y > roof.height - 0.1 { return down && near(roof) ? roof : nil }
        if let i = tops.firstIndex(where: { $0.covers(q) && abs($0.height - p.y) < 0.1 }) { return down ? (i > 0 ? tops[i - 1] : nil) : tops[i + 1] }
        return !down && p.y < 0.3 && near(tops[0]) ? tops[0] : nil
    }
    /// The middle of the glazed tile on the front of a step. The parapet has one on either side.
    static func tile(_ t: Top, inside: Bool = false) -> V3 {
        switch t.kind {
        case .bench: point(t.along, t.depth - 0.033, t.height - 0.3)
        case .sill, .canopy: point(t.along, t.depth + 0.014, t.height - 0.09)
        case .condenser: point(t.along - 0.3, t.depth + 0.03, t.height - 0.32) // on the side one comes from
        case .roof: point(t.along, inside ? -0.252 : 0.012, 8.03)
        }
    }

    /// Resolve by distance, support and player intent. No automatic chain.
    func landing(from start: V3, aim: V2, press: Bool, standing: Bool, place: Place) -> Place.Landing? {
        guard start.x > 4, start.x < 10, start.z > -6, start.z < 8 else { return nil }
        let here = V2(start.x, start.z)
        let local = Self.local(here)
        let current = tops.first { $0.covers(local) && abs($0.height - start.y) < 0.06 }
        var best: Place.Landing?
        var score = -Float.infinity
        for top in tops {
            let goal = Self.center(top)
            let rise = goal.y - start.y
            let delta = V2(goal.x, goal.z) - here
            let distance = simd_length(delta)
            guard distance > 0.08, abs(rise) > 0.12, abs(rise) <= 1.18 else { continue }
            if let current {
                guard press, distance <= 1.62 else { continue }
                if standing && rise < 0 && current.kind != .roof { continue }
            } else {
                guard top.kind == .bench, rise > 0, distance <= (press ? 1.1 : 0.84) else { continue }
            }
            let facing = delta / distance
            let alignment = simd_dot(aim, facing)
            guard (standing && current != nil) || alignment > 0.55 else { continue }
            let value = alignment + (rise > 0 ? 0.08 : 0)
            guard value > score else { continue }
            let target = V2(goal.x, goal.z)
            guard abs(place.walkingFloor(target, below: goal.y + 0.04) - goal.y) < 0.02,
                  place.supportsPaws(at: target, top: goal.y, facing: facing) else { continue }
            let rim = top.kind == .roof || current?.kind == .roof
            let crest = rim ? Float(8.39) : max(start.y, goal.y) + 0.16
            best = Place.Landing(goal: goal, facing: facing, compact: true, crest: crest)
            score = value
        }
        return best
    }
}
