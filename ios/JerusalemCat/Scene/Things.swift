import Foundation
import RealityKit

/// What can be met, taken and played with, as it is seen: people, pomegranates, rugs, pots and cushions. Life says where everything is.
@MainActor
final class Things {
    let root = Entity()
    private let shapes: Shapes
    private var poms: [Entity] = [], pots: [Entity?] = [], people: [(entity: Entity, models: [Entity], material: CustomMaterial)] = [] // of each a full body and a light one for the far end of the street
    private var golden = Entity(), balls: [Entity] = []

    init(world: World, life: Life) throws {
        shapes = try Shapes(world, .roaming)
        func make(_ name: String, on parent: Entity? = nil) -> Entity { let e = shapes.make(name); (parent ?? root).addChild(e); return e }
        poms = life.poms.map { _ in make("pom") }
        golden = make("golden")
        golden.scale = V3(repeating: 1.8)
        for (i, spot) in life.antics.spots.enumerated() {
            let e = make("spot\(i)")
            (e.position, e.scale, e.orientation) = (spot.at, V3(repeating: spot.size), simd_quatf(angle: spot.yaw, axis: [0, 1, 0]))
            pots.append(!shapes.has("pot\(i)") ? nil : make("pot\(i)", on: e))
        }
        let round = try Shapes(world, file: "Places/loose", "things")
        balls = life.loose.balls.map { let e = round.make($0.kind.rawValue); root.addChild(e); return e }
        let bodies = try Shapes(world, file: "Places/people", "things")
        for i in life.people.indices {
            let e = Entity(), models = ["body", "far"].flatMap { bodies.make("\($0)\(i % 8)").children.map { $0 } }
            models.forEach { e.addChild($0) }
            root.addChild(e)
            guard models.count == 2, let material = world.material("person") as? CustomMaterial else { continue }
            people.append((e, models, material))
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
        for (i, ball) in life.loose.balls.enumerated() { balls[i].position = ball.at; balls[i].orientation = ball.turned }
        for i in people.indices {
            let p = life.people[i], away = simd_length(p.position - near), seen = p.isOut && away < 60, far = away > (people[i].models[1].isEnabled ? 12 : 13) ? 1 : 0
            people[i].entity.isEnabled = seen
            guard seen else { continue }
            for k in 0...1 where people[i].models[k].isEnabled != (k == far) { people[i].models[k].isEnabled = k == far }
            people[i].entity.position = p.position
            people[i].entity.orientation = simd_quatf(angle: p.yaw, axis: [0, 1, 0])
            people[i].entity.scale = V3(repeating: p.size)
            people[i].material.custom.value = [p.stride, min(1, p.speed / 1.25), p.wave, p.head]
            people[i].models[far].components[ModelComponent.self]?.materials = [people[i].material]
        }
    }
}
