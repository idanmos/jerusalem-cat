import Foundation
import simd

/// Somebody as they are seen: where they are, and what the body does.
struct Figure {
    var position: V3, yaw: Float, size: Float
    var stride: Float = 0, speed: Float = 0, wave: Float = 0, head: Float = 0
    var isOut = true
}

/// People out for a walk on the real footpaths beside a course (`tools/walks.js`). Each has a pace of their own and goes on from path to path;
/// they keep to the right, stop for a look over the park, and turn to the cat when it runs by above them.
struct Passers {
    struct Path { let points: [V3], long: Float }

    private struct Walker {
        var figure: Figure, path: Int, at: Float, back: Bool    // how far along the path, and which way
        let pace, phase: Float, friendly: Bool
        var wait: Float = 0, bored: Float = 0, notice: Float = -1, side = Float.random(in: 0.35...0.8)
        var still = false, homeYaw: Float = 0   // standing with friends in the evening, facing them
    }

    let paths: [Path]
    private let meets: [[(path: Int, at: Float)]]               // what begins or passes near the start and the end of each path
    private var walkers: [Walker] = []
    var figures: [Figure] { walkers.map(\.figure) }

    init?(_ data: Data, count most: Int, night: Bool = false) {
        guard let lines = try? JSONDecoder().decode([[Int]].self, from: data), !lines.isEmpty else { return nil }
        let paths: [Path] = lines.map { q in
            let p = stride(from: 0, to: q.count - 2, by: 3).map { V3(Float(q[$0]), Float(q[$0 + 1]), Float(q[$0 + 2])) / 100 }
            return Path(points: p, long: Passers.step * Float(p.count - 1))
        }
        self.paths = paths
        meets = paths.indices.flatMap { i in [paths[i].points.first!, paths[i].points.last!].map { end in
            paths.indices.compactMap { j -> (path: Int, at: Float)? in
                guard j != i, let k = paths[j].points.indices.min(by: { simd_length(paths[j].points[$0] - end) < simd_length(paths[j].points[$1] - end) }), simd_length(paths[j].points[k] - end) < 3 else { return nil }
                return (j, Passers.step * Float(k))
            }
        } }
        let all = paths.reduce(0) { $0 + $1.long }
        let every: Float = night ? 12 : 40   // the evening market is fuller than a park path, and slower
        for i in 0..<min(most, Int(all / every)) {                  // spread over all the paths alike
            var at = all * (Float(i) + .random(in: 0...1)) / Float(min(most, Int(all / every))), path = 0
            while path < paths.count - 1, at > paths[path].long { at -= paths[path].long; path += 1 }
            var w = Walker(figure: Figure(position: .zero, yaw: 0, size: .random(in: 0.96...1.04)), path: path, at: min(at, paths[path].long), back: .random(),
                           pace: night ? .random(in: 0.7...1.0) : .random(in: 1...1.4), phase: .random(in: 0...6), friendly: .random(in: 0...1) < 0.6)
            let (p, way) = place(w)
            w.figure.position = p; w.figure.yaw = atan2(-way.x, -way.y); w.figure.stride = w.phase
            walkers.append(w)
        }
        if night {   // small groups standing talking beside the way, as outside a bar; one holds a glass up now and then
            var spot: Float = 20
            while spot < all - 10 {
                var at = spot, path = 0
                while path < paths.count - 1, at > paths[path].long { at -= paths[path].long; path += 1 }
                var seed = Walker(figure: Figure(position: .zero, yaw: 0, size: 1), path: path, at: min(at, paths[path].long), back: false, pace: 0, phase: 0, friendly: true)
                seed.side = 1.1
                let (centre, way) = place(seed)
                let aside = V3(-way.y, 0, way.x)
                for k in 0..<(2 + Int.random(in: 0...1)) {
                    let angle = Float(k) * 2.1 + .random(in: 0...0.7)
                    var w = Walker(figure: Figure(position: centre + aside * (cos(angle) * 0.55) + V3(way.x, 0, way.y) * (sin(angle) * 0.55), yaw: 0, size: .random(in: 0.96...1.04)),
                                   path: path, at: seed.at, back: false, pace: 0, phase: .random(in: 0...6), friendly: true)
                    w.still = true
                    let to = centre - w.figure.position
                    w.homeYaw = atan2(-to.x, -to.z); w.figure.yaw = w.homeYaw; w.figure.stride = w.phase
                    walkers.append(w)
                }
                spot += .random(in: 38...55)
            }
        }
    }

