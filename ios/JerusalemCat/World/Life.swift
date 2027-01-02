import Foundation
import simd

/// The one thing worth doing next, for the screen to point at.
struct Wish: Equatable {
    enum Kind { case kitten, home, golden, corner }
    let kind: Kind, at: V3
}

/// What there is to do and to meet in the place: pomegranates, three lost kittens, a golden one up high, street cats, people, and the things a cat plays with.
struct Life {
    private struct File: Decodable { let start: V3, poms: [V3], kittens: [V3], golden: V3, people: [Float], spots: [Antics.Spot] }
    enum Event { case pom(V3), kitten(V3), golden(V3), call(V3, kitten: Bool), foot(V3), antic(Antics.Event), hit(Loose.Hit), knock(Loose.Knock) }
    struct Pom { var at: V3, taken = false }

    let start: V3
    let rooftopKitten: Int?
    private(set) var courtyard = Courtyard()
    private(set) var poms: [Pom]
    private(set) var golden: Pom
    private(set) var kittens: [Kitten]
    private(set) var cats: [StreetCat]
    private(set) var people: [Person]
    let lanes: Lanes
    private(set) var antics: Antics
    private(set) var loose: Loose
    static let doorway = V2(-5.55, -36.2)  // before it the game opens
    static let doorstep = (at: V3(-5.357, 0.63, -36.725), yaw: Float(-2.667)) // and there the cat sits. green.py keeps the pots off it
    var opening = false                    // it is there still: whoever comes near waits outside the picture, or the signs would lie over them
    private static func seen(_ p: V2) -> Bool { simd_length(p - doorway) < 6 }
    private(set) var events: [Event] = []
    private var trail = Trail(), order: [Int] = []
    private enum Goal: Equatable { case kitten(Int), home, golden, secret(Int), spot(Int), pom(Int) }
    private var goal: Goal?, secrets: Set<String>, beside: Float = 0   // for how long it has been standing by a secret
    private var reply: (kitten: Int, left: Float)?, voice: (at: V3, left: Float)?   // who answers in a moment, and where a call came from

    var taken: Int { poms.lazy.filter(\.taken).count }
    var found: Int { order.count }
    /// one bit for each kitten found, by which kitten it is, for the album
    var kittenBits: Int { order.reduce(0) { $0 | (1 << $1) } }

    /// `secrets` are the ids of those found on earlier visits.
    init(_ data: Data, place: Place, known: [Int] = [], secrets: Set<String> = []) throws {
        self.secrets = secrets
        let file = try JSONDecoder().decode(File.self, from: data)
        // A new visit must not inherit the previous positions of chairs or crates.
        place.setSupports([])
        start = file.start
        rooftopKitten = file.kittens.indices.filter { file.kittens[$0].y > file.start.y + 2 }.min {
            simd_length(file.kittens[$0] - file.start) < simd_length(file.kittens[$1] - file.start)
        }
        poms = file.poms.map { Pom(at: $0) }
        golden = Pom(at: file.golden)
        kittens = file.kittens.map { Kitten(place: place, at: $0) }
        antics = Antics(file.spots)
        // a football in the court, and oranges that fell off the crate at the wall
        let lying: [(Loose.Kind, V2)] = [(.football, [-1.5, -9]), (.orange, [-5.5, 7.9]), (.orange, [-5.1, 8.5]), (.orange, [-6.1, 7.6]), (.orange, [-4.7, 7.7]), (.orange, [-5.7, 7.2])]
        let dress = Loose.roamingDressing(place) // what hangs and what tips, first in the roaming (TASKS Next 5)
        loose = Loose(lying.filter { place.open($0.1, wide: 0.15) }.map { Loose.Ball($0.0, [$0.1.x, place.ground($0.1), $0.1.y]) },
                      things: dress.things, hanging: dress.hanging, cloths: dress.lines.flatMap(\.washing), lines: dress.lines)
        place.setSupports(loose.things)
        // people and street cats start in the streets, not on top of each other
        let home = V2(file.start.x, file.start.z)
        var free = place.streets.filter { simd_length($0) < Place.reach - 4 && simd_length($0 - home) > 4 && !Life.seen($0) && place.open($0, wide: 0.45) }.shuffled()
        func corner() -> V2 { let p = free.popLast() ?? home; free.removeAll { simd_length($0 - p) < 5 }; return p }
        people = file.people.enumerated().map { Person(at: corner(), place: place, size: $1, met: $0 < known.count ? known[$0] : 0) }
        lanes = Lanes(place)
        cats = (0..<4).map { _ in StreetCat(place: place, at: corner()) }
    }

