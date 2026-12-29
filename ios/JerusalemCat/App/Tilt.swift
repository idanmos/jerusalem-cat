import CoreMotion
import simd
import UIKit

/// Steering by leaning the phone. The way it is held when the button is pressed is the middle.
@MainActor
final class Tilt {
    private let motion = CMMotionManager()
    private var middle: Double?
    private var turned = UIInterfaceOrientation.unknown

    var isOn: Bool { motion.isDeviceMotionActive }

    func toggle() { isOn ? stop() : start() }
    func stop() { motion.stopDeviceMotionUpdates() }
    /// The way the phone is held now is straight ahead.
    func start() {
        middle = nil; middleAside = nil
        if isOn { return }
        motion.deviceMotionUpdateInterval = 1 / 100
        motion.startDeviceMotionUpdates()
    }

    /// How far it leans to a side only, from -1 to 1: 2.5 degrees are none, 20 are all the way. As tilt.js of the web game
    var aside: Float {
        guard let (right, _) = pull else { return 0 }
        let lean = asin(max(-1, min(1, right))) * 180 / .pi
        if middleAside == nil { middleAside = lean }
        let d = lean - middleAside!
        return Float(max(-1, min(1, (abs(d) - 2.5) / 17.5)) * (d < 0 ? -1 : 1)) * (abs(d) < 2.5 ? 0 : 1)
    }
    private var middleAside: Double?

    /// Right and down, up to 1 long, like the stick
    var stick: V2 {
        guard let (right, up) = pull, let g = motion.deviceMotion?.gravity else { return .zero }
        let pitch = atan2(-up, -g.z), side = asin(max(-1, min(1, right)))
        if middle == nil { middle = pitch }
        let lean = V2(Float(side), Float(remainder(pitch - middle!, 2 * .pi))) / 0.24, size = simd_length(lean)
        return size < 0.18 ? .zero : lean / size * min(1, (size - 0.18) / 0.82)
    }

    /// the pull of the earth along the sides of the picture: to the right, and up
    private var pull: (right: Double, up: Double)? {
        guard isOn, let g = motion.deviceMotion?.gravity else { return nil }
        let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene
        let way = scene?.interfaceOrientation ?? .portrait
        if way != turned { turned = way; middle = nil; middleAside = nil }
        return switch way {
        case .landscapeRight: (-g.y, g.x)
        case .landscapeLeft: (g.y, -g.x)
        case .portraitUpsideDown: (-g.x, -g.y)
        default: (g.x, g.y)
        }
    }
}
