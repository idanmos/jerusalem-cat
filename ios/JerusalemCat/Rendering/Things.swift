import Foundation
import RealityKit

/// What can be met, taken and played with, as it is seen: people, pomegranates, rugs, pots and cushions. Life says where everything is.
@MainActor
final class Things {
    let root = Entity()
    private let shapes: Shapes
    private var poms: [Entity] = [], pots: [Entity?] = []
    private let people: PeopleBodies
    private var golden = Entity(), balls: [Entity] = [], looseThings: [Entity] = [], looseHanging: [Entity] = [], spills: [Entity] = []
    private var clothMeshes: [(mesh: LowLevelMesh, entity: Entity, cloth: Int, still: Bool)] = []
    private let world: World

    init(world: World, life: Life) throws {
        self.world = world
        shapes = try Shapes(world, .roaming)
        people = try PeopleBodies(world, count: life.people.count)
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
        // what tips, what hangs and the washing, first in the roaming; a missing shape draws nothing, as on a course
        looseThings = life.loose.things.map { let e = round.make($0.kind.rawValue); root.addChild(e); return e }
        looseHanging = life.loose.hanging.map { let e = round.make("hanging-" + $0.kind.rawValue); root.addChild(e); return e }
        spills = life.loose.things.map { let e = round.make($0.kind == .bucket ? "spill-water" : "spill-earth"); e.isEnabled = false; root.addChild(e); return e }
        for i in life.loose.cloths.indices { if let made = try? clothMesh(life.loose.cloths[i]) { clothMeshes.append((made.0, made.1, i, false)) } }
        root.addChild(people.root)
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
        for (e, thing) in zip(looseThings, life.loose.things) {
            let shown = thing.shown
            e.isEnabled = !thing.broken && simd_length(shown.at - near) < 40
            if e.isEnabled { e.position = shown.at; e.orientation = shown.turned }
        }
        for (e, thing) in zip(spills, life.loose.things) {   // what spilt stays where it fell, until somebody tidies
            e.isEnabled = thing.spilt && (thing.asleep || thing.broken) && simd_length(thing.at - near) < 40
            if e.isEnabled { e.position = thing.at + V3(thing.lean.x, 0, thing.lean.y) * thing.reach * 1.5 + [0, 0.006, 0]; e.orientation = simd_quatf(angle: thing.yaw, axis: [0, 1, 0]) }
        }
        for (e, hung) in zip(looseHanging, life.loose.hanging) {
            let shown = hung.shown
            e.isEnabled = simd_length(shown.at - near) < 40
            if e.isEnabled { e.position = shown.at; e.orientation = shown.turned }
        }
        for i in clothMeshes.indices { // a cloth that hangs still was written once, and is left alone
            let cloth = life.loose.cloths[clothMeshes[i].cloth], near = simd_length(cloth.middle - near) < 40
            if clothMeshes[i].entity.isEnabled != near { clothMeshes[i].entity.isEnabled = near }
            if near, cloth.awake || !clothMeshes[i].still { writeCloth(clothMeshes[i].mesh, cloth) }
            if near { clothMeshes[i].still = !cloth.awake }
        }
        people.show(life.people.map(\.figure), from: near)
    }

    // MARK: cloth, point by point, as on a course (CourseThings) but at the cat's real size
    private struct ClothPoint { var place, normal: (Float, Float, Float); var uv, uv1: (Float, Float); var colour: (Float, Float, Float, Float); var pad: (Float, Float) }
    private func clothMesh(_ cloth: Loose.Cloth) throws -> (LowLevelMesh, Entity) {
        var d = LowLevelMesh.Descriptor()
        d.vertexCapacity = cloth.points.count
        d.indexCapacity = cloth.indices.count * 2
        d.indexType = .uint32
        d.vertexAttributes = [
            .init(semantic: .position, format: .float3, offset: 0), .init(semantic: .normal, format: .float3, offset: 12),
            .init(semantic: .uv0, format: .float2, offset: 24), .init(semantic: .uv1, format: .float2, offset: 32),
            .init(semantic: .color, format: .float4, offset: 40), // after two float3s and two float2s
        ]
        d.vertexLayouts = [.init(bufferIndex: 0, bufferStride: MemoryLayout<ClothPoint>.stride)]
        let mesh = try LowLevelMesh(descriptor: d)
        var both: [UInt32] = cloth.indices
        for k in stride(from: 0, to: cloth.indices.count, by: 3) { both += [cloth.indices[k], cloth.indices[k + 2], cloth.indices[k + 1]] }
        mesh.withUnsafeMutableIndices { to in both.withUnsafeBytes { to.copyMemory(from: $0) } }
        mesh.parts.replaceAll([LowLevelMesh.Part(indexCount: d.indexCapacity, topology: .triangle, bounds: BoundingBox(min: [-60, -10, -60], max: [60, 30, 60]))])
        let e = Entity()
        e.components.set(ModelComponent(mesh: try MeshResource(from: mesh), materials: [world.material("plain")]))
        e.components.set(DynamicLightShadowComponent(castsShadow: true))
        root.addChild(e)
        return (mesh, e)
    }
    private func writeCloth(_ mesh: LowLevelMesh, _ cloth: Loose.Cloth) {
        let n = cloth.across + 1, tint = V3(sqrt(cloth.colour.x), sqrt(cloth.colour.y), sqrt(cloth.colour.z))
        mesh.replaceUnsafeMutableBytes(bufferIndex: 0) { to in
            let to = to.bindMemory(to: ClothPoint.self)
            for k in cloth.points.indices {
                let i = k % n, j = k / n
                let a = cloth.points[j * n + min(i + 1, cloth.across)] - cloth.points[j * n + max(i - 1, 0)]
                let b = cloth.points[min(j + 1, cloth.down) * n + i] - cloth.points[max(j - 1, 0) * n + i]
                let p = cloth.points[k], normal = simd_normalize(simd_cross(b, a) + [0, 0, 0.0001])
                let shade: Float = i % 2 == 0 ? 1 : 0.88
                to[k] = ClothPoint(place: (p.x, p.y, p.z), normal: (normal.x, normal.y, normal.z),
                                   uv: (Float(i) / Float(cloth.across), Float(j) / Float(cloth.down)), uv1: (0.12, 0),
                                   colour: (tint.x * shade, tint.y * shade, tint.z * shade, 1), pad: (0, 0))
            }
        }
    }
}