    /// The button: meows, or begins what the thing beside the cat is good for.
    mutating func press(_ hero: Walker) -> Bool {
        if let spot = antics.near(hero) { antics.start(spot); return true }
        if let i = rooftopKitten, !kittens[i].found || courtyard.phase == .returning { courtyard.call() }
        // whichever kitten is looked for answers from where it is, and the one that goes home from beside the cat
        if reply == nil, case .kitten(let i) = goal, i != rooftopKitten { reply = (i, 0.45) }
        if reply == nil, goal == .home, let i = rooftopKitten { reply = (i, 0.45) }
        for i in cats.indices where simd_length(cats[i].walker.position - hero.position) < 14 { cats[i].hear() }
        return false
    }

    mutating func tickCourtyard(_ seconds: Float) { courtyard.tick(seconds, inside: Courtyard.inside(trail.here ?? start, start)) }

    mutating func update(_ dt: Float, hero: inout Walker, wish: V2, press: Bool, held: Bool, hour: Float = 14.4, stick: V2? = nil) {
        events.removeAll(keepingCapacity: true)
        if antics.busy, simd_length(wish) > 0.3 || press { antics.stop() }
        let own = antics.update(dt, &hero)
        events += antics.events.map { .antic($0) }
        hero.place.setSupports(loose.things)
        if let own {
            hero.move(dt, wish: own, press: false, held: held)
        } else {
            hero.movePlayer(dt, wish: wish, press: press, held: held, stick: stick ?? wish)
        }
        makeWay(&hero)
        trail.add(dt, hero)

        let nose = hero.position + V3(0, 0.15, 0)
        for i in poms.indices where !poms[i].taken {
            let d = nose - poms[i].at, far = simd_length(d)
            if far > 1.05 { continue }
            poms[i].at += d * min(1, dt * (14 - far * 8)) // they come to the cat
            if far < 0.3 { poms[i].taken = true; events.append(.pom(poms[i].at)) }
        }
        if !golden.taken, simd_length(golden.at - nose) < 0.75 { golden.taken = true; events.append(.golden(golden.at)) }

        var line = [hero.position], until = trail.last // one behind the other
        for i in order {
            kittens[i].follow(dt, trail, hero: hero, cats: line, bodies: bodies, until: until)
            line.append(kittens[i].walker.position); if kittens[i].leads { until = min(until, kittens[i].at) }
            if kittens[i].calls { events.append(.call(kittens[i].walker.position, kitten: true)) }
        }
        for i in kittens.indices where !kittens[i].found {
            kittens[i].wait(dt, hero: hero)
            if kittens[i].calls && !(i == rooftopKitten && courtyard.answering) { events.append(.call(kittens[i].walker.position, kitten: true)) }
            if simd_length(kittens[i].walker.position - hero.position) < 0.8 {
                order.insert(i, at: i == rooftopKitten ? 0 : order.count) // the one that goes home is right behind him
                kittens[i].join(trail)
                events.append(.kitten(kittens[i].walker.position))
            }
        }
        if let i = rooftopKitten, courtyard.phase != .home {
            let together = hero.state == .ground && Courtyard.inside(hero.position, start)
                && kittens[i].walker.state == .ground
                && simd_length(kittens[i].walker.position - hero.position) < 3
            if courtyard.step(dt, joined: kittens[i].found, together: together) {
                kittens[i].answer()
                events.append(.call(kittens[i].walker.position, kitten: true))
            }
        }
        look(dt, hero.position)
        for i in cats.indices {
            cats[i].update(dt, hero: hero, hour: hour)
            if cats[i].calls { events.append(.call(cats[i].walker.position, kitten: false)) }
        }
        // two who meet stop for a word
        for i in people.indices where people[i].canTalk { for j in people.indices.dropFirst(i + 1) where people[j].canTalk && simd_length(people[i].position - people[j].position) < 1.9 {
            let time = Float.random(in: 5...11); people[i].talk(to: people[j].position, for: time); people[j].talk(to: people[i].position, for: time); break
        } }
        let outCount = Int((Float(people.count) * Person.outShare(hour: hour)).rounded())
        for i in people.indices where !opening || !Life.seen(V2(people[i].position.x, people[i].position.z)) {
            people[i].update(dt, hero.place, lanes, hero: hero.position, others: people.indices.filter { $0 != i && people[$0].isOut }.map { people[$0].position }, hour: hour, out: i < outCount)
            if people[i].stepped { events.append(.foot(people[i].position)) }
        }
        loose.update(dt, hero.place, hero: hero, feet: people.filter(\.isOut).map { ($0.position, V3(-sin($0.yaw), 0, -cos($0.yaw)) * $0.speed) }, mounting: hero.mounting)
        loose.separatePlayer(&hero)
        loose.tidy(hero.position); antics.tidy(hero.position)
        events += loose.hits.map { .hit($0) }; events += loose.knocks.map { .knock($0) }
    }

