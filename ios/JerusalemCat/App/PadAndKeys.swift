#if os(macOS)
import AppKit
#endif
import CoreHaptics
import GameController
import Observation

/// Brings a game controller and a keyboard to Device. Whichever is there: they come and go in the middle of a run.
/// First written by Gemini, checked and joined by Claude. The controller has not been tried with a real one.
@MainActor @Observable
final class PadAndKeys {
    /// what is in the player's hand, or nil for a finger. The touch controls hide then, and menus show what is picked.
    private(set) var used = Machine.bare
    var inUse: Bool { used != nil }
    /// No finger was on the screen for a while: the quiet screen puts its buttons away.
    private(set) var idle = false
    @ObservationIgnored private var leaving: Task<Void, Never>?
    @ObservationIgnored let device: Device
    @ObservationIgnored var wheel: (Float) -> Void = { _ in } // of the mouse, up is more. Only on a Mac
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
        on(.GCControllerDidDisconnect) { $0.lost(.controller) }
        #if os(macOS)
        listen()
        #else
        on(.GCKeyboardDidConnect) { $0.find() }
        on(.GCKeyboardDidDisconnect) { $0.lost(.keyboard) }
        #endif
        find()
        touched()
    }

    /// a finger is on the screen again, or the last one has left it
    func touched(lifted: Bool = false) {
        hands.byDevice = Machine.bare != nil; device.now = Machine.bare; if used != Machine.bare { used = Machine.bare }
        if idle { idle = false }
        leaving?.cancel()
        leaving = lifted ? Task { [weak self] in try? await Task.sleep(for: .seconds(3)); if !Task.isCancelled { self?.idle = true } } : nil
    }
    func letGo() { device.forget(.keyboard); device.forget(.controller); device.forget(.remote) }

    private func lost(_ from: Device.From) {
        device.forget(from)
        if from == .controller { engine = nil }
        if used == from { touched(); gone() }
        find()
    }

    private func find() {
        #if !os(macOS)
        GCKeyboard.coalesced?.keyboardInput?.keyChangedHandler = { [weak self] _, _, code, down in
            MainActor.assumeIsolated { if let key = PadAndKeys.keys[code] { self?.device.press(code.rawValue, key, .keyboard, down) } }
        }
        #endif
        for controller in GCController.controllers() {
            if controller.extendedGamepad == nil, let remote = controller.microGamepad { // of a television: the middle is where the thumb lands
                remote.dpad.valueChangedHandler = { [weak self] _, x, y in MainActor.assumeIsolated { self?.device.lean([x, -y], .remote) } }
                for (i, (button, key)) in [(remote.buttonA, Device.Key.jump), (remote.buttonX, .act), (remote.buttonMenu, .pause)].enumerated() {
                    button.pressedChangedHandler = { [weak self] _, _, down in MainActor.assumeIsolated { self?.device.press(-30 - i, key, .remote, down) } }
                }
            }
            guard let pad = controller.extendedGamepad else { continue }
            pad.leftThumbstick.valueChangedHandler = { [weak self] _, x, y in MainActor.assumeIsolated { self?.device.lean([x, -y]) } } // up is more there, and less here
            pad.rightThumbstick.valueChangedHandler = { [weak self] _, x, y in MainActor.assumeIsolated { self?.device.turn([x, -y]) } }
            let buttons: [(GCControllerButtonInput, Device.Key)] = [
                (pad.dpad.left, .left), (pad.dpad.right, .right), (pad.dpad.up, .up), (pad.dpad.down, .down),
                (pad.buttonA, .jump), (pad.buttonB, .second), (pad.buttonX, .act), (pad.buttonMenu, .pause), (pad.buttonY, .view),
            ]
            for (i, (button, key)) in buttons.enumerated() {
                button.pressedChangedHandler = { [weak self] _, _, down in MainActor.assumeIsolated { self?.device.press(-10 - i, key, .controller, down) } }
            }
            if engine == nil, let made = controller.haptics?.createEngine(withLocality: .default) { made.playsHapticsOnly = true; try? made.start(); engine = made }
        }
    }

    #if os(macOS)
    /// On a Mac the keys come with the events of the window. Those of the game go no further, or the Mac would beep at each of them.
    /// Keep the AppKit event in its monitor and return only the consumption decision from the main actor.
    private func listen() {
        _ = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged, .scrollWheel]) { [weak self] event in
            let consumed = MainActor.assumeIsolated {
                if event.type == .scrollWheel { self?.wheel(Float(event.scrollingDeltaY) * (event.hasPreciseScrollingDeltas ? 0.004 : 0.06)); return false }
                let command = !event.modifierFlags.isDisjoint(with: [.command, .control])
                if event.type == .flagsChanged { if command { self?.letGo() }; return false } // while Command is down no key is heard to come up
                guard let self, let key = PadAndKeys.keys[event.keyCode], !command else { return false }
                self.device.press(Int(event.keyCode), key, .keyboard, event.type == .keyDown)
                NSCursor.setHiddenUntilMouseMoves(true)
                return true
            }
            return consumed ? nil : event
        }
    }
    /// by their place on the keyboard, so that they are the same in Hebrew
    private static let keys: [UInt16: Device.Key] = [
        123: .left, 0: .left, 124: .right, 2: .right, 126: .up, 13: .up, 125: .down, 1: .down,
        49: .jump, 36: .jump, 76: .jump, 14: .act, 46: .act, 53: .pause, 35: .pause, 8: .view,
    ]
    #else
    private static let keys: [GCKeyCode: Device.Key] = [
        .leftArrow: .left, .keyA: .left, .rightArrow: .right, .keyD: .right, .upArrow: .up, .keyW: .up, .downArrow: .down, .keyS: .down,
        .spacebar: .jump, .returnOrEnter: .jump, .keypadEnter: .jump, .keyE: .act, .keyM: .act, .escape: .pause, .keyP: .pause, .keyC: .view, // some keyboards of an iPad have no Escape
    ]
    #endif
}
