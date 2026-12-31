import Foundation
import RealityKit

/// The bodies of people, for every place: of each a full one, and a light one for the far end of the street.
/// Near enough to see a face, each person also blinks: two small lids of their own skin tone close over the eyes
/// for a fifth of a second every few seconds, each on a rhythm of their own. The lids follow the head exactly as
/// `personLimbs` in Surfaces.metal moves it (the head's turn, the shoulders' sway against the legs, the bob).
@MainActor
final class PeopleBodies {
    let root = Entity()
    private var all: [(entity: Entity, models: [Entity], material: CustomMaterial, lids: [Entity], body: Int)] = []
    private let lidMesh = MeshResource.generateSphere(radius: 1)

    // Where each body's eyes sit and the tone of its skin, measured on the bodies tools/people.py makes
    // (the eye pieces of people.things; the tones are the ones named there). x is half the distance between
    // the eyes, then the height and how far forward the face is there; people look to -z.
    private static let faces: [(x: Float, y: Float, z: Float, skin: (Float, Float, Float))] = [
        (0.0305, 1.613, -0.133, (0.886, 0.690, 0.541)), (0.0305, 1.614, -0.135, (0.851, 0.639, 0.478)),
        (0.0305, 1.615, -0.126, (0.706, 0.482, 0.337)), (0.0305, 1.602, -0.162, (0.827, 0.639, 0.486)),
        (0.0305, 1.621, -0.136, (0.710, 0.482, 0.337)), (0.0305, 1.604, -0.190, (0.878, 0.710, 0.557)),
        (0.0305, 1.163, -0.105, (0.851, 0.639, 0.478)), (0.0305, 1.614, -0.135, (0.902, 0.741, 0.604)),
    ]

    init(_ world: World, count: Int) throws {
        let bodies = try Shapes(world, file: "Places/people", "things")
        for i in 0..<count {
            let e = Entity(), models = ["body", "far"].flatMap { bodies.make("\($0)\(i % 8)").children.map { $0 } }
            models.forEach { e.addChild($0) }
            let face = PeopleBodies.faces[i % 8]
            let skin = SimpleMaterial(color: .init(red: CGFloat(face.skin.0), green: CGFloat(face.skin.1), blue: CGFloat(face.skin.2), alpha: 1), roughness: 0.55, isMetallic: false)
            let lids = [-1, 1].map { _ in
                let lid = Entity()
                lid.components.set(ModelComponent(mesh: lidMesh, materials: [skin]))
                lid.isEnabled = false
                e.addChild(lid)
                return lid
            }
            root.addChild(e)
            guard models.count == 2, let material = world.material("person") as? CustomMaterial else { continue }
            all.append((e, models, material, lids, i % 8))
        }
    }

    func show(_ figures: [Figure], from eye: V3, reach: Float = 60, may: (V3) -> Bool = { _ in true }) {
        let now = Date().timeIntervalSinceReferenceDate
        for (i, p) in figures.enumerated() where i < all.count {
            let away = simd_length(p.position - eye), seen = p.isOut && away < reach && may(p.position), far = away > (all[i].models[1].isEnabled ? 12 : 13) ? 1 : 0
            all[i].entity.isEnabled = seen
            guard seen else { continue }
            for k in 0...1 where all[i].models[k].isEnabled != (k == far) { all[i].models[k].isEnabled = k == far }
            all[i].entity.position = p.position
            all[i].entity.orientation = simd_quatf(angle: p.yaw, axis: [0, 1, 0])
            all[i].entity.scale = V3(repeating: p.size)
            let step = min(1, p.speed / 1.25)
            all[i].material.custom.value = [p.stride, step, p.wave, p.head]
            all[i].models[far].components[ModelComponent.self]?.materials = [all[i].material]
            blink(i, p, step: step, near: far == 0, now: now)
        }
    }

    /// One blink: shut and open again in about 0.22 s, every 2.6 to 5.2 s, never two people together.
    /// A person blinks some 15 to 20 times a minute at rest, less while walking and looking about.
    private func blink(_ i: Int, _ p: Figure, step: Float, near: Bool, now: Double) {
        let lids = all[i].lids
        let period = 2.6 + Double((i * 37) % 10) * 0.29
        let at = (now + Double(i) * 1.618).truncatingRemainder(dividingBy: period)
        let shut = near && at < 0.22 ? Float(sin(at / 0.22 * .pi)) : 0
        for (lid, side) in zip(lids, [-1, 1] as [Float]) {
            lid.isEnabled = shut > 0.03
            guard lid.isEnabled else { continue }
            let face = PeopleBodies.faces[all[i].body]
            let child: Float = all[i].body == 6 ? 0.72 : 1   // as personLimbs marks a child
            // the head's turn about its neck, then the shoulders' sway, then the bob: limb() in Surfaces.metal
            func spinY(_ v: V3, _ a: Float) -> V3 { V3(v.x * cos(a) + v.z * sin(a), v.y, -v.x * sin(a) + v.z * cos(a)) }   // spinY in Surfaces.metal
            let neck = V3(0, 1.5, 0.02) * child
            var q = neck + spinY(V3(side * face.x, face.y, face.z) - neck, p.head)
            q = spinY(q, sin(p.stride) * 0.07 * step)
            q.y -= child * 0.03 * step * abs(sin(p.stride))
            lid.position = q
            lid.orientation = simd_quatf(angle: p.head + sin(p.stride) * 0.07 * step, axis: [0, 1, 0])
            lid.scale = V3(0.0165, 0.0015 + 0.008 * shut, 0.0075)
        }
    }
}
