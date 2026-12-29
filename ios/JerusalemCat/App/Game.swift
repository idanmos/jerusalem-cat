import Foundation
import Metal
import Observation
import RealityKit
import SwiftUI

/// Holds the parts together: the thumb moves the cat, the camera follows, the body shows it, and the phone sounds and trembles with it.
@MainActor @Observable
final class Game {
    enum Stage { case loading, playing, failed(String) }

    private(set) var stage = Stage.loading
    private(set) var problems: [String] = []
    var look = Look() { didSet { world?.apply(look) } }
    let pace = Pace()
    @ObservationIgnored let hands = Hands()
    private(set) var tilting = false
    @ObservationIgnored private let tilt = Tilt()
    @ObservationIgnored private var world: World?
    @ObservationIgnored private var body: CatBody?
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
            var body: CatBody?
            do { body = try CatBody(device: device, library: library, world: world) } catch { problems.append("CatBody: \(error)") }
            let walker = Walker(place: place, at: [-4, 6], yaw: 0)
            eye.components.set(PerspectiveCameraComponent(near: 0.05, far: 12000, fieldOfViewInDegrees: 62))
            content.add(world.root)
            if let body { content.add(body.root) }
            content.add(eye)
            content.audioListener = eye
            feel = await Feel(world: world.root, problems: &problems)
            (self.world, self.body, self.walker, camera) = (world, body, walker, FollowCamera(behind: walker))
            updates = content.subscribe(to: SceneEvents.Update.self) { [weak self] event in self?.update(Float(event.deltaTime)) }
            self.problems = problems
            problems.forEach { print("JerusalemCat:", $0) }
            pace.loaded(in: Date().timeIntervalSince(from))
            stage = .playing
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
        cat.move(dt, wish: [thumb.x * c + thumb.y * s, thumb.y * c - thumb.x * s], press: hands.takePress(), held: hands.jumping)
        camera.drag(hands.takeDrag())
        camera.update(dt, cat)
        pose.update(dt, cat)
        body?.show(pose, cat, time: time)
        eye.look(at: camera.target, from: camera.position, relativeTo: nil)
        feel?.update(dt, cat, pose)
        (walker, self.camera) = (cat, camera)
    }

    func lean() { tilt.toggle(); tilting = tilt.isOn }
    func meow() { pose.meow(); feel?.meow() }
    func rest() { hands.letGo(); feel?.rest() }
}
