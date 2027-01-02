import Foundation
import simd

/// What the cat can stand on, climb and bump into: the ground, the houses and the crates.
final class Place {
    struct House: Decodable {
        let p: [V2]          // outline: x to the east, z to the south
        let top: Float
        let rim: Float       // the low wall around a flat roof
        let tris: [[V3]]     // a tiled roof
        var centre: V2 { p.reduce(.zero, +) / Float(p.count) }
        var full: Float { top + rim }
    }
    struct Wall { let normal: V2, top: Float; var thing = false }   // a thing: a crate, a garden wall; what is only in the way has its top at the feet
    /// A tree that would carry a cat: where it stands, the ground there, how thick the trunk is,
    /// how high its fork or a thick branch is, and how wide a seat that fork makes.
    struct Tree { let at: V2, base: Float, trunk: Float, fork: Float, seat: Float }
    private struct Ground: Decodable { let x, z: Float; let n: Int; let m: Int?; let step: Float?; let h: [Float] }
    private struct File: Decodable { let ground: Ground; let houses: [House]; let solids: [[Float]]; let streets: [V2]; let doors: [[Float]]?; let trees: [[Float]]?; let bounds: [Float]?; let blocks, niches: [[Float]]? }
    /// A thing as it is drawn (tools/solids.py): an upright body with a level or a sloping top, on the ground, on a roof or on another one.
    /// What does not carry a cat, a pot or a gas bottle, it slips off.
    private struct Block {
        let p: [V2], top, thick: Float, tilt: V2, carries: Bool      // `top` over the middle; no thickness is a floor that lies on another body
        let middle, low, high, long: V2, half: Float                 // `long`: the way of its longest side, `half` as far as it goes from the middle
        var crown: Float?                                            // the coping on it, where a cat that climbs it comes out
        let sheer: Bool                                              // a fence or a net, 3 cm thick: one sees through it, and the eye passes
        init(_ s: [Float]) {
            (top, thick, tilt, carries) = (s[0], s[1], [s[2], s[3]], s[4] > 0)
            p = stride(from: 5, to: s.count - 1, by: 2).map { [s[$0], s[$0 + 1]] }
            middle = p.reduce(.zero, +) / Float(p.count); low = p.reduce(p[0], simd_min); high = p.reduce(p[0], simd_max)
            let sides = p.indices.map { [p] in p[($0 + 1) % p.count] - p[$0] }
            let long = simd_normalize(sides.max { simd_length_squared($0) < simd_length_squared($1) }!), reach = p.map { [middle] in simd_dot($0 - middle, long) }
            self.long = long; half = min(reach.max()!, -reach.min()!)
            sheer = thick > 1 && half > 0.4 && p.allSatisfy { [middle] in abs(($0.x - middle.x) * long.y - ($0.y - middle.y) * long.x) < 0.025 }
        }
        func height(_ q: V2) -> Float { top + simd_dot(tilt, q - middle) }
        func near(_ q: V2, _ r: Float) -> Bool { q.x > low.x - r && q.x < high.x + r && q.y > low.y - r && q.y < high.y + r }
        /// Whether a point is over it. What carries nobody reaches 2 cm farther: a cat does not fall through the slit between two pots.
        func under(_ q: V2) -> Bool { near(q, 0.02) && (Place.inside(p, q) || !carries && Place.nearest(p, q).distance < 0.02) }
        /// The outline of what of it stands between two heights: all, or the part of a slope.
        func part(over y: Float, under head: Float) -> [V2] {
            if tilt == .zero { return top > y && top - thick < head ? p : [] }
            var shape = p
            for (way, limit) in [(tilt, y - top), (-tilt, top - thick - head)] {
                let d = shape.map { simd_dot(way, $0 - middle) - limit }
                shape = shape.indices.flatMap { i -> [V2] in
                    let j = (i + 1) % shape.count, cross = shape[i] + (shape[j] - shape[i]) * (d[i] / (d[i] - d[j]))
                    return (d[i] >= 0 ? [shape[i]] : []) + (d[i] * d[j] < 0 ? [cross] : [])
                }
                if shape.count < 3 { return [] }
            }
            return shape
        }
    }
    /// The recess of a window or a door: between two heights the wall of its house goes round it.
    private struct Niche { let from, to: Float, middle: V2, wide: Float, shape: [V2] }

    static let tall: Float = 0.26  // the back of a cat: what is higher, it passes beneath
    static let reach: Float = 46   // the heart of the place: who lives there stays this close to the middle
    /// Where the cat may go: [west, east, north, south]. Nahlaot alone is the disc of `reach`;
    /// joined to the market across Agrippas Street, the place says so in its file and the cat
    /// walks the seam with no loading screen between. The middle stays in Nahlaot, so the
    /// painted map, the baked ground light and every saved place keep their numbers.
    let bounds: [Float]
    let bounded: Bool   // the file said where the cat may go; without it, the old disc of `reach`
    let streets: [V2]
    let doors: [[Float]]           // the step before each door, and the way it looks
    private let ground: Ground
    /// Read-only collision footprints shared with the exploration map.
    let houses: [House]
    private let solids: [[Float]]                    // what stands in the street: place, radius, and for a thing to stand on its height
    let trees: [Tree]
    private var blocks: [Block] = [], niches: [Int: [Niche]] = [:]
    // Legacy seat exports use three discs 50 cm apart for a continuous 144 x 40 cm plank.
    private struct Seat {
        let center, axis: V2
        let top: Float
        func covers(_ point: V2) -> Bool {
            let v = point - center
            return abs(simd_dot(v, axis)) <= 0.72 && abs(v.x * axis.y - v.y * axis.x) <= 0.2
        }
    }
    private var seats: [Seat] = []
    private var seatSamples = Set<Int>()
    var ledges: CourtyardLedges?
    struct Landing {
        let goal: V3, facing: V2
        let compact: Bool
        var clearance: Float = 0
        var crest: Float? = nil
    }

