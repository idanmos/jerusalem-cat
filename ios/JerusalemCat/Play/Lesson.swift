import Foundation

/// The first lesson, inside a course: when the cat comes to its first gap, time slows down and a hint shows what to do.
/// Each move is shown until the player has made it once (gliding, which one can do without, twice at most), and never for long.
/// The rules and numbers of lesson.js. First written by Gemini.
final class Lesson {
    enum Move: CaseIterable { case jump, side, glide }
    struct Hint: Equatable { let way: Save.Steering, move: Move }

    private static let slow = 0.22, hold = 2.6, again = 1.2   // the speed of time, the longest it stays slow, the pause between two hints (seconds)

    private(set) var now: Hint?, way: Save.Steering?
    private var left: [Move] = [], pace = 1.0, glides = 0, wait = 0.0, shown = 0.0, still = 0.0
    private let learned: (Save.Steering) -> Void

    init(learned: @escaping (Save.Steering) -> Void) { self.learned = learned }

    /// `moves`: none for a player who knows this way of steering
    func start(_ way: Save.Steering, _ moves: [Move] = Move.allCases) {
        (self.way, left, now, pace, glides, wait, still) = (way, moves, nil, 1, 0, 0, 0)
    }

    // MARK: what the player did

    func did(_ move: Move) {
        guard let way, let i = left.firstIndex(of: move) else { return }
        left.remove(at: i)
        if now?.move == move { now = nil; wait = Lesson.again }
        if left.isEmpty { learned(way) }
    }
    /// The stick or the phone: -1 to 1, right and ahead. With the stick it is a push ahead, with the phone a lean to a side.
    func lead(side: Double, ahead: Double) {
        if way == .stick && ahead > 0.2 || way == .tilt && abs(side) > 0.3 { did(.side) }
    }
    func saw(_ events: [Runner.Event]) {
        for e in events {
            switch e { case .jump: did(.jump); case .glide, .soar: did(.glide); default: break }
        }
    }

    // MARK: time

    /// `dt`: seconds that really passed. `held`: the cat stands, and only a jump takes it on. Answers how fast time goes now.
    func step(_ dt: Double, _ cat: Runner, held: Bool) -> Double {
        wait -= dt
        still = held ? still + dt : 0
        if left.isEmpty { // the lesson is over: a reminder, only when the player seems not to know what to do
            if now != nil { if !held { now = nil } } else if still > 1.6 { show(.jump) }
            return 1
        }
        if let hint = now {
            shown += dt
            if shown > Lesson.hold {
                now = nil; wait = Lesson.again
                if hint.move == .glide { glides += 1; if glides == 2 { did(.glide) } }
            }
        } else if wait <= 0 {
            if left == [.glide] { if cat.state == .air, !cat.climbing, abs(cat.v.y) < 2 { show(.glide) } }
            else if cat.state == .ground {
                if left.contains(.side), way != .swipe || !left.contains(.jump) { show(.side) }
                else if left.contains(.jump), held || Lesson.gap(cat) { show(.jump) }
            }
        }
        pace += ((now == nil ? 1 : Lesson.slow) - pace) * min(1, dt * 14)
        return pace
    }
    private func show(_ move: Move) { if let way { now = Hint(way: way, move: move); shown = 0 } }

    /// Is the roof about to end under the running cat?
    static func gap(_ cat: Runner) -> Bool {
        let l = hypot(cat.v.x, cat.v.z)
        if l < 4 { return false }
        let x = cat.p.x + cat.v.x / l * 2.2, z = cat.p.z + cat.v.z / l * 2.2
        return !cat.course.plats.contains { q in
            let at = q.local(x, z)
            return abs(at.x) < q.halfX && abs(at.z) < q.halfZ && abs(q.y + q.slope * at.z - cat.p.y) < 0.7
        }
    }
}
