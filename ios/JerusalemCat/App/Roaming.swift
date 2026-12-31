import Foundation
import RealityKit
import simd

/// The free roaming in Nahlaot: a cat as large as life, and everything that lives there.
@MainActor
final class Roaming: Stage {
    let root = Entity()
    private(set) var hud = Hud()
    private(set) var eye = Eye()
    private let tools: Tools, things: Things, body: CatBody, kittens: [CatBody], cats: [CatBody]
    private var life: Life, walker: Walker, camera: FollowCamera, pose = CatPose(), cape = Cape(), leisure = Leisure()
    private var frame = 0, time: Float = 0, field: Float
    private let glow = LedgeModels.glow(), returned: Bool
    /// Whose eye it is: the player's, the opening on a roof, or a look at both cats home.
    enum Shot { case follow, opening, home }
    private(set) var shot = Shot.follow
    private var over: Float = 0        // how far the eye has gone from the player's view to the shot, 0 to 1
    private var home: Float = 0        // seconds since both came home
    var marks = true                   // paws on the steps, and the arrow to them
    private(set) var pointer: (kind: Mark.Kind, at: V3)?
    private var told: (kind: Mark.Kind, at: V3, left: Float)?, asked: Float?, idle: Float = 0, aside: Float = 0
    private let lampLight = Entity()   // one real light at dusk, carried with the cat like the evening course's
    var aspect: Float
    /// how much is seen from below to above, in degrees: a wide picture sees enough to its sides
    private var fullField: Float { lerp(48, 62, Float(upright(Double(aspect)))) }
    private var word: (line: String, seconds: Float)?
    private var tour: [[Float]] = [], stop = 0, stay: Float = 0 // pictures of many spots in one visit, in the simulator only

    init(_ tools: Tools, view: FollowCamera.View, known: [Int], returnedBefore: Bool = false, aspect: Float) throws {
        returned = returnedBefore
        (self.tools, self.aspect, field) = (tools, aspect, lerp(48, 62, Float(upright(Double(aspect)))))
        let place = try Place(Files.data("Nahlaot", "json")), life = try Life(Files.data("Life", "json"), place: place, known: known)
        let ledges = CourtyardLedges()
        place.ledges = ledges
        let facade = try LedgeModels.make(ledges)
        things = try Things(world: tools.world, life: life)
        body = try CatBody(.hero, fur: tools.fur, world: tools.world)
        kittens = try life.kittens.indices.map { try CatBody(.other(coat: [2, 4, 3][$0 % 3]), fur: tools.fur, world: tools.world) }
        cats = try life.cats.indices.map { try CatBody(.other(coat: $0 % 4 + 1), fur: tools.fur, world: tools.world) }
        self.life = life
        tour = Machine.asked("CATPOS")?.split(separator: ";").map { $0.split(separator: ",").compactMap { Float($0) } }.filter { $0.count == 4 } ?? []
        walker = tour.first.map { Walker(place: place, on: [$0[0], $0[1], $0[2]], yaw: $0[3]) } ?? Walker(place: place, on: life.start, yaw: 0)
        if let hour = Machine.asked("CATHOUR").flatMap(Float.init) { tools.world.stay(atHour: hour) }
        camera = FollowCamera(behind: walker, view)
        for cat in [body] + kittens + cats { root.addChild(cat.root) }
        root.addChild(things.root)
        root.addChild(facade)
        root.addChild(glow)
        hud.allPoms = life.poms.count
        lampLight.components.set(PointLightComponent(color: .init(red: 1, green: 0.72, blue: 0.42, alpha: 1), intensity: 0, attenuationRadius: 11))
        root.addChild(lampLight)
        greet()
        tools.feel.birds(at: [[4, 5, -36], [16, 5, -58], [-34, 6, -44]])
    }

    func takeWord() -> (line: String, seconds: Float)? { defer { word = nil }; return word }
    /// where the hero stands, and what this visit has found, for the album
    var heroAt: V3 { walker.position }
    var visit: (kittens: Int, golden: Bool, poms: Int, spots: Int) { (life.kittenBits, life.golden.taken, life.taken, life.antics.used) }

    private func greet() {
        if life.rooftopKitten != nil && !returned { word = (String(localized: "A kitten on the roof. Meow in the courtyard to call it."), 4) }
    }
    private func put(_ at: V3, yaw: Float) {
        walker = Walker(place: walker.place, on: at, yaw: yaw); camera = FollowCamera(behind: walker, view)
        (pose, cape, leisure, over) = (CatPose(), Cape(), Leisure(), 0)
    }
    /// The opening: the cat sits on a roof, and the place lives on below it.
    func wait() { shot = .opening; word = nil; put(OpeningShot.spot, yaw: OpeningShot.yaw) }
    /// Down to the start of every visit.
    func arrive() { shot = .follow; put(life.start, yaw: 0); greet() }
    /// The eye goes over to both cats at home, and back to the player.
    func look(home on: Bool) { shot = on ? .home : .follow; home = 0 }