    private static let step: Float = 2                           // between two points of a path, about

    /// Where somebody is, a little to the right of the middle, and which way they go.
    private func place(_ w: Walker) -> (V3, V2) {
        let p = paths[w.path].points, t = min(max(0, w.at / Passers.step), Float(p.count - 1)), i = min(Int(t), p.count - 2)
        var way = V2(p[i + 1].x - p[i].x, p[i + 1].z - p[i].z)
        way *= (w.back ? -1 : 1) / simd_length(way)
        return (p[i] + (p[i + 1] - p[i]) * (t - Float(i)) + V3(-way.y, 0, way.x) * w.side, way)
    }

    mutating func update(_ dt: Float, time: Float, cat: V3) {
        for i in walkers.indices {
            var w = walkers[i], f = w.figure
            let to = V2(cat.x - f.position.x, cat.z - f.position.z), near = simd_length(to)
            guard near < 130 else { continue }                   // who is far away waits for the cat to come
            w.bored -= dt
            if w.notice < 0, w.bored < 0, near < 13 { w.notice = 0 }
            var top = w.pace, look = sin(time * 0.6 + w.phase) * 0.3, waving: Float = 0
            var (goal, way) = place(w)
            var yaw = atan2(-way.x, -way.y)
            if w.still { goal = f.position; yaw = w.homeYaw; top = 0; waving = sin(time * 0.23 + w.phase) > 0.72 ? 0.25 : 0 }   // talking, a glass raised now and then
            if w.notice >= 0 {                                   // a cat with a red cape does not pass every day
                w.notice += dt; top = 0; yaw = atan2(-to.x, -to.y)
                look = clamp(turn(from: f.yaw, to: yaw), -1, 1)
                waving = w.friendly && w.notice > 0.6 && w.notice < 3 ? 1 : 0
                if w.notice > 4 || near > 17 { w.notice = -1; w.bored = .random(in: 20...40) }
            } else if w.wait > 0 {
                w.wait -= dt; top = 0; yaw = f.yaw
            }
            for (j, o) in walkers.enumerated() where j != i {    // nobody walks into the back of somebody else
                let d = V2(o.figure.position.x - f.position.x, o.figure.position.z - f.position.z), l = simd_length(d)
                if l < 0.8 { let off = l > 0.05 ? d / l : V2(-way.y, way.x) * (i < j ? 1 : -1); goal -= V3(off.x, 0, off.y) * (0.8 - l) * 1.6 } // arm's length
                if l < 1.3, simd_dot(d, way) > 0.6 * l, o.back == w.back || o.path != w.path { top = min(top, o.figure.speed * 0.8) }
            }
            f.speed += (top - f.speed) * ease(5, dt)
            w.at += f.speed * dt * (w.back ? -1 : 1)
            if w.at < 0 || w.at > paths[w.path].long {           // the end of a path: on to one that meets it, or a look around and back
                let next = meets[w.path * 2 + (w.back ? 0 : 1)]
                if next.isEmpty { w.at = min(max(0, w.at), paths[w.path].long); w.back.toggle(); w.wait = .random(in: 3...9) }
                else {
                    let n = next.randomElement()!, long = paths[n.path].long
                    w.path = n.path; w.at = n.at; w.back = n.at > long * 0.8 ? true : n.at < long * 0.2 ? false : .random()
                }
            }
            let step = (goal - f.position) * ease(4, dt), long = simd_length(step)
            f.position += step * min(1, 2 * dt / max(long, 1e-5)) * (top > 0 || f.speed > 0.1 ? 1 : 0)
            f.yaw += turn(from: f.yaw, to: yaw) * ease(4, dt)
            f.stride += f.speed * dt * 4.1 / f.size
            f.wave += (waving - f.wave) * ease(6, dt)
            f.head += (look - f.head) * ease(5, dt)
            w.figure = f; walkers[i] = w
        }
    }
}
