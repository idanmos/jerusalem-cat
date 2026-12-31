import Foundation
import simd

typealias V2 = SIMD2<Float>
typealias V3 = SIMD3<Float>

func lerp(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
func clamp(_ v: Float, _ low: Float = 0, _ high: Float = 1) -> Float { min(high, max(low, v)) }
func smooth(_ a: Float, _ b: Float, _ v: Float) -> Float { let t = clamp((v - a) / (b - a)); return t * t * (3 - 2 * t) }

/// How much of the way to go in `dt` seconds, so that the pace is the same at 60 and at 120 pictures a second.
func ease(_ rate: Float, _ dt: Float) -> Float { 1 - exp(-rate * dt) }
func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
func clamp(_ v: Double, _ low: Double = 0, _ high: Double = 1) -> Double { min(high, max(low, v)) }
func ease(_ rate: Double, _ dt: Double) -> Double { 1 - exp(-rate * dt) }

/// The angle from `a` to `b`, the short way around.
func turn(from a: Float, to b: Float) -> Float { atan2(sin(b - a), cos(b - a)) }

extension float4x4 {
    init(move p: V3) { self.init(columns: ([1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [p.x, p.y, p.z, 1])) }
    init(scale s: V3) { self.init(diagonal: [s.x, s.y, s.z, 1]) }
    init(_ turn: simd_quatf, at p: V3) { self.init(turn); columns.3 = [p.x, p.y, p.z, 1] }
    /// x, then y, then z, as three.js does it
    init(turnX x: Float, y: Float, z: Float) {
        self.init(simd_quatf(angle: x, axis: [1, 0, 0]) * simd_quatf(angle: y, axis: [0, 1, 0]) * simd_quatf(angle: z, axis: [0, 0, 1]))
    }
    var place: V3 { [columns.3.x, columns.3.y, columns.3.z] }
    func point(_ p: V3) -> V3 { let q = self * SIMD4<Float>(p.x, p.y, p.z, 1); return [q.x, q.y, q.z] }
}

/// 1 for a picture that stands upright, 0 for one that lies on its side. `aspect` is its width through its height
func upright(_ aspect: Double) -> Double { clamp((0.85 - aspect) / 0.35) }