    /// What the hero turns its head to.
    func gaze(from p: V3) -> V3? {
        let others = kittens.filter { !$0.found }.map { $0.walker.position + V3(0, 0.12, 0) } + cats.map { $0.walker.position + V3(0, 0.25, 0) } + (golden.taken ? [] : [golden.at])
        return others.filter { simd_length($0 - p) < 5 }.min { simd_length($0 - p) < simd_length($1 - p) } ?? voice?.at
    }

    /// Keeps to one thing until it is found, or another of its kind is much nearer, and lets the next kitten be heard.
    private mutating func look(_ dt: Float, _ p: V3) {
        // the album counts a corner from 3 m. The wish leads up to the thing itself, until it was used or looked at for a while
        if let here = Album.nearby(p).first(where: { simd_length($0.at! - p) < 1.7 }) {
            beside += dt
            let spot = antics.spots.firstIndex { simd_length($0.at - here.at!) < 1 }
            if beside > 5 || spot.map({ antics.used >> $0 & 1 == 1 }) ?? true { secrets.insert(here.id) }
        } else { beside = 0 }
        let next = next(from: p)
        if next != goal {
            goal = next
            if case .kitten(let i) = next, i != rooftopKitten { reply = (i, 3) } else if let wish = wish(from: p) { voice = (wish.at, 3) } // the cat looks where to go next
        }
        if let (i, left) = reply {
            reply = left > dt ? (i, left - dt) : nil
            if left <= dt { kittens[i].answer(); events.append(.call(heard(kittens[i].walker.position, from: p), kitten: true)) }
        }
        for case .call(let at, true) in events { voice = (at, 3) }
        if let (at, left) = voice { voice = left > dt ? (at, left - dt) : nil }
    }
    /// A far voice carries over the roofs: as loud as from ten metres, from the same side.
    private func heard(_ at: V3, from p: V3) -> V3 { let d = at - p; return p + d * min(1, 10 / max(simd_length(d), 0.01)) }

    private func next(from p: V3) -> Goal? {
        if let i = rooftopKitten, !kittens[i].found { return .kitten(i) }
        if rooftopKitten != nil, courtyard.phase != .home { return .home }
        func nearest(_ all: [(Goal, V3)]) -> Goal? {
            guard let best = all.min(by: { simd_length($0.1 - p) < simd_length($1.1 - p) }) else { return nil }
            if let kept = all.first(where: { $0.0 == goal }), simd_length(best.1 - p) > simd_length(kept.1 - p) * 0.3 - 2 { return kept.0 }
            return best.0
        }
        return nearest(kittens.indices.filter { !kittens[$0].found }.map { (.kitten($0), kittens[$0].walker.position) })
            ?? (golden.taken ? nil : .golden)
            ?? nearest(Album.secrets.indices.compactMap { i in Album.secrets[i].at.flatMap { secrets.contains(Album.secrets[i].id) ? nil : (.secret(i), $0) } })
            // and the two secrets that are deeds: every corner used, every pomegranate gathered
            ?? (secrets.contains("corners") ? nil : nearest(antics.spots.indices.filter { antics.used >> $0 & 1 == 0 }.map { (.spot($0), antics.spots[$0].at) }))
            ?? (secrets.contains("pomegranates") ? nil : nearest(poms.indices.filter { !poms[$0].taken }.map { (.pom($0), poms[$0].at) }))
    }

    /// The cat goes around the legs of people and around other cats, not through them:
    /// the whole body keeps out, nose first (Walker.keepOut), not only its middle.
    private func makeWay(_ hero: inout Walker) {
        hero.keepOut(of: bodies + loose.lines.flatMap { [$0.from, $0.to] }.map { ($0 - [0, Loose.Line.high, 0], Float(0.03)) })
    }
    private var bodies: [(V3, Float)] { people.filter(\.isOut).map { ($0.position, 0.24) } + cats.map { ($0.walker.position, 0.18) } }
}

extension Life {
    /// The one thing worth doing next from here: the rooftop kitten, home with it, the other kittens, the golden pomegranate, then the secrets not found yet,
    /// down to the last corner to play in and the last pomegranate. Nil when all is found.
    func wish(from p: V3) -> Wish? {
        switch goal ?? next(from: p) {
        case .kitten(let i): Wish(kind: .kitten, at: kittens[i].walker.position)
        case .home: Wish(kind: .home, at: start)
        case .golden: Wish(kind: .golden, at: golden.at)
        case .secret(let i): Album.secrets[i].at.map { Wish(kind: .corner, at: $0) }
        case .spot(let i): Wish(kind: .corner, at: antics.spots[i].at)
        case .pom(let i): Wish(kind: .corner, at: poms[i].at)
        case nil: nil
        }
    }
}
