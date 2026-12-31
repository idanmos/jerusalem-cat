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
    private let ball = MeshResource.generateSphere(radius: 1)
    private var paints: [Spark: any Material] = [:]

    init(_ world: World, _ number: Int, _ course: Course) throws {
        (self.course, self.world) = (course, world)
        let shapes = try Shapes(world, .course(number))
        func make(_ name: String) -> Entity { let e = shapes.make(name); root.addChild(e); return e }
        paints = [.pom: glow([1.6, 0.32, 0.2], 0.9), .flame: glow([2.6, 1.25, 0.35], 1), .heart: glow([2.2, 0.35, 0.5], 1)]
        for o in course.items {
            switch o.kind {
            case .pom: poms.append((o, make("pom")))
            case .secret: golden = (o, make("golden"))
            case .kit: beams.append((o, light([1.5, 1.2, 0.7], 0.22)))
            case .lamp:
                let flame = light([3.2, 1.7, 0.5], 1), halo = light([1.6, 0.75, 0.22], 0.34)
                lamps.append((o, flame, halo, 0))
            }
        }
        awnings = course.plats.filter { $0.kind == .tramp }.enumerated().map { i, q in
            let e = make("awning\(i)")
            e.position = V3(SIMD3<Float>(D3(q.x, q.y, q.z)))
            return (q, e, 0, 0)
        }
        baskets = course.ropes.map { rope in let b = make("basket"), w = shapes.make("wheel"); b.addChild(w); return (rope, b, w, 0) }
        cars = course.trains.enumerated().flatMap { n, train in train.cars.enumerated().map { ($1, make("car\(n).\($0)")) } }
        sparks = (0..<48).map { _ in let e = light([1, 1, 1], 1); e.isEnabled = false; return (e, .zero, 9, 1, 0.1, nil) }
    }

    /// `home`: the seconds since the cat came home; then every lantern along the way is lit, one after the other
    func update(_ dt: Double, time: Double, near eye: D3, hero: Runner, home: Double?) {
        let t = Float(time), step = Float(dt)
        for (i, (o, e)) in poms.enumerated() {
            let d = o.at - eye, far = hypot3(d.x, d.y, d.z)
            e.isEnabled = !o.got && far > 2.4 && far < 60 && home == nil
            guard e.isEnabled else { continue }
            let k = Float(i), grow = Float(clamp((far - 2.4) / 1.8) * clamp((60 - far) / 12))
            e.position = V3(SIMD3<Float>(o.at)) + [0, -0.24 + sin(t * 2.4 + k * 0.6) * 0.09, 0]
            e.orientation = simd_quatf(angle: t * 1.4 + k * 0.4, axis: [0, 1, 0]) * simd_quatf(angle: 0.18, axis: [0, 0, 1])
            e.scale = V3(repeating: 4.7 * max(0.01, grow))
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
        // an awning is a spring: the cat's landing pushes it down
        for i in awnings.indices {
            if hero.events.contains(where: { if case .bounce(let q) = $0 { q === awnings[i].plat } else { false } }) { awnings[i].speed = 9 }
            if hero.on === awnings[i].plat { awnings[i].speed += 26 * step }
            awnings[i].speed += (-awnings[i].dip * 170 - awnings[i].speed * 9) * step
            awnings[i].dip += awnings[i].speed * step
            awnings[i].cloth.scale = [1, 1 + awnings[i].dip * 7, 1]
        }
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
