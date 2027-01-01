import Foundation
import RealityKit

/// The shapes of the things of a place, each around its own zero. One shape may stand in many places.
@MainActor
final class Shapes {
    private(set) var models: [String: [ModelComponent]] = [:]

    convenience init(_ world: World, _ site: World.Site) throws { try self.init(world, file: site.things.0, site.things.1) }
    init(_ world: World, file: String, _ kind: String, only wanted: (String) -> Bool = { _ in true }) throws {
        let pack = try Pack(Files.data(file, kind))
        for piece in pack.pieces where wanted(piece.name) {
            models[String(piece.name.drop { $0 != "." }.dropFirst()), default: []].append(ModelComponent(mesh: try World.mesh(pack, piece), materials: [world.material(piece.material)]))
        }
    }
    func has(_ name: String) -> Bool { models[name] != nil }
    func make(_ name: String) -> Entity {
        let e = Entity()
        if models[name] == nil, let made = Self.fallback(name) { e.addChild(made); return e }
        for model in models[name] ?? [] {
            let m = Entity()
            m.components.set(model)
            m.components.set(DynamicLightShadowComponent(castsShadow: true))
            e.addChild(m)
        }
        return e
    }

    /// The loose things at their real sizes (tools/loose.py), drawn from primitives until
    /// Data/Places/loose.things is regenerated with all nine pieces: a pot that tips must be
    /// seen to tip, never simulated invisibly. The baked shape wins the moment it exists.
    private static func fallback(_ name: String) -> Entity? {
        func part(_ mesh: MeshResource, _ rgb: (CGFloat, CGFloat, CGFloat), _ at: V3, rough: MaterialScalarParameter = 0.9) -> Entity {   // roughness takes a literal, never a Float
            let e = Entity()
            e.components.set(ModelComponent(mesh: mesh, materials: [SimpleMaterial(color: .init(red: rgb.0, green: rgb.1, blue: rgb.2, alpha: 1), roughness: rough, isMetallic: false)]))
            e.components.set(DynamicLightShadowComponent(castsShadow: true))
            e.position = at
            return e
        }
        let clay: (CGFloat, CGFloat, CGFloat) = (0.55, 0.28, 0.16), clayDark: (CGFloat, CGFloat, CGFloat) = (0.42, 0.2, 0.12)
        let wood: (CGFloat, CGFloat, CGFloat) = (0.52, 0.38, 0.22), leaf: (CGFloat, CGFloat, CGFloat) = (0.16, 0.3, 0.1)
        let root = Entity()
        switch name {
        case "pot":
            root.addChild(part(.generateCylinder(height: 0.3, radius: 0.155), clay, [0, 0.15, 0]))
            root.addChild(part(.generateCylinder(height: 0.04, radius: 0.17), clayDark, [0, 0.29, 0]))
            for at in [V3(0, 0.38, 0), [0.09, 0.34, 0.04], [-0.09, 0.35, -0.03]] { root.addChild(part(.generateSphere(radius: 0.09), leaf, at)) }
        case "jug", "hanging-jug":
            let drop: Float = name == "jug" ? 0 : -0.23
            root.addChild(part(.generateCylinder(height: 0.34, radius: 0.11), clayDark, [0, 0.17 + drop, 0]))
            root.addChild(part(.generateCylinder(height: 0.14, radius: 0.055), clayDark, [0, 0.4 + drop, 0]))
            if drop != 0 { root.addChild(part(.generateCylinder(height: 0.34, radius: 0.006), (0.3, 0.25, 0.2), [0, 0.35, 0])) }
        case "bucket":
            root.addChild(part(.generateCylinder(height: 0.3, radius: 0.145), (0.2, 0.35, 0.5), [0, 0.15, 0], rough: 0.55))
            root.addChild(part(.generateCylinder(height: 0.03, radius: 0.155), (0.45, 0.45, 0.47), [0, 0.3, 0], rough: 0.4))
        case "crate":
            root.addChild(part(.generateBox(size: [0.42, 0.32, 0.32], cornerRadius: 0.01), wood, [0, 0.16, 0]))
            for at in [V3(-0.11, 0.35, -0.06), [0.02, 0.36, 0.05], [0.13, 0.35, -0.05]] { root.addChild(part(.generateSphere(radius: 0.055), (0.83, 0.4, 0.05), at)) }
        case "hanging-lamp":
            root.addChild(part(.generateCone(height: 0.12, radius: 0.1), (0.25, 0.25, 0.27), [0, 0.1, 0], rough: 0.5))
            root.addChild(part(.generateSphere(radius: 0.07), (0.95, 0.62, 0.25), [0, -0.02, 0], rough: 0.35))
            root.addChild(part(.generateCylinder(height: 0.36, radius: 0.006), (0.25, 0.25, 0.27), [0, 0.34, 0]))
        case "hanging-sign":
            root.addChild(part(.generateBox(size: [0.6, 0.36, 0.035], cornerRadius: 0.01), wood, [0, 0, 0]))
            root.addChild(part(.generateBox(size: [0.52, 0.07, 0.01]), (0.75, 0.68, 0.5), [0, 0.1, 0.025]))
            for x in [Float(-0.24), 0.24] { root.addChild(part(.generateCylinder(height: 0.34, radius: 0.007), (0.3, 0.3, 0.32), [x, 0.35, 0])) }
        case "chair":   // a plastic garden chair: seat, back, four legs
            let white: (CGFloat, CGFloat, CGFloat) = (0.88, 0.87, 0.84)
            root.addChild(part(.generateBox(size: [0.44, 0.04, 0.42], cornerRadius: 0.015), white, [0, 0.45, 0], rough: 0.6))
            root.addChild(part(.generateBox(size: [0.44, 0.42, 0.035], cornerRadius: 0.015), white, [0, 0.68, -0.21], rough: 0.6))
            for x in [Float(-0.19), 0.19] { for z in [Float(-0.18), 0.18] { root.addChild(part(.generateCylinder(height: 0.45, radius: 0.022), white, [x, 0.225, z], rough: 0.6)) } }
        case "tank":   // a rooftop water tank: it does not move, it only answers
            root.addChild(part(.generateCylinder(height: 0.9, radius: 0.28), (0.55, 0.57, 0.58), [0, 0.45, 0], rough: 0.45))
            root.addChild(part(.generateCone(height: 0.12, radius: 0.29), (0.45, 0.47, 0.48), [0, 0.96, 0], rough: 0.45))
        case "spill-earth": root.addChild(part(.generateCylinder(height: 0.012, radius: 0.24), (0.16, 0.11, 0.07), [0, 0.006, 0]))
        case "spill-water": root.addChild(part(.generateCylinder(height: 0.01, radius: 0.2), (0.25, 0.4, 0.5), [0, 0.005, 0], rough: 0.25))
        default: return nil
        }
        return root
    }
}