    /// A wall-backed seat is too shallow to face the wall. Keep the whole
    /// body on the plank and pick the direction closest to the approach.
    func furnitureLanding(from start: V3, approach: V2, deliberate: Bool, speed: Float = 0, touchdown: Float? = nil, narrow: Bool = false) -> Landing? {
        let here = V2(start.x, start.z), roof = touchdown == nil ? lid(here, over: start.y + 0.1) : .infinity
        let reach: Float = deliberate ? 1.24 + speed * 0.08 : 0.82 // at a run it leaps from further away
        var best: Landing?
        var nearest: Float = touchdown == nil ? reach + 0.001 : 0.245
        func consider(_ center: V2, top: Float, axis: V2, width: Float, clearance: Float = 0) {
            let delta = center - here
            let distance = simd_length(delta)
            let toward = simd_dot(delta, approach)
            guard distance < nearest, touchdown != nil || toward > 0.01, top + 0.2 < roof,
                  abs(delta.x * approach.y - delta.y * approach.x) <= width,
                  abs(walkingFloor(center, below: top + 0.05) - top) < 0.015 else { return }
            let facing = simd_dot(axis, approach) < -0.001 ? -axis : axis
            guard supportsPaws(at: center, top: top, facing: facing) else { return }
            for d: Float in [-0.29, 0, 0.30] {
                let end = center + facing * d
                if blocked([end.x, top + 0.16, end.y]) { return }
            }
            nearest = distance
            best = Landing(goal: V3(center.x, top, center.y), facing: facing, compact: true, clearance: clearance)
        }
        // A top too narrow to stand across, a sill, a cabinet, the drum of a boiler: along it, clear of the wall behind it.
        if narrow {
            let a = patch(here - (reach - 0.4)), z = patch(here + (reach - 0.4))
            for x in a.x...z.x { for y in a.y...z.y { for i in blockNet[[x, y]] ?? [] where blocks[i].carries && blocks[i].tilt == .zero {
                let b = blocks[i], axis = b.long, normal = V2(-axis.y, axis.x), delta = b.middle - here, rise = b.top - start.y
                guard touchdown.map({ abs(b.top - $0) < 0.03 }) ?? (rise > 0.14 && rise < Walker.leap) else { continue }
                let across = simd_dot(approach, normal), t = abs(across) > 0.1 ? clamp(simd_dot(delta, normal) / across, 0, reach) : reach, room = max(0, b.half - 0.3)
                let stand = b.middle + axis * clamp((touchdown == nil ? t : 0) * simd_dot(approach, axis) - simd_dot(delta, axis), -room, room)
                var clear = V3(stand.x, b.top, stand.y)
                push(&clear, radius: girth([stand.x, stand.y], at: b.top), step: Walker.step)
                consider([clear.x, clear.z], top: b.top, axis: axis, width: 0.34)
            } } }
            return best
        }
        for seat in seats {
            let rise = seat.top - start.y
            let delta = seat.center - here
            guard simd_dot(delta, delta) < 2.1 else { continue }
            if let level = touchdown {
                guard abs(seat.top - level) < 0.01, seat.covers(here) else { continue }
            } else if rise <= 0.14 || rise > 0.56 { continue }
            let axis = seat.axis
            let normal = V2(-axis.y, axis.x)
            let across = simd_dot(approach, normal)
            let depth = simd_dot(delta, normal)
            let along = simd_dot(approach, axis)
            // Project onto the plank, including oblique approaches at either end.
            let t = abs(across) > 0.1 ? clamp(depth / across, 0, reach) : reach
            let offset = clamp((touchdown == nil ? t : 0) * along - simd_dot(delta, axis), -0.40, 0.40)
            let facing = abs(along) < 0.001 && offset > 0 ? -axis : axis
            consider(seat.center + axis * offset, top: seat.top, axis: facing, width: 0.34)
        }
        for prop in props {
            guard let height = prop.supportHeight else { continue }
            let top = prop.at.y + height, rise = top - start.y
            let center = V2(prop.at.x, prop.at.z), delta = center - here
            guard simd_dot(delta, delta) <= reach * reach else { continue }
            if let level = touchdown {
                guard abs(top - level) < 0.01 else { continue }
            } else if rise <= 0.14 || rise > (deliberate ? 1.2 : 1.0) { continue }
            // Across the chair, clear of its back. Along the long axis of a crate.
            let axis = prop.kind == .tank ? approach : V2(cos(prop.yaw), -sin(prop.yaw))
            // From behind, the paws must also clear the slatted chair back.
            let behind = simd_dot(delta, V2(sin(prop.yaw), cos(prop.yaw))) > 0.12
            let clearance: Float = prop.kind == .chair && behind ? 0.40 : 0
            consider(center, top: top, axis: axis, width: prop.kind.half.x + 0.05, clearance: clearance)
        }
        // A sill: stand where the body fits beside the house, and along it.
        if deliberate || touchdown != nil {
            for i in things(here) where solids[i].count > 4 && solids[i][4] > Walker.step && !seatSamples.contains(i) {
                let s = solids[i], top = s[1] + s[4], rise = top - start.y
                guard touchdown.map({ abs(top - $0) < 0.01 }) ?? (rise > 0.14 && rise < 1.4) else { continue }
                var stand = V3(s[0], top, s[2])
                push(&stand, radius: Walker.radius, step: Walker.step)
                var beside = stand
                guard let n = push(&beside, radius: Walker.radius + 0.1, step: Walker.step)?.normal else { continue }
                consider([stand.x, stand.z], top: top, axis: [-n.y, n.x], width: 0.25)
            }
        }
        return best
    }

