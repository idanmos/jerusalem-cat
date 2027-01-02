import Foundation
import RealityKit
import simd

/// A course, from the first roof to the house at its end. The rules are in Runner, Pilot and Score; here they are seen, heard and felt.
@MainActor
final class Run: Stage {
    enum Phase: Equatable { case running, out, home, done }  // no hearts are left; the cat is home, and then the result
    static let steering = [Save.Steering.stick: String(localized: "The left thumb leads, the right thumb jumps"), .swipe: String(localized: "\(Name.cat) runs alone: swipe to a side, up to jump"), .tilt: String(localized: "Tilt to lead, touch to jump")]

    let root = Entity()
    let number: Int, course: Course
    private(set) var score: Score, phase = Phase.running
    private(set) var hud = Hud(), eye = Eye()
    /// Show takeoff and landing paint when route guidance is enabled.
    var marks: Bool {
        get { things.routePaint.isEnabled }
        set { things.routePaint.isEnabled = newValue }
    }
    var steering: Save.Steering
    var aspect: Float { get { Float(camera.aspect) } set { camera.aspect = Double(newValue) } }
    private let tools: Tools, things: CourseThings, body: CatBody, bodies: [CatBody]
    private let cat: Runner, pilot: Pilot, kittens: [Kit], flock: BirdBodies
    private var birds: Birds
    private var loose: Loose, balls: [Entity] = []
    private let roofs: RoofFloor
    private var wild: (herds: Herds, lakes: WaterBirds, bodies: WildBodies)?
    private var zoo: (beasts: Beasts, bodies: BeastBodies)?
    private var passers: (all: Passers, bodies: PeopleBodies)? // people on the paths of a park
    private var lampLight: Entity?   // the nearest lamp of the evening, falling on the cat as it passes
    private var lampAt = V3.zero, twist: Float = 0
    private var camera: CourseCamera, shown: CourseCat, pose = CatPose(), steps = Steps(), thumb = Thumb(), cape = Cape(cut: .shoulder)
    private var slack = D3.zero, time = 0.0, ended = 0.0
    private var word: (line: String, seconds: Float)?
    private var wordRank = 0, began = false   // a heart line is not overwritten by a pomegranate in the same breath
    private let lesson: Lesson, taught: () -> Set<Save.Steering>

    init(_ tools: Tools, _ number: Int, steering: Save.Steering, aspect: Float, taught: @escaping () -> Set<Save.Steering>, learned: @escaping (Save.Steering) -> Void) throws {
        (self.tools, self.number, self.steering, self.taught, lesson) = (tools, number, steering, taught, Lesson(learned: learned))
        course = try Course(Files.data("Courses/\(number)", "json"))
        (score, cat) = (Score(course), Runner(course))
        pilot = Pilot(cat)
        camera = CourseCamera(cat, pilot, aspect: Double(aspect))
        shown = CourseCat(course)
        things = try CourseThings(tools.world, number, course)
        body = try CatBody(.hero, fur: tools.fur, world: tools.world, far: true)
        let course = course
        kittens = course.items.filter { $0.kind == .kit }.map { Kit($0, course: course) }
        bodies = try kittens.map { try CatBody(.other(coat: [2, 4, 3][$0.number % 3]), fur: tools.fur, world: tools.world, far: true) }
        birds = Birds(course, number: number)
        flock = BirdBodies(try tools.world.birds(), birds)
        (roofs, loose) = (RoofFloor(course), RoofFloor.things(course, number: number))
        let round = try Shapes(tools.world, file: "Places/loose", "things")
        balls = loose.balls.map { let e = round.make($0.kind.rawValue); e.scale = V3(repeating: CourseCat.size); root.addChild(e); return e }
        if let life = try? JSONDecoder().decode(Wild.self, from: Files.data("Courses/\(number)life", "json")) {
            let herds = Herds(life, course), lakes = WaterBirds(life), bodies = try WildBodies(herds, lakes, tools.world)
            wild = (herds, lakes, bodies); root.addChild(bodies.root)
        }
        if let yards = try? JSONDecoder().decode([Beasts.Yard].self, from: Files.data("Courses/\(number)yards", "json")) {
            let beasts = Beasts(yards, course), bodies = try BeastBodies(beasts, tools.world)
            zoo = (beasts, bodies); root.addChild(bodies.root)
        }
        if let data = try? Files.data("Courses/\(number)walks", "json"), let all = Passers(data, count: 32, night: course.night) {
            let bodies = try PeopleBodies(tools.world, count: all.figures.count)
            passers = (all, bodies); root.addChild(bodies.root)
        }
        if course.night {   // one real light, no shadow, carried from lamp to lamp
            let light = Entity()
            light.components.set(PointLightComponent(color: .init(red: 1, green: 0.72, blue: 0.42, alpha: 1), intensity: 0, attenuationRadius: 12))
            lampLight = light; root.addChild(light)
        }
        for cat in [body] + bodies { root.addChild(cat.root) }
        root.addChild(flock.root)
        root.addChild(things.root)
        tools.feel.birds(at: [])
        tell()
    }

