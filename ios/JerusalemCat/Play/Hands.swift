import Foundation

/// What the player asks for, whatever it is asked with. A finger, and a keyboard or a controller, each keep their own part, so that letting go of one never lets go of the other.
/// Read once a picture by what is on now.
@MainActor
final class Hands {
    struct Held { var stick = V2.zero, jump = false, down = false }   // stick: right and down, up to 1 long. down: slower on a roof, a dive in the air
    var finger = Held(), device = Held()
    var byDevice = false         // the last one to ask was a keyboard or a controller
    var turning = V2.zero        // a stick that turns the view as long as it is held
    private var pressed = false
    private var dragged = V2.zero
    private var strokes: [V2] = []

    var stick: V2 { let s = finger.stick + device.stick, l = hypot(s.x, s.y); return l > 1 ? s / l : s }
    var jumping: Bool { finger.jump || device.jump }
    var down: Bool { finger.down || device.down }

    /// a jump was asked for: even the shortest press between two pictures counts
    func press() { pressed = true }
    func drag(_ d: V2) { dragged += d }
    func stroke(_ d: V2) { strokes.append(d) }
    func takePress() -> Bool { defer { pressed = false }; return pressed }
    func takeDrag(_ dt: Float) -> V2 { defer { dragged = .zero }; return dragged + turning * dt * 360 }
    func takeStrokes() -> [V2] { defer { strokes.removeAll() }; return strokes }
    func letGo() { finger = Held(); device = Held(); turning = .zero; pressed = false; dragged = .zero; strokes.removeAll() }
}
