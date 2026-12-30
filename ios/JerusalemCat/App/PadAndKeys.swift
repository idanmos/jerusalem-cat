import CoreHaptics
import GameController
import Observation

/// Brings a game controller and a keyboard to Device. Whichever is there: they come and go in the middle of a run.
/// First written by Gemini, checked and joined by Claude. The controller has not been tried with a real one.
@MainActor @Observable
final class PadAndKeys {
    /// what is in the player's hand, or nil for a finger. The touch controls hide then, and menus show what is picked.
    private(set) var used: Device.From?
    var inUse: Bool { used != nil }
    @ObservationIgnored let device: Device
    @ObservationIgnored private let hands: Hands
    @ObservationIgnored private let gone: () -> Void
    @ObservationIgnored private var watch: [any NSObjectProtocol] = []
    @ObservationIgnored private var engine: CHHapticEngine?
    /// the controller's own haptics, while it is what the player holds
    var rumble: CHHapticEngine? { used == .controller ? engine : nil }

    /// `gone`: what was in use is not there any more
    init(_ hands: Hands, gone: @escaping () -> Void) {
        (self.hands, self.gone, device) = (hands, gone, Device(hands))
        device.onUse = { [weak self] in self?.used = $0 }
        func on(_ name: Notification.Name, _ what: @escaping @MainActor (PadAndKeys) -> Void) {
            watch.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { if let self { what(self) } } })
        }
        on(.GCControllerDidConnect) { $0.find() }
        on(.GCKeyboardDidConnect) { $0.find() }
        on(.GCControllerDidDisconnect) { $0.lost(.controller) }
        on(.GCKeyboardDidDisconnect) { $0.lost(.keyboard) }
        find()
    }

    /// a finger is on the screen again
    func touched() { hands.byDevice = false; device.now = nil; if used != nil { used = nil } }
    func letGo() { device.forget(.keyboard); device.forget(.controller) }

    private func lost(_ from: Device.From) {
        device.forget(from)
        if from == .controller { engine = nil }
        if used == from { touched(); gone() }
        find()
    }

    private func find() {
        GCKeyboard.coalesced?.keyboardInput?.keyChangedHandler = { [weak self] _, _, code, down in
            MainActor.assumeIsolated { if let key = PadAndKeys.keys[code] { self?.device.press(code.rawValue, key, .keyboard, down) } }
        }
        for controller in GCController.controllers() {
            guard let pad = controller.extendedGamepad else { continue }
            pad.leftThumbstick.valueChangedHandler = { [weak self] _, x, y in MainActor.assumeIsolated { self?.device.lean([x, -y]) } } // up is more there, and less here
            pad.rightThumbstick.valueChangedHandler = { [weak self] _, x, y in MainActor.assumeIsolated { self?.device.turn([x, -y]) } }
            let buttons: [(GCControllerButtonInput, Device.Key)] = [
                (pad.dpad.left, .left), (pad.dpad.right, .right), (pad.dpad.up, .up), (pad.dpad.down, .down),
                (pad.buttonA, .jump), (pad.buttonB, .second), (pad.buttonX, .act), (pad.buttonMenu, .pause),
            ]
            for (i, (button, key)) in buttons.enumerated() {
                button.pressedChangedHandler = { [weak self] _, _, down in MainActor.assumeIsolated { self?.device.press(-10 - i, key, .controller, down) } }
            }
            if engine == nil, let made = controller.haptics?.createEngine(withLocality: .default) { made.playsHapticsOnly = true; try? made.start(); engine = made }
        }
    }

    private static let keys: [GCKeyCode: Device.Key] = [
        .leftArrow: .left, .keyA: .left, .rightArrow: .right, .keyD: .right, .upArrow: .up, .keyW: .up, .downArrow: .down, .keyS: .down,
        .spacebar: .jump, .returnOrEnter: .jump, .keypadEnter: .jump, .keyE: .act, .keyM: .act, .escape: .pause, .keyP: .pause, // some keyboards of an iPad have no Escape
    ]
}
