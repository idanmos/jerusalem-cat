import Foundation
import RealityKit

/// The map screen: the whole city as a small model under a slow camera, with a light over every place where the cat has been home.
@MainActor
final class CityMap: Stage {
    let root = Entity()
    let city: City
    private(set) var camera: CityCamera
    let hud = Hud()
    var held = false
    /// Nobody touches it and the camera has arrived: the screen may rest
    var resting: Bool { !held && camera.settled }
    var aspect: Float { get { camera.aspect } set { camera.aspect = newValue; go(to: place) } }
    private var place: World.Site
    private var lights: [Entity] = [], time: Float = 0

    init(_ tools: Tools, _ save: Save, at site: World.Site, aspect: Float) throws {
        city = try JSONDecoder().decode(City.self, from: Files.data("City", "json"))
        place = site
        camera = CityCamera(city.at(site), far: aspect > 1 ? 28 : 40, aspect: aspect) // from high above, down to the place
        camera.go(to: city.at(site))
        if var glow = tools.world.material("glow") as? CustomMaterial {
            glow.custom.value = [2.4, 1.3, 0.4, 0.55]
            let ball = MeshResource.generateSphere(radius: 1.1)
            for pin in city.courses where save.places[pin.number]?.time != nil {
                let e = Entity()
                e.position = pin.at
                e.components.set(ModelComponent(mesh: ball, materials: [glow]))
                e.components.set(DynamicLightShadowComponent(castsShadow: false))
                root.addChild(e)
                lights.append(e)
            }
        }
        tools.feel.birds(at: [])
    }

    var eye: Eye { Eye(position: camera.position, target: camera.target, field: CityCamera.field) }
    func takeWord() -> (line: String, seconds: Float)? { nil }
    func act() {}
    func update(_ dt: Float, _ hands: Hands, lean: V2?) {
        time += dt
        camera.update(dt, held: held)
        for (i, e) in lights.enumerated() { e.scale = V3(repeating: 1 + 0.06 * sin(time * 1.7 + Float(i))) }
    }

    func pan(_ part: V2) { camera.pan(part) }
    func zoom(_ k: Float, from: V2) { camera.zoom(k, from: from) }
    func go(to site: World.Site) { place = site; camera.go(to: city.at(site)) }

    /// Where the pins are on the screen. The free roaming is -1
    var pins: [Int: V2] {
        var all: [Int: V2] = [:]
        for pin in city.courses { all[pin.number] = camera.seen(pin.at) }
        all[-1] = camera.seen(city.roaming)
        return all
    }
}

extension City {
    func at(_ site: World.Site) -> V3 {
        if case .course(let n) = site { courses.first { $0.number == n }?.at ?? roaming } else { roaming }
    }
}
