import Foundation
import RealityKit

/// The shapes of the things of a place, each around its own zero. One shape may stand in many places.
@MainActor
final class Shapes {
    private var parts: [String: [(mesh: MeshResource, material: String)]] = [:]
    private let world: World

    init(_ world: World, _ site: World.Site) throws {
        self.world = world
        let pack = try Pack(Files.data(site.things.0, site.things.1))
        for piece in pack.pieces {
            parts[String(piece.name.drop { $0 != "." }.dropFirst()), default: []].append((try World.mesh(pack, piece), piece.material))
        }
    }
    func has(_ name: String) -> Bool { parts[name] != nil }
    func make(_ name: String) -> Entity {
        let e = Entity()
        for part in parts[name] ?? [] {
            let m = Entity()
            m.components.set(ModelComponent(mesh: part.mesh, materials: [world.material(part.material)]))
            m.components.set(DynamicLightShadowComponent(castsShadow: true))
            e.addChild(m)
        }
        return e
    }
}
