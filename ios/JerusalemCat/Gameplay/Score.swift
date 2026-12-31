import Foundation

/// What a run brings: pomegranates and streaks, lanterns, three kittens, the hidden golden pomegranate, and three hearts.
/// The same rules as the collecting in main.js of the web game. Call `step` after every step of the cat, before its events are cleared.
final class Score {
    enum News { case pom(Course.Item, chain: Int), lantern(Course.Item), kitten(Course.Item, count: Int), golden(Course.Item), heart, heartLost, streak(worth: Int), streakLost, leap, basket, bump }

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
