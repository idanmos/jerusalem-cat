import Foundation
import RealityKit
import simd

/// What the cat climbs by, and the iron and rope that hold what hangs. Static, batched by finish. No per-frame mesh rebuilding.
@MainActor
enum LedgeModels {
    /// The steps up the wall and their paw tiles. tools/steps.py draws them from the numbers in CourtyardLedges: run it again when one changes.
    static func make(_ world: World) throws -> Entity {
        let shapes = try Shapes(world, file: "Places/steps", "things")
        let steps = shapes.make("steps")
        guard shapes.has("niche") else { throw Files.Missing.file("steps.things niche") }
        steps.addChild(shapes.make("niche"))
        return steps
    }

    /// The light round the tile of the next step.
    static func glow() -> Entity {
        ModelEntity(mesh: .generatePlane(width: 0.201, height: 0.201, cornerRadius: 0.018), materials: [UnlitMaterial(color: .init(red: 1, green: 0.76, blue: 0.36, alpha: 1))])
    }

    private enum Finish: CaseIterable {
        case iron, rope, oak
        var rgb: V3 {
            switch self {
            case .iron: [0.22, 0.23, 0.22]
            case .rope: [0.78, 0.74, 0.64]
            case .oak: [0.46, 0.26, 0.13]
            }
        }
    }
    private struct Batch {
        var vertices = [V3](), normals = [V3](), indices = [UInt32]()
        mutating func quad(_ p: V3, _ a: V3, _ b: V3) {
            let i = UInt32(vertices.count)
            let n = simd_normalize(simd_cross(a,b))
            vertices += [p-a-b, p+a-b, p+a+b, p-a+b]
            normals += [n,n,n,n]
            indices += [i,i+1,i+2,i,i+2,i+3]
        }
        mutating func box(_ p: V3, _ x: V3, _ y: V3, _ z: V3) {
            quad(p+x,y,z); quad(p-x,z,y)
            quad(p+y,z,x); quad(p-y,x,z)
            quad(p+z,x,y); quad(p-z,y,x)
        }
        /// A round bar along a line, its two ends closed.
        mutating func bar(_ line: [V3], _ r: Float, round: UInt32 = 10) {
            let first = simd_normalize(line[1] - line[0]), side = simd_normalize(simd_cross(first, abs(first.y) < 0.9 ? [0, 1, 0] : [1, 0, 0]))
            for (k, p) in line.enumerated() {
                let way = simd_normalize(line[min(k + 1, line.count - 1)] - line[max(k - 1, 0)]), a = simd_normalize(side - way * simd_dot(side, way)), b = simd_cross(way, a), i = UInt32(vertices.count)
                for s in 0..<round { let t = Float(s) / Float(round) * 2 * .pi, n = a * cos(t) + b * sin(t); vertices.append(p + n * r); normals.append(n) }
                guard k > 0 else { continue }
                for s in 0..<round { let q = (s + 1) % round; indices += [i - round + s, i - round + q, i + q, i - round + s, i + q, i + s] }
            }
            for (p, way) in [(line[0], -first), (line[line.count - 1], simd_normalize(line[line.count - 1] - line[line.count - 2]))] {
                let a = simd_normalize(simd_cross(way, abs(way.y) < 0.9 ? [0, 1, 0] : [1, 0, 0])), b = simd_cross(way, a), i = UInt32(vertices.count)
                for s in 0..<round { let t = Float(s) / Float(round) * 2 * .pi; vertices.append(p + (a * cos(t) + b * sin(t)) * r); normals.append(way) }
                for s in 1..<round - 1 { indices += [i, i + s, i + s + 1] }
            }
        }
    }

