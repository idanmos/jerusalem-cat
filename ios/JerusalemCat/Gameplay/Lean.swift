import Foundation
import simd

/// Steering by leaning the phone: the pull of the earth goes in, a stick comes out. The way the phone is held at the start is the middle.
struct Lean {
    enum Hold { case upright, upsideDown, topLeft, topRight } // how the picture stands on the phone, by where the phone's top is
    private(set) var stick = V2.zero             // right and down, up to 1 long
    private(set) var aside: Float = 0            // to a side only, from -1 to 1: 2.5 degrees are none, 20 are all the way. As tilt.js of the web game
    private var hold: Hold?, turned = 0.0, ready = false, middle = 0.0, middleAside = 0.0

    /// The way the phone is held now is straight ahead.
    mutating func start() { hold = nil }

    /// `spin`: how fast the phone turns, in radians a second. The picture turns before the hands are done,
    /// so after that it steers again only once the phone is held still, and that is the new middle.
    mutating func feel(_ g: SIMD3<Double>, spin: Double, at time: Double, hold now: Hold) {
        let (right, up) = switch now {
        case .upright: (g.x, g.y)
        case .upsideDown: (-g.x, -g.y)
        case .topLeft: (-g.y, g.x)
        case .topRight: (g.y, -g.x)
        }
        let pitch = atan2(-up, -g.z), side = asin(max(-1, min(1, right)))
        if now != hold { (turned, ready) = (hold == nil ? -.infinity : time, false); hold = now }
        if !ready {
            let since = time - turned
            guard since > 1.5 || since > 0.3 && spin < 0.6 else { (stick, aside) = (.zero, 0); return }
            (ready, middle, middleAside) = (true, pitch, side)
        }
        let lean = V2(Float(side), Float(remainder(pitch - middle, 2 * .pi))) / 0.24, size = simd_length(lean)
        stick = size < 0.18 ? .zero : lean / size * min(1, (size - 0.18) / 0.82)
        let d = (side - middleAside) * 180 / .pi
        aside = abs(d) < 2.5 ? 0 : Float(min(1, (abs(d) - 2.5) / 17.5) * (d < 0 ? -1 : 1))
    }
}
