import Foundation
import simd

/// The hero's cape: in a glide the kerchief unrolls into a long red cape, tied at the neck. It lies over the back as the back bends,
/// and past the hips it is free in the wind. The shape comes from the web game (cape.js); new here is that it follows the spine and swings into a turn.
struct Cape {
    /// Folded shoulder cloth for the hero, with a kerchief option for the original silhouette.
    enum Cut { case shoulder, kerchief }
    var cut: Cut = .kerchief
    /// Fraction of the kerchief tail tucked under the visible cloth.
    var tucked: Float { cut == .shoulder ? max(0.62, open) : open }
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

    /// Resting profile measured from the hero mesh in cat.body, with clearance for the combed coat.
    /// - Parameter z: Distance along the spine in decimetres.
    /// - Returns: Height of the folded cloth in model coordinates.
    private static func shoulderHeight(_ z: Float) -> Float {
        2.645 + 0.18 * (1 - smooth(-1.25, 0.12, z)) + 0.29 * (1 - smooth(-1.45, -1.03, z))
    }

    /// Fit the inner edge under the scarf, using the neck and chest weights measured in cat.body.
    /// - Parameters:
    ///   - u: Signed width coordinate from left to right.
    ///   - distance: Distance behind the seam in model decimetres.
    ///   - chest: Chest transform in the caller's world.
    ///   - neck: Neck transform in the same world.
    /// - Returns: A skinned point at the start of the shoulder panel.
    private static func collarSeam(_ u: Float, distance: Float, chest: float4x4, neck: float4x4) -> V3 {
        let square = u * u
        let rise = 2.974 + 0.008 * u - 0.09 * square - 0.055 * square * square * square
        let depth = -1.237 - 0.05 * square - 0.012 * u
        let point = V3(u * (0.33 + 0.24 * distance), rise - 0.36 * distance, depth + 0.73 * distance)
        let weight = 0.62 + 0.26 * smooth(0, 0.7, abs(u))
        return simd_mix(chest.point(point), neck.point(point), V3(repeating: weight))
    }

    /// `floor` and `push` keep the free cloth out of the ground and the walls, in the
    /// caller's own metres; without them it still keeps off the body.
    mutating func update(_ dt: Float, _ pose: CatPose, gliding: Bool,
                         floor: (V3) -> Float = { _ in -1e6 }, push: (inout V3) -> Void = { _ in }) {
        time += dt
        open += ((gliding ? 1 : 0) - open) * ease(gliding ? 3.5 : 8, dt) // unrolls, does not pop
        guard cut == .shoulder || open > 0.04 else { points.removeAll(keepingCapacity: true); return }
        drift += (pose.trail - drift) * ease(5, dt)
        let length = cut == .shoulder ? lerp(0.34, 1, open) : open
        let folded = cut == .shoulder ? 1 - open : 0
        let t = time, chest = pose.body * pose.skin[2], hips = pose.body * pose.skin[0], n = Cape.across + 1
        let neck = pose.body * pose.skin[3]
        var place = [V3](); place.reserveCapacity(n * (Cape.along + 1))
        for j in 0...Cape.along {
            let v = Float(j) / Float(Cape.along), z = -1.42 + 5.3 * v * length, free = max(0, v - 0.4) / 0.6 * open
            let wide = lerp(0.4, 0.72, 1 - pow(1 - v, 1.7)) * (1 - 0.35 * smooth(0.8, 1, v)) * lerp(0.6, 1, length), drop = lerp(0.5, 0.3, v), follow = smooth(-0.6, 1, z) // a kerchief cape, not a sail: the hem narrows, no square corners
            // Blend by physical distance so unrolling the hem cannot slide the neckline.
            let distance = z + 1.42
            let seam = cut == .shoulder ? 1 - smooth(0, 0.62, distance) : 0
            for i in 0...Cape.across {
                let u = Float(i) / Float(Cape.across) * 2 - 1
                let wave = free * (0.38 * sin(t * 5 - v * 7 + u * 2.2) + 0.14 * sin(t * 9 - v * 12 - u * 3.4)) - 0.12 * (1 - u * u) * free + 0.02 * sin(t * 7 - v * 9) * v // the sheet folds and ripples across, it does not flap as one board
                // Short folds follow the shoulder and relax as the gliding fabric stretches.
                let fold = folded * smooth(0, 0.23, v)
                // Fan the pleats from the neck. The tucked layers widen around the shoulder blades.
                let gather = 1 - smooth(0.08, 0.76, v)
                let crease = fold * ((0.05 + 0.031 * gather) * cos(10 * u + 2.4 * v) + 0.021 * sin(17 * u - 6 * v))
                let height = lerp(2.2 + Cape.high(z), Cape.shoulderHeight(z), folded)
                let fall = lerp(drop, 0.165 + 0.28 * sin(.pi * v * 0.91), folded)
                // Give the combed shoulder fur room under the binding, fading into the tapered hem.
                let allowance = 0.042 * fold * (1 - smooth(0.68, 0.94, v))
                let edge = u * (wide * (1 + 0.21 * fold + 0.16 * folded * gather) + allowance)
                let tuck = fold * (0.034 + 0.048 * smooth(0.75, 1, v) + 0.016 * sin(15 * v + 3 * u))
                let p = V3(edge + free * (0.1 * sin(t * 3 - v * 4) + drift * 1.6 * free), height - u * u * fall + wave * (1 - folded * 0.82) + crease + tuck, z + fold * (0.095 * u - 0.22 * v * u * u))
                var cloth = simd_mix(chest.point(p), hips.point(p), V3(repeating: follow))
                if seam > 0 {
                    let anchor = Self.collarSeam(u, distance: distance, chest: chest, neck: neck)
                    cloth = simd_mix(cloth, anchor, V3(repeating: seam))
                }
                place.append(cloth)
            }
        }
        // the free cloth keeps off the body and tail, out of walls, and above the ground it trails over
        let scale = simd_length(V3(chest.columns.0.x, chest.columns.0.y, chest.columns.0.z))   // decimetres to the caller's metres
        let spineA = chest.point([0, 2.2, -0.6]), spineB = hips.point([0, 2.2, 1.0])
        for k in place.indices where k / n >= 4 {   // the neck rows stay pinned
            var p = place[k]
            let ab = spineB - spineA, t = clamp(simd_dot(p - spineA, ab) / simd_dot(ab, ab))
            let c = spineA + ab * t, d = p - c, l = simd_length(d), r = lerp(0.62, 0.445, folded) * scale
            if l < r, l > 1e-5 { p = c + d / l * r }
            // The folded part is inside the cat's collision envelope.
            if open > 0.04 {
                push(&p)
                p.y = max(p.y, floor(p) + 0.15 * scale)
            }
            place[k] = p
        }
        points = place.indices.map { k in
            let i = k % n, j = k / n
            let a = place[j * n + min(i + 1, n - 1)] - place[j * n + max(i - 1, 0)], b = place[min(j + 1, Cape.along) * n + i] - place[max(j - 1, 0) * n + i]
            let normal = simd_cross(b, a)
            return Point(place: place[k], normal: simd_length_squared(normal) > 1e-16 ? simd_normalize(normal) : [0, 1, 0], uv: [Float(i) / Float(n - 1), Float(j) / Float(Cape.along)])
        }
    }

    /// the same for every picture
    static let indices: [UInt32] = (0..<along).flatMap { j in (0..<across).flatMap { i in
        let a = UInt32(j * (across + 1) + i), b = a + UInt32(across + 1)
        return [a, b, a + 1, a + 1, b, b + 1]
    } }
}
