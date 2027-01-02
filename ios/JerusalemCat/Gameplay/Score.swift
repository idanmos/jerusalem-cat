import Foundation

/// Short races share the full course physics but have independent finish rules and records.
struct Sprint {
    /// The daytime market uses its first cable crossing as the finish landmark.
    static let market = 0
    /// Approximate endpoint for the simplified map path. Scoring uses the actual cable.
    static let marketMapFraction = 0.38
    /// During a ride, the percentage follows the basket along the first cable.
    enum MarketCue: Equatable { case awnings, board, ride(percent: Int), land }
    private(set) var marketCue: MarketCue?
    private let marketLanding: Double?
    /// Stable course identifier.
    let number: Int
    private var start: Double?
    private var firstTrain: ObjectIdentifier?
    private(set) var elapsed = 0.0
    private(set) var finish: Double?
    private(set) var progress = 0
    private(set) var bonus = 0
    /// Optional side-roof guidance in route space, independent of the interface language.
    enum Detour { case right, left, rejoin }
    private(set) var detour: Detour?

    /// Use the prize roof's local frame so the prompt expires as the player passes it.
    /// - Parameter cat: Current course runner.
    /// - Returns: A side choice on approach or a return jump on the side roof.
    private func direction(_ cat: Runner) -> Detour? {
        if cat.on?.side == true { return .rejoin }
        guard bonus == 0, firstTrain == nil, cat.state != .carry,
              let side = cat.course.plats.first(where: { $0.side }) else { return nil }
        let local = side.local(cat.p.x, cat.p.z)
        guard (-1.5...19).contains(local.z), abs(local.x) < 17 else { return nil }
        return local.x < 0 ? .right : .left
    }

    /// Resolve the first receiving roof from the course path once at the start.
    /// - Parameters:
    ///   - number: Stable identifier from City.json.
    ///   - course: Loaded collision and cable data.
    init(number: Int, course: Course) {
        self.number = number
        if number == Self.market, let exit = course.ropes.first?.b {
            marketLanding = course.way.min { a, b in
                hypot(a.p.x - exit.x, a.p.z - exit.z) < hypot(b.p.x - exit.x, b.p.z - exit.z)
            }?.s
            marketCue = .awnings
        } else {
            marketLanding = nil
        }
    }

    /// Track the cable crossing and credit a complete ride only once. A rescue before landing cancels the credit.
    /// - Parameters:
    ///   - cat: Current runner.
    ///   - landing: Along-route position of the receiving roof.
    ///   - firstEvent: First event from this physics step.
    private mutating func crossMarket(_ cat: Runner, landing: Double, firstEvent: Int) {
        let cable = cat.course.ropes.first
        for event in cat.events.dropFirst(firstEvent) {
            switch event {
            case .fling(let rope) where rope === cable: bonus = 2
            case .lift, .fall, .splash, .set: bonus = 0
            default: break
            }
        }
        progress = min(99, Int(clamp(cat.s / max(1, landing)) * 100))
        if cat.state == .line, let cable, cat.rope === cable {
            marketCue = .ride(percent: min(99, Int(clamp(cable.at) * 100)))
        } else if cat.s >= landing - (cable?.length ?? 0) + 1 {
            marketCue = .land
        } else {
            marketCue = progress < 68 ? .awnings : .board
        }
        guard cat.state == .ground, cat.s >= landing,
              cat.on?.kind == .roof || cat.on?.kind == .crate else { return }
        finish = max(0, elapsed - Double(bonus))
    }

    /// Count only distinct trains under the paws. A jump over a car is not a transfer.
    /// - Parameters:
    ///   - cat: Runner after the current physics step.
    ///   - golden: Whether the optional side roof prize was collected.
    ///   - firstEvent: Start of the new events in the frame buffer.
    mutating func advance(_ cat: Runner, golden: Bool, firstEvent: Int) {
        guard finish == nil else { return }
        if start == nil, hypot(cat.v.x, cat.v.z) > 0.1 || cat.v.y > 0.1 { start = cat.time }
        guard let start else { return }
        elapsed = cat.time - start
        let fraction = clamp(cat.s / cat.course.long)
        let grounded = cat.state == .ground && cat.on != nil
        if let marketLanding {
            crossMarket(cat, landing: marketLanding, firstEvent: firstEvent)
        } else if number == 4 {
            bonus = golden ? 5 : 0
            detour = direction(cat)
            if let train = cat.car?.train {
                let identity = ObjectIdentifier(train)
                if firstTrain == nil { firstTrain = identity }
                if firstTrain != identity { finish = max(0, elapsed - Double(bonus)) }
            }
            progress = firstTrain == nil ? 0 : 50
        } else {
            progress = min(99, Int(fraction * 500))
            if grounded, fraction >= 0.20 { finish = elapsed }
        }
        if finish != nil { progress = 100 }
    }
}

/// What a run brings: pomegranates and streaks, lanterns, three kittens, the hidden golden pomegranate, and three hearts.
/// The same rules as the collecting in main.js of the web game. Call `step` after every step of the cat, before its events are cleared.
final class Score {
    enum News { case pom(Course.Item, chain: Int), lantern(Course.Item), kitten(Course.Item, count: Int), golden(Course.Item), heart, heartLost, streak(worth: Int), streakLost, leap, basket, bump }

    /// Present only for a short race. Full course recordings use the original score.
    private(set) var sprint: Sprint?