    /// Check the four paw pads, not just the projection of the belly.
    func supportsPaws(at center: V2, top: Float, facing: V2) -> Bool {
        let side = V2(-facing.y, facing.x) * 0.055, tilt = self.tilt(center, at: top)
        for offset: Float in [-0.12, 0.12] {
            for paw in [facing * offset + side, facing * offset - side] {
                let there = top + simd_dot(tilt, paw)
                if abs(walkingFloor(center + paw, below: there + 0.04) - there) > 0.045 { return false }
            }
        }
        return true
    }

    /// Where a cat that stops gathers itself: the nearest place, and the way it faces there, with its paws and its rump on the top.
    /// Nil if it is well as it stands, or if the top is too small for all of it.
    func rest(from here: V2, top: Float, facing: V2) -> (at: V2, facing: V2)? {
        // 7 cm more than the body itself: the rounds reach so far past what is drawn
        let tilt = self.tilt(here, at: top)
        func carries(_ p: V2, _ way: V2) -> Bool {
            let side = V2(-way.y, way.x) * 0.05
            for along: Float in [0.17, -0.21] { for paw in [p + way * along + side, p + way * along - side] {
                let there = top + simd_dot(tilt, paw - here)
                if abs(walkingFloor(paw, below: there + 0.04) - there) >= 0.045 { return false }
            } }
            return true
        }
        func room(_ p: V2, _ way: V2) -> Bool { [Float(0.29), 0, -0.28].allSatisfy { !blocked([p.x + way.x * $0, top + 0.16 + simd_dot(tilt, p + way * $0 - here), p.y + way.y * $0]) } }
        if carries(here, facing) { return nil }
        let axis = block(here, at: top).map { simd_dot($0.long, facing) < 0 ? -$0.long : $0.long }          // along a sill, whichever way it came
        for far in stride(from: axis == nil ? Float(0.04) : 0, through: 0.36, by: 0.04) { for k in 0..<(far > 0 ? 16 : 1) {
            let way = V2(sin(Float(k) * .pi / 8), cos(Float(k) * .pi / 8)), p = here + way * far
            if far > 0, carries(p, way), room(p, way) { return (p, way) }
            if let axis { for way in [axis, -axis] where carries(p, way) && room(p, way) { return (p, way) } }
        } }
        return nil
    }

    private var props: [Loose.Thing] = []

    /// Snapshot before locomotion. Physics still uses floor() so a prop cannot support itself.
    func setSupports(_ things: [Loose.Thing]) {
        props.removeAll(keepingCapacity: true)
        for thing in things where thing.supportHeight != nil || thing.kind.fixed { props.append(thing) }
    }

    func walkingFloor(_ p: V2, below ceiling: Float) -> Float {
        var y = floor(p, below: ceiling)
        for thing in props {
            guard let rise = thing.supportHeight else { continue }
            let top = thing.at.y + rise
            guard top <= ceiling, top > y else { continue }
            let v = p - V2(thing.at.x, thing.at.z)
            guard simd_dot(v, v) < 0.16 else { continue }
            let c = cos(thing.yaw), s = sin(thing.yaw)
            let x = v.x * c - v.y * s, z = v.x * s + v.y * c
            if thing.kind == .tank {
                if simd_length(v) <= 0.26 { y = top }
            } else if abs(x) <= thing.kind.half.x && abs(z) <= thing.kind.half.y {
                y = top
            }
        }
        return y
    }

    private var net: [SIMD2<Int32>: [Int]] = [:]
    private var thingNet: [SIMD2<Int32>: [Int]] = [:]
    private let cell: Float = 12

