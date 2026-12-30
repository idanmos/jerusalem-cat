import Foundation
import RealityKit

/// The shapes of the things of a place, each around its own zero. One shape may stand in many places.
@MainActor
final class Shapes {
    private(set) var models: [String: [ModelComponent]] = [:]

    convenience init(_ world: World, _ site: World.Site) throws { try self.init(world, file: site.things.0, site.things.1) }
    init(_ world: World, file: String, _ kind: String) throws {
        let pack = try Pack(Files.data(file, kind))
        for piece in pack.pieces {
            models[String(piece.name.drop { $0 != "." }.dropFirst()), default: []].append(ModelComponent(mesh: try World.mesh(pack, piece), materials: [world.material(piece.material)]))
        }
    }
    func has(_ name: String) -> Bool { models[name] != nil }
    func make(_ name: String) -> Entity {
        let e = Entity()
        for model in models[name] ?? [] {
            let m = Entity()
            m.components.set(model)
            m.components.set(DynamicLightShadowComponent(castsShadow: true))
            e.addChild(m)
        }
        return e
    }
}
