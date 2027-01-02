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
    private var life: Life, walker: Walker, camera: FollowCamera, pose = CatPose(), cape = Cape(cut: .shoulder), leisure = Leisure()
    private var frame = 0, time: Float = 0, field: Float
    private let glow = LedgeModels.glow(), returned: Bool
    /// Whose eye it is: the player's, the opening on a roof, or a look at both cats home.
    enum Shot { case follow, opening, home }
    private(set) var shot = Shot.follow
    private var over: Float = 0        // how far the eye has gone from the player's view to the shot, 0 to 1
    private var scene: HomeScene?      // while both sit at home, and until the eye and the kittens are back
    var free: HomeScene.Free?          // the part of the picture that the words of the home screen leave
    var marks = true                   // paws on the steps, and the arrow to them
    private(set) var pointer: Guide.Goal?
    private var guide = Guide()
    /// Warm wall lantern, active only near the courtyard at dusk and night.
    private let courtyardLight = Entity()
    private let lampLight = Entity()   // one real light after dark, in the scene at home only
    var aspect: Float
    /// how much is seen from below to above, in degrees: a wide picture sees enough to its sides
    private var fullField: Float { lerp(48, 62, Float(upright(Double(aspect)))) }
    private var word: (line: String, seconds: Float)?
    private var tour: [[Float]] = [], hours: [Float] = [], stop = 0, stay: Float = 0 // pictures of many spots and hours in one visit, in the simulator only
    private var lens: Eye? // a stop with six numbers is a camera without a cat

    init(_ tools: Tools, view: FollowCamera.View, known: [Int], found: Set<String> = [], returnedBefore: Bool = false, aspect: Float) throws {
        returned = returnedBefore
        (self.tools, self.aspect, field) = (tools, aspect, lerp(48, 62, Float(upright(Double(aspect)))))
        let place = try Place(Files.data("Nahlaot", "json")), life = try Life(Files.data("Life", "json"), place: place, known: known, secrets: found)
        streetPlan = StreetPlan(place: place)
        let ledges = CourtyardLedges()
        place.ledges = ledges
        let facade = try LedgeModels.make(tools.world)
        things = try Things(world: tools.world, life: life)
        body = try CatBody(.hero, fur: tools.fur, world: tools.world)
        kittens = try life.kittens.indices.map { try CatBody(.other(coat: [2, 4, 3][$0 % 3]), fur: tools.fur, world: tools.world) }
        cats = try life.cats.indices.map { try CatBody(.other(coat: $0 % 4 + 1), fur: tools.fur, world: tools.world) }
        self.life = life
        tour = Machine.asked("CATPOS")?.split(separator: ";").map { $0.split(separator: ",").compactMap { Float($0) } }.filter { $0.count == 4 || $0.count == 6 || $0.count == 11 } ?? []
        walker = tour.first.map { Walker(place: place, on: [$0[0], $0[1], $0[2]], yaw: $0[3]) } ?? Walker(place: place, on: life.start, yaw: 0)
        hours = Machine.asked("CATHOUR")?.split(separator: ";").compactMap { Float($0) } ?? []
        if let hour = hours.first { tools.world.stay(atHour: hour) }
        camera = FollowCamera(behind: walker, view)
        for cat in [body] + kittens + cats { root.addChild(cat.root) }
        root.addChild(things.root)
        root.addChild(facade)
        root.addChild(glow)
        hud.allPoms = life.poms.count
        lampLight.components.set(PointLightComponent(color: .init(red: 1, green: 0.84, blue: 0.66, alpha: 1), intensity: 0, attenuationRadius: 11))
        root.addChild(lampLight)
        courtyardLight.position = CourtyardLedges.lantern
        courtyardLight.components.set(PointLightComponent(color: .init(red: 1, green: 0.78, blue: 0.54, alpha: 1),
                                                         intensity: 0, attenuationRadius: 4.8))
        courtyardLight.isEnabled = false
        root.addChild(courtyardLight)
        greet()
        birds()
    }

    func takeWord() -> (line: String, seconds: Float)? { defer { word = nil }; return word }
    /// where the hero stands, and what this visit has found, for the album
    var heroAt: V3 { walker.position }
    /// Immutable street shapes for the current exploration visit.
    let streetPlan: StreetPlan
    /// Current coordinates and angles in the same basis as stick movement.
    var mapPose: StreetPlan.Pose {
        StreetPlan.Pose(center: V2(walker.position.x, walker.position.z), camera: camera.yaw, heading: walker.yaw)
    }
    /// How far the picture sinks in a pause, so that the paws stand under the shutter.
    var sunk: CGFloat { CGFloat(clamp(0.96 - (eye.seen(walker.position, aspect: aspect).y + 1) / 2, 0, 0.38)) }
    var visit: (kittens: Int, golden: Bool, poms: Int, spots: Int) { (life.kittenBits, life.golden.taken, life.taken, life.antics.used) }

    private func greet() {
        if life.rooftopKitten != nil && !returned { word = (String(localized: "A kitten on the roof. Meow in the courtyard to call it."), 4) }
    }
    private func put(_ at: V3, yaw: Float) {
        walker = Walker(place: walker.place, on: at, yaw: yaw); camera = FollowCamera(behind: walker, view)
        (pose, cape, leisure, over) = (CatPose(), Cape(cut: .shoulder), Leisure(), 0)
    }
    /// The opening: the cat sits on the step of a doorway, and the place lives on around it.
    func wait() {
        shot = .opening; word = nil; life.opening = true; rising = false
        put(Life.doorstep.at, yaw: Life.doorstep.yaw)
        for _ in 0..<160 { pose.update(0.05, walker) } // it has sat there for a while
    }
    /// The player comes in, and the cat gets up.
    func rise() { rising = true }
    private var rising = false
    /// They sing in the trees of the lanes.
    func birds() { tools.feel.birds(at: [[4, 5, -36], [16, 5, -58], [-34, 6, -44]]) }
    /// Down to the start of every visit.
    func arrive() { shot = .follow; life.opening = false; put(life.start, yaw: 0); guide = Guide(); greet() }
    /// The eye goes over to both cats at home, and back to the player.
    func look(home on: Bool) { shot = on ? .home : .follow; if on { scene = nil } else { leisure = Leisure(); scene?.part() } }

    private var delivered = false
    func tickCourtyard(_ seconds: Float) { life.tickCourtyard(seconds) }
    func takeHomeTime() -> Double? {
        guard !delivered, life.courtyard.phase == .home else { return nil }
        delivered = true
        return life.courtyard.elapsed
    }

    func update(_ dt: Float, _ hands: Hands, lean: V2?) {
        time += dt
        if !tour.isEmpty { travel(dt) }
        let thumb = hands.stick == .zero ? lean ?? .zero : hands.stick
        let s = sin(camera.yaw), c = cos(camera.yaw) // where the thumb points on the screen is where the cat goes
        let wish = V2(thumb.x * c + thumb.y * s, thumb.y * c - thumb.x * s)
        life.update(dt, hero: &walker, wish: wish, press: hands.takePress(), held: hands.jumping, hour: tools.world.roamingHour, stick: thumb)
        tools.feel.sing(hour: tools.world.roamingHour)   // dawn chorus, night silence
        lampLight.position = walker.position + (scene?.lamp(over) ?? [0, 2.2, 0])
        lightLamp()
        tell()
        if shot == .home, scene == nil, walker.state == .ground, walker.speed < 0.3 {
            scene = HomeScene(walker, life, from: eye.position, light: tools.world.roamingLook.toLight, staged: Machine.asked("CATKITTENS").flatMap(Int.init) ?? (Machine.asked("CATSCREEN") == "home" ? 1 : 0))
            tools.feel.hear(.kitten(scene?.guests.first?.cat.head ?? walker.position))
        }
        scene?.update(dt, &walker, life.kittens)
        camera.autoTurn = autoTurn
        camera.drag(hands.takeDrag(dt))
        camera.update(dt, walker)
        let next = showNext()
        if let i = life.rooftopKitten {
            hud.courtyard = life.courtyard.cue(from: walker.position, yaw: camera.yaw,
                                               roof: life.kittens[i].walker.position, start: life.start)
        }
        if frame % 6 == 0 { hud.near = walker.reaches(wish) }
        pose.capeOpen = cape.tucked
        var rest = leisure.update(dt, walker)
        if shot == .opening { rest = .init(wash: rest.wash && !rising, stretch: rising) } // before a guest it does not lie down
        if let scene, !scene.parting { pose.update(dt, scene.host(walker), act: scene.act, gaze: scene.gaze) }
        else if lens != nil && body.root.isEnabled {
            let ahead = V3(-sin(walker.yaw), 0.33, -cos(walker.yaw))
            pose.update(dt, walker, act: .init(), gaze: walker.position + ahead)
        }
        else { pose.update(dt, walker, act: life.antics.busy ? life.antics.act : rest, gaze: shot == .opening && sin(time * 0.4) > -0.2 ? eye.position : life.gaze(from: walker.position)) } // it looks up at whoever stands there, and away again
        cape.update(dt, pose, gliding: walker.gliding && walker.state == .air,
                    floor: { walker.floor([$0.x, $0.z], below: $0.y + 0.3) },
                    push: { if !walker.clear($0) { _ = walker.place.push(&$0, radius: 0.015, step: 0) } })
        body.wear(cape)
        draw()
        field = lerp(field, fullField, ease(7, dt))
        eye = Eye(position: camera.position, target: camera.target, field: field)
        over = min(1, max(0, over + (shot == .follow ? -dt / 0.9 : shot == .opening ? 1 : dt / (scene?.takes ?? .infinity))))
        if let scene, shot != .opening {
            eye = scene.eye(from: eye, over: over * over * (3 - 2 * over), around: walker.position, aspect: aspect, free: free)
            if shot == .follow, over == 0, scene.guests.isEmpty { self.scene = nil }
        } else if over > 0 { eye = eye.toward(shotEye(dt), over * over * (3 - 2 * over)) }
        if let lens { eye = lens } else { eye.cat = simd_length(walker.position + [0, 0.2, 0] - eye.position) }
        point(dt, next)
        tools.feel.update(walker, pose, purring: pose.sitting || life.antics.act.nap)
        for event in life.events { tools.feel.hear(event) }
    }

    /// Fade the approach light with the street lamps and preserve the home scene's own fill.
    private func lightLamp() {
        let look = tools.world.roamingLook
        lampLight.isEnabled = scene != nil
        lampLight.components[PointLightComponent.self]?.intensity = look.beside * over
        let distance = simd_length(walker.position - CourtyardLedges.lantern)
        let power = look.lamps * (1 - smooth(6, 10, distance))
        courtyardLight.isEnabled = power > 0.001
        if courtyardLight.isEnabled {
            courtyardLight.components[PointLightComponent.self]?.intensity = 1550 * power
        }
    }
    /// Whether the sun reaches a point now, or a house stands before it
    func sunny(_ p: V3) -> Bool {
        let way = tools.world.roamingLook.toLight
        return tools.world.roamingLook.daylight > 0.3 && !stride(from: Float(0.2), to: 60, by: 0.25).contains { walker.place.blocked(p + way * $0) }
    }
    /// The hour was turned by hand while everything stands still.
    func relight() { lightLamp() }

    private var lastShot = Eye()
    private func shotEye(_ dt: Float) -> Eye {
        if shot == .opening { lastShot = OpeningShot(aspect: aspect).eye }
        return lastShot
    }

    /// Whether the arrow is on the screen, and where to.
    private func point(_ dt: Float, _ step: (at: V3, climbing: Bool)?) {
        let far = step.map { !eye.seen($0.at, aspect: aspect).inside } ?? false
        guide.update(dt, events: life.events, wish: life.wish(from: walker.position), step: marks ? step?.at : nil, climbing: step?.climbing ?? false, far: far,
                     home: life.courtyard.phase == .returning ? life.start + [0, 0.3, 0] : nil)
        pointer = shot == .follow ? guide.goal : nil
    }

    /// Advances the simulator tour. Eleven values specify cat pose, eye, target and vertical field of view.
    /// - Parameter dt: Elapsed simulation time in seconds.
    private func travel(_ dt: Float) {
        stay -= dt
        guard stay <= 0, stop < tour.count else { return }
        let s = tour[stop]; stay = 3
        lens = s.count == 6 ? Eye(position: [s[0], s[1], s[2]], target: [s[0] - sin(s[3]) * cos(s[4]), s[1] + sin(s[4]), s[2] - cos(s[3]) * cos(s[4])], field: s[5]) : nil
        if s.count == 11 {
            (pose, cape, leisure) = (CatPose(), Cape(cut: .shoulder), Leisure())
            lens = Eye(position: [s[4], s[5], s[6]], target: [s[7], s[8], s[9]], field: s[10])
        }
        body.root.isEnabled = s.count != 6
        walker = Walker(place: walker.place, on: [s[0], s[1], s[2]], yaw: s[3]); camera = FollowCamera(behind: walker, view)
        if hours.count > 1 { tools.world.stay(atHour: hours[stop % hours.count]) }
        print("TOUR", stop); fflush(stdout); stop += 1
    }

    /// Lights the tile of the next step, until the kitten was brought home once. Gives back where that step is, and whether the cat is on its way.
    private func showNext() -> (at: V3, climbing: Bool)? {
        let phase = life.courtyard.phase, down = phase == .returning
        let next = returned || phase == .home ? nil : walker.place.ledges?.next(from: walker.position, down: down)
        glow.isEnabled = next != nil && marks
        guard let next else { return nil }
        let inside = down && next.kind == .roof, out = CourtyardLedges.out * (inside ? -1 : 1), beat = 0.5 + 0.5 * sin(time * 3)
        glow.position = CourtyardLedges.tile(next, inside: inside)
        glow.orientation = simd_quatf(angle: atan2(out.x, out.y), axis: [0, 1, 0])
        glow.scale = V3(repeating: 1 + 0.12 * beat)
        glow.components.set(OpacityComponent(opacity: 0.35 + 0.6 * beat))
        return (CourtyardLedges.center(next), down || next.kind != .bench)
    }

    /// All that is seen of the cats and the things. Cats far away are moved only every third picture.
    private func draw() {
        frame += 1
        var moved = [(body: body, pose: pose)]
        body.place(walker)
        body.placeContacts(walker, pose: pose)
        func other(_ body: CatBody, _ cat: some Mover, _ pose: CatPose, _ i: Int, size: Float) {
            let far = simd_length(cat.position - walker.position)
            body.root.isEnabled = far < 45
            guard far < 12 || far < 45 && (frame + i) % 3 == 0 || frame < 4 else { return }
            moved.append((body, pose)); body.place(cat, size: size)
        }
        for (i, k) in life.kittens.enumerated() {
            if let guest = scene?.guests.first(where: { $0.index == i }) { other(kittens[i], guest.cat, guest.pose, i, size: 0.5) } else { other(kittens[i], k.walker, k.pose, i, size: 0.5) }
        }
        for (i, k) in life.cats.enumerated() { other(cats[i], k.walker, k.pose, i + 1, size: 1) }
        things.show(life, time: time, near: walker.position, eye: camera.position)
        tools.fur.draw(moved, time: time, eye: (camera.position, simd_normalize(camera.target - camera.position)))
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
    /// Preserve the chosen orbit across a new shot.
    var autoTurn = false
    var view: FollowCamera.View { get { camera.view } set { camera.view = newValue } }

    /// The button: a meow, or what the thing beside the cat is good for.
    func act() {
        if life.press(walker) { return }
        pose.meow(); tools.feel.meow()
        hud.calls += 1; hud.call = eye.seen(walker.position + [0, 0.3, 0], aspect: aspect); guide.ask()
    }
}

extension Eye {
    /// Part of the way over to another view.
    func toward(_ b: Eye, _ t: Float) -> Eye { Eye(position: position + (b.position - position) * t, target: target + (b.target - target) * t, tilt: lerp(tilt, b.tilt, t), field: lerp(field, b.field, t)) }
}
private extension V2 { var inside: Bool { Swift.max(abs(x), abs(y)) <= 1 } }
