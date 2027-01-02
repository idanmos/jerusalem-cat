import Foundation
import RealityKit

/// The map screen: the whole city as a small model under a slow camera, centered on the free-roaming neighborhood.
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

    init(_ tools: Tools, _ save: Save, at site: World.Site, aspect: Float) throws {
        city = try JSONDecoder().decode(City.self, from: Files.data("City", "json"))
        place = site
        camera = CityCamera(city.at(site), far: aspect > 1 ? 28 : 40, aspect: aspect) // from high above, down to the place
        camera.mirrored = Bundle.main.preferredLocalizations.first == "he"
        go(to: site)
        tools.feel.birds(at: [])
    }

    var eye: Eye { Eye(position: camera.position, target: camera.target, field: CityCamera.field) }
    func takeWord() -> (line: String, seconds: Float)? { nil }
    func act() {}
    func update(_ dt: Float, _ hands: Hands, lean: V2?) {
        camera.update(dt, held: held)
    }

    func pan(_ part: V2) { camera.pan(part) }
    func zoom(_ k: Float, from: V2) { camera.zoom(k, from: from) }
    /// Frames the walk in exploration or restores the selected race overview.
    /// - Parameter site: The map selection.
    func go(to site: World.Site) {
        place = site
        if site == .roaming { camera.frameWalk(city) }
        else { camera.go(to: city.at(site)) }
    }

    /// Where the pins are on the screen. The free roaming is -1
    var pins: [Int: V2] {
        var all: [Int: V2] = [:]
        if case .course(let number) = place { all[number] = camera.seen(city.at(place)) }
        else { all[-1] = camera.seen(city.roaming) }
        return all
    }
}

extension City {
    func at(_ site: World.Site) -> V3 {
        if case .course(let n) = site { courses.first { $0.number == n }?.at ?? roaming } else { roaming }
    }
}
