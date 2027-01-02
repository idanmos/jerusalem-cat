import Foundation
import simd

/// The small city of the map screen: what stands where, and how it is looked at. One unit is a hundred metres. tools/city.py writes City.json.
struct City: Decodable {
    struct Pin: Decodable, Identifiable {
        let number: Int, name, hint, find: String, hard: Int, at: V3
        let path: [V3], road: [V3]?       // the true way of the course, and the streets from here to the next place
        var id: Int { number }
    }
    let courses: [Pin], roaming: V3

    /// The same outbound street coordinates used by the continuous round-trip simulation.
    static let marketWalk: [V2] = [[0, 0], [-3, -36], [-3, -72], [-2, -82], [-3, -91], [-23, -93], [-21, -105], [-23, -116], [-48, -122], [-56.5, -125.5], [-70.5, -177.5], [-72, -190], [-76, -192.3], [-86.4, -191.7], [-98.3, -191], [-110.3, -190.3], [-122.5, -189.7], [-124, -221], [-127, -282]]

    /// Projects local ground metres into the miniature city, using the street plane for icons.
    /// - Parameter metres: Local X and Z relative to the street export origin (100, 232).
    /// - Returns: Position in hundred-metre city units.
    func streetPoint(_ metres: V2) -> V3 {
        V3(1 + metres.x / 100, roaming.y, 2.32 + metres.y / 100)
    }
}

/// A camera above the city. One finger moves it, two bring it closer, and it glides to where it is sent.
struct CityCamera {
    static let field: Float = 40, pitch: Float = 0.92
    private static let low = V2(-52, -13), high = V2(31, 47)
    private(set) var target: V3, far: Float               // where it is
    private var goal: V3, goalFar: Float                  // and where it is going
    var aspect: Float { didSet { if (aspect > 1) != (oldValue > 1) { goalFar = usual } } } // the width of the picture through its height

    init(_ at: V3, far: Float, aspect: Float) { (target, goal, self.far, goalFar, self.aspect) = (at, at, far, far, aspect); goalFar = usual }

    private var usual: Float { aspect > 1 ? 28 : 48 } // Idan: more zoomed out, more of the city at once
    private var reach: ClosedRange<Float> { 4...(aspect > 1 ? 40 : 60) } // a wide picture would see past the end of the city
    /// The words stand where one begins to read on a wide picture, and below on a tall one: a place is looked at beside them, or over them.
    private var aside: V3 { aspect > 1 ? [(mirrored ? -0.17 : 0.17) * 2 * half * goalFar * aspect, 0, 0] : [0, 0, -0.12 * 2 * half * goalFar / sin(Self.pitch)] }
    var mirrored = false

    var position: V3 { target + V3(0, sin(Self.pitch), cos(Self.pitch)) * far }
    private var half: Float { tan(Self.field * .pi / 360) }

    /// `part` is a movement in parts of the height of the screen: right, down
    mutating func pan(_ part: V2) {
        let wide = 2 * half * far
        goal.x = min(max(goal.x - part.x * wide, Self.low.x), Self.high.x)
        goal.z = min(max(goal.z - part.y * wide / sin(Self.pitch), Self.low.y), Self.high.y)
    }
    /// Closer (above 1) or farther, around a point that is `from` the middle of the screen, in parts of its height
    mutating func zoom(_ k: Float, from: V2 = .zero) {
        let to = min(max(goalFar / k, reach.lowerBound), reach.upperBound)
        pan(from * (to / goalFar - 1))
        goalFar = to
    }
    mutating func go(to at: V3) { goalFar = usual; goal = at - aside } // a new place is seen from the usual height, not wherever a pinch left it

    /// Frames the walk between the tabs and the map card while preserving manual pan and zoom.
    /// - Parameter city: City whose street plane carries the route.
    mutating func frameWalk(_ city: City) {
        goalFar = aspect > 1 ? 11 : 13
        goal = city.streetPoint([-63, -141]) - aside
    }

    /// It has arrived: nothing moves, so the map screen can rest and draw less
    var settled: Bool { target == goal && far == goalFar }

    /// `held`: a finger is on it, so it follows at once. Near enough is arrived, and it snaps the last half dot.
    mutating func update(_ dt: Float, held: Bool) {
        let k = 1 - exp(-dt * (held ? 26 : 4.5))
        target += (goal - target) * k
        far += (goalFar - far) * k
        if simd_length(goal - target) < 0.01, abs(goalFar - far) < 0.01 { target = goal; far = goalFar }
    }

    /// Where a point of the city is on the screen: 0...1 from the left and from the top
    func seen(_ p: V3) -> V2? {
        let d = p - position, ahead = V3(0, -sin(Self.pitch), -cos(Self.pitch)), up = V3(0, cos(Self.pitch), -sin(Self.pitch))
        let deep = simd_dot(d, ahead)
        guard deep > 0.1 else { return nil }
        return V2(0.5 + d.x / (deep * half * aspect) / 2, 0.5 - simd_dot(d, up) / (deep * half) / 2)
    }
}
