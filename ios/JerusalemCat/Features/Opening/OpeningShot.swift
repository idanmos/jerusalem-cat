import Foundation
import simd

/// The first screen looks at a doorway of the lanes, level and at right angles to its wall. So what hangs there keeps its place and its shape,
/// and the picture and the signs are laid out here together. All lengths on the screen are parts of its height.
///
/// Another view to come back to, over red roofs to the Bridge of Strings: the cat on a parapet at -27.02, 11.195, 11.62 with a yaw of 1.44, the eye looking along -293 degrees.
/// Upright: field 50, 2.15 m back, 0.7 m up, the cat at .37 of the width and .69 of the height (.74 on an iPad). Wide: field 42, 1.3 m, 0.37 m, at .7 (.3 in Hebrew) and .8.
struct OpeningShot {
    /// The middle of the sill, in the face of the wall, and the way one looks at it: a round arch of stone that has the morning sun, with 14 m of open lane before it.
    /// The map has number 16 of Einayim La-Mishpat here (OpenStreetMap, addr:housenumber).
    static let door = V3(Life.doorway.x, 0.63, Life.doorway.y), yaw: Float = 1.5454, number = 16
    private static let back = V3(sin(yaw), 0, cos(yaw)), right = V3(back.z, 0, -back.x), far: Float = 4.8
    /// A point by metres: to the right of the door's middle, over its sill, and out of the wall
    static func on(_ u: Float, _ v: Float, out: Float = 0) -> V3 { door + right * u + [0, v, 0] + back * out }
    /// The cat sits on the step, half turned to whoever comes.
    static var cat: (at: V3, yaw: Float) {
        let way = back * sin(0.5) - right * cos(0.5)
        return (on(0.53, 0, out: 0.18), atan2(-way.x, -way.z))
    }

    enum Thing: CaseIterable { case plaque, enter, note, map, album, settings, number, bell, post }
    /// The middle of each thing in metres, as `on` takes them, and its size in points. The number covers the plate that is drawn on the wall.
    typealias Place = (u: Float, v: Float, wide: Float, high: Float)
    private static let tall: [Thing: Place] = [
        .plaque: (0.42, 2.63, 350, 96), .enter: (0, 1.32, 204, 92), .note: (0, 0.72, 112, 76),
        .map: (0.9925, 2.095, 133, 66), .album: (0.9925, 1.155, 126, 126), .settings: (0.9925, 0.51, 126, 118),
        .number: (0.826, 1.606, 48, 34), .bell: (0.555, 1.66, 14, 22), .post: (1.16, 1.7, 54, 68)
    ]
    private static let broad: [Thing: Place] = [
        .plaque: (-1.86, 1.85, 264, 92), .enter: (0, 1.19, 204, 84), .note: (0, 0.55, 100, 70),
        .map: (1.86, 2, 264, 68), .album: (1.33, 1, 126, 128), .settings: (2.39, 1, 126, 128),
        .number: (0.826, 1.606, 31, 22), .bell: (0.555, 1.68, 9, 14), .post: (-1.86, 0.95, 35, 44)
    ]
    func place(_ thing: Thing) -> Place { (wide ? Self.broad : Self.tall)[thing]! }

    let aspect: Float, wide: Bool
    let point: Float                // a point of a phone that is 390 wide, or 874 on its side
    let metre: Float                // a metre of the wall
    private let sill: Float         // how far down the sill is

    init(aspect: Float) {
        (self.aspect, wide) = (aspect, aspect > 1)
        if wide {
            point = min(aspect / (Machine.isTV ? 874 : aspect > 2 ? 874 : 763), 1 / 402) // the island, or the edge of a television, takes its part of both sides
            metre = 130 * point; sill = 0.5 + 110 * point
        } else {
            let top: Float = aspect < 0.5 ? 66 : 27 // under the island, or under the clock
            point = min(aspect / 390, 1 / (top + 667)); metre = 200 * point; sill = (top + 574 + (1 / point - top - 667) * 0.2) * point
        }
    }
    /// Upright, the door stands to the left of the middle and leaves room for the signs.
    var eye: Eye {
        let at = Self.on(wide ? 0 : 0.42, (sill - 0.5) / metre, out: Self.far)
        return Eye(position: at, target: at - Self.back, field: 2 * atan(0.5 / (metre * Self.far)) * 180 / .pi)
    }
}
