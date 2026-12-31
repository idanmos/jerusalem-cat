import Foundation
import RealityKit
import simd

/// What moves on a course besides the cats: pomegranates, the flames of lanterns, awnings that give under the cat, baskets on their ropes, and sparks.
@MainActor
final class CourseThings {
    enum Spark { case pom, flame, heart }
    let root = Entity()

    private let course: Course, world: World
    private var poms: [(item: Course.Item, entity: Entity)] = [], golden: (item: Course.Item, entity: Entity)?
    private var lamps: [(item: Course.Item, flame: Entity, halo: Entity, lit: Float)] = []
    private var awnings: [(plat: Plat, cloth: Entity, dip: Float, speed: Float)] = []
    private var baskets: [(rope: Rope, basket: Entity, wheel: Entity, at: Double)] = []
    private var cars: [(plat: Plat, body: Entity)] = []     // of the light rail
    private var beams: [(item: Course.Item, entity: Entity)] = []
    private var sparks: [(entity: Entity, v: V3, life: Float, long: Float, size: Float, kind: Spark?)] = [], next = 0
    // what hangs and what tips beside the way (RoofFloor.dressing), in the cat's own measure
    private var dressing: Loose
    private let roofs: RoofFloor
    private var looseThings: [Entity] = [], looseHanging: [Entity] = [], spills: [Entity] = []
    private var clothMeshes: [(mesh: LowLevelMesh, entity: Entity, cloth: Int)] = []
    private var awningCloths: [Int] = []   // the cloth of each awning plat, in the same order
    private let ball = MeshResource.generateSphere(radius: 1)
    private var paints: [Spark: any Material] = [:]

    init(_ world: World, _ number: Int, _ course: Course) throws {
        (self.course, self.world) = (course, world)
        dressing = RoofFloor.dressing(course, number: number)
        roofs = RoofFloor(course)
        let shapes = try Shapes(world, .course(number))
        func make(_ name: String) -> Entity { let e = shapes.make(name); root.addChild(e); return e }
        paints = [.pom: glow([1.6, 0.32, 0.2], 0.9), .flame: glow([2.6, 1.25, 0.35], 1), .heart: glow([2.2, 0.35, 0.5], 1)]
        for o in course.items {
            switch o.kind {
            case .pom:
                let e = make("pom")
                let crown = Entity() // the calyx: a pomegranate, not a red ball
                crown.components.set(ModelComponent(mesh: .generateCone(height: 0.04, radius: 0.022),
                    materials: [SimpleMaterial(color: .init(red: 0.32, green: 0.16, blue: 0.08, alpha: 1), roughness: 0.95, isMetallic: false)]))
                crown.position = [0, 0.13, 0]; e.addChild(crown)
                poms.append((o, e))
            case .secret: golden = (o, make("golden"))
            case .kit: beams.append((o, light([1.5, 1.2, 0.7], 0.22)))
            case .lamp:
                let flame = light([3.2, 1.7, 0.5], 1), halo = light([1.6, 0.75, 0.22], 0.34)
                lamps.append((o, flame, halo, 0))
            }
        }
        let canvas: [(Double, Double, Double)] = [(0.62, 0.52, 0.38), (0.55, 0.42, 0.32), (0.48, 0.52, 0.44), (0.58, 0.46, 0.42), (0.44, 0.48, 0.52)]
        awnings = course.plats.filter { $0.kind == .tramp }.enumerated().map { i, q in
            let e = make("awning\(i)")
            // the baked awning is neon green; faded canvas instead, one shared material per tone
            let c = canvas[i % canvas.count] // the model lives on child entities, not on e itself
            for child in e.children { if var model = child.components[ModelComponent.self] {
                model.materials = [SimpleMaterial(color: .init(red: CGFloat(c.0), green: CGFloat(c.1), blue: CGFloat(c.2), alpha: 1), roughness: 0.92, isMetallic: false)]
                child.components.set(model) } }
            e.position = V3(SIMD3<Float>(D3(q.x, q.y, q.z)))
            return (q, e, 0, 0)
        }
        baskets = course.ropes.map { rope in let b = make("basket"), w = shapes.make("wheel"); b.addChild(w); return (rope, b, w, 0) }
        let looseShapes = try Shapes(world, file: "Places/loose", "things")
        looseThings = dressing.things.map { let e = looseShapes.make($0.kind.rawValue); e.scale = V3(repeating: CourseCat.size); root.addChild(e); return e }
        looseHanging = dressing.hanging.map { let e = looseShapes.make("hanging-" + $0.kind.rawValue); e.scale = V3(repeating: CourseCat.size); root.addChild(e); return e }
        spills = dressing.things.map { let e = looseShapes.make($0.kind == .bucket ? "spill-water" : "spill-earth"); e.scale = V3(repeating: CourseCat.size); e.isEnabled = false; root.addChild(e); return e }
        awningCloths = dressing.cloths.indices.filter { dressing.cloths[$0].kind == .awning }
        for i in dressing.cloths.indices {
            if let made = try? clothMesh(dressing.cloths[i]) { clothMeshes.append((made.0, made.1, i)) }
        }
        cars = course.trains.enumerated().flatMap { n, train in train.cars.enumerated().map { ($1, make("car\(n).\($0)")) } }
        sparks = (0..<48).map { _ in let e = light([1, 1, 1], 1); e.isEnabled = false; return (e, .zero, 9, 1, 0.1, nil) }
    }

