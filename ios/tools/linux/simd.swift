// The few things of Apple's simd module that Play/ uses, so that it can be compiled and tried on Linux.
import Foundation
public typealias F2 = SIMD2<Float>; public typealias F3 = SIMD3<Float>; public typealias F4 = SIMD4<Float>
public func simd_dot(_ a: F2, _ b: F2) -> Float { (a * b).sum() }
public func simd_dot(_ a: F3, _ b: F3) -> Float { (a * b).sum() }
/// Returns squared length without taking a square root.
public func simd_length_squared(_ a: F2) -> Float { simd_dot(a, a) }
/// Returns squared length for world coordinates and mesh normals.
public func simd_length_squared(_ a: F3) -> Float { simd_dot(a, a) }
public func simd_length(_ a: F2) -> Float { simd_dot(a, a).squareRoot() }
public func simd_length(_ a: F3) -> Float { simd_dot(a, a).squareRoot() }
public func simd_normalize(_ a: F3) -> F3 { a / simd_length(a) }
public func simd_cross(_ a: F3, _ b: F3) -> F3 { [a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x] }
public func simd_min(_ a: F2, _ b: F2) -> F2 { [min(a.x, b.x), min(a.y, b.y)] }
public func simd_max(_ a: F2, _ b: F2) -> F2 { [max(a.x, b.x), max(a.y, b.y)] }
public func simd_clamp(_ v: F2, _ a: F2, _ b: F2) -> F2 { simd_max(a, simd_min(v, b)) }
public func simd_mix(_ a: F3, _ b: F3, _ t: F3) -> F3 { a + (b - a) * t }
public struct simd_quatf {
    public var vector: F4
    public init(vector: F4) { self.vector = vector }
    public init(angle: Float, axis: F3) { let s = sin(angle / 2); vector = [axis.x * s, axis.y * s, axis.z * s, cos(angle / 2)] }
    public init(from a: F3, to b: F3) { let c = simd_cross(a, b), w = 1 + simd_dot(a, b), v: F4 = [c.x, c.y, c.z, w], l = (v * v).sum().squareRoot(); vector = l > 1e-6 ? v / l : [1, 0, 0, 0] }
    public static func * (p: simd_quatf, q: simd_quatf) -> simd_quatf {
        let a = p.vector, b = q.vector
        let x = a.w * b.x + a.x * b.w + a.y * b.z - a.z * b.y, y = a.w * b.y - a.x * b.z + a.y * b.w + a.z * b.x
        let z = a.w * b.z + a.x * b.y - a.y * b.x + a.z * b.w, w = a.w * b.w - a.x * b.x - a.y * b.y - a.z * b.z
        return simd_quatf(vector: [x, y, z, w])
    }
}
public struct float4x4 {
    public var columns: (F4, F4, F4, F4)
    public init(columns: (F4, F4, F4, F4)) { self.columns = columns }
    public init(diagonal d: F4) { columns = ([d.x, 0, 0, 0], [0, d.y, 0, 0], [0, 0, d.z, 0], [0, 0, 0, d.w]) }
    public init(_ q: simd_quatf) {
        let v = q.vector, (x, y, z, w) = (v.x, v.y, v.z, v.w)
        columns.0 = [1 - 2 * (y * y + z * z), 2 * (x * y + z * w), 2 * (x * z - y * w), 0]
        columns.1 = [2 * (x * y - z * w), 1 - 2 * (x * x + z * z), 2 * (y * z + x * w), 0]
        columns.2 = [2 * (x * z + y * w), 2 * (y * z - x * w), 1 - 2 * (x * x + y * y), 0]
        columns.3 = [0, 0, 0, 1]
    }
    public static func * (m: float4x4, v: F4) -> F4 { let a = m.columns.0 * v.x, b = m.columns.1 * v.y, c = m.columns.2 * v.z; return a + b + c + m.columns.3 * v.w }
    public static func * (a: float4x4, b: float4x4) -> float4x4 { float4x4(columns: (a * b.columns.0, a * b.columns.1, a * b.columns.2, a * b.columns.3)) }
    /// The transposed matrix converts world directions to the body's local axes.
    public var transpose: float4x4 {
        let (a, b, c, d) = columns
        return float4x4(columns: ([a.x, b.x, c.x, d.x], [a.y, b.y, c.y, d.y],
                                  [a.z, b.z, c.z, d.z], [a.w, b.w, c.w, d.w]))
    }
    public var inverse: float4x4 { // of a turn, a scale and a move
        let a = F3(columns.0.x, columns.0.y, columns.0.z), b = F3(columns.1.x, columns.1.y, columns.1.z), c = F3(columns.2.x, columns.2.y, columns.2.z), t = F3(columns.3.x, columns.3.y, columns.3.z)
        let d = simd_dot(a, simd_cross(b, c)), r0 = simd_cross(b, c) / d, r1 = simd_cross(c, a) / d, r2 = simd_cross(a, b) / d
        return float4x4(columns: ([r0.x, r1.x, r2.x, 0], [r0.y, r1.y, r2.y, 0], [r0.z, r1.z, r2.z, 0], [-simd_dot(r0, t), -simd_dot(r1, t), -simd_dot(r2, t), 1]))
    }
}
public let matrix_identity_float4x4 = float4x4(diagonal: [1, 1, 1, 1])

public func simd_normalize(_ q: simd_quatf) -> simd_quatf { var a = q; a.vector /= (q.vector * q.vector).sum().squareRoot(); return a }
public func simd_normalize(_ a: F2) -> F2 { a / simd_length(a) }

/// Interpolates a scalar cloth coordinate with the same convention as Apple SIMD.
public func simd_mix(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }

/// Componentwise lower bound of two points in the camera mesh.
public func simd_min(_ a: F3, _ b: F3) -> F3 { [min(a.x, b.x), min(a.y, b.y), min(a.z, b.z)] }
/// Componentwise upper bound of two points in the camera mesh.
public func simd_max(_ a: F3, _ b: F3) -> F3 { [max(a.x, b.x), max(a.y, b.y), max(a.z, b.z)] }

extension simd_quatf {
    /// Rotates a direction using the same unit quaternion matrix as the model.
    public func act(_ direction: F3) -> F3 {
        let rotated = float4x4(self) * F4(direction, 0)
        return F3(rotated.x, rotated.y, rotated.z)
    }
}