    /// Select short scoring before the first step.
    /// - Parameters:
    ///   - number: Stable course identifier.
    ///   - runner: The runner sharing this sprint's physics and course.
    func startSprint(number: Int, runner: Runner) {
        runner.flight = .rescueOnly
        sprint = Sprint(number: number, course: course)
    }

    private(set) var poms = 0, flow = 0, hearts = 3, lanterns = 0, kittens = 0, golden = false
    private(set) var home: Double?               // the time of the run, once the cat is home
    private(set) var lost = false                // no hearts are left: the run begins again
    var news: [News] = []
    let lanternsInAll: Int
    /// a long streak makes each pomegranate worth more
    var worth: Int { flow >= 25 ? 3 : flow >= 10 ? 2 : 1 }
    /// how much of the streak's time is left, from 0 to 1
    var warm: Double { clamp(left / Self.patience) }
    var found: Int { (0..<3).filter { kittens >> $0 & 1 > 0 }.count }

    private static let patience = 2.6
    private let course: Course
    private var left = 0.0, chain = 0, last = -9.0, bumped = -9.0, over: Plat?, leapt: Set<ObjectIdentifier> = [], full: Set<ObjectIdentifier> = []

    init(_ course: Course) { self.course = course; lanternsInAll = course.items.filter { $0.kind == .lamp }.count }

    /// `fast`: the cat's speed on the ground before this step
    func step(_ dt: Double, _ cat: Runner, _ wish: Runner.Wish, fast: Double, eventsFrom firstEvent: Int = 0) {
        let p = cat.p
        // running into something: a bump, and the streak is over
        if fast > 5, wish.x * wish.x + wish.z * wish.z > 0.5, hypot(cat.v.x, cat.v.z) < 2.5, cat.time - bumped > 1 { bumped = cat.time; if flow >= 4 { news.append(.streakLost) }; flow = 0; news.append(.bump) }
        for e in cat.events.dropFirst(firstEvent) {
            switch e {
            case .land:
                if over != nil, cat.on?.kind != .crate { more(2); poms += worth; news.append(.leap) } // a leap over something
                over = nil
            case .fling(let rope):
                let on = course.items.filter { $0.rope === rope }
                if !on.isEmpty, !full.contains(ObjectIdentifier(rope)), on.allSatisfy(\.got) { full.insert(ObjectIdentifier(rope)); poms += 10; news.append(.basket) }
            case .bounce: more(2)
            case .fall, .splash: if flow >= 4 { news.append(.streakLost) }; flow = 0; over = nil; hearts -= 1; news.append(.heartLost)
            case .set: if hearts <= 0 { lost = true }
            default: break
            }
        }
        for o in course.items where !o.got { reach(o, p, dt, cat.time) }
        if cat.state == .air {
            for q in course.plats where q.kind == .crate && p.y > q.y - 0.05 && p.y < q.y + 1.7 && !leapt.contains(ObjectIdentifier(q)) {
                let l = q.local(p.x, p.z)
                if abs(l.x) < q.halfX, abs(l.z) < q.halfZ { leapt.insert(ObjectIdentifier(q)); over = q }
            }
        }
        if cat.state != .carry, cat.state != .line, cat.car?.train?.solo != true { left -= dt }
        if left <= 0 { if flow >= 4 { news.append(.streakLost) }; flow = 0 }
        if sprint != nil {
            sprint?.advance(cat, golden: golden, firstEvent: firstEvent)
            home = sprint?.finish
            // Reaching the full finish without the required transfer cannot earn a short record.
            if home == nil, cat.state == .ground, cat.on === course.goal { lost = true }
            return
        }
        if home == nil, cat.state == .ground, cat.on === course.goal, course.goal.local(p.x, p.z).z < course.goal.halfZ - 2.6 { home = cat.time }
    }

    private func more(_ n: Int) { let was = worth; flow += n; left = Self.patience; if worth > was { news.append(.streak(worth: worth)) } }

    private func reach(_ o: Course.Item, _ p: D3, _ dt: Double, _ time: Double) {
        // a pomegranate close by comes to the cat
        if o.kind == .pom, o.rope == nil {
            let a = p.x - o.at.x, b = p.y + 0.5 - o.at.y, c = p.z - o.at.z, d = hypot3(a, b, c)
            if d < 2.1, d > 0.01 { o.at += D3(a, b, c) * min(1, dt * (14 - d * 4) / d) }
        }
        let dx = o.at.x - p.x, dz = o.at.z - p.z, dy = o.at.y - p.y - (o.kind == .kit ? 0 : 0.3)
        if dx * dx + dz * dz > o.reach * o.reach || abs(dy) > (o.kind == .lamp ? 2.6 : 1.9) { return }
        o.got = true
        switch o.kind {
        case .pom:
            more(1)
            let was = poms / 40
            poms += worth
            if poms / 40 > was, hearts < 3 { hearts += 1; news.append(.heart) } // forty bring a heart back
            chain = time - last < 1.1 ? min(10, chain + 1) : 0; last = time
            news.append(.pom(o, chain: chain))
        case .lamp: lanterns += 1; more(2); news.append(.lantern(o))
        case .kit: more(3); kittens |= 1 << o.number; news.append(.kitten(o, count: found))
        case .secret: golden = true; news.append(.golden(o))
        }
    }
}
