import Foundation
import RealityKit
import simd

/// Static facade, batched by finish. No per-frame mesh rebuilding.
@MainActor
enum LedgeModels {
    private enum Finish: CaseIterable {
        case limestone, sand, oak, iron, enamel, teal, canvas, cobalt, glaze
        var rgb: V3 {
            switch self {
            case .limestone: [0.86, 0.77, 0.60]
            case .sand: [0.66, 0.54, 0.41]
            case .oak: [0.46, 0.26, 0.13]
            case .iron: [0.14, 0.18, 0.19]
            case .enamel: [0.77, 0.76, 0.68]
            case .teal: [0.12, 0.40, 0.40]
            case .canvas: [0.95, 0.85, 0.66]
            case .cobalt: [0.09, 0.24, 0.55]
            case .glaze: [0.97, 0.96, 0.92]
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
        mutating func oval(_ p: V3, _ a: V3, _ b: V3) {
            let i = UInt32(vertices.count), round: UInt32 = 20
            vertices.append(p)
            for k in 0..<round { let t = Float(k) / Float(round) * 2 * .pi; vertices.append(p + a * cos(t) + b * sin(t)); indices += [i, i + 1 + k, i + 1 + (k + 1) % round] }
            normals += Array(repeating: simd_normalize(simd_cross(a, b)), count: Int(round) + 1)
        }
    }

    static func make(_ facade: CourtyardLedges) throws -> Entity {
        var batches = [Finish: Batch]()
        let a = CourtyardLedges.along, o = CourtyardLedges.out
        let along = V3(a.x,0,a.y), inward = V3(-o.x,0,-o.y), up = V3(0,1,0)
        for top in facade.tops where top.kind != .roof {
            let w = top.width, d = top.depth, h = top.thickness
            // Local height zero is always the collision plane. Depth starts at the wall.
            func part(_ finish: Finish, _ u: Float, _ y: Float, _ depth: Float,
                      _ width: Float, _ height: Float, _ length: Float, roll: Float = 0) {
                let p = CourtyardLedges.point(top.along + u, depth, top.height + y)
                let x = (along * cos(roll) + up * sin(roll)) * (width / 2)
                let vertical = (up * cos(roll) - along * sin(roll)) * (height / 2)
                batches[finish, default: Batch()].box(p,x,vertical,inward * (length / 2))
            }
            switch top.kind {
            case .bench:
                let baseHeight = h - 0.10
                for i in 0..<4 {
                    part(i == 1 ? .limestone : .sand, (Float(i)-1.5)*w/4, -0.10-baseHeight/2, d/2, w/4-0.008, baseHeight, d-0.09)
                }
                part(.limestone,0,-0.055,d/2,w,0.11,d)
                part(.sand,0,-0.10,d-0.008,w-0.025,0.015,0.016)
            case .sill:
                part(.limestone,0,-0.05,d/2,w,0.10,d)
                part(.sand,0,-0.13,d/2,w-0.08,0.06,d-0.04)
                for sign: Float in [-1,1] {
                    let u = sign*w*0.31
                    part(.sand,u,-0.24,0.22,0.13,0.16,0.44)
                    part(.limestone,u,-0.37,0.11,0.11,0.10,0.22)
                }
            case .canopy:
                // A flat timber shade with a striped cloth cover and a short valance.
                for i in 0..<9 {
                    let u = (Float(i)-4)*w/9
                    let dye: Finish = i.isMultiple(of: 2) ? .teal : .canvas
                    part(dye,u,-0.012,d/2,w/9,0.024,d)
                    part(dye,u,-0.082,d-0.012,w/9-0.002,0.12,0.024)
                }
                part(.oak,0,-0.062,d/2,w-0.04,h-0.024,d-0.04)
                for sign: Float in [-1,1] {
                    part(.iron,sign*w*0.36,-0.122,d/2,0.045,0.045,d)
                    part(.iron,sign*w*0.36,-0.23,0.034,0.045,0.34,0.068)
                }
            case .condenser:
                part(.enamel,0,-h/2,d/2,w,h,d)
                part(.iron,0.15,-0.29,d+0.008,0.49,0.49,0.016)
                for i in 0..<16 {
                    let angle = Float(i) * .pi / 8
                    part(.enamel,0.15+0.21*cos(angle),-0.29+0.21*sin(angle),d+0.023,
                         0.017,0.086,0.016,roll: angle)
                }
                for i in -4...4 {
                    part(.sand,0.15,-0.29+Float(i)*0.045,d+0.034,0.46,0.01,0.01)
                    part(.iron,-0.30,-0.32+Float(i)*0.033,d+0.004,0.22,0.012,0.008)
                }
                part(.teal,-0.30,-0.095,d+0.006,0.22,0.05,0.012)
                for sign: Float in [-1,1] { part(.iron,sign*0.33,-h-0.025,d/2,0.05,0.05,d) }
            case .roof: break
            }
        }
        // A glazed tile with a paw on every step, painted like the ceramic signs of the city.
        for top in facade.tops {
            for side: Float in top.kind == .roof ? [1, -1] : [1] {
                let p = CourtyardLedges.tile(top, inside: side < 0), x = along * -side * 0.085, y = up * 0.085, z = inward * -side * 0.006
                batches[.glaze, default: Batch()].box(p, x, y, z)
                batches[.cobalt, default: Batch()].quad(p + z * 1.5, x * 0.9, y * 0.9)
                for (u, v, w, h) in [(-0.51, 0.08, 0.16, 0.21), (-0.2, 0.42, 0.16, 0.23), (0.2, 0.42, 0.16, 0.23), (0.51, 0.08, 0.16, 0.21), (0, -0.32, 0.39, 0.3)] as [(Float, Float, Float, Float)] {
                    batches[.glaze, default: Batch()].oval(p + z * 2 + x * u + y * v, x * w, y * h)
                }
            }
        }
        return try entity(batches)
    }

    /// The light round the tile of the next step.
    static func glow() -> Entity {
        ModelEntity(mesh: .generatePlane(width: 0.23, height: 0.23, cornerRadius: 0.03), materials: [UnlitMaterial(color: .init(red: 1, green: 0.76, blue: 0.36, alpha: 1))])
    }

    /// Iron posts, two ropes and a wooden peg wherever a piece of washing is held, and the arm of whatever hangs by a wall.
    static func washing(_ loose: Loose) throws -> Entity {
        var batches = [Finish: Batch]()
        let up = V3(0, 1, 0)
        for hung in loose.hanging {
            guard let wall = hung.wall else { continue }
            let long = simd_length(hung.anchor - wall), out = (hung.anchor - wall) / long, side = simd_cross(up, out)
            func bar(_ a: V3, _ b: V3, _ thick: Float) {
                let way = simd_normalize(b - a)
                batches[.iron, default: Batch()].box((a + b) / 2, way * (simd_length(b - a) / 2), simd_cross(side, way) * thick, side * thick)
            }
            bar(wall - out * 0.08, hung.anchor + out * 0.03, 0.011)
            bar(wall - up * 0.3 - out * 0.03, wall + out * long * 0.72, 0.008)
            batches[.iron, default: Batch()].box(wall - up * 0.15 + out * 0.006, out * 0.008, up * 0.2, side * 0.03)
        }
        for line in loose.lines {
            let along = simd_normalize(line.to - line.from), side = line.side
            for top in [line.from, line.to] {
                batches[.iron, default: Batch()].box(top - up * (Loose.Line.high / 2 + 0.05), along * 0.02, up * (Loose.Line.high / 2 + 0.05), side * 0.02)
                batches[.iron, default: Batch()].box(top, along * 0.015, up * 0.015, side * (Loose.Line.apart + 0.05))
            }
            for sign: Float in [-1, 1] {
                batches[.canvas, default: Batch()].box((line.from + line.to) / 2 + side * sign * Loose.Line.apart, along * (simd_length(line.to - line.from) / 2), up * 0.004, side * 0.004)
            }
            for cloth in loose.cloths where cloth.kind == .laundry {
                for k in [0, cloth.across / 2, cloth.across] { batches[.oak, default: Batch()].box(cloth.home[k], along * 0.006, up * 0.032, side * 0.012) }
            }
        }
        return try entity(batches)
    }

    private static func entity(_ batches: [Finish: Batch]) throws -> Entity {
        let root = Entity()
        for finish in Finish.allCases {
            guard let batch = batches[finish] else { continue }
            var descriptor = MeshDescriptor()
            descriptor.positions = MeshBuffers.Positions(batch.vertices)
            descriptor.normals = MeshBuffers.Normals(batch.normals)
            descriptor.primitives = .triangles(batch.indices)
            let mesh = try MeshResource.generate(from: [descriptor])
            let c = finish.rgb
            let material = SimpleMaterial(color: .init(red: CGFloat(c.x), green: CGFloat(c.y), blue: CGFloat(c.z), alpha: 1),
                                          roughness: 0.85, isMetallic: finish == .iron)
            let e = Entity()
            e.components.set(ModelComponent(mesh: mesh, materials: [material]))
            e.components.set(DynamicLightShadowComponent(castsShadow: true))
            root.addChild(e)
        }
        return root
    }
}
