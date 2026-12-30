import Foundation
import RealityKit

/// The wild animals of a place as they are seen: gazelles, whose legs move on the GPU by four numbers that each has for itself, and the birds of the lakes.
@MainActor
final class WildBodies {
    let root = Entity()
    private var gazelles: [(entity: Entity, model: Entity, material: CustomMaterial)] = []
    private var birds: [(body: Entity, head: Entity, wings: [Entity])] = []

    init(_ herds: Herds, _ lakes: WaterBirds, _ world: World) throws {
        if !herds.all.isEmpty, let material = world.material("gazelle") as? CustomMaterial {
            let shapes = try Shapes(world, file: "Places/gazelles", "things")
            for g in herds.all {
                let e = shapes.make(g.kind.rawValue)
                guard let model = e.children.first else { continue }
                root.addChild(e); gazelles.append((e, model, material))
            }
        }
        if !lakes.all.isEmpty {
            let shapes = try Shapes(world, file: "Places/waterbirds", "things")
            birds = lakes.all.map { b in
                let name = b.kind.rawValue, all = (shapes.make(name), shapes.make(name + ".head"), [shapes.make(name + ".wing"), shapes.make(name + ".wing")])
                for e in [all.0, all.1] + all.2 { root.addChild(e) }
                return all
            }
        }
    }

    /// `seen`: whether anything at a place can be in the picture
    func show(_ herds: Herds, _ lakes: WaterBirds, from eye: D3, seen: (D3) -> Bool) {
        func close(_ p: D3, _ most: Double) -> Bool { hypot(p.x - eye.x, p.z - eye.z) < most && seen(p) }
        for (g, b) in zip(herds.all, gazelles) {
            b.entity.isEnabled = close(g.p, 140)
            guard b.entity.isEnabled else { continue }
            let look = g.seen
            var material = b.material
            material.custom.value = look.pose
            b.entity.position = V3(SIMD3<Float>(look.p))
            b.entity.orientation = simd_quatf(angle: Float(look.yaw), axis: [0, 1, 0]) * simd_quatf(angle: Float(look.pitch), axis: [1, 0, 0])
            b.entity.scale = V3(repeating: look.size)
            b.model.components[ModelComponent.self]?.materials = [material]
        }
        for (w, b) in zip(lakes.all, birds) {
            let look = w.seen, on = look.seen && close(w.p, 70)
            for e in [b.body, b.head] { e.isEnabled = on }
            for (e, side) in zip(b.wings, [1, -1] as [Float]) {
                e.isEnabled = on && look.wing != nil
                if let up = look.wing, on { e.transform.matrix = look.body * float4x4(simd_quatf(angle: side * Float(0.35 + up * 0.8), axis: [0, 0, 1]), at: [side * 0.05, 0.06, -0.04]) * float4x4(scale: [side, 1, 1]) }
            }
            if on { b.body.transform.matrix = look.body; b.head.transform.matrix = look.head }
        }
    }
}