    /// Selects short scoring and bird-assisted recovery before the first frame.
    func startSprint() {
        score.startSprint(number: number, runner: cat)
    }

    /// Keep only steering instructions in timed sprints.
    func takeWord() -> (line: String, seconds: Float)? {
        defer { word = nil; wordRank = 0 }
        return score.sprint == nil || wordRank == 1 ? word : nil
    }
    private func say(_ line: String, _ seconds: Float, rank: Int) { if rank >= wordRank { word = (line, seconds); wordRank = rank } }
    func act() { pose.meow(); tools.feel.meow() }

    func update(_ dt: Float, _ hands: Hands, lean: V2?) {
        let dt = Double(dt)
        if phase == .running { teach(hands, lean); lesson.step(dt) }
        time += dt
        switch phase {
        case .running: play(dt, hands, lean)
        case .home: ended += dt; if ended > 4.2 { phase = .done }
        case .out, .done: ended += dt
        }
        let home = phase == .home || (phase == .done && score.sprint == nil)
        show(dt, home: home)
        if home { arrive(dt) } else { eye = Eye(position: V3(SIMD3<Float>(camera.position)), target: V3(SIMD3<Float>(camera.target)), tilt: Float(camera.tilt), field: Float(camera.field)) }
        cat.events.removeAll(); score.news.removeAll()
        tell()
    }

    // MARK: the rules

    /// Without a phone to lean, or with keys or a controller in hand, the stick leads.
    private func way(_ hands: Hands, _ lean: V2?) -> Save.Steering { steering == .tilt && (lean == nil || hands.byDevice) ? .stick : steering }

    /// A way of steering that is new to the player begins with its lesson, also when it is changed on the way.
    private func teach(_ hands: Hands, _ lean: V2?) {
        let way = way(hands, lean)
        if way != lesson.way {
            let known = taught().contains(way)
            if known, began { say(Run.steering[way]!, 4.5, rank: 1) }   // only when changed on the way; at the start the short onboarding is enough (Idan, Dec 31)
            began = true
            lesson.start(way, teach: !known)
        }
        lesson.lead(ahead: -Double(hands.stick.y))
    }

    private func play(_ dt: Double, _ hands: Hands, _ lean: V2?) {
        var push: Pilot.Push?, brake = false
        switch way(hands, lean) {
        case .stick: push = thumb.push(hands.stick, dt)
        case .tilt: push = .init(side: Double(lean?.x ?? 0), ahead: 1, place: true)
        case .swipe: for d in hands.takeStrokes() { if d.y == 0 { pilot.step(Double(d.x)) } }; brake = hands.down && cat.state == .ground
        }
        let press = hands.takePress()
        var left = dt, first = true
        while left > 1e-6 { // the rules were made for sixty steps a second or more
            let h = min(left, 1 / 60)
            var wish = pilot.steer(h, brake: brake, push: push)
            wish.jump = hands.jumping || press && first
            wish.press = press && first
            wish.dive = steering == .swipe && hands.down && cat.state == .air
            let at = cat.p, speed = hypot3(cat.v.x, cat.v.y, cat.v.z)
            // Rendering consumes the whole frame. Scoring consumes each physics event once.
            let firstEvent = cat.events.count
            let fast = cat.state == .ground ? hypot(cat.v.x, cat.v.z) : 0
            cat.step(h, wish)
            slack = CourseCat.ease(slack, from: at, to: cat, speed: speed, h)
            score.step(h, cat, wish, fast: fast, eventsFrom: firstEvent)
            if score.sprint?.finish != nil { break }
            if cat.events.dropFirst(firstEvent).contains(where: { if case .set = $0 { true } else { false } }) { pilot.restart(); steps.forget() }
            left -= h; first = false
        }
        steps.update(dt, cat)
        if score.lost { phase = .out; ended = 0; tools.feel.sad() }
        else if score.home != nil { phase = score.sprint == nil ? .home : .done; ended = 0; tools.feel.arrive(cat.p) }
    }

    // MARK: what is seen and heard

