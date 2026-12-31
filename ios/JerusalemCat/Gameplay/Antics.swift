import Foundation
import simd

/// The nonsense of a cat: it scratches a rug, pushes a pot off its stand, naps on a cushion. Only when the player asks:
/// one button, which meows, or does what the thing beside the cat is good for. As antics.js in the web game.
struct Antics {
    enum Kind: String, Decodable { case rug, pot, nap }
    struct Spot: Decodable {
        let kind: Kind, at: V3, yaw: Float, size: Float
        /// where the cat stands to use it, on its open side
        var front: V2 { let far: Float = kind == .rug ? 0.31 : kind == .pot ? 0.38 : -0.05; return [at.x + sin(yaw) * far, at.z + cos(yaw) * far] }
        var long: Float { kind == .rug ? 2.1 : kind == .pot ? 1.9 : .infinity } // a nap goes on until the player has had enough
    }
    struct Pot { var slide: Float = 0, shown: Float = 0, fall: Float?, broken = false }
    enum Event { case scratch, push, crash(V3), purr, prize }

    let spots: [Spot]
    private(set) var pots: [Pot]
    private(set) var act = CatPose.Act()
    private(set) var events: [Event] = []
    private var now: Int?, time: Float = 0, walking: Float = 0, there = false
    private var prized = Set<Int>()

    init(_ spots: [Spot]) { self.spots = spots; pots = spots.map { _ in Pot() } }

    var busy: Bool { now != nil }
    /// Somebody puts a broken pot back, whole, when the cat is far enough not to see.
    /// What was prized stays prized: the album keeps its credit.
    mutating func tidy(_ hero: V3) {
        for i in pots.indices where pots[i].broken && simd_length(spots[i].at - hero) > 25 { pots[i] = Pot() }
    }
    /// one bit for each corner used long enough to be prized, for the album
    var used: Int { prized.reduce(0) { $0 | (1 << $1) } }

    /// The thing that the button would use just now.
    func near(_ cat: Walker) -> Int? {
        guard cat.state == .ground, now == nil else { return nil }
        return spots.indices.first { i in
            let s = spots[i], p = V2(cat.position.x, cat.position.z)
            return pots[i].fall == nil && abs(s.at.y - cat.position.y) < 0.4 && simd_length(s.front - p) < 2.2 && !cat.place.solid([s.front.x, s.at.y + 0.3, s.front.y])
        }
    }
    mutating func start(_ spot: Int) { now = spot; time = 0; walking = 0; there = false }
    mutating func stop() { now = nil; act = .init() }

    /// Where the cat should go by itself, or nil when the player leads.
    mutating func update(_ dt: Float, _ cat: inout Walker) -> V2? {
        events.removeAll(keepingCapacity: true)
        for i in pots.indices { drop(i, dt) }
        guard let i = now else { return nil }
        let s = spots[i], way = s.front - V2(cat.position.x, cat.position.z), far = simd_length(way)
        guard cat.state == .ground, abs(s.at.y - cat.position.y) < 0.5 else { stop(); return nil }
        if !there {
            walking += dt
            if walking > 3 { stop(); return nil }
            if far > 0.06 { return way / far * clamp(far, 0.25, 0.6) }
            there = true
        }
        cat.settle(dt, at: s.front, yaw: s.yaw)
        guard abs(turn(from: cat.yaw, to: s.yaw)) < 0.3 else { return .zero }
        let was = time
        time += dt
        func beat(_ every: Float, from: Float = 0) -> Bool { ((time - from) / every).rounded(.down) > ((was - from) / every).rounded(.down) }
        act = .init()
        switch s.kind {
        case .rug:
            act.scratch = time < s.long - 0.3
            if act.scratch, time > 0.35, beat(0.24) { events.append(.scratch) }
        case .pot:
            act.paw = time < 1.6 ? max(0, sin(time * 9.5)) : 0
            if pots[i].fall == nil, beat(0.66, from: 0.17) { pots[i].slide += 0.13; events.append(.push); if pots[i].slide > 0.3 { pots[i].fall = 0 } }
        case .nap:
            act.nap = true
            if beat(3) { events.append(.purr) }
        }
        if time > min(s.long, 6), prized.insert(i).inserted { events.append(.prize) }
        if time > s.long { stop() }
        return .zero
    }

    private mutating func drop(_ i: Int, _ dt: Float) {
        pots[i].shown += (pots[i].slide - pots[i].shown) * ease(16, dt)
        guard let t = pots[i].fall, !pots[i].broken else { return }
        pots[i].fall = t + dt
        if place(ofPot: i).height < -0.05 { pots[i].broken = true; events.append(.crash(spots[i].at)) }
    }
    /// Along the stand and up, before the size of the thing, and how far it has tipped over.
    func place(ofPot i: Int) -> (back: Float, height: Float, tip: Float) {
        guard let t = pots[i].fall else { return (-pots[i].shown, 0.34, 0) }
        return (-0.26 - t * 0.5, 0.34 - 4.9 / spots[i].size * t * t, -t * 5.5)
    }
}