    init(_ data: Data) throws {
        let file = try JSONDecoder().decode(File.self, from: data)
        (ground, houses, solids, streets, doors) = (file.ground, file.houses, file.solids, file.streets, file.doors ?? [])
        trees = (file.trees ?? []).filter { $0.count > 5 }.map { Tree(at: [$0[0], $0[2]], base: $0[1], trunk: $0[3], fork: $0[4], seat: $0[5]) }
        bounded = file.bounds?.count == 4
        bounds = bounded ? file.bounds! : [-Place.reach, Place.reach, -Place.reach, Place.reach]
        let supports = solids.filter { $0.count >= 5 && $0[3] == 0.2 && $0[4] == 0.42 }
        for mid in supports {
            let center = V2(mid[0], mid[2])
            let offsets = supports.compactMap { s -> V2? in
                let d = V2(s[0], s[2]) - center
                return abs(s[1] - mid[1]) < 0.01 && abs(simd_length(d) - 0.5) < 0.01 ? d : nil
            }
            if offsets.count == 2, simd_length(offsets[0] + offsets[1]) < 0.01 {
                for (index, sample) in solids.enumerated() where sample.count >= 5 && sample[3] == 0.2 && sample[4] == 0.42 {
                    if abs(sample[1] - mid[1]) < 0.01 && simd_length(V2(sample[0], sample[2]) - center) < 0.51 {
                        seatSamples.insert(index)
                    }
                }
                seats.append(Seat(center: center, axis: offsets[0] / simd_length(offsets[0]), top: mid[1] + mid[4]))
            }
        }
        blocks = (file.blocks ?? []).filter { $0.count > 10 }.map(Block.init)
        for (i, b) in blocks.enumerated() {
            let a = patch(b.low - 0.5), z = patch(b.high + 0.5)
            for x in a.x...z.x { for y in a.y...z.y { blockNet[[x, y], default: []].append(i) } }
        }
        for i in blocks.indices where !blocks[i].carries {
            let b = blocks[i], over = bodies(b.middle).map { blocks[$0] }.filter { $0.carries && Place.inside($0.p, b.middle) && abs($0.height(b.middle) - $0.thick - b.top) < 0.06 }
            blocks[i].crown = over.map(\.top).max()
        }
        for n in file.niches ?? [] where n.count == 11 && houses.indices.contains(Int(n[0])) {
            let house = Int(n[0]), c = (0..<4).map { V2(n[3 + 2 * $0], n[4 + 2 * $0]) }, p = houses[house].p
            let side = p.indices.min { a, b in Place.nearest([p[a], p[(a + 1) % p.count]], c[0]).distance + Place.nearest([p[a], p[(a + 1) % p.count]], c[3]).distance
                < Place.nearest([p[b], p[(b + 1) % p.count]], c[0]).distance + Place.nearest([p[b], p[(b + 1) % p.count]], c[3]).distance }!
            var shape = p; shape.insert(contentsOf: simd_dot(c[3] - c[0], p[(side + 1) % p.count] - p[side]) > 0 ? c : c.reversed(), at: side + 1)
            niches[house, default: []].append(Niche(from: n[1], to: n[2], middle: (c[0] + c[3]) / 2, wide: simd_length(c[3] - c[0]), shape: shape))
        }
        for (i, h) in houses.enumerated() where blocks.isEmpty || h.rim > 0 || !h.tris.isEmpty {   // a crate that the exporter calls a house is a block
            let low = h.p.reduce(h.p[0]) { simd_min($0, $1) } - 1, high = h.p.reduce(h.p[0]) { simd_max($0, $1) } + 1
            let a = key(low), b = key(high)
            for x in a.x...b.x { for z in a.y...b.y { net[[x, z], default: []].append(i) } }
        }
        for (i, s) in solids.enumerated() where blocks.isEmpty {
            let r = s[3] + 1.2, a = key([s[0] - r, s[2] - r]), b = key([s[0] + r, s[2] + r])
            for x in a.x...b.x { for z in a.y...b.y { thingNet[[x, z], default: []].append(i) } }
        }
    }
    private func things(_ p: V2) -> [Int] { thingNet[key(p)] ?? [] }
    private var blockNet: [SIMD2<Int32>: [Int]] = [:]
    private func patch(_ p: V2) -> SIMD2<Int32> { [Int32((p.x / 2).rounded(.down)), Int32((p.y / 2).rounded(.down))] }
    private func bodies(_ p: V2) -> [Int] { blockNet[patch(p)] ?? [] }                  // within half a metre
    /// The outline of a house as it is at some height: a recess is open.
    private func shape(_ i: Int, _ p: V2, from y: Float, to head: Float) -> [V2] {
        niches[i]?.first { y > $0.from - 0.15 && head < $0.to && simd_length(p - $0.middle) < $0.wide / 2 + 0.4 }?.shape ?? houses[i].p
    }
    /// The tree whose trunk is within `reach` of a point, if one is.
    func tree(near p: V2, reach: Float) -> Tree? { trees.first { simd_length($0.at - p) < $0.trunk + reach } }

    private func key(_ p: V2) -> SIMD2<Int32> { [Int32((p.x / cell).rounded(.down)), Int32((p.y / cell).rounded(.down))] }
    private func around(_ p: V2) -> [Int] { net[key(p)] ?? [] }

    /// Is this point where the cat may go, with `margin` to spare from the edge of the place?
    func inside(_ p: V2, margin: Float = 0) -> Bool {
        p.x > bounds[0] + margin && p.x < bounds[1] - margin && p.y > bounds[2] + margin && p.y < bounds[3] - margin
    }
    /// The nearest edge of the place, and how much room is left before it (negative beyond it).
    func edge(_ p: V2) -> (out: V2, room: Float) {
        if !bounded { let far = simd_length(p); return (p / max(far, 0.01), Place.reach - far) }
        let rooms: [(V2, Float)] = [([-1, 0], p.x - bounds[0]), ([1, 0], bounds[1] - p.x), ([0, -1], p.y - bounds[2]), ([0, 1], bounds[3] - p.y)]
        return rooms.min { $0.1 < $1.1 }!
    }