    /// `home`: the seconds since the cat came home; then every lantern along the way is lit, one after the other
    /// Answers the knocks of what hangs and tips, in the cat's own measure, to be heard.
    @discardableResult
    func update(_ dt: Double, time: Double, near eye: D3, hero: Runner, home: Double?) -> [Loose.Knock] {
        let t = Float(time), step = Float(dt)
        for (i, (o, e)) in poms.enumerated() {
            let d = o.at - eye, far = hypot3(d.x, d.y, d.z)
            e.isEnabled = !o.got && far > 2.4 && far < 60 && home == nil
            guard e.isEnabled else { continue }
            let k = Float(i), grow = Float(clamp((far - 2.4) / 1.8) * clamp((60 - far) / 12))
            e.position = V3(SIMD3<Float>(o.at)) + [0, -0.24 + sin(t * 2.4 + k * 0.6) * 0.09, 0]
            e.orientation = simd_quatf(angle: t * 1.4 + k * 0.4, axis: [0, 1, 0]) * simd_quatf(angle: 0.18, axis: [0, 0, 1])
            e.scale = V3(repeating: 3.4 * (0.92 + 0.16 * abs(sin(k * 12.9898))) * max(0.01, grow)) // each its own size, none a ball on the head
        }
        for (q, e) in cars {
            let d = hypot(q.x - eye.x, q.z - eye.z)
            e.isEnabled = d < 260
            guard e.isEnabled else { continue }
            e.position = V3(SIMD3<Float>(D3(q.x, q.bottom, q.z)))
            e.orientation = simd_quatf(angle: Float(q.yaw), axis: [0, 1, 0]) * simd_quatf(angle: -atan(Float(q.slope)), axis: [1, 0, 0])
        }
        if let (o, e) = golden {
            e.isEnabled = !o.got
            e.position = V3(SIMD3<Float>(o.at)) + [0, sin(t * 2) * 0.12 - 0.3, 0]
            e.orientation = simd_quatf(angle: t * 1.5, axis: [0, 1, 0]); e.scale = V3(repeating: 6)
        }
        for (o, e) in beams {
            e.isEnabled = !o.got
            e.position = V3(SIMD3<Float>(o.at)) + [0, 0.5, 0]
            e.scale = V3(repeating: 1.25 + 0.12 * sin(t * 3))
        }
        for i in lamps.indices {
            let l = lamps[i], on = l.item.got || (home.map { $0 * 14 > hypot(l.item.at.x - hero.p.x, l.item.at.z - hero.p.z) } ?? false)
            lamps[i].lit += ((on ? 1 : 0) - l.lit) * ease(4, step)
            let lit = lamps[i].lit, k = Float(i), flicker = 0.85 + 0.1 * sin(t * 11 + k * 3) + 0.07 * sin(t * 23 + k)
            (l.flame.isEnabled, l.halo.isEnabled) = (lit > 0.02, lit > 0.02)
            guard lit > 0.02 else { continue }
            let at = V3(SIMD3<Float>(l.item.at)) + [0, 1.6, 0]
            l.flame.position = at + [sin(t * 9 + k) * 0.01, 0, 0]
            l.flame.scale = V3(0.09, 0.16 * flicker, 0.09) * lit
            l.halo.position = at; l.halo.scale = V3(repeating: 0.85 * flicker * lit)
        }
        // an awning is cloth on its frame: the cat's landing pushes it down and it swings after.
        // The throw itself is the rules', unchanged. Where the cloth could not be made, the baked
        // awning dips as a spring, as before.
        for i in awnings.indices {
            let landed = hero.events.contains(where: { if case .bounce(let q) = $0 { q === awnings[i].plat } else { false } })
            if i < awningCloths.count, clothMeshes.contains(where: { $0.cloth == awningCloths[i] }) {
                awnings[i].cloth.isEnabled = false
                if landed { dressing.stirCloth(awningCloths[i], [0, -2.4, 0]) }
                if hero.on === awnings[i].plat { dressing.stirCloth(awningCloths[i], [0, -0.35, 0]) }
            } else {
                if landed { awnings[i].speed = 9 }
                if hero.on === awnings[i].plat { awnings[i].speed += 26 * step }
                awnings[i].speed += (-awnings[i].dip * 170 - awnings[i].speed * 9) * step
                awnings[i].dip += awnings[i].speed * step
                awnings[i].cloth.scale = [1, 1 + awnings[i].dip * 7, 1]
            }
        }
        // what hangs and what tips answers the cat and never blocks it
        dressing.update(step, roofs, hero: Cat(hero))
        dressing.tidy(Cat(hero).position)
        for (e, thing) in zip(spills, dressing.things) {
            let at = (thing.at + V3(thing.lean.x, 0, thing.lean.y) * thing.reach * 1.5 + [0, 0.006, 0]) * CourseCat.size
            e.isEnabled = thing.spilt && (thing.asleep || thing.broken) && hypot(at.x - Float(eye.x), at.z - Float(eye.z)) < 70
            if e.isEnabled { e.position = at; e.orientation = simd_quatf(angle: thing.yaw, axis: [0, 1, 0]) }
        }
        for (e, thing) in zip(looseThings, dressing.things) {
            let shown = thing.shown, at = shown.at * CourseCat.size
            e.isEnabled = !thing.broken && hypot(at.x - Float(eye.x), at.z - Float(eye.z)) < 70
            if e.isEnabled { e.position = at; e.orientation = shown.turned }
        }
        for (e, hung) in zip(looseHanging, dressing.hanging) {
            let shown = hung.shown, at = shown.at * CourseCat.size
            e.isEnabled = hypot(at.x - Float(eye.x), at.z - Float(eye.z)) < 70
            if e.isEnabled { e.position = at; e.orientation = shown.turned }
        }
        for made in clothMeshes { writeCloth(made.mesh, made.entity, dressing.cloths[made.cloth], near: eye) }
        for i in baskets.indices {
            let b = baskets[i], l = b.rope, on = hero.state == .line && hero.rope === l, q = l.point(l.at), way = atan2(-(l.b.x - l.a.x), -(l.b.z - l.a.z))
            b.basket.position = V3(SIMD3<Float>(D3(q.x, q.y + Runner.hang + l.bob, q.z)))
            let swing = Float(l.swing) + (on ? 0 : sin(t * 1.1 + Float(i) * 7) * 0.035)
            b.basket.orientation = simd_quatf(angle: Float(way), axis: [0, 1, 0]) * simd_quatf(angle: on ? 0 : sin(t * 1.3 + Float(i) * 9) * 0.02, axis: [1, 0, 0]) * simd_quatf(angle: swing, axis: [0, 0, 1])
            b.wheel.orientation = b.wheel.orientation * simd_quatf(angle: Float((b.at - l.at) * l.length * 4), axis: [1, 0, 0])
            baskets[i].at = l.at
        }
        for i in sparks.indices where sparks[i].life < sparks[i].long {
            sparks[i].life += step
            sparks[i].v.y -= 3 * step
            let s = sparks[i], left = max(0, 1 - s.life / s.long)
            s.entity.position += s.v * step
            s.entity.scale = V3(repeating: s.size * (0.4 + 0.6 * left) * min(1, left * 4) + 0.001)
            s.entity.isEnabled = left > 0
        }
        return dressing.knocks
    }