    /// Iron posts, two ropes and a wooden peg wherever a piece of washing is held, and the arm of whatever hangs by a wall.
    static func washing(_ loose: Loose) throws -> Entity {
        var iron = Batch(), rope = Batch(), oak = Batch()
        let up = V3(0, 1, 0)
        for hung in loose.hanging {
            guard let wall = hung.wall else { continue }
            let long = simd_length(hung.anchor - wall), out = (hung.anchor - wall) / long, side = simd_cross(up, out)
            // one round bar with its end turned up, a brace under it, and a plate held to the stone by four bolts
            iron.bar([wall - out * 0.08, hung.anchor + out * 0.015, hung.anchor + out * 0.034 + up * 0.007, hung.anchor + out * 0.042 + up * 0.026], 0.011)
            iron.bar([wall - up * 0.3 - out * 0.03, wall - up * 0.3 + out * 0.018, wall - up * 0.27 + out * 0.045, wall - up * 0.006 + out * long * 0.72], 0.008)
            iron.box(wall - up * 0.15 + out * 0.004, out * 0.004, up * 0.2, side * 0.024)
            for v: Float in [0.03, -0.09, -0.21, -0.335] { iron.bar([wall + up * v, wall + up * v + out * 0.014], 0.007, round: 6) }
        }
        for line in loose.lines {
            let along = simd_normalize(line.to - line.from), side = line.side, arm = Loose.Line.apart + 0.05
            for top in [line.from, line.to] {
                if let out = line.out { // an arm from the wall with a brace under it
                    let wall = top - out * Loose.Line.off
                    iron.bar([wall - out * 0.06, top + out * arm], 0.011)
                    iron.bar([wall - up * 0.27 - out * 0.02, wall - up * 0.24 + out * 0.04, top - up * 0.004 + out * 0.05], 0.008, round: 8)
                    iron.box(wall - up * 0.13 + out * 0.004, out * 0.004, up * 0.17, along * 0.022)
                    continue
                }
                iron.bar([top - up * (Loose.Line.high + 0.1), top + up * 0.012], 0.021, round: 14)
                iron.bar([top - side * arm, top + side * arm], 0.013)
                for sign: Float in [-1, 1] { iron.bar([top - up * 0.16, top + side * sign * arm * 0.62], 0.007, round: 8) }
                iron.bar([top - up * (Loose.Line.high + 0.02), top - up * (Loose.Line.high - 0.006)], 0.055, round: 16)
            }
            for sign: Float in [-1, 1] {
                let a = line.from + side * sign * Loose.Line.apart, b = line.to + side * sign * Loose.Line.apart
                rope.bar([a - along * 0.03, b + along * 0.03], 0.0035, round: 6)
                for (p, way) in [(a, -along), (b, along)] { rope.bar([p + way * 0.012, p + way * 0.034], 0.008, round: 8) }   // the knots
            }
            for cloth in loose.cloths where cloth.kind == .laundry {
                for k in cloth.cut.pegs { oak.box(cloth.home[k], along * 0.006, up * 0.032, side * 0.012) }
            }
        }
        return try entity([.iron: iron, .rope: rope, .oak: oak])
    }

    private static func entity(_ batches: [Finish: Batch]) throws -> Entity {
        let root = Entity()
        for finish in Finish.allCases {
            guard let batch = batches[finish], !batch.indices.isEmpty else { continue }
            var descriptor = MeshDescriptor()
            descriptor.positions = MeshBuffers.Positions(batch.vertices)
            descriptor.normals = MeshBuffers.Normals(batch.normals)
            descriptor.primitives = .triangles(batch.indices)
            let mesh = try MeshResource.generate(from: [descriptor])
            let c = finish.rgb
            let material = SimpleMaterial(color: .init(red: CGFloat(c.x), green: CGFloat(c.y), blue: CGFloat(c.z), alpha: 1),
                                          roughness: finish == .iron ? 0.6 : 0.85, isMetallic: false)
            let e = Entity()
            e.components.set(ModelComponent(mesh: mesh, materials: [material]))
            e.components.set(DynamicLightShadowComponent(castsShadow: true))
            root.addChild(e)
        }
        return root
    }
}