    private func show(_ dt: Double, home: Bool) {
        for e in cat.events {
            switch e {
            case .land(let v, _): camera.land(v)
            case .glide: camera.glide(lane: pilot.lane)
            default: break
            }
            tools.feel.hear(e, cat)
        }
        for n in score.news { hear(n) }
        if phase == .running { camera.update(dt, cat, pilot, shown: cat.p + slack) }
        shown.follow(cat, slack: slack, sitting: home, Float(dt))
        if home { shown.face(eye.position, ease: Float(1 - exp(-dt * 5))) }
        let lost = kittens.first { !$0.item.got && hypot($0.item.at.x - cat.p.x, $0.item.at.z - cat.p.z) < 9 }
        pose.capeOpen = cape.tucked
        // the rules keep only the middle out of walls; the spine bends aside where head or hind would clip
        let ahead = V2(-sin(shown.yaw), -cos(shown.yaw)), right = V2(-ahead.y, ahead.x)
        func pushed(_ along: Float) -> Float { var q = shown.position + V3(ahead.x, 0, ahead.y) * along; let was = q; course.pushOut(&q); return (q.x - was.x) * right.x + (q.z - was.z) * right.y }
        let want = clamp(-(pushed(0.18) - pushed(-0.135)) * 2.2, -0.5, 0.5)
        twist += (want - twist) * ease(10, Float(dt))
        pose.update(Float(dt), shown, act: .init(glad: home || lost != nil, twist: twist), gaze: lost.map { V3(SIMD3<Float>($0.item.at)) / CourseCat.size })
        shown.updateRaceCape(&cape, pose: pose, gliding: shown.gliding && cat.state == .air, dt: Float(dt))
        body.wear(cape)
        body.place(shown)
        var moved = [(body: body, pose: pose)]
        let view = atan2(camera.position.x - camera.target.x, camera.position.z - camera.target.z)
        for (kit, body) in zip(kittens, bodies) {
            let far = hypot(kit.item.at.x - cat.p.x, kit.item.at.z - cat.p.z)
            guard kit.item.got || far < 70 else { body.root.isEnabled = false; continue }
            kit.update(dt, hero: cat, trail: steps, view: view, home: home)
            if kit.calls { tools.feel.mew(kit.item.at, soft: far / 26) }
            body.root.isEnabled = home || camera.mayShow(D3(kit.cat.position * CourseCat.size)) // behind the camera neither its fur nor its body costs anything
            guard body.root.isEnabled else { continue }
            body.place(kit.cat, size: 0.5)
            moved.append((body, kit.pose))
        }
        tools.fur.draw(moved, time: Float(time))
        birds.update(dt, time: time, hero: cat, at: cat.p + slack, kitten: kittens.first { !$0.item.got && hypot($0.item.at.x - cat.p.x, $0.item.at.z - cat.p.z) < 15 }?.item.at)
        flock.show(birds, from: camera.position) { home || camera.mayShow($0) }
        if let at = birds.fright { tools.feel.flutter(at) }
        loose.update(Float(dt), roofs, hero: shown)
        for (e, ball) in zip(balls, loose.balls) {
            let at = ball.at * CourseCat.size, near = D3(SIMD3<Double>(at)) - cat.p
            e.isEnabled = hypot3(near.x, near.y, near.z) < 60
            if e.isEnabled { e.position = at; e.orientation = ball.turned }
        }
        for hit in loose.hits { tools.feel.hear(Life.Event.hit(.init(kind: hit.kind, at: hit.at * CourseCat.size, speed: hit.speed))) }
        if wild != nil {
            let senses = Senses(dt: dt, time: time, cat: cat.p, catRuns: hypot(cat.v.x, cat.v.z) > 3)
            wild!.herds.update(senses, course); wild!.lakes.update(senses, course)
            wild!.bodies.show(wild!.herds, wild!.lakes, from: camera.position) { home || camera.mayShow($0) }
            if let at = wild!.herds.start { tools.feel.hooves(at) }
            if let at = wild!.lakes.fright { tools.feel.flutter(at) }
        }
        if zoo != nil {
            zoo!.beasts.update(Senses(dt: dt, time: time, cat: cat.p, catRuns: hypot(cat.v.x, cat.v.z) > 2), course)
            zoo!.bodies.show(zoo!.beasts, from: camera.position) { home || camera.mayShow($0) }
        }
        if passers != nil {
            passers!.all.update(Float(dt), time: Float(time), cat: V3(SIMD3<Float>(cat.p)))
            passers!.bodies.show(passers!.all.figures, from: V3(SIMD3<Float>(camera.position)), reach: 75) { home || camera.mayShow(D3(SIMD3<Double>($0))) }
        }
        if let lampLight {   // the nearest lamp takes over smoothly; its light falls on fur, cape and people alike
            let hero = V3(SIMD3<Float>(cat.p))
            if let lamp = course.items.filter({ $0.kind == .lamp }).min(by: { simd_length(V3(SIMD3<Float>($0.at)) - hero) < simd_length(V3(SIMD3<Float>($1.at)) - hero) }) {
                let at = V3(SIMD3<Float>(lamp.at)) + [0, 1.6, 0], d = simd_length(at - hero)
                lampAt = lampAt == .zero ? at : simd_mix(lampAt, at, V3(repeating: Float(1 - exp(-dt * 3))))
                lampLight.position = lampAt
                lampLight.components[PointLightComponent.self]?.intensity = 1800 * min(1, 5 / (d + 1))
            }
        }
        for knock in things.update(dt, time: time, near: camera.position, hero: cat, home: home ? ended : nil) {
            tools.feel.hear(Life.Event.knock(.init(material: knock.material, at: knock.at * CourseCat.size, speed: knock.speed, broke: knock.broke)))
        }
        tools.feel.update(shown, pose, purring: home && ended > 1.5 || pose.sitting && cat.state != .line, eye: eye.position)
    }