    private var delivered = false
    func tickCourtyard(_ seconds: Float) { life.tickCourtyard(seconds) }
    func takeHomeTime() -> Double? {
        guard !delivered, life.courtyard.phase == .home else { return nil }
        delivered = true
        return life.courtyard.elapsed
    }

    func update(_ dt: Float, _ hands: Hands, lean: V2?) {
        time += dt
        if tour.count > 1 { travel(dt) }
        let thumb = hands.stick == .zero ? lean ?? .zero : hands.stick
        let s = sin(camera.yaw), c = cos(camera.yaw) // where the thumb points on the screen is where the cat goes
        let wish = V2(thumb.x * c + thumb.y * s, thumb.y * c - thumb.x * s)
        life.update(dt, hero: &walker, wish: wish, press: hands.takePress(), held: hands.jumping, hour: tools.world.roamingHour, stick: thumb)
        tools.feel.sing(hour: tools.world.roamingHour)   // dawn chorus, night silence
        lampLight.position = walker.position + [0, 2.2, 0]
        lightLamp()
        tell()
        camera.drag(hands.takeDrag(dt))
        camera.update(dt, walker)
        let next = showNext()
        if let i = life.rooftopKitten {
            hud.courtyard = life.courtyard.cue(from: walker.position, yaw: camera.yaw,
                                               roof: life.kittens[i].walker.position, start: life.start)
        }
        if frame % 6 == 0 { hud.near = walker.reaches(wish) }
        pose.capeOpen = cape.open
        let rest = leisure.update(dt, walker)
        pose.update(dt, walker, act: life.antics.busy ? life.antics.act : rest, gaze: life.gaze(from: walker.position))
        cape.update(dt, pose, gliding: walker.gliding && walker.state == .air,
                    floor: { walker.floor([$0.x, $0.z], below: $0.y + 0.3) },
                    push: { if !walker.clear($0) { _ = walker.place.push(&$0, radius: 0.015, step: 0) } })
        body.wear(cape)
        draw()
        field = lerp(field, fullField, ease(7, dt))
        eye = Eye(position: camera.position, target: camera.target, field: field)
        over = min(1, max(0, over + (shot == .follow ? -dt / 0.9 : shot == .home ? dt / 1.8 : 1)))
        if over > 0 { eye = eye.toward(shotEye(dt), over * over * (3 - 2 * over)) }
        point(dt, next)
        tools.feel.update(walker, pose, purring: pose.sitting || life.antics.act.nap)
        for event in life.events { tools.feel.hear(event) }
    }

    private func lightLamp() { lampLight.components[PointLightComponent.self]?.intensity = tools.world.roamingLook.lamps * 1800 }
    /// The hour was turned by hand while everything stands still.
    func relight() { lightLamp() }

    private var lastShot = Eye()
    private func shotEye(_ dt: Float) -> Eye {
        home += dt
        switch shot {
        case .opening: lastShot = OpeningShot.eye(walker, time: time, aspect: aspect)
        case .home: lastShot = HomeShot.eye(walker, kitten: life.rooftopKitten.map { life.kittens[$0].walker.position } ?? walker.position, time: home, aspect: aspect)
        case .follow: break
        }
        return lastShot
    }

    /// What the arrow points to: whoever answered a call, the next step when it is out of the picture, the way home.
    /// A player who found nothing for a while is shown what comes next, for a moment.
    private func point(_ dt: Float, _ step: V3?) {
        idle += dt
        for event in life.events {
            switch event {
            case .call(let at, kitten: true): told = (.kitten, at, 2.4); asked = nil; idle = 0
            case .kitten, .golden, .pom: idle = 0
            default: break
            }
        }
        if let left = asked { asked = left - dt; if left < 0 { asked = nil; tell(what: life.wish(from: walker.position)) } }
        if idle > 40 { idle = 0; tell(what: life.wish(from: walker.position)) }
        if let t = told { told = t.left > dt ? (t.kind, t.at, t.left - dt) : nil }
        let far = step.map { !eye.seen($0, aspect: aspect).inside } ?? false
        aside = min(0.6, max(0, aside + (far ? dt : -2 * dt)))
        pointer = if shot != .follow { nil }
            else if let told { (told.kind, told.at) }
            else if marks, let step, aside > 0.5 || (pointer?.kind == .step && aside > 0) { (.step, step) }
            else if step == nil, life.courtyard.phase == .returning { (.home, life.start + [0, 0.3, 0]) }
            else { nil }
    }
    private func tell(what wish: Wish?) {
        guard let wish else { return }
        let kind: Mark.Kind = switch wish.kind { case .kitten: .kitten; case .home: .home; case .golden: .golden; case .corner: .corner }
        told = (kind, wish.at, 2.4)
    }

