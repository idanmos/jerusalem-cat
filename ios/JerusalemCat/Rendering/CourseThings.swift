import Foundation
import RealityKit
import simd

/// What moves on a course besides the cats: pomegranates, the flames of lanterns, awnings that give under the cat, baskets on their ropes, and sparks.
@MainActor
final class CourseThings {
    enum Spark { case pom, flame, heart }
    let root = Entity()
    /// Ground paint shares the player's route guidance preference.
    let routePaint = Entity()

    /// Paint paired chevrons at real roof exits and a broken line on the next roof.
    /// - Throws: A mesh generation error if RealityKit cannot build the two batches.
    private func markGaps() throws {
        var gold = [V3](), mint = [V3]()
        // Resolve route endpoints against flat collision tops, excluding trains and props.
        func support(_ point: D3) -> Plat? {
            course.plats.first { roof in
                guard roof.kind == .roof, roof.train == nil, roof.slope == 0, abs(roof.y - point.y) < 0.06 else { return false }
                let local = roof.local(point.x, point.z)
                return abs(local.x) <= roof.halfX + 0.08 && abs(local.z) <= roof.halfZ + 0.08
            }
        }
        for (start, end) in zip(course.way, course.way.dropFirst()) {
            guard !start.around, !end.around, (1.1...10).contains(end.s - start.s),
                  let from = support(start.p), let to = support(end.p), from !== to else { continue }
            let forward = D3(end.p.x - start.p.x, 0, end.p.z - start.p.z) / (end.s - start.s)
            let right = D3(-forward.z, 0, forward.x)
            // Reject an entire stroke if it would hang over an oblique corner.
            func stroke(_ roof: Plat, _ origin: D3, _ x: Double, _ z: Double, _ dx: Double, _ dz: Double, _ width: Double) -> [V3] {
                let a = D3(origin.x, roof.y + 0.035, origin.z) + right * x + forward * z
                let b = a + right * dx + forward * dz
                let w = forward * width
                let points = [a, b, b + w, a, b + w, a + w]
                guard points.allSatisfy({ p in
                    let q = roof.local(p.x, p.z)
                    return abs(q.x) < roof.halfX && abs(q.z) < roof.halfZ
                }) else { return [] }
                return points.map { V3($0) }
            }
            var arrows = [V3](), landing = [V3]()
            for z in [-2.18, -1.48] {
                arrows += stroke(from, start.p, -0.93, z, 0.93, 0.44, 0.23)
                arrows += stroke(from, start.p, 0, z + 0.44, 0.93, -0.44, 0.23)
            }
            for x in [-1.08, -0.30, 0.48] { landing += stroke(to, end.p, x, 1.08, 0.60, 0, 0.32) }
            guard arrows.count == 24, landing.count == 18 else { continue }
            gold += arrows
            mint += landing
        }
        for (points, color) in [(gold, V3(1, 0.58, 0.08)), (mint, V3(0.12, 0.94, 0.78))] where !points.isEmpty {
            var descriptor = MeshDescriptor()
            descriptor.positions = MeshBuffers.Positions(points)
            descriptor.normals = MeshBuffers.Normals(Array(repeating: V3(0, 1, 0), count: points.count))
            descriptor.primitives = .triangles(points.indices.map { UInt32($0) })
            let mesh = try MeshResource.generate(from: [descriptor])
            routePaint.addChild(ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: .init(red: CGFloat(color.x), green: CGFloat(color.y), blue: CGFloat(color.z), alpha: 1))]))
        }
        root.addChild(routePaint)
    }

    private let course: Course, world: World
    private var poms: [(item: Course.Item, entity: Entity)] = [], golden: (item: Course.Item, entity: Entity)?
    private var lamps: [(item: Course.Item, flame: Entity, halo: Entity, lit: Float)] = []
    private var awnings: [(plat: Plat, cloth: Entity, dip: Float, speed: Float)] = []
    private var baskets: [(rope: Rope, basket: Entity, wheel: Entity, at: Double)] = []
    private var cars: [(plat: Plat, body: Entity, leaves: [(entity: Entity, shut: Float, open: Float)], riders: [Entity], open: Float, warn: Float)] = []     // of the light rail, with its doors and people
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

    /// Share one flared calyx across the fruit. Its base overlaps the baked skin at y = 0.106.
    /// - Returns: A double-sided crown with six tapered sepals.
    /// - Throws: A mesh generation error if RealityKit cannot allocate the geometry.
    private static func calyx() throws -> MeshResource {
        var vertices = [V3](), normals = [V3]()
        for index in 0..<12 {
            let angle = Float(index) * .pi / 6
            let tip = index.isMultiple(of: 2)
            let radial = V3(cos(angle), 0, sin(angle))
            vertices.append(radial * 0.013)
            vertices.append(radial * (tip ? 0.026 : 0.015) + V3(0, tip ? 0.030 : 0.012, 0))
            let normal = simd_normalize(radial - V3(0, 0.4, 0))
            normals.append(contentsOf: [normal, normal])
        }
        var indices = [UInt32]()
        for i: UInt32 in 0..<12 {
            let a = i * 2, b = (a + 2) % 24
            indices.append(contentsOf: [a, a + 1, b, b, a + 1, b + 1])
        }
        var mesh = MeshDescriptor()
        mesh.positions = MeshBuffers.Positions(vertices + vertices)
        mesh.normals = MeshBuffers.Normals(normals + normals.map { -$0 })
        mesh.primitives = .triangles(indices + indices.reversed().map { $0 + 24 })
        return try MeshResource.generate(from: [mesh])
    }

    init(_ world: World, _ number: Int, _ course: Course) throws {
        (self.course, self.world) = (course, world)
        dressing = RoofFloor.dressing(course, number: number)
        roofs = RoofFloor(course)
        try markGaps()
        let shapes = try Shapes(world, .course(number))
        func make(_ name: String) -> Entity { let e = shapes.make(name); root.addChild(e); return e }
        let calyx = try Self.calyx()
        let rind = SimpleMaterial(color: .init(red: 0.47, green: 0.15, blue: 0.045, alpha: 1), roughness: 0.78, isMetallic: false)
        paints = [.pom: glow([1.5, 0.64, 0.11], 0.84), .flame: glow([2.6, 1.25, 0.35], 1), .heart: glow([2.2, 0.35, 0.5], 1)]
        for o in course.items {
            switch o.kind {
            case .pom:
                let e = make("pom")
                let crown = Entity() // the calyx: a pomegranate, not a red ball
                crown.components.set(ModelComponent(mesh: calyx, materials: [rind]))
                crown.position = [0, 0.106, 0]
                e.addChild(crown)
                poms.append((o, e))
            case .secret:
                let fruit = make("golden")
                let crown = ModelEntity(mesh: calyx, materials: [SimpleMaterial(color: .init(red: 0.98, green: 0.64, blue: 0.17, alpha: 1), roughness: 0.35, isMetallic: true)])
                crown.position = [0, 0.106, 0]
                fruit.addChild(crown)
                golden = (o, fruit)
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
        cars = course.trains.enumerated().flatMap { n, train in train.cars.enumerated().map { i, q in
            let body = make("car\(n).\(i)")
            let dressed = CourseThings.dressCar(body, halfZ: Float(q.halfZ), seed: n * 7 + i)
            return (q, body, dressed.leaves, dressed.riders, Float(1), Float(0))
        } }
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
            e.position = V3(SIMD3<Float>(o.at)) + [0, -0.18 + sin(t * 1.8 + k * 0.6) * 0.047, 0]
            e.orientation = simd_quatf(angle: t * 0.57 + k * 0.4, axis: [0, 1, 0]) * simd_quatf(angle: 0.18, axis: [0, 0, 1])
            e.scale = V3(repeating: 2.85 * (0.92 + 0.16 * abs(sin(k * 12.9898))) * max(0.01, grow)) // each its own size, none a ball on the head
        }
        for i in cars.indices {
            let q = cars[i].plat, e = cars[i].body
            let d = hypot(q.x - eye.x, q.z - eye.z)
            e.isEnabled = d < 260
            guard e.isEnabled else { continue }
            e.position = V3(SIMD3<Float>(D3(q.x, q.bottom, q.z)))
            e.orientation = simd_quatf(angle: Float(q.yaw), axis: [0, 1, 0]) * simd_quatf(angle: -atan(Float(q.slope)), axis: [1, 0, 0])
            // doors stand open while the train waits, close as it pulls away, open again on arrival;
            // the rules have no dwell, so this is the picture only, never the physics
            let near = d < 90
            for leaf in cars[i].leaves { leaf.entity.isEnabled = near }
            for rider in cars[i].riders { rider.isEnabled = near }
            guard near else { continue }
            // doors warn before they close: a held half-open beat while the train begins
            // to pull, then shut; on arrival they open once it has truly stopped
            let speed = Float(q.train?.speed ?? 0)
            cars[i].warn = speed < 0.05 ? 0 : min(1, cars[i].warn + step / 0.9)
            let want: Float = speed < 0.05 ? 1 : cars[i].warn < 1 ? 0.45 : 0
            cars[i].open += (want - cars[i].open) * ease(2.2, step)
            for leaf in cars[i].leaves { leaf.entity.position.z = lerp(leaf.shut, leaf.open, cars[i].open) }
            for (k, rider) in cars[i].riders.enumerated() {   // sway with the ride; stopped, they look out at the cat
                rider.position.y = 1.98 + sin(t * (1.2 + speed * 0.35) + Float(k) * 2.3) * (0.006 + min(0.02, speed * 0.004))
                rider.orientation = simd_quatf(angle: speed < 0.05 && d < 25 ? sin(t * 0.6 + Float(k)) * 0.35 : sin(t * 0.4 + Float(k) * 1.7) * 0.12, axis: [0, 1, 0])
            }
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

    /// Doors and people for a car whose baked shape is a solid loft: dark recesses, two
    /// sliding leaves a door, and riders' heads and shoulders in the window band, all
    /// children of the car so they ride with it. The proper cutouts need the binary regen.
    private static func dressCar(_ body: Entity, halfZ: Float, seed: Int) -> (leaves: [(entity: Entity, shut: Float, open: Float)], riders: [Entity]) {
        func paint(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ rough: MaterialScalarParameter = 0.7) -> SimpleMaterial {
            SimpleMaterial(color: .init(red: r, green: g, blue: b, alpha: 1), roughness: rough, isMetallic: false)
        }
        let recess = paint(0.05, 0.05, 0.06, 0.95), leafLow = paint(0.92, 0.92, 0.9, 0.5), leafHigh = paint(0.16, 0.18, 0.2, 0.35)
        let coats = [paint(0.35, 0.25, 0.4), paint(0.2, 0.3, 0.45), paint(0.55, 0.3, 0.2), paint(0.25, 0.4, 0.3), paint(0.6, 0.55, 0.45)]
        let skins = [paint(0.886, 0.69, 0.541, 0.55), paint(0.706, 0.482, 0.337, 0.55), paint(0.902, 0.741, 0.604, 0.55)]
        var leaves: [(entity: Entity, shut: Float, open: Float)] = [], riders: [Entity] = []
        let centres: [Float] = halfZ > 7 ? [-0.61, 0, 0.61].map { $0 * halfZ } : [-0.42, 0.42].map { $0 * halfZ }
        for side in [Float(-1), 1] {
            for centre in centres {
                let hole = Entity()
                hole.components.set(ModelComponent(mesh: .generateBox(size: [0.02, 1.95, 1.24]), materials: [recess]))
                hole.position = [side * 1.398, 1.32, centre]; body.addChild(hole)
                for dir in [Float(-1), 1] {
                    let leaf = Entity()
                    let low = Entity(); low.components.set(ModelComponent(mesh: .generateBox(size: [0.025, 1.1, 0.62]), materials: [leafLow])); low.position = [0, -0.42, 0]
                    let high = Entity(); high.components.set(ModelComponent(mesh: .generateBox(size: [0.025, 0.85, 0.62]), materials: [leafHigh])); high.position = [0, 0.55, 0]
                    leaf.addChild(low); leaf.addChild(high)
                    leaf.position = [side * 1.415, 1.32, centre + dir * 0.31]
                    body.addChild(leaf)
                    leaves.append((leaf, centre + dir * 0.31, centre + dir * 0.89))
                }
            }
            for k in 0..<3 {   // riders between the doors, heads in the window band
                let z = (Float(k) - 1) * halfZ * 0.55 + (side > 0 ? halfZ * 0.18 : -halfZ * 0.18)
                let rider = Entity()
                let shoulders = Entity(); shoulders.components.set(ModelComponent(mesh: .generateBox(size: [0.03, 0.42, 0.46], cornerRadius: 0.08), materials: [coats[(seed + k + (side > 0 ? 2 : 0)) % coats.count]]))
                shoulders.position = [0, -0.38, 0]
                let head = Entity(); head.components.set(ModelComponent(mesh: .generateSphere(radius: 0.13), materials: [skins[(seed + k) % skins.count]]))
                rider.addChild(shoulders); rider.addChild(head)
                rider.position = [side * 1.40, 1.98, z]
                body.addChild(rider); riders.append(rider)
            }
        }
        return (leaves, riders)
    }

    /// Short amber flecks keep takeoffs readable during a chain of fruit.
    /// - Parameters:
    ///   - at: World-space pickup location.
    ///   - count: Requested particle count.
    ///   - kind: Pickup effect.
    func burst(_ at: D3, _ count: Int, _ kind: Spark) {
        for _ in 0..<(kind == .pom ? min(3, count) : count) {
            let i = next, a = Float.random(in: 0...(2 * .pi)), v = Float.random(in: 0.7...2)
            next = (next + 1) % sparks.count
            if sparks[i].kind != kind { sparks[i].kind = kind; sparks[i].entity.components[ModelComponent.self]?.materials = [paints[kind]!] }
            sparks[i].entity.position = V3(SIMD3<Float>(at))
            let lifetime: Float = kind == .pom ? .random(in: 0.17...0.32) : .random(in: 0.45...0.95)
            let radius: Float = kind == .pom ? .random(in: 0.035...0.07) : .random(in: 0.08...0.17)
            (sparks[i].v, sparks[i].life, sparks[i].long, sparks[i].size) = ([cos(a) * v, .random(in: 0.8...2.6), sin(a) * v], 0, lifetime, radius)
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
            .init(semantic: .color, format: .float4, offset: 40), // after two float3s and two float2s
        ]
        d.vertexLayouts = [.init(bufferIndex: 0, bufferStride: MemoryLayout<ClothPoint>.stride)]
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
