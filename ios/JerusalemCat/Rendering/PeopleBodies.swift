import Foundation
import RealityKit

/// The bodies of people, for every place: of each a full one, and a light one for the far end of the street.
/// Near enough to see a face, each person also blinks: two small lids of their own skin tone close over the eyes
/// for a fifth of a second every few seconds, each on a rhythm of their own. The lids follow the head exactly as
/// `personLimbs` in Surfaces.metal moves it (the head's turn, the shoulders' sway against the legs, the bob).
@MainActor
final class PeopleBodies {
    let root = Entity()
    private var all: [(entity: Entity, models: [Entity], material: CustomMaterial, lids: [Entity], body: Int, faded: Float)] = []
    private var last = 0.0
    private let lidMesh = MeshResource.generateSphere(radius: 1)
    private let world: World

    // Where each body's eyes sit and the tone of its skin, measured on the bodies tools/people.py makes
    // (the eye pieces of people.things; the tones are the ones named there). x is half the distance between
    // the eyes, then the height and how far forward the face is there; people look to -z.
    private static let faces: [(x: Float, y: Float, z: Float, skin: (Float, Float, Float))] = [
        (0.0305, 1.613, -0.133, (0.886, 0.690, 0.541)), (0.0305, 1.614, -0.135, (0.851, 0.639, 0.478)),
        (0.0305, 1.615, -0.126, (0.706, 0.482, 0.337)), (0.0305, 1.602, -0.162, (0.827, 0.639, 0.486)),
        (0.0305, 1.621, -0.136, (0.710, 0.482, 0.337)), (0.0305, 1.604, -0.190, (0.878, 0.710, 0.557)),
        (0.0305, 1.163, -0.105, (0.851, 0.639, 0.478)), (0.0305, 1.614, -0.135, (0.902, 0.741, 0.604)),
    ]

    /// Coats from the middle of November to the middle of March, when even the warmest hour of a usual day in Jerusalem
    /// stays under 20 degrees. A course has its one afternoon, and its people keep their clothes.
    static func winter(_ day: Int) -> Bool { day >= 319 || day <= 74 }

    init(_ world: World, count: Int) throws {
        self.world = world
        let look = world.roamingLook, worn = look.live && PeopleBodies.winter(look.dayOfYear) ? "winter" : "summer"
        let bodies = try Shapes(world, file: "Places/people", "things") { $0.contains("body") || $0.contains(worn) }   // the other clothes stay in the file
        for i in 0..<count {
            // near: what a person shows all the year, and the clothes around it
            let e = Entity(), models = [["body", worn], [worn + "far"]].map { names in
                let model = Entity()
                for name in names { for part in bodies.make("\(name)\(i % 8)").children.map({ $0 }) { model.addChild(part) } }
                e.addChild(model)
                return model
            }
            let face = PeopleBodies.faces[i % 8]
            let skin = SimpleMaterial(color: .init(red: CGFloat(face.skin.0), green: CGFloat(face.skin.1), blue: CGFloat(face.skin.2), alpha: 1), roughness: 0.55, isMetallic: false)
            let lids = [-1, 1].map { _ in
                let lid = Entity()
                lid.components.set(ModelComponent(mesh: lidMesh, materials: [skin]))
                lid.isEnabled = false
                e.addChild(lid)
                return lid
            }
            guard models.map(\.children.count) == [2, 1], let material = world.material("person") as? CustomMaterial else { e.isEnabled = false; continue }
            root.addChild(e)
            all.append((e, models, material, lids, i % 8, 0))
        }
    }

    /// `past`: the eye that looks past them at the cat, which is `from`. Whoever stands between the two fades away
    func show(_ figures: [Figure], from eye: V3, past: V3? = nil, reach: Float = 60, may: (V3) -> Bool = { _ in true }) {
        let now = Date().timeIntervalSinceReferenceDate, dt = Float(min(0.1, now - last)), look = world.roamingLook; last = now
        for (i, p) in figures.enumerated() where i < all.count {
            let away = simd_length(p.position - eye), seen = p.isOut && away < reach && may(p.position), far = away > (all[i].models[1].isEnabled ? 12 : 13) ? 1 : 0
            all[i].entity.isEnabled = seen
            guard seen else { continue }
            for k in 0...1 where all[i].models[k].isEnabled != (k == far) { all[i].models[k].isEnabled = k == far }
            all[i].entity.position = p.position
            all[i].entity.orientation = simd_quatf(angle: p.yaw, axis: [0, 1, 0])
            all[i].entity.scale = V3(repeating: p.size)
            let step = min(1, p.speed / 1.25)
            if let past { all[i].faded += (FollowCamera.hides(p.position, tall: 1.75 * p.size, from: past, cat: eye) - all[i].faded) * ease(9, dt) }
            all[i].material.custom.value = [p.stride, step, p.wave + 2 * min(31, (all[i].faded * 33).rounded()), p.head]
            // The pose uses the custom vector. Carry daylight separately from local lanterns.
            all[i].material.roughness = .init(scale: min(1, look.forShaders.x), texture: nil)
            all[i].material.metallic = .init(scale: (look.sunHeight + 1) / 2, texture: nil)
            all[i].material.specular.scale = look.live ? look.lamps : 0   // the four numbers are full of the pose: this one says how much the lamps of the lanes burn
            for part in all[i].models[far].children { part.components[ModelComponent.self]?.materials = [all[i].material] }
            blink(i, p, step: step, near: far == 0 && all[i].faded < 0.1, now: now)
        }
    }

    /// One blink: shut and open again in about 0.22 s, every 2.6 to 5.2 s, each on a rhythm of their own.
    /// A person blinks some 12 to 23 times a minute, less while walking and looking about.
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
            // the head's turn about its neck, the shoulders' sway, the trunk's roll and sway, the bob: limb() in Surfaces.metal, whole
            func spinY(_ v: V3, _ a: Float) -> V3 { V3(v.x * cos(a) + v.z * sin(a), v.y, -v.x * sin(a) + v.z * cos(a)) }   // spinY in Surfaces.metal
            func spinZ(_ v: V3, _ a: Float) -> V3 { V3(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a), v.z) }   // spinZ in Surfaces.metal
            let neck = V3(0, 1.5, 0.02) * child, hip = V3(0, 0.9, 0) * child
            let sway = sin(p.stride) * 0.07 * step, roll = sin(p.stride) * 0.045 * step
            var q = neck + spinY(V3(side * face.x, face.y, face.z) - neck, p.head)
            q = spinY(q, sway)
            q = spinZ(q - hip, roll) + hip
            q.x += child * 0.02 * sin(p.stride) * step
            q.y -= child * 0.03 * step * abs(sin(p.stride)) + 0.003   // and 3 mm lower, so the lid still covers at the breath's trough
            lid.position = q
            lid.orientation = simd_quatf(angle: roll, axis: [0, 0, 1]) * simd_quatf(angle: p.head + sway, axis: [0, 1, 0])
            lid.scale = V3(0.0165, 0.002 + 0.011 * shut, 0.0075)   // taller: breathing lifts the eye some 8 mm at rest, on the shader's clock
        }
    }
}
