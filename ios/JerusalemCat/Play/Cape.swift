import Foundation
import simd

/// The hero's cape: in a glide the kerchief unrolls into a long red cape, tied at the neck. It lies over the back as the back bends,
/// and past the hips it is free in the wind. The shape comes from the web game (cape.js); new here is that it follows the spine and swings into a turn.
struct Cape {
    static let across = 14, along = 22
    struct Point { var place, normal: V3; var uv: V2 }   // in the world
    private(set) var points: [Point] = []
    private(set) var open: Float = 0                      // 0 is a kerchief
    private var time: Float = 0, drift: Float = 0

    // the line of the back that it lies on, fur included: how far back, how high above the chest. In decimetres, as the body
    private static let back: [V2] = [[-1.42, 1.02], [-1, 0.83], [-0.4, 0.66], [0.2, 0.56], [1, 0.62], [1.6, 0.66], [2.6, 0.72], [4, 0.62]]
    private static func high(_ z: Float) -> Float {
        let i = min(back.count - 1, max(1, back.firstIndex { $0.x > z } ?? back.count - 1)), a = back[i - 1], b = back[i]
        return lerp(a.y, b.y, clamp((z - a.x) / (b.x - a.x)))
    }

    mutating func update(_ dt: Float, _ pose: CatPose, gliding: Bool) {
        time += dt
        open += ((gliding ? 1 : 0) - open) * ease(gliding ? 3.5 : 8, dt) // unrolls, does not pop
        guard open > 0.04 else { points.removeAll(keepingCapacity: true); return }
        drift += (pose.trail - drift) * ease(5, dt)
        let t = time, chest = pose.body * pose.skin[2], hips = pose.body * pose.skin[0], n = Cape.across + 1
        var place = [V3](); place.reserveCapacity(n * (Cape.along + 1))
        for j in 0...Cape.along {
            let v = Float(j) / Float(Cape.along), z = -1.42 + 5.3 * v * open, free = max(0, v - 0.4) / 0.6
            let wide = lerp(0.42, 0.85, 1 - pow(1 - v, 1.7)) // a kerchief cape, not a sail * lerp(0.6, 1, open), drop = lerp(0.5, 0.3, v), follow = smooth(-0.6, 1, z)
            for i in 0...Cape.across {
                let u = Float(i) / Float(Cape.across) * 2 - 1
                let wave = free * (0.26 * sin(t * 5 - v * 7 + u * 0.7) + 0.09 * sin(t * 9 - v * 12 - u * 2)) + 0.02 * sin(t * 7 - v * 9) * v
                let p = V3(u * wide + free * (0.1 * sin(t * 3 - v * 4) + drift * 1.6 * free), 2.2 + Cape.high(z) - u * u * drop + wave, z)
                place.append(simd_mix(chest.point(p), hips.point(p), V3(repeating: follow)))
            }
        }
        points = place.indices.map { k in
            let i = k % n, j = k / n
            let a = place[j * n + min(i + 1, n - 1)] - place[j * n + max(i - 1, 0)], b = place[min(j + 1, Cape.along) * n + i] - place[max(j - 1, 0) * n + i]
            return Point(place: place[k], normal: simd_normalize(simd_cross(b, a)), uv: [Float(i) / Float(n - 1), Float(j) / Float(Cape.along)])
        }
    }

    /// the same for every picture
    static let indices: [UInt32] = (0..<along).flatMap { j in (0..<across).flatMap { i in
        let a = UInt32(j * (across + 1) + i), b = a + UInt32(across + 1)
        return [a, b, a + 1, a + 1, b, b + 1]
    } }
}
