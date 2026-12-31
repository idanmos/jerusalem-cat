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
        if left < 0 {
            switch kind {
            case .sit: (kind, left) = Bool.random() ? (.wash, .random(in: 7...14)) : (.loaf, .random(in: 20...50))
            case .wash: (kind, left) = (.sit, .random(in: 5...12))
            case .loaf: (kind, left) = (.stretch, 2.6)
            case .stretch: (kind, left) = (.sit, .random(in: 6...14))
            }
        }
        return .init(wash: kind == .wash, loaf: kind == .loaf, stretch: kind == .stretch)
    }
}
