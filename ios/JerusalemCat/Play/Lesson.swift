import Foundation

/// The one short word at the start of a first run with the stick: push ahead to run.
/// It goes as soon as the player does it, and after a few seconds in any case. Nothing else is explained in play:
/// no jump, no glide, no slowing of time (Idan, Dec 31, playing: the explanations annoyed him).
final class Lesson {
    struct Hint: Equatable { let way: Save.Steering }

    private static let hold = 3.5   // the longest it stays, in seconds

    private(set) var now: Hint?, way: Save.Steering?
    private var pending = false, shown = 0.0
    private let learned: (Save.Steering) -> Void

    init(learned: @escaping (Save.Steering) -> Void) { self.learned = learned }

    /// `teach`: false for a player who knows this way of steering. Only the stick is explained.
    func start(_ way: Save.Steering, teach: Bool) {
        (self.way, pending, now, shown) = (way, teach && way == .stick, nil, 0)
    }

    /// The stick, -1 to 1 ahead: a push ahead is the lesson learnt.
    func lead(ahead: Double) { if pending, ahead > 0.2 { finish() } }

    /// `dt`: seconds that really passed.
    func step(_ dt: Double) {
        guard pending, let way else { return }
        if now == nil { now = Hint(way: way); shown = 0 }
        else { shown += dt; if shown > Lesson.hold { finish() } }
    }

    private func finish() {
        pending = false; now = nil
        if let way { learned(way) }
    }
}
