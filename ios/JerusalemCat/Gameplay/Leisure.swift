import Foundation

/// What a cat does when nobody wants anything of it: it sits, washes a paw and its face, lies down with the paws folded, and stretches when it gets up.
/// The first step or jump ends it at once.
struct Leisure {
    enum Kind { case sit, wash, loaf, stretch }
    private(set) var kind = Kind.sit
    private var rest: Float = 0, left: Float = .random(in: 4...8)

    mutating func update(_ dt: Float, _ cat: some Mover) -> CatPose.Act {
        guard cat.speed < 0.1, cat.state == .ground else { rest = 0; kind = .sit; left = .random(in: 4...8); return .init() }
        rest += dt
        if rest > 3.5 { left -= dt } // by then it sits
        // a cat does not lie down or wash its face into a wall: what it may do here, by the room around it
        let ahead = V3(-sin(cat.yaw), 0, -cos(cat.yaw)), side = V3(-ahead.z, 0, ahead.x), at = cat.position + [0, 0.13, 0]
        let roomAhead = cat.clear(at + ahead * 0.36), roomBehind = cat.clear(at - ahead * 0.36)
        let roomSides = cat.clear(at + side * 0.22) && cat.clear(at - side * 0.22)
        if left < 0 {
            switch kind {
            case .sit:
                if roomAhead, roomBehind, roomSides, Bool.random() { (kind, left) = (.loaf, .random(in: 20...50)) }
                else if roomAhead { (kind, left) = (.wash, .random(in: 7...14)) }
                else { left = .random(in: 3...6) } // nowhere to stretch: it just sits and looks
            case .wash: (kind, left) = (.sit, .random(in: 5...12))
            case .loaf: (kind, left) = roomAhead ? (.stretch, 2.6) : (.sit, .random(in: 5...10))
            case .stretch: (kind, left) = (.sit, .random(in: 6...14))
            }
        }
        return .init(wash: kind == .wash, loaf: kind == .loaf, stretch: kind == .stretch)
    }
}