    func ground(_ p: V2) -> Float {
        let step = ground.step ?? 1, n = ground.n, m = ground.m ?? n
        let u = clamp((p.x - ground.x) / step, 0, Float(n) - 1.001), v = clamp((p.y - ground.z) / step, 0, Float(m) - 1.001)
        let i = Int(u), j = Int(v), a = u - Float(i), b = v - Float(j)
        return lerp(lerp(ground.h[j * n + i], ground.h[j * n + i + 1], a), lerp(ground.h[(j + 1) * n + i], ground.h[(j + 1) * n + i + 1], a), b)
    }

    /// The highest thing to stand on that is not above `y`.
    func floor(_ p: V2, below y: Float) -> Float { floor(p, below: y, eye: false) }
    func floor(_ p: V2, below y: Float, eye: Bool) -> Float {
        var best = ground(p)
        if let top = ledges?.surface(p), top.height <= y { best = max(best, top.height) }
        for seat in seats where seat.top > best && seat.top <= y && seat.covers(p) { best = seat.top }
        for i in around(p) where houses[i].top - 3 < y && houses[i].full + 4 > best && Place.inside(houses[i].p, p) {
            let roof = roof(houses[i], p)
            if roof > best, roof <= y || (!houses[i].tris.isEmpty && houses[i].top < y) { best = roof }
        }
        for i in things(p) where !seatSamples.contains(i) { let s = solids[i]; if s.count > 4, s[3] > 0.12 /* a post at the edge ends there, it carries nobody */, s[1] + s[4] <= y, s[1] + s[4] > best, simd_length(V2(s[0], s[2]) - p) < s[3] + 0.07 { best = s[1] + s[4] } } // a bench, a crate, a sill
        for i in bodies(p) where !(eye && blocks[i].sheer) { let top = blocks[i].height(p); if top > best, top <= y, blocks[i].under(p) { best = top } }
        for t in trees where t.base + t.fork <= y && t.base + t.fork > best && simd_length(t.at - p) < t.seat { best = t.base + t.fork } // the fork of a tree
        return best
    }
    /// The block whose top is under a point, at that height.
    private func block(_ p: V2, at y: Float) -> Block? {
        bodies(p).lazy.map { self.blocks[$0] }.filter { abs($0.height(p) - y) < 0.03 && $0.under(p) }.max { $0.height(p) < $1.height(p) }
    }
    /// How steep it is there, up to the east and up to the south. Only of what is drawn as a block.
    func tilt(_ p: V2, at y: Float) -> V2 { block(p, at: y)?.tilt ?? .zero }
    func carries(_ p: V2, at y: Float) -> Bool { block(p, at: y)?.carries ?? true }
    /// How far its middle keeps from a wall. On a sill that is as wide as it is drawn: 7 cm at the thighs, 9 at a run.
    func girth(_ p: V2, at y: Float) -> Float { block(p, at: y) == nil ? Walker.radius : 0.09 }
    /// On a pot or a gas bottle there is no place to stand: the way off, to the nearest side with room for the whole cat.
    /// Nil in a groove, such as the one between a flower box and the window behind it: there it may stand.
    func slip(_ p: V2, at y: Float, facing: V2) -> V2? {
        guard let b = block(p, at: y), !b.carries else { return nil }
        let ways = b.p.indices.map { i -> (way: V2, far: Float) in
            let a = b.p[i], d = b.p[(i + 1) % b.p.count] - a, out = simd_normalize(V2(d.y, -d.x)) * (simd_dot(V2(d.y, -d.x), a - b.middle) > 0 ? 1 : -1)
            return (out, simd_dot(a - p, out))
        }.sorted { $0.far < $1.far }
        func room(_ side: (way: V2, far: Float), _ end: V2 = .zero, down: Bool = false) -> Bool {
            let q = p + side.way * (side.far + 0.16) + end, from = V3(q.x, down ? walkingFloor(q, below: y) : y, q.y); var to = from
            push(&to, radius: 0.1, step: down ? Walker.step : 0.05)
            return simd_length(to - from) < 0.02
        }
        if ways.prefix(2).allSatisfy({ $0.far < 0.15 && !room($0) }) { return nil }
        let free = ways.filter { side in [.zero, side.way * 0.25].allSatisfy { room(side, $0) && room(side, $0, down: true) } } // on its way down it turns to where it goes
        return (free.first { room($0, facing * 0.21) && room($0, facing * -0.2) } ?? free.first ?? ways.first { room($0) } ?? ways.first)?.way
    }
    /// Whether the whole cat finds room there, whichever way it then faces.
    func room(_ p: V3) -> Bool {
        func moved(_ q: inout V3, _ radius: Float) -> Float { let was = q; push(&q, radius: radius, step: Walker.step, cat: true); return simd_length(q - was) }
        var stand = p
        guard moved(&stand, Walker.radius) < 0.17, moved(&stand, Walker.radius) < 0.02 else { return false } // pushed far away, or to and fro
        return (0..<8).contains { k in [Float(-0.2), 0.21].allSatisfy { var end = stand + V3(sin(Float(k) * .pi / 8), 0, cos(Float(k) * .pi / 8)) * $0; return moved(&end, 0.09) < 0.02 } }
    }
    /// The underside of what is over a point, `within` its rim: a cat that jumps beneath a shelf meets it with its head.
    func lid(_ p: V2, over y: Float, within: Float = 0, eye: Bool = false) -> Float {
        bodies(p).reduce(.infinity) { low, i in
            let b = blocks[i]; guard b.thick > 0, b.near(p, 0), !(eye && b.sheer) else { return low }
            let under = b.height(p) - b.thick
            return under > y && under < low && Place.inside(b.p, p) && (within == 0 || Place.nearest(b.p, p).distance > within) ? under : low
        }
    }

