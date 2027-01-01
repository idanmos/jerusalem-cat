import Foundation

/// A keyboard and a game controller: what is held down now, and what that means. In a game it is for the cat, in a menu for the choice.
/// The keys are those of the browser game. PadAndKeys brings the presses; nothing here is Apple's. First written by Gemini.
@MainActor
final class Device {
    enum Key: String { case left, right, up, down, jump, second, act, pause, view } // second: jumps in the game, leaves a menu
    enum Go { case back, on, choose, leave }
    enum From { case keyboard, controller, remote } // the remote of a television

    var playing: () -> Bool = { false }
    var strokes = false                          // the cat runs by itself, and keys are strokes
    var mirrored = false                         // Hebrew: what comes next is on the left
    var onGo: (Go) -> Void = { _ in }, onAct: () -> Void = {}, onPause: () -> Void = {}, onView: () -> Void = {}, onUse: (From) -> Void = { _ in }
    var onSide: (Float) -> Bool = { _ in false } // left or right in a menu: true if what is picked took it for itself
    var now: From?                               // the last one that was touched, until a finger is
    private let hands: Hands
    private var held: [Int: (key: Key, from: From)] = [:] // by the number of the button, so that A and the left arrow can be held together
    private var stick = V2.zero

    init(_ hands: Hands) { self.hands = hands }

    /// `code` is any number that belongs to this one button
    func press(_ code: Int, _ key: Key, _ from: From, _ isDown: Bool) {
        guard isDown != (held[code] != nil) else { return }
        held[code] = isDown ? (key, from) : nil
        if isDown { use(from); playing() ? inGame(key) : inMenu(key) }
        refresh()
    }

    /// The left stick, or a thumb on the remote, right and down. Where only steps count, it is four keys.
    func lean(_ raw: V2, _ from: From = .controller) {
        let steps = strokes || !playing()
        stick = Stick.shaped(raw, dead: Stick.worn)
        if stick != .zero { use(from) }
        for (code, key, far) in [(-1, Key.left, -raw.x), (-2, .right, raw.x), (-3, .up, -raw.y), (-4, .down, raw.y)] {
            press(code, key, from, steps && far > (held[code] == nil ? 0.6 : 0.35))
        }
        refresh()
    }
    /// The right stick turns the view
    func turn(_ raw: V2) { let v = hypot(raw.x, raw.y) < 0.15 ? .zero : raw; if v != .zero { use(.controller) }; hands.turning = v }

    /// It is gone, or the game is not in front: whatever it held is let go.
    func forget(_ from: From) {
        held = held.filter { $0.value.from != from }
        if from != .keyboard { stick = .zero; hands.turning = .zero }
        refresh()
    }

    private func use(_ from: From) { if now != from { now = from; hands.byDevice = true; onUse(from) } }

    private func inGame(_ key: Key) {
        switch key {
        case .jump, .second: hands.press()
        case .up: if strokes { hands.press() }
        case .left: if strokes { hands.stroke([-1, 0]) }
        case .right: if strokes { hands.stroke([1, 0]) }
        case .down: break
        case .act: onAct()
        case .pause: onPause()
        case .view: onView()
        }
    }
    private func inMenu(_ key: Key) {
        switch key {
        case .left: if !onSide(-1) { onGo(mirrored ? .on : .back) }
        case .right: if !onSide(1) { onGo(mirrored ? .back : .on) }
        case .up: onGo(.back)
        case .down: onGo(.on)
        case .jump: onGo(.choose)
        case .second, .pause: onGo(.leave)
        case .act, .view: break
        }
    }

    private func refresh() {
        guard playing() else { hands.device = .init(); return }
        func has(_ keys: Key...) -> Bool { held.values.contains { keys.contains($0.key) } }
        func one(_ yes: Bool) -> Float { yes ? 1 : 0 }
        var now = Hands.Held()
        now.jump = has(.jump, .second) || strokes && has(.up)
        now.down = strokes && has(.down)
        if !strokes {
            let v = stick + V2(one(has(.right)) - one(has(.left)), one(has(.down)) - one(has(.up))), l = hypot(v.x, v.y)
            now.stick = l > 1 ? v / l : v
        }
        hands.device = now
    }
}