    private func hear(_ n: Score.News) {
        tools.feel.hear(n, cat)
        // Keep the approach visible. Hearts and the time bonus already have dedicated counters.
        if score.sprint != nil {
            switch n {
            case .streak, .streakLost: return
            default: break
            }
        }
        switch n {
        case .pom(let o, _): things.burst(o.at, 5, .pom)
        case .lantern(let o): things.burst(o.at + D3(0, 1.6, 0), 9, .flame)
        case .kitten(let o, let count):
            kittens.first { $0.item === o }?.join(count - 1)
            things.burst(o.at + D3(0, 0.9, 0), 8, .heart)
            say([String(localized: "The first kitten is back"), String(localized: "Another one on the way home"), String(localized: "All three are with you")][min(2, count - 1)], 3, rank: 3)
        case .golden(let o): things.burst(o.at, 14, .flame); say(score.sprint?.bonus == 5 ? String(localized: "Golden detour · −5 s") : String(localized: "You found a hidden golden pomegranate"), 3, rank: 2)
        case .heart: things.burst(cat.p + D3(0, 1.2, 0), 8, .heart); say(String(localized: "You got a heart back"), 2.2, rank: 3)
        case .streak(let worth): say(worth == 2 ? String(localized: "A streak! Every pomegranate counts as 2") : String(localized: "A wild streak! Every pomegranate counts as 3"), 1.8, rank: 2)
        case .basket: things.burst(cat.p + D3(0, 1, 0), 12, .heart); say(String(localized: "A full basket!"), 1.8, rank: 2)
        case .leap: things.burst(cat.p + D3(0, 0.5, 0), 6, .flame)
        case .heartLost: say(String(localized: "A heart is gone"), 2.2, rank: 4)
        case .streakLost: say(String(localized: "The streak is broken"), 1.6, rank: 3)
        case .bump: break
        }
    }

    /// The end: the picture comes round to the cat's face, and the cats sit together before the house.
    private func arrive(_ dt: Double) {
        let k = smooth(0, 1, Float(ended / 4)), way = camera.target - camera.position, yaw = Float(atan2(-way.x, -way.z)) + 0.32 * k
        let p = shown.position * CourseCat.size, r = lerp(11, 6.2, k), ease = 1 - exp(-Float(dt) * 3)
        eye.position += (p + V3(sin(yaw) * r, lerp(4.3, 1.9, k), cos(yaw) * r) - eye.position) * ease
        eye.target += (p + V3(0, lerp(1.2, 0.55, k), 0) - eye.target) * ease
        eye.tilt += -eye.tilt * ease
    }

    private func tell() {
        var now = Hud(poms: score.poms, kittens: score.kittens, golden: score.golden)
        now.hint = phase == .running ? lesson.now : nil
        // A waiting pilot has reached a tram transfer or the return jump from a side roof.
        now.near = marks && phase == .running && cat.state == .ground &&
            (pilot.waiting || cat.blocked != nil || cat.ladder != nil)
        now.run = .init(
            marketCue: score.sprint?.marketCue,
            detour: marks ? score.sprint?.detour : nil,
            tenths: score.sprint.map { Int($0.elapsed * 10) },
            bonus: score.sprint?.bonus ?? 0,
            hearts: max(0, score.hearts),
            lanterns: score.lanterns,
            allLanterns: score.lanternsInAll,
            worth: score.worth,
            streak: score.flow >= 4 ? score.flow : 0,
            warm: score.flow >= 4 ? Int(score.warm * 20) * 5 : 0,
            way: score.sprint?.progress ?? Int(clamp(cat.s / course.long) * 100)
        )
        if now != hud { hud = now }
    }
}