    /// Is this point inside a house?
    func solid(_ p: V3) -> Bool {
        let q = V2(p.x, p.z)
        return around(q).contains { houses[$0].full > p.y && Place.inside(shape($0, q, from: p.y, to: p.y), q) }
    }
    /// Is this point inside anything at all: a house, a thing in the street, a trunk? For the `eye` of the camera a fence is nothing.
    func blocked(_ p: V3, eye: Bool = false) -> Bool { depth(p, eye: eye) > 0 }

    /// How deep a point is inside a house or a thing in the street; 0 outside. For the tests.
    func depth(_ p: V3, eye: Bool = false) -> Float {
        let q = V2(p.x, p.z)
        var deep: Float = 0
        if let top = ledges?.surface(q), p.y < top.height, p.y > top.height - top.thickness {
            deep = min(top.height - p.y, p.y - top.height + top.thickness)
        }
        for i in around(q) where houses[i].full > p.y && houses[i].top > p.y { let walls = shape(i, q, from: p.y, to: p.y); if Place.inside(walls, q) { deep = max(deep, Place.nearest(walls, q).distance) } }
        for i in bodies(q) where blocks[i].near(q, 0) && !(eye && blocks[i].sheer) {
            let b = blocks[i], down = b.height(q) - p.y
            if down > 0, down < b.thick, Place.inside(b.p, q) { deep = max(deep, min(down, b.thick - down, Place.nearest(b.p, q).distance)) }
        }
        for i in things(q) { let s = solids[i]; if p.y > s[1] - 0.5, p.y < s[1] + (s.count > 4 ? s[4] : 1.3) { deep = max(deep, s[3] - simd_length(V2(s[0], s[2]) - q)) } }
        for t in trees where p.y > t.base - 0.5 && p.y < t.base + t.fork { deep = max(deep, t.trunk - simd_length(t.at - q)) }
        return deep
    }
    /// Where a body can walk against something: around every thing in the street, and along the walls of the houses.
    var bumps: [(at: V2, name: String)] {
        (blocks.isEmpty ? solids : []).map { (V2($0[0], $0[2]), $0.count > 4 ? "bench" : "thing") }
            + blocks.filter { b in b.thick > 0 && abs(b.top - b.thick - ground(b.middle)) < 0.4 && b.top > ground(b.middle) + Walker.step }.map { ($0.middle, $0.carries ? "bench" : "thing") }
            + trees.map { ($0.at, "tree") }
            + houses.filter { blocks.isEmpty || $0.rim > 0 || !$0.tris.isEmpty }.flatMap { h in h.p.indices.flatMap { i in let a = h.p[i], b = h.p[(i + 1) % h.p.count]; return [(a, "corner"), ((a + b) / 2, "wall")] } }
    }

    /// Is there room to stand for a body this wide?
    func open(_ p: V2, wide r: Float) -> Bool {
        let y = ground(p) + 0.35
        if things(p).contains(where: { let s = solids[$0]; return abs(s[1] - y) < 1.5 && simd_length(V2(s[0], s[2]) - p) < s[3] + r }) { return false }
        if trees.contains(where: { abs($0.base - y) < 1.5 && simd_length($0.at - p) < $0.trunk + r }) { return false }
        // what one steps over is not in the way, nor what hangs above the head of a cat and beside a man
        if bodies(p).contains(where: { let b = blocks[$0]; return b.near(p, r) && b.top > y - 0.1 && b.top - b.thick < y + 0.75 && b.thick > 0 && (Place.inside(b.p, p) || Place.nearest(b.p, p).distance < r) }) { return false }
        return ![V2(0, 0), V2(r, 0), V2(-r, 0), V2(0, r), V2(0, -r)].contains { solid([p.x + $0.x, y, p.y + $0.y]) }
    }
    /// The nearest point of a house wall.
    func wall(near p: V2) -> V2? { around([p.x, p.y]).map { Place.nearest(houses[$0].p, p) }.min { $0.distance < $1.distance }?.point }
    /// Is the straight way free?
    func open(from a: V2, to b: V2, wide r: Float) -> Bool {
        let n = max(1, Int(simd_length(b - a) / 0.3))
        return (1...n).allSatisfy { open(a + (b - a) * (Float($0) / Float(n)), wide: r) }
    }

