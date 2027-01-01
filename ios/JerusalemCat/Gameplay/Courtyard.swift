import Foundation
import simd

/// A single Nahlaot visit. Keep the same kitten throughout, even if another comes closer.
/// Nothing here steers the cat or changes the rules for joining its trail.
struct Courtyard {
    static let secret = "courtyard-return"
    enum Phase { case quiet, looking, returning, home }
    struct Cue: Equatable {
        let sector: Int     // clockwise from screen up, independent of reading direction
        let level: Int
        let returning: Bool
    }
    private(set) var phase = Phase.quiet
    private(set) var elapsed = 0.0
    private var away = 0.0        // since the cat last left the courtyard: a visit that began without a call counts from there
    private var reveal: Float = 0
    private var reply: Float?
    var answering: Bool { reply != nil }
    private var cooldown: Float = 0

    static func inside(_ point: V3, _ start: V3) -> Bool {
        let d = point - start
        return abs(d.y) < 1 && d.x * d.x + d.z * d.z <= 2.4 * 2.4
    }

    mutating func call() {
        guard phase != .home, cooldown <= 0 else { return }
        cooldown = 1.6
        if phase == .quiet { phase = .looking; elapsed = away }
        if phase == .looking { reply = 0.45 }
        reveal = 7
    }

    /// The game supplies unclamped active frame time. Menus and loading never tick it.
    mutating func tick(_ seconds: Float, inside: Bool = false) {
        if phase == .looking || phase == .returning { elapsed += Double(seconds) }
        away = inside ? 0 : away + Double(seconds)
    }

    /// True for exactly one frame when the kitten should answer.
    mutating func step(_ dt: Float, joined: Bool, together: Bool) -> Bool {
        cooldown = max(0, cooldown - dt)
        reveal = max(0, reveal - dt)
        if joined, phase == .quiet || phase == .looking {
            if phase == .quiet { elapsed = away }
            phase = .returning
            reply = nil
            reveal = 9
        }
        if phase == .returning && together { phase = .home }
        guard let left = reply else { return false }
        if left > dt { reply = left - dt; return false }
        reply = nil
        return true
    }

    /// `via` is the next step on the way there, if there is one: the arrow points to it and not through a wall.
    func cue(from p: V3, yaw: Float, roof: V3, start: V3, via: V3? = nil) -> Cue? {
        guard reveal > 0, phase == .looking || phase == .returning else { return nil }
        let goal = phase == .looking ? roof : start, d = goal - p, way = (via ?? goal) - p
        let side = way.x * cos(yaw) - way.z * sin(yaw)
        let forward = -way.x * sin(yaw) - way.z * cos(yaw)
        let sector = side * side + forward * forward < 0.16 ? -1 :
            (Int((atan2(side, forward) * 4 / Float.pi).rounded()) + 8) % 8
        return Cue(sector: sector, level: d.y > 1.5 ? 1 : (d.y < -1.5 ? -1 : 0), returning: phase == .returning)
    }
}
