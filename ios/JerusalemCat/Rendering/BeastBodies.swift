import Foundation
import RealityKit

/// The animals of the zoo as they are seen. Their legs, necks and trunks move on the GPU, by four numbers that each has for itself.
@MainActor
final class BeastBodies {
    let root = Entity()
    private var all: [(entity: Entity, model: Entity, material: CustomMaterial)] = []

    init(_ beasts: Beasts, _ world: World) throws {
        guard let coat = world.material("beast") as? CustomMaterial, let fur = world.material("gazelle") as? CustomMaterial else { return }
        let shapes = try Shapes(world, file: "Places/beasts", "things"), gazelles = try Shapes(world, file: "Places/gazelles", "things")
        for b in beasts.all {
            let e = b.kind == .gazelle ? gazelles.make("female") : shapes.make(b.kind.rawValue)
            guard let model = e.children.first else { continue }
            root.addChild(e); all.append((e, model, b.kind == .gazelle ? fur : coat))
        }
    }

    func show(_ beasts: Beasts, from eye: D3, seen: (D3) -> Bool) {
        for (animal, b) in zip(beasts.all, all) {
            let look = animal.seenAs
            b.entity.isEnabled = hypot(look.p.x - eye.x, look.p.z - eye.z) < (animal.kind == .flamingo ? 90 : 170) && seen(look.p)
            guard b.entity.isEnabled else { continue }
            var material = b.material
            material.custom.value = look.pose
            b.entity.position = V3(SIMD3<Float>(look.p))
            b.entity.orientation = simd_quatf(angle: Float(look.yaw), axis: [0, 1, 0])
            b.entity.scale = V3(repeating: look.size)
            b.model.components[ModelComponent.self]?.materials = [material]
        }
    }
}