    /// Pushes a round body out of the walls, out of what stands in the street and off a trunk.
    /// Houses and things are settled together, round after round: in a gap narrower than the body
    /// pushing out of one thing alone would push into the next. Gives back the highest wall it touched.
    @discardableResult
    func push(_ p: inout V3, radius: Float, step: Float) -> Wall? { push(&p, radius: radius, step: step, cat: false) }
    /// The eye of the camera, off everything but a fence.
    @discardableResult
    func push(eye p: inout V3, radius: Float) -> Wall? { push(&p, radius: radius, step: 0, cat: false, eye: true) }
    /// A full water tank stops a cat. What lies loose is not stopped by itself.
    @discardableResult
    func push(_ p: inout V3, radius: Float, step: Float, cat: Bool, eye: Bool = false) -> Wall? {
        var hit: Wall?
        for _ in 0..<5 {
            var moved = false
            for i in around([p.x, p.z]) where houses[i].full >= p.y + step {
                let h = houses[i], q = V2(p.x, p.z), walls = shape(i, q, from: p.y, to: p.y + Place.tall), (near, distance) = Place.nearest(walls, q), within = Place.inside(walls, q)
                let onRoof = within && p.y > h.top - 0.3 && distance > 0.12 // past the middle of its low wall, so a nose from outside is not pulled in
                let out = onRoof ? 0.24 + radius - distance : within ? distance + radius : radius - distance
                guard out > 0 else { continue }
                var n = distance > 1e-4 ? (q - near) / distance : [1, 0]
                if within && !onRoof { n = -n }
                p.x += n.x * out; p.z += n.y * out
                moved = true
                if !onRoof, hit == nil || h.full > hit!.top { hit = Wall(normal: n, top: h.full) }
            }
            // Block the exposed edge of a slab, leaving space to pass beneath it.
            if let ledges, p.x > 5, p.x < 10, p.z > -5, p.z < 7 {
                let q = CourtyardLedges.local([p.x, p.z])
                // The shallow terracotta planter in steps.py is fixed to the wall above the bench.
                // Resolve towards the street so a cat cannot be wedged behind its rim.
                if cat, p.y < 0.536, p.y + Place.tall > 0.37 {
                    let sideways = max(0, abs(q.x - 1.119) - 0.12)
                    if sideways < radius, q.y >= 0 {
                        let depth = 0.112 + sqrt(radius * radius - sideways * sideways)
                        if q.y < depth {
                            let shift = CourtyardLedges.out * (depth - q.y)
                            p.x += shift.x
                            p.z += shift.y
                            moved = true
                            continue
                        }
                    }
                }
                for top in ledges.tops where top.kind != .roof && p.y < top.height - step
                    && p.y + 0.26 > top.height - top.thickness {
                    let u = q.x - top.along
                    let dx = top.width / 2 + radius - abs(u)
                    let dz = top.depth + radius - q.y
                    guard dx > 0, dz > 0, q.y >= 0 else { continue }
                    let normal = dx < dz ? CourtyardLedges.along * (u < 0 ? -1 : 1) : CourtyardLedges.out
                    let shift = normal * min(dx, dz)
                    p.x += shift.x
                    p.z += shift.y
                    moved = true
                }
            }
            for i in things([p.x, p.z]) {
                let s = solids[i]
                guard p.y > s[1] - 0.5, p.y < s[1] + (s.count > 4 ? s[4] - step : 1.3) else { continue }
                let d = V2(p.x - s[0], p.z - s[2]), l = simd_length(d), out = s[3] + radius - l
                if out > 0 {
                    let normal = l > 1e-5 ? d / l : V2(1, 0)
                    p.x += normal.x * out; p.z += normal.y * out; moved = true
                    // a bench or a statue base taller than a step is a wall to climb, with its top to land on
                    if s.count > 4, hit == nil || s[1] + s[4] < hit!.top { hit = Wall(normal: normal, top: s[1] + s[4]) } } // the bench before the house wall behind it
            }
            for i in bodies([p.x, p.z]) where blocks[i].thick > 0 && blocks[i].near([p.x, p.z], radius) && !(eye && blocks[i].sheer) {
                let b = blocks[i], q = V2(p.x, p.z), part = b.part(over: p.y + (b.carries ? step : min(step, 0.05)), under: p.y + Place.tall)
                guard part.count > 2 else { continue }
                let (near, distance) = Place.nearest(part, q), within = Place.inside(part, q), out = within ? distance + radius : radius - distance
                guard out > 0 else { continue }
                let n = distance > 1e-4 ? (q - near) / (within ? -distance : distance) : simd_normalize(q - b.middle + V2(1e-4, 0))
                p.x += n.x * out; p.z += n.y * out; moved = true
                let top = b.carries ? b.height(near) : b.crown ?? p.y                           // a pot only stops
                if hit == nil || hit!.top <= p.y || top > p.y && top < hit!.top { hit = Wall(normal: n, top: top, thing: true) } // the bench before the house wall behind it
            }
            for t in trees where p.y > t.base - 0.5 && p.y < t.base + t.fork - 0.35 {
                let d = V2(p.x, p.z) - t.at, l = simd_length(d), out = t.trunk + radius - l
                if out > 0 {
                    let normal = l > 1e-5 ? d / l : V2(1, 0)
                    p.x += normal.x * out; p.z += normal.y * out; moved = true; hit = hit ?? Wall(normal: normal, top: p.y) }
            }
            if cat { for t in props where t.kind.fixed && p.y > t.at.y - 0.3 && p.y < t.at.y + t.kind.height - step {
                let d = V2(p.x - t.at.x, p.z - t.at.z), l = simd_length(d), out = t.reach + radius - l
                if out > 0 {
                    let normal = l > 1e-5 ? d / l : V2(1, 0)
                    p.x += normal.x * out; p.z += normal.y * out; moved = true; hit = hit ?? Wall(normal: normal, top: p.y) }
            } }
            if !moved { break }
        }
        return hit
    }
    /// The house that a thing in the way stands before.
    func wall(behind p: V3, _ n: V2) -> Wall? {
        let q = V2(p.x, p.z), all = around(q).filter { houses[$0].full > p.y + 1 }.map { (top: houses[$0].full, at: Place.nearest(houses[$0].p, q)) }
        guard let near = all.min(by: { $0.at.distance < $1.at.distance }), near.at.distance < 0.8, near.at.distance > 0.01 else { return nil }
        let out = (q - near.at.point) / near.at.distance
        return simd_dot(out, n) > 0.5 ? Wall(normal: out, top: near.top) : nil
    }
    /// How far a climber has to come out of its wall, or may go back in, for what sticks out between its paws and just over its head.
    /// It comes out no faster than it goes up: round an air conditioner it begins earlier than round a sill.
    func berth(_ p: V3, _ n: V2, radius: Float, tall: Float) -> Float? {
        if blocks.isEmpty { return nil }
        let q = V2(p.x, p.z), wall = around(q).filter { houses[$0].full > p.y }.map { Place.nearest(houses[$0].p, q).distance }.min() ?? radius
        let back = min(0, radius - wall), ways = stride(from: Float(0), through: 0.8, by: 0.02)
        func meets(_ b: Block, _ far: Float) -> Bool { Place.inside(b.p, q + n * far) || Place.nearest(b.p, q + n * far).distance < radius - 0.02 }
        let out = bodies(q).map { blocks[$0] }.filter { b in
            let over = b.top - b.thick - p.y - tall
            return b.thick > 0 && b.near(q, 1) && b.top > p.y + 0.02 && (over < 0 || over < 0.8 && over < ways.first { !meets(b, $0) } ?? 0.8)
        }
        func free(_ far: Float) -> Bool { !out.contains { meets($0, far) } }
        if !free(0) { return ways.first(where: free) ?? 0 }
        return stride(from: -0.02, through: back, by: -0.02).first { !free($0) }.map { $0 + 0.02 } ?? back // to the wall, but not through what stands before it
    }
    /// Whether a climber comes out from under all that hangs over it on this wall, as far out as `berth` takes it: from under a sill or an awning, not from under a balcony.
    func clear(_ p: V3, _ n: V2, radius: Float, tall: Float, to top: Float) -> Bool {
        let q = V2(p.x, p.z), over = bodies(q).map { blocks[$0] }.filter { $0.thick > 0 && $0.near(q, 1) && $0.top - $0.thick > p.y + Place.tall && $0.top - $0.thick < top }
        if over.isEmpty { return true }
        let from = min(0, radius - (around(q).filter { houses[$0].full > p.y }.map { Place.nearest(houses[$0].p, q).distance }.min() ?? radius))
        return stride(from: p.y, to: top, by: 0.2).allSatisfy { y in
            let out = over.filter { $0.top > y + 0.02 && $0.top - $0.thick < y + tall }
            return stride(from: from, through: from + 0.8, by: 0.02).contains { far in !out.contains { Place.inside($0.p, q + n * far) || Place.nearest($0.p, q + n * far).distance < radius - 0.02 } }
        }
    }

