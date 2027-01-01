import Foundation

/// The feel of the stick, in one place, so Android mirrors the same numbers.
/// Measured against mobile AAA sticks: a small dead zone, a gentle curve so a
/// small push walks and only the edge runs, and acceleration that is quick but
/// never a snap. Times are to 90% of the asked speed: 1 - exp(-rate * t).
enum Stick {
    static let dead: Float = 0.08        // of the radius: below this, still
    static let worn: Float = 0.12        // the same for a controller: a used stick never quite returns to its middle
    static let curve: Float = 1.35       // push^curve: half push is 0.35 of full
    static let reach: Float = 72         // points of thumb travel, full deflection
    static let accel: Float = 7.5        // ground, asking: 90% in 0.31 s
    static let brake: Float = 11         // ground, letting go: 90% stopped in 0.21 s
    static let air: Float = 3.5          // in the air the way bends, it does not snap
    static let turn: Float = 10          // yaw follows the way, ground
    static let turnCap: Float = 7        // radians a second at most, ground: a full swing in ~0.45 s
    static let buffer: Float = 0.16      // a jump press waits this long for a landing
    static let coyote: Float = 0.12      // and is still good this long after an edge

    /// A raw stick, up to 1 long, shaped: dead zone taken out and the rest curved.
    static func shaped(_ raw: V2) -> V2 { shaped(raw, dead: dead) }

    /// Returns the input shaped for the specified device dead zone.
    static func shaped(_ raw: V2, dead: Float) -> V2 {
        let l = hypot(raw.x, raw.y)
        guard l > dead else { return .zero }
        let k = pow(min(1, (l - dead) / (1 - dead)), curve) / l
        return raw * k
    }
}
