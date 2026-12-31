import RealityKit

/// The bodies of people, for every place: of each a full one, and a light one for the far end of the street.
@MainActor
final class PeopleBodies {
    let root = Entity()
    private var all: [(entity: Entity, models: [Entity], material: CustomMaterial)] = []

    init(_ world: World, count: Int) throws {
        let bodies = try Shapes(world, file: "Places/people", "things")
        for i in 0..<count {
            let e = Entity(), models = ["body", "far"].flatMap { bodies.make("\($0)\(i % 8)").children.map { $0 } }
            models.forEach { e.addChild($0) }
            root.addChild(e)
            guard models.count == 2, let material = world.material("person") as? CustomMaterial else { continue }
            all.append((e, models, material))
        }
    }

    func show(_ figures: [Figure], from eye: V3, reach: Float = 60, may: (V3) -> Bool = { _ in true }) {
        for (i, p) in figures.enumerated() where i < all.count {
            let away = simd_length(p.position - eye), seen = p.isOut && away < reach && may(p.position), far = away > (all[i].models[1].isEnabled ? 12 : 13) ? 1 : 0
            all[i].entity.isEnabled = seen
            guard seen else { continue }
            for k in 0...1 where all[i].models[k].isEnabled != (k == far) { all[i].models[k].isEnabled = k == far }
            all[i].entity.position = p.position
            all[i].entity.orientation = simd_quatf(angle: p.yaw, axis: [0, 1, 0])
            all[i].entity.scale = V3(repeating: p.size)
            all[i].material.custom.value = [p.stride, min(1, p.speed / 1.25), p.wave, p.head]
            all[i].models[far].components[ModelComponent.self]?.materials = [all[i].material]
        }
    }
}
