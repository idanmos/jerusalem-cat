import Foundation
import RealityKit

/// What can be met, taken and played with, as it is seen: people, pomegranates, rugs, pots and cushions. Life says where everything is.
@MainActor
final class Things {
    let root = Entity()
    private var parts: [String: [(mesh: MeshResource, material: String)]] = [:]
    private let world: World
    private var poms: [Entity] = [], pots: [Entity?] = [], people: [(entity: Entity, model: Entity, material: CustomMaterial)] = []
    private var golden = Entity()

    init(world: World, life: Life) throws {
        self.world = world
        for piece in try Piece.read(Files.data("Things", "mesh")) {
            parts[String(piece.name.drop { $0 != "." }.dropFirst()), default: []].append((try World.mesh(piece), piece.material))
        }
        poms = life.poms.map { _ in make("pom") }
        golden = make("golden")
        golden.scale = V3(repeating: 1.8)
        for (i, spot) in life.antics.spots.enumerated() {
            let e = make("spot\(i)")
            (e.position, e.scale, e.orientation) = (spot.at, V3(repeating: spot.size), simd_quatf(angle: spot.yaw, axis: [0, 1, 0]))
            pots.append(parts["pot\(i)"] == nil ? nil : make("pot\(i)", on: e))
        }
        for i in life.people.indices {
            let e = make("body\(i)")
            guard let model = e.children.first, let material = world.material("person") as? CustomMaterial else { continue }
            people.append((e, model, material))
        }
    }

    func show(_ life: Life, time: Float, near: V3) {
        for (i, pom) in life.poms.enumerated() {
            poms[i].isEnabled = !pom.taken && simd_length(pom.at - near) < 32
            guard poms[i].isEnabled else { continue }
            poms[i].position = pom.at + [0, sin(time * 2 + Float(i)) * 0.02, 0]
            poms[i].orientation = simd_quatf(angle: time * 0.9 + Float(i), axis: [0, 1, 0])
        }
        golden.isEnabled = !life.golden.taken
        golden.position = life.golden.at + [0, 0.22 + sin(time * 2) * 0.04, 0]
        golden.orientation = simd_quatf(angle: time * 1.5, axis: [0, 1, 0])
        for (i, pot) in pots.enumerated() {
            guard let pot else { continue }
            let p = life.antics.place(ofPot: i)
            pot.isEnabled = !life.antics.pots[i].broken
            pot.position = [0, p.height, p.back]
            pot.orientation = simd_quatf(angle: p.tip, axis: [1, 0, 0])
        }
        for i in people.indices {
            let p = life.people[i]
            people[i].entity.position = p.position
            people[i].entity.orientation = simd_quatf(angle: p.yaw, axis: [0, 1, 0])
            people[i].entity.scale = V3(repeating: p.size)
            people[i].material.custom.value = [p.stride, min(1, p.speed / 1.25), p.wave, p.head]
            people[i].model.components[ModelComponent.self]?.materials = [people[i].material]
        }
    }

    private func make(_ name: String, on parent: Entity? = nil) -> Entity {
        let e = Entity()
        for part in parts[name] ?? [] {
            let m = Entity()
            m.components.set(ModelComponent(mesh: part.mesh, materials: [world.material(part.material)]))
            m.components.set(DynamicLightShadowComponent(castsShadow: true))
            e.addChild(m)
        }
        (parent ?? root).addChild(e)
        return e
    }
}