    private func travel(_ dt: Float) {
        stay -= dt
        guard stay <= 0, stop < tour.count else { return }
        let s = tour[stop]; stay = 3
        walker = Walker(place: walker.place, on: [s[0], s[1], s[2]], yaw: s[3]); camera = FollowCamera(behind: walker, view)
        print("TOUR", stop); fflush(stdout); stop += 1
    }

    /// Lights the tile of the next step, until the kitten was brought home once. Gives back where that step is.
    private func showNext() -> V3? {
        let phase = life.courtyard.phase, down = phase == .returning
        let next = returned || phase == .home ? nil : walker.place.ledges?.next(from: walker.position, down: down)
        glow.isEnabled = next != nil && marks
        guard let next else { return nil }
        let inside = down && next.kind == .roof, out = CourtyardLedges.out * (inside ? -1 : 1), beat = 0.5 + 0.5 * sin(time * 3)
        glow.position = CourtyardLedges.tile(next, inside: inside)
        glow.orientation = simd_quatf(angle: atan2(out.x, out.y), axis: [0, 1, 0])
        glow.scale = V3(repeating: 1 + 0.12 * beat)
        glow.components.set(OpacityComponent(opacity: 0.35 + 0.6 * beat))
        return CourtyardLedges.center(next)
    }

    /// All that is seen of the cats and the things. Cats far away are moved only every third picture.
    private func draw() {
        frame += 1
        var moved = [(body: body, pose: pose)]
        body.place(walker)
        func other(_ body: CatBody, _ cat: Walker, _ pose: CatPose, _ i: Int, size: Float) {
            let far = simd_length(cat.position - walker.position)
            body.root.isEnabled = far < 45
            guard far < 12 || far < 45 && (frame + i) % 3 == 0 || frame < 4 else { return }
            moved.append((body, pose)); body.place(cat, size: size)
        }
        for (i, k) in life.kittens.enumerated() { other(kittens[i], k.walker, k.pose, i, size: 0.5) }
        for (i, k) in life.cats.enumerated() { other(cats[i], k.walker, k.pose, i + 1, size: 1) }
        things.show(life, time: time, near: walker.position)
        tools.fur.draw(moved, time: time)
    }

    /// What happened, for the numbers and the words on the screen.
    private func tell() {
        (hud.poms, hud.kittens, hud.golden) = (life.taken, 1 << life.found - 1, life.golden.taken)
        hud.use = life.antics.near(walker).map { life.antics.spots[$0].kind }
        for event in life.events {
            switch event {
            case .kitten: word = ([String(localized: "The first kitten is found, and it follows you"), String(localized: "Another kitten joins"), String(localized: "All three are with you!")][min(2, life.found - 1)], 3.5)
            case .golden: word = (String(localized: "You found a hidden golden pomegranate"), 3.5)
            default: break
            }
        }
    }

    /// how often each neighbour has met the cat, to be kept for the next visit
    var known: [Int] { life.people.map(\.met) }
    var view: FollowCamera.View { get { camera.view } set { camera.view = newValue } }

    /// The button: a meow, or what the thing beside the cat is good for.
    func act() {
        if life.press(walker) { return }
        pose.meow(); tools.feel.meow()
        hud.calls += 1; hud.call = eye.seen(walker.position + [0, 0.3, 0], aspect: aspect); asked = 1; idle = 0
    }
}

extension Eye {
    /// Part of the way over to another view.
    func toward(_ b: Eye, _ t: Float) -> Eye { Eye(position: position + (b.position - position) * t, target: target + (b.target - target) * t, tilt: lerp(tilt, b.tilt, t), field: lerp(field, b.field, t)) }
}
private extension V2 { var inside: Bool { max(abs(x), abs(y)) <= 1 } }

// Stand-ins until the rules bring their own.
struct Wish: Equatable { enum Kind { case kitten, home, golden, corner }; let kind: Kind, at: V3 }
extension Life { func wish(from p: V3) -> Wish? { golden.taken ? nil : Wish(kind: .golden, at: golden.at) } }
extension Walker { func reaches(_ way: V2) -> Bool { false } }