    func burst(_ at: D3, _ count: Int, _ kind: Spark) {
        for _ in 0..<count {
            let i = next, a = Float.random(in: 0...(2 * .pi)), v = Float.random(in: 0.7...2)
            next = (next + 1) % sparks.count
            if sparks[i].kind != kind { sparks[i].kind = kind; sparks[i].entity.components[ModelComponent.self]?.materials = [paints[kind]!] }
            sparks[i].entity.position = V3(SIMD3<Float>(at))
            (sparks[i].v, sparks[i].life, sparks[i].long, sparks[i].size) = ([cos(a) * v, .random(in: 0.8...2.6), sin(a) * v], 0, .random(in: 0.45...0.95), .random(in: 0.08...0.17))
        }
    }

    /// The hero in the cat's own measure, for the loose things.
    private struct Cat: Mover {
        var position: V3, velocity: V3, yaw: Float
        var state = Walker.State.ground, events: [Walker.Event] = []
        init(_ hero: Runner) {
            position = V3(SIMD3<Float>(hero.p)) / CourseCat.size
            velocity = V3(SIMD3<Float>(hero.v)) / CourseCat.size
            yaw = Float(hero.face)
        }
        func floor(_ p: V2, below y: Float) -> Float { 0 }
    }

    // MARK: cloth, point by point, as the cape is made

