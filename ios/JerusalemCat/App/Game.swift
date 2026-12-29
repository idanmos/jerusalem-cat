import Foundation
import Metal
import Observation
import RealityKit
import SwiftUI

/// Holds the parts together: the thumb moves the cat, the camera follows, the body shows it, and the phone sounds and trembles with it.
@MainActor @Observable
final class Game {
    enum Stage { case loading, playing, failed(String) }
    struct Score: Equatable { var poms = 0, allPoms = 0, kittens = 0, golden = false; var use: Antics.Kind? } // `use` is what the button does now, a meow if nothing

    private(set) var stage = Stage.loading
    private(set) var problems: [String] = []
    var look = Look() { didSet { world?.apply(look) } }
    let pace = Pace()
    @ObservationIgnored let hands = Hands()
    private(set) var tilting = false
    @ObservationIgnored private let tilt = Tilt()
    @ObservationIgnored private var world: World?
    private(set) var score = Score()
    private(set) var word: String?                        // a line in the middle of the screen, for a moment
    @ObservationIgnored private var life: Life?
    @ObservationIgnored private var things: Things?
    @ObservationIgnored private var fur: CatFur?
    @ObservationIgnored private var body: CatBody?
    @ObservationIgnored private var kittens: [CatBody] = []
    @ObservationIgnored private var cats: [CatBody] = []
    @ObservationIgnored private var frame = 0
    @ObservationIgnored private var feel: Feel?
    @ObservationIgnored private var walker: Walker?
    @ObservationIgnored private var pose = CatPose()
    @ObservationIgnored private var camera: FollowCamera?
    @ObservationIgnored private let eye = Entity()
    @ObservationIgnored private var updates: EventSubscription?
    @ObservationIgnored private var time: Float = 0

    func start(_ content: inout RealityViewCameraContent) async {
        let from = Date()
        content.camera = .virtual
        do {
            guard let device = MTLCreateSystemDefaultDevice(), let library = device.makeDefaultLibrary() else { throw Files.Missing.file("Metal") }
            let place = try Place(Files.data("Nahlaot", "json")), world = World(library: library)
            try await world.load(look: look)
            var problems = world.problems
            if let light = await Sky.light(&problems) { content.environment = .skybox(light) }
            var walker = Walker(place: place, at: [-4, 6], yaw: 0)
            do {
                let life = try Life(Files.data("Life", "json"), place: place)
                walker = Walker(place: place, on: life.start, yaw: 0)
                things = try Things(world: world, life: life)
                self.life = life
            } catch { problems.append("Life: \(error)") }
            do {
                let fur = try CatFur(device: device, library: library)
                self.fur = fur
                body = try CatBody(.hero, fur: fur, world: world)
                kittens = try (life?.kittens ?? []).indices.map { try CatBody(.other(coat: [2, 4, 3][$0 % 3]), fur: fur, world: world) }
                cats = try (life?.cats ?? []).indices.map { try CatBody(.other(coat: $0 % 4 + 1), fur: fur, world: world) }
            } catch { problems.append("CatBody: \(error)") }
            eye.components.set(PerspectiveCameraComponent(near: 0.05, far: 12000, fieldOfViewInDegrees: 62))
            content.add(world.root)
            for cat in [body].compactMap(\.self) + kittens + cats { content.add(cat.root) }
            if let things { content.add(things.root) }
            content.add(eye)
            content.audioListener = eye
            feel = await Feel(world: world.root, problems: &problems)
            (self.world, self.walker, camera) = (world, walker, FollowCamera(behind: walker))
            score.allPoms = life?.poms.count ?? 0
            updates = content.subscribe(to: SceneEvents.Update.self) { [weak self] event in self?.update(Float(event.deltaTime)) }
            self.problems = problems
            problems.forEach { print("JerusalemCat:", $0) }
            pace.loaded(in: Date().timeIntervalSince(from))
            stage = .playing
            say("הולכים לאן שרוצים. קפיצה ליד קיר היא טיפוס", for: 5)
        } catch {
            stage = .failed("\(error)")
        }
    }

    private func update(_ delta: Float) {
        guard var cat = walker, var camera else { return }
        pace.tick(Double(delta))
        let dt = min(delta, 1 / 20)
        guard dt > 0 else { return }
        time += dt
        let thumb = hands.stick == .zero ? tilt.stick : hands.stick
        let s = sin(camera.yaw), c = cos(camera.yaw) // where the thumb points on the screen is where the cat goes
        let wish = V2(thumb.x * c + thumb.y * s, thumb.y * c - thumb.x * s), press = hands.takePress()
        if var life {
            self.life = nil // the only copy is the one that changes
            life.update(dt, hero: &cat, wish: wish, press: press, held: hands.jumping)
            tell(life, dt)
            self.life = life
        } else { cat.move(dt, wish: wish, press: press, held: hands.jumping) }
        camera.drag(hands.takeDrag())
        camera.update(dt, cat)
        pose.update(dt, cat, act: life?.antics.act ?? .init(), gaze: life?.gaze(from: cat.position))
        draw(cat)
        eye.look(at: camera.target, from: camera.position, relativeTo: nil)
        feel?.update(cat, pose, life?.events ?? [], napping: life?.antics.act.nap ?? false)
        (walker, self.camera) = (cat, camera)
    }

    /// All that is seen of the cats and the things. Cats far away are moved only every third picture.
    private func draw(_ cat: Walker) {
        frame += 1
        var moved: [(body: CatBody, pose: CatPose)] = []
        if let body { moved.append((body, pose)); body.place(cat) }
        if let life {
            func other(_ body: CatBody, _ walker: Walker, _ pose: CatPose, _ i: Int, size: Float) {
                let far = simd_length(walker.position - cat.position)
                body.root.isEnabled = far < 45
                guard far < 12 || far < 45 && (frame + i) % 3 == 0 || frame < 4 else { return }
                moved.append((body, pose)); body.place(walker, size: size)
            }
            for (i, k) in life.kittens.enumerated() where i < kittens.count { other(kittens[i], k.walker, k.pose, i, size: 0.5) }
            for (i, k) in life.cats.enumerated() where i < cats.count { other(cats[i], k.walker, k.pose, i + 1, size: 1) }
            things?.show(life, time: time, near: cat.position)
        }
        fur?.draw(moved, time: time)
    }

    /// What happened, for the numbers and the words on the screen.
    private func tell(_ life: Life, _ passed: Float) {
        var now = score
        (now.poms, now.kittens, now.golden) = (life.taken, life.found, life.golden.taken)
        now.use = walker.flatMap { life.antics.near($0) }.map { life.antics.spots[$0].kind }
        if now != score { score = now }
        for event in life.events {
            switch event {
            case .kitten: say(["גור ראשון נמצא, והוא הולך אחריך", "עוד גור מצטרף", "כל השלושה איתך!"][min(2, life.found - 1)], for: 3.5)
            case .golden: say("מצאת רימון זהב נסתר", for: 3.5)
            default: break
            }
        }
        if let left = wordLeft { wordLeft = left - passed; if left < 0 { word = nil; wordLeft = nil } }
    }
    @ObservationIgnored private var wordLeft: Float?
    private func say(_ line: String, for seconds: Float) { word = line; wordLeft = seconds }

    func lean() { tilt.toggle(); tilting = tilt.isOn }
    /// The button: a meow, or what the thing beside the cat is good for.
    func act() {
        guard let walker, life?.press(walker) != true else { return }
        pose.meow(); feel?.meow()
    }
    func rest() { hands.letGo(); feel?.rest() }
}
