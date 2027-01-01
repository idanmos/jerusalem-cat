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
    struct Wall { let normal: V2, top: Float }
    /// A low block to walk around or step up on, as a garden bed or a stone planter. Its top may slope along it.
    struct Slab {
        let at: V2, axis: V2, half: V2, from: Float, to: Float   // `half`: along the axis and across it; the height at both ends
        init(_ s: [Float]) { at = [s[0], s[1]]; axis = [s[2], s[3]]; half = [s[4], s[5]]; from = s[6]; to = s[7] }
        func local(_ p: V2) -> V2 { let d = p - at; return [simd_dot(d, axis), d.y * axis.x - d.x * axis.y] }
        func top(_ q: V2) -> Float { lerp(from, to, clamp(q.x / half.x * 0.5 + 0.5)) }
        /// How far outside it a point is; below zero inside.
        func away(_ q: V2) -> Float { let d = V2(abs(q.x), abs(q.y)) - half; return simd_length(simd_max(d, .zero)) + min(max(d.x, d.y), 0) }
        /// The way out of it from there.
        func out(_ q: V2) -> V2 {
            let d = V2(abs(q.x), abs(q.y)) - half, side = V2(q.x < 0 ? -1 : 1, q.y < 0 ? -1 : 1)
            let n = d.x > 0 && d.y > 0 ? simd_normalize(d) * side : d.x > d.y ? V2(side.x, 0) : V2(0, side.y)
            return axis * n.x + V2(-axis.y, axis.x) * n.y
        }
    }
    /// A tree that would carry a cat: where it stands, the ground there, how thick the trunk is,
    /// how high its fork or a thick branch is, and how wide a seat that fork makes.
    struct Tree { let at: V2, base: Float, trunk: Float, fork: Float, seat: Float }
    private struct Ground: Decodable { let x, z: Float; let n: Int; let m: Int?; let step: Float?; let h: [Float] }
    private struct File: Decodable { let ground: Ground; let houses: [House]; let solids: [[Float]]; let streets: [V2]; let doors: [[Float]]?; let trees: [[Float]]?; let slabs: [[Float]]?; let lamps: [[Float]]?; let bounds: [Float]? }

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
    private let houses: [House]
    private let solids: [[Float]]                    // what stands in the street: place, radius, and for a thing to stand on its height
    let trees: [Tree]
    let slabs: [Slab]
    let lamps: [V3]                // the lanterns on the walls and over the doors
    private var slabNet: [SIMD2<Int32>: [Int]] = [:]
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
    private var sills: [Seat] = [], sillNet: [SIMD2<Int32>: [Int]] = [:]   // tops against a house wall, and the way along it
    var ledges: CourtyardLedges?
    struct Landing {
        let goal: V3, facing: V2
        let compact: Bool
        var clearance: Float = 0
        var crest: Float? = nil
    }

    /// A wall-backed seat is too shallow to face the wall. Keep the whole
    /// body on the plank and pick the direction closest to the approach.
    func furnitureLanding(from start: V3, approach: V2, deliberate: Bool, touchdown: Float? = nil) -> Landing? {
        let here = V2(start.x, start.z)
        let reach: Float = deliberate ? 0.94 : 0.82
        var best: Landing?
        var nearest: Float = touchdown == nil ? reach + 0.001 : 0.245
        func consider(_ center: V2, top: Float, axis: V2, width: Float, clearance: Float = 0) {
            let delta = center - here
            let distance = simd_length(delta)
            let toward = simd_dot(delta, approach)
            guard distance < nearest, touchdown != nil || toward > 0.01,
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
        // a sill, or a low wall along a house: too narrow to face the house, so the cat stands along it
        for i in sillNet[key(here)] ?? [] {
            let sill = sills[i], rise = sill.top - start.y
            if let level = touchdown { guard abs(sill.top - level) < 0.01 else { continue } }
            else if rise <= 0.14 || rise > (deliberate ? 1.36 : 0.5) { continue }
            consider(sill.center, top: sill.top, axis: sill.axis, width: 0.24)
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
        return best
    }

    /// Check the four paw pads, not just the projection of the belly.
    func supportsPaws(at center: V2, top: Float, facing: V2) -> Bool {
        let side = V2(-facing.y, facing.x) * 0.055
        for offset: Float in [-0.12, 0.12] {
            let row = center + facing * offset
            if abs(walkingFloor(row + side, below: top + 0.04) - top) > 0.045 ||
               abs(walkingFloor(row - side, below: top + 0.04) - top) > 0.045 { return false }
        }
        return true
    }

    private var props: [Loose.Thing] = []

    /// Snapshot before locomotion. Physics still uses floor() so a prop cannot support itself.
    func setSupports(_ things: [Loose.Thing]) {
        props.removeAll(keepingCapacity: true)
        for thing in things where thing.supportHeight != nil { props.append(thing) }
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
        lamps = (file.lamps ?? []).filter { $0.count > 2 }.map { V3($0[0], $0[1], $0[2]) }
        slabs = (file.slabs ?? []).filter { $0.count > 7 }.map(Slab.init)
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
        for (i, h) in houses.enumerated() {
            let low = h.p.reduce(h.p[0]) { simd_min($0, $1) } - 1, high = h.p.reduce(h.p[0]) { simd_max($0, $1) } + 1
            let a = key(low), b = key(high)
            for x in a.x...b.x { for z in a.y...b.y { net[[x, z], default: []].append(i) } }
        }
        for (i, s) in slabs.enumerated() {
            let r = V2(repeating: simd_length(s.half) + 1.2), a = key(s.at - r), b = key(s.at + r)
            for x in a.x...b.x { for z in a.y...b.y { slabNet[[x, z], default: []].append(i) } }
        }
        for (i, s) in solids.enumerated() {
            let r = s[3] + 1.2, a = key([s[0] - r, s[2] - r]), b = key([s[0] + r, s[2] + r])
            for x in a.x...b.x { for z in a.y...b.y { thingNet[[x, z], default: []].append(i) } }
        }
        for s in solids where s.count > 4 && s[3] == 0.16 {
            let at = V2(s[0], s[2]), top = s[1] + s[4]
            var wall: (out: V2, far: Float)?
            for i in around(at) where houses[i].full > top + 0.3 {
                let (near, far) = Place.nearest(houses[i].p, at), within = Place.inside(houses[i].p, at), signed = within ? -far : far
                guard signed < wall?.far ?? 0.34, far > 1e-4 else { continue }
                wall = ((within ? near - at : at - near) / far, signed)
            }
            guard let wall, wall.far > -0.06 else { continue }
            let r: Float = 1.2, center = at + wall.out * max(0, Place.along - wall.far)   // as far from the wall as its side needs
            let a = key(center - r), b = key(center + r)
            for x in a.x...b.x { for z in a.y...b.y { sillNet[[x, z], default: []].append(sills.count) } }
            sills.append(Seat(center: center, axis: V2(-wall.out.y, wall.out.x), top: top))
        }
    }
    private static let along: Float = Walker.radius + 0.005
    private func things(_ p: V2) -> [Int] { thingNet[key(p)] ?? [] }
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
    func floor(_ p: V2, below y: Float) -> Float {
        var best = ground(p)
        if let top = ledges?.surface(p), top.height <= y { best = max(best, top.height) }
        for seat in seats where seat.top > best && seat.top <= y && seat.covers(p) { best = seat.top }
        for i in around(p) where houses[i].top - 3 < y && houses[i].full + 4 > best && Place.inside(houses[i].p, p) {
            let roof = roof(houses[i], p)
            if roof > best, roof <= y || (!houses[i].tris.isEmpty && houses[i].top < y) { best = roof }
        }
        for i in things(p) where !seatSamples.contains(i) { let s = solids[i]; if s.count > 4, s[1] + s[4] <= y, s[1] + s[4] > best, simd_length(V2(s[0], s[2]) - p) < s[3] + 0.07 { best = s[1] + s[4] } } // a bench, a crate, a sill
        for i in slabNet[key(p)] ?? [] { let s = slabs[i], q = s.local(p); if s.away(q) < 0.03 { let top = s.top(q); if top <= y, top > best { best = top } } }
        for t in trees where t.base + t.fork <= y && t.base + t.fork > best && simd_length(t.at - p) < t.seat { best = t.base + t.fork } // the fork of a tree
        return best
    }

    /// Is this point inside a house?
    func solid(_ p: V3) -> Bool {
        let q = V2(p.x, p.z)
        return around(q).contains { houses[$0].full > p.y && Place.inside(houses[$0].p, q) }
    }
    /// Is this point inside anything at all: a house, a thing in the street, a trunk? For the camera.
    func blocked(_ p: V3) -> Bool { depth(p) > 0 }

    /// How deep a point is inside a house or a thing in the street; 0 outside. For the tests.
    func depth(_ p: V3) -> Float {
        let q = V2(p.x, p.z)
        var deep: Float = 0
        if let top = ledges?.surface(q), p.y < top.height, p.y > top.height - top.thickness {
            deep = min(top.height - p.y, p.y - top.height + top.thickness)
        }
        for i in around(q) where houses[i].full > p.y && houses[i].top > p.y && Place.inside(houses[i].p, q) { deep = max(deep, Place.nearest(houses[i].p, q).distance) }
        for i in things(q) { let s = solids[i]; if p.y > s[1] - 0.5, p.y < s[1] + (s.count > 4 ? s[4] : 1.3) { deep = max(deep, s[3] - simd_length(V2(s[0], s[2]) - q)) } }
        for i in slabNet[key(q)] ?? [] { let s = slabs[i], l = s.local(q); if p.y < s.top(l), p.y > s.top(l) - 1 { deep = max(deep, -s.away(l)) } }
        for t in trees where p.y > t.base - 0.5 && p.y < t.base + t.fork { deep = max(deep, t.trunk - simd_length(t.at - q)) }
        return deep
    }
    /// Where a body can walk against something: around every thing in the street, and along the walls of the houses.
    var bumps: [(at: V2, name: String)] {
        var all: [(at: V2, name: String)] = solids.map { (V2($0[0], $0[2]), $0.count > 4 ? "bench" : "thing") }
        for s in slabs { for k: Float in [-0.8, 0, 0.8] { all.append((s.at + s.axis * (s.half.x * k), "slab")) } }
        for t in trees { all.append((t.at, "tree")) }
        for h in houses { for i in h.p.indices { let a = h.p[i], b = h.p[(i + 1) % h.p.count]; all.append((a, "corner")); all.append(((a + b) / 2, "wall")) } }
        return all
    }

    /// Is there room to stand for a body this wide?
    func open(_ p: V2, wide r: Float) -> Bool {
        let y = ground(p) + 0.35
        if things(p).contains(where: { let s = solids[$0]; return abs(s[1] - y) < 1.5 && simd_length(V2(s[0], s[2]) - p) < s[3] + r }) { return false }
        if (slabNet[key(p)] ?? []).contains(where: { slabs[$0].away(slabs[$0].local(p)) < r }) { return false }
        if trees.contains(where: { abs($0.base - y) < 1.5 && simd_length($0.at - p) < $0.trunk + r }) { return false }
        return ![V2(0, 0), V2(r, 0), V2(-r, 0), V2(0, r), V2(0, -r)].contains { solid([p.x + $0.x, y, p.y + $0.y]) }
    }
    /// Is the straight way free?
    func open(from a: V2, to b: V2, wide r: Float) -> Bool {
        let n = max(1, Int(simd_length(b - a) / 0.3))
        return (1...n).allSatisfy { open(a + (b - a) * (Float($0) / Float(n)), wide: r) }
    }

    /// Pushes a round body out of the walls, out of what stands in the street and off a trunk.
    /// Houses and things are settled together, round after round: in a gap narrower than the body
    /// pushing out of one thing alone would push into the next. Gives back the highest wall it touched.
    @discardableResult
    func push(_ p: inout V3, radius: Float, step: Float) -> Wall? {
        var hit: Wall?
        for _ in 0..<5 {
            var moved = false
            for i in around([p.x, p.z]) where houses[i].full >= p.y + step {
                let h = houses[i], q = V2(p.x, p.z), (near, distance) = Place.nearest(h.p, q), within = Place.inside(h.p, q)
                let onRoof = within && p.y > h.top - 0.3 // inside its low wall, not inside the house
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
            for i in slabNet[key([p.x, p.z])] ?? [] {
                let s = slabs[i], q = s.local([p.x, p.z]), top = s.top(q), out = radius - s.away(q)
                guard out > 0, p.y < top - step, p.y > top - 1 else { continue }
                let n = s.out(q)
                p.x += n.x * out; p.z += n.y * out; moved = true
                if hit == nil || top < hit!.top { hit = Wall(normal: n, top: top) }
            }
            for t in trees where p.y > t.base - 0.5 && p.y < t.base + t.fork - 0.35 {
                let d = V2(p.x, p.z) - t.at, l = simd_length(d), out = t.trunk + radius - l
                if out > 0 {
                    let normal = l > 1e-5 ? d / l : V2(1, 0)
                    p.x += normal.x * out; p.z += normal.y * out; moved = true }
            }
            if !moved { break }
        }
        return hit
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