    private struct ClothPoint { var place, normal: (Float, Float, Float); var uv, uv1: (Float, Float); var colour: (Float, Float, Float, Float); var pad: (Float, Float) }
    private func clothMesh(_ cloth: Loose.Cloth) throws -> (LowLevelMesh, Entity) {
        var d = LowLevelMesh.Descriptor()
        d.vertexCapacity = cloth.points.count
        d.indexCapacity = cloth.indices.count * 2   // both sides: plain cloth is not drawn from behind
        d.indexType = .uint32
        d.vertexAttributes = [
            .init(semantic: .position, format: .float3, offset: 0), .init(semantic: .normal, format: .float3, offset: 12),
            .init(semantic: .uv0, format: .float2, offset: 24), .init(semantic: .uv1, format: .float2, offset: 32),
            .init(semantic: .color, format: .float4, offset: 48),
        ]
        d.vertexLayouts = [.init(bufferIndex: 0, bufferStride: 64)]
        let mesh = try LowLevelMesh(descriptor: d)
        var both: [UInt32] = cloth.indices
        for k in stride(from: 0, to: cloth.indices.count, by: 3) { both += [cloth.indices[k], cloth.indices[k + 2], cloth.indices[k + 1]] }
        mesh.withUnsafeMutableIndices { to in both.withUnsafeBytes { to.copyMemory(from: $0) } }
        let part = LowLevelMesh.Part(indexCount: d.indexCapacity, topology: .triangle, bounds: BoundingBox(min: [-7000, -500, -7000], max: [7000, 500, 7000]))
        mesh.parts.replaceAll([part])
        let e = Entity()
        e.components.set(ModelComponent(mesh: try MeshResource(from: mesh), materials: [world.material("plain")]))
        e.components.set(DynamicLightShadowComponent(castsShadow: true))
        root.addChild(e)
        return (mesh, e)
    }
    /// Canvas stripes: every other band a little paler, as woven cloth in the sun.
    private func stripe(_ i: Int, _ tint: V3) -> (Float, Float, Float, Float) { let k: Float = i % 2 == 0 ? 1 : 0.88; return (tint.x * k, tint.y * k, tint.z * k, 1) }
    private func writeCloth(_ mesh: LowLevelMesh, _ entity: Entity, _ cloth: Loose.Cloth, near eye: D3) {
        let middle = cloth.middle * CourseCat.size
        entity.isEnabled = hypot(middle.x - Float(eye.x), middle.z - Float(eye.z)) < 70
        guard entity.isEnabled else { return }
        let n = cloth.across + 1, tint = V3(sqrt(cloth.colour.x), sqrt(cloth.colour.y), sqrt(cloth.colour.z))
        mesh.replaceUnsafeMutableBytes(bufferIndex: 0) { to in
            let to = to.bindMemory(to: ClothPoint.self)
            for k in cloth.points.indices {
                let i = k % n, j = k / n
                let a = cloth.points[j * n + min(i + 1, cloth.across)] - cloth.points[j * n + max(i - 1, 0)]
                let b = cloth.points[min(j + 1, cloth.down) * n + i] - cloth.points[max(j - 1, 0) * n + i]
                let p = cloth.points[k] * CourseCat.size, normal = simd_normalize(simd_cross(b, a) + [0, 0, 0.0001])
                to[k] = ClothPoint(place: (p.x, p.y, p.z), normal: (normal.x, normal.y, normal.z),
                                   uv: (Float(i) / Float(cloth.across), Float(j) / Float(cloth.down)), uv1: (0.12, 0),
                                   colour: stripe(i, tint), pad: (0, 0))
            }
        }
    }

    // MARK: light

    private func glow(_ color: V3, _ strength: Float) -> any Material {
        guard var m = world.material("glow") as? CustomMaterial else { return world.material("glow") }
        m.custom.value = SIMD4(color, strength)
        return m
    }
    private func light(_ color: V3, _ strength: Float) -> Entity {
        let e = Entity()
        e.components.set(ModelComponent(mesh: ball, materials: [glow(color, strength)]))
        e.components.set(DynamicLightShadowComponent(castsShadow: false))
        root.addChild(e)
        return e
    }
}
