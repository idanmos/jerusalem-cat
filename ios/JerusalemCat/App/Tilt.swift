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

    func toggle() {
        middle = nil
        if isOn { return motion.stopDeviceMotionUpdates() }
        motion.deviceMotionUpdateInterval = 1 / 100
        motion.startDeviceMotionUpdates()
    }

    /// Right and down, up to 1 long, like the stick
    var stick: V2 {
        guard isOn, let g = motion.deviceMotion?.gravity else { return .zero }
        let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene
        let way = scene?.interfaceOrientation ?? .portrait
        if way != turned { turned = way; middle = nil }
        let (right, up) = switch way { // the pull of the earth along the sides of the picture
        case .landscapeRight: (-g.y, g.x)
        case .landscapeLeft: (g.y, -g.x)
        case .portraitUpsideDown: (-g.x, -g.y)
        default: (g.x, g.y)
        }
        let pitch = atan2(-up, -g.z), side = asin(max(-1, min(1, right)))
        if middle == nil { middle = pitch }
        let lean = V2(Float(side), Float(remainder(pitch - middle!, 2 * .pi))) / 0.24, size = simd_length(lean)
        return size < 0.18 ? .zero : lean / size * min(1, (size - 0.18) / 0.82)
    }
}
