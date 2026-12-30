#if os(iOS)
import CoreMotion
import UIKit

/// The phone's own feeling of how it is held, for Lean.
@MainActor
final class Tilt {
    private let motion = CMMotionManager()
    private var lean = Lean()

    var isOn: Bool { motion.isDeviceMotionActive }
    var isThere: Bool { motion.isDeviceMotionAvailable }

    func toggle() { isOn ? stop() : start() }
    func stop() { motion.stopDeviceMotionUpdates() }
    /// The way the phone is held now is straight ahead.
    func start() {
        lean.start()
        if isOn { return }
        motion.deviceMotionUpdateInterval = 1 / 100
        motion.startDeviceMotionUpdates()
    }

    /// once a picture
    func read() -> Lean {
        guard isOn, let m = motion.deviceMotion else { return Lean() }
        let hold: Lean.Hold = switch (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.interfaceOrientation {
        case .landscapeRight: .topLeft
        case .landscapeLeft: .topRight
        case .portraitUpsideDown: .upsideDown
        default: .upright
        }
        let spin = m.rotationRate
        lean.feel([m.gravity.x, m.gravity.y, m.gravity.z], spin: (spin.x * spin.x + spin.y * spin.y + spin.z * spin.z).squareRoot(), at: m.timestamp, hold: hold)
        return lean
    }
}
#else
/// Nothing to tilt
@MainActor
final class Tilt {
    let isOn = false, isThere = false
    func toggle() {}
    func stop() {}
    func start() {}
    func read() -> Lean { Lean() }
}
#endif