    private func roof(_ h: House, _ p: V2) -> Float {
        for t in h.tris {
            let (a, b, c) = (t[0], t[1], t[2]), d = (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
            if abs(d) < 1e-9 { continue }
            let u = ((b.z - c.z) * (p.x - c.x) + (c.x - b.x) * (p.y - c.z)) / d, v = ((c.z - a.z) * (p.x - c.x) + (a.x - c.x) * (p.y - c.z)) / d
            if u >= -0.01, v >= -0.01, u + v <= 1.01 { return u * a.y + v * b.y + (1 - u - v) * c.y }
        }
        return h.rim > 0 && Place.nearest(h.p, p).distance < 0.24 ? h.full : h.top
    }

    static func inside(_ shape: [V2], _ p: V2) -> Bool {
        var answer = false, j = shape.count - 1
        for i in shape.indices {
            let a = shape[i], b = shape[j]
            if (a.y > p.y) != (b.y > p.y), p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x { answer.toggle() }
            j = i
        }
        return answer
    }

    static func nearest(_ shape: [V2], _ p: V2) -> (point: V2, distance: Float) {
        var best = (point: p, distance: Float.greatestFiniteMagnitude)
        for i in shape.indices {
            let a = shape[i], d = shape[(i + 1) % shape.count] - a, q = a + d * clamp(simd_dot(p - a, d) / max(simd_dot(d, d), 1e-9)), l = simd_length(p - q)
            if l < best.distance { best = (q, l) }
        }
        return best
    }
}
