import simd

/// What the arrow on the screen points to. It comes when it helps and leaves again: at the start of a visit, after a meow,
/// when nothing was found for a while, and on the climb while the next step is out of the picture.
struct Guide {
    enum Kind { case step, kitten, home, golden, corner }
    typealias Goal = (kind: Kind, at: V3)
    private(set) var goal: Goal?
    private var told: Goal?, stay: Float = 0, asked: Float?, idle: Float = 0
    private var lead: Float = 5             // seconds left in which the way there is shown as well
    private var away: Float = 0             // how long the next step has been out of the picture

    /// The player meowed and waits for an answer.
    mutating func ask() { asked = 1; idle = 0 }

    /// `step`: the next step of the climb, `climbing`: the cat is already on it, `far`: that step is out of the picture.
    mutating func update(_ dt: Float, events: [Life.Event], wish: @autoclosure () -> Wish?, step: V3?, climbing: Bool, far: Bool, home: V3?) {
        idle += dt; lead = max(0, lead - (told == nil ? dt : 0))
        for event in events {
            switch event {
            case .call(let at, kitten: true) where asked != nil: tell(wish() ?? Wish(kind: .kitten, at: at)) // a lost kitten also calls by itself, every few seconds
            case .kitten: idle = 0; lead = 5
            case .golden, .pom: idle = 0
            default: break
            }
        }
        if let left = asked { asked = left - dt; if left < dt { tell(wish()) } }
        if idle > 40 { tell(wish()) }
        stay -= dt; if stay <= 0 { told = nil }
        away = min(0.6, max(0, away + (far ? dt : -2 * dt)))
        let helps = climbing ? away > 0.5 || goal?.kind == .step && away > 0 : far && lead > 0
        if let told { goal = told }
        else if let step { goal = helps ? (.step, step) : nil }
        else if let home, lead > 0 { goal = (.home, home) }
        else { goal = nil }
    }
    private mutating func tell(_ wish: Wish?) {
        asked = nil; idle = 0; lead = 4
        guard let wish else { return }
        let kind: Kind = switch wish.kind { case .kitten: .kitten; case .home: .home; case .golden: .golden; case .corner: .corner }
        told = (kind, wish.at); stay = 2.4
    }
}

// A stand-in until the rules of the whole trip bring their own.
struct Wish: Equatable { enum Kind { case kitten, home, golden, corner }; let kind: Kind, at: V3 }
extension Life {
    func wish(from p: V3) -> Wish? {
        if let i = rooftopKitten, !kittens[i].found { return Wish(kind: .kitten, at: kittens[i].walker.position) }
        if courtyard.phase == .returning { return Wish(kind: .home, at: start) }
        return golden.taken ? nil : Wish(kind: .golden, at: golden.at)
    }
}
