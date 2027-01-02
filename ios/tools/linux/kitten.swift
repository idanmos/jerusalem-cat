import Foundation
import simd

/// Rebuild a straight trail around the observed street corner with a stationary obstacle.
/// - Parameter place: The playable neighbourhood.
/// - Returns: Whether all followers clear the corner without a rescue or an idle fault.
private func groundCorner(_ place: Place) -> Bool {
    let start = V3(15.0054, -0.1488, 13.0288)
    let leader = Walker(place: place, on: [9.2599, -0.2886, 41.1687], yaw: 0)
    let line = [leader.position, V3(14.5, -0.1428, 19.2345), V3(14.5012, -0.1449, 16.5494)]
    var trail = Trail()
    trail.add(0.05, Walker(place: place, at: [14.5, 13], yaw: .pi))
    let beginning = trail
    for index in 1...90 {
        trail.add(0.05, Walker(place: place, at: [14.5, 13 + Float(index) * 0.25], yaw: .pi))
    }
    trail.add(0.05, leader)
    for hz in [20, 30, 60, 120] {
        for shift: Float in [-0.05, 0, 0.05] {
            for radius: Float in [0, 0.18, 0.24] {
                let obstacle = V3(14.7902 + shift, -0.1488, 12.9579)
                var kitten = Kitten(place: place, at: start)
                kitten.join(beginning)
                for _ in 0..<(6 * hz) {
                    kitten.follow(1 / Float(hz), trail, hero: leader, cats: line,
                                  bodies: radius == 0 ? [] : [(obstacle, radius)], until: trail.last)
                    if simd_length(kitten.walker.position - start) > 1 { break }
                }
                if kitten.fetched > 0 || simd_length(kitten.walker.position - start) <= 1 {
                    print("FAIL ground corner", hz, shift, radius, kitten.walker.position)
                    return false
                }
            }
        }
    }
    return true
}

/// Follow the leader down the park wall with a second cat guarding the other side.
/// - Parameter place: Loaded park collision geometry.
/// - Returns: Whether the kitten reaches the street without spending six seconds within one metre.
private func parkDescent(_ place: Place) -> Bool {
    let leader = V3(-5.369715, 0.627, -36.59573)
    let second = V3(-5.36, 0.58, -37.38)
    let roof = V3(-6.0, 6.319, -37.07)
    var hero = Walker(place: place, on: leader, yaw: 0)
    hero.shift(by: leader - hero.position)
    var passed = true
    for hz in [20, 30, 60, 120] {
        let dt = 1 / Float(hz)
        var trail = Trail()
        trail.add(dt, hero)
        var kitten = Kitten(place: place, at: roof)
        kitten.join(trail)
        var climbed = false
        var anchor = kitten.walker.position
        var still = 0
        for _ in 0..<(hz * 10) {
            kitten.follow(dt, trail, hero: hero, cats: [leader, second], bodies: [], until: trail.last)
            climbed = climbed || kitten.clings
            let position = kitten.walker.position
            if simd_length(position - anchor) > 1 {
                anchor = position
                still = 0
            } else {
                still += 1
            }
            if still > 6 * hz || (climbed && !kitten.clings && kitten.walker.state == .ground && position.y < 1) { break }
        }
        let at = kitten.walker.position
        if still > 6 * hz || !climbed || kitten.clings || kitten.walker.state != .ground || at.y >= 1 ||
            abs(at.y - place.walkingFloor([at.x, at.z], below: at.y + 0.1)) > 0.14 ||
            min(simd_length(at - leader), simd_length(at - second)) < 0.22 || kitten.fetched > 0 {
            print("FAIL park descent", hz, at)
            passed = false
        }
    }
    return passed
}

/// The whole trip: a call, the climb, the kitten found, and both of them home on the ground.
/// Only a stick and a jump move the cat, at four rates of pictures, slow and quick, with pauses, detours and falls.
/// It cannot prove how the trip feels, that a player finds the way, or that the kitten looks right in a real picture.
func kitten(_ place: Place, _ file: String) throws -> Bool {
    let data = try Data(contentsOf: URL(fileURLWithPath: file).deletingLastPathComponent().appendingPathComponent("Life.json"))
    place.ledges = CourtyardLedges()
    guard parkDescent(place), groundCorner(place) else { return false }
    // A resting follower was suspended above the cabinet corner on a newcomer trip.
    let corner = V3(-5.4221435, 2.1967988, -31.572441)
    var follower = Walker(place: place, on: [corner.x, 1.57, corner.z], yaw: 0)
    follower.shift(by: corner - follower.position)
    follower.releaseUnsupportedGround()
    guard follower.state == .air else { print("FAIL unsupported follower"); return false }
    for _ in 0..<40 { follower.move(0.05, wish: .zero, press: false, held: false) }
    guard follower.state == .ground, follower.position.y < corner.y - 0.14 else { print("FAIL follower descent", follower.position); return false }
    // A sideways correction can leave the paws below the park step after ordinary movement.
    let park = V3(0.560376, 0.44182748, -30.66727)
    for hz in [20, 30, 60, 120] {
        var kitten = Walker(place: place, on: park, yaw: 0)
        kitten.shift(by: park - kitten.position)
        let top = place.walkingFloor([park.x, park.z], below: park.y + Walker.step)
        guard top > park.y + 0.06 else { print("FAIL missing park step"); return false }
        for _ in 0..<(hz / 10) { kitten.settleFollowerStep(1 / Float(hz)) }
        guard abs(kitten.position.y - top) < 0.001 else { print("FAIL park support", hz, kitten.position, top); return false }
    }
    // Reproduce the cabinet contact seen during the pointed park visit.
    let cabinet = V3(-5.337752, 0.5349994, -31.657124)
    var beside = Walker(place: place, on: cabinet, yaw: 0)
    beside.shift(by: cabinet - beside.position)
    guard place.blocked(beside.position + [0, Place.tall, 0]) else { print("FAIL missing cabinet"); return false }
    beside.clearFollowerContact(0.05)
    guard !place.blocked(beside.position + [0, Place.tall, 0]),
          simd_length(beside.position - cabinet) <= 0.151 else { print("FAIL cabinet correction", beside.position); return false }
    let ways = Ways(place)
    // The first whole visit in the sweep uses seed 2010. Each run starts with a fresh crowd.
    if let count = ProcessInfo.processInfo.environment["GROUND_RUNS"].flatMap(Int.init), count > 0 {
        for run in 1...count {
            var trip = Trip(try Life(data, place: place), ways, hz: 20, pace: 1, down: .steps, seed: 2010, calls: true)
            trip.recordGround = true
            let ended = trip.play() && trip.everything() && trip.home(with: [0, 1, 2])
            print("Ground visit", run, "finished", ended, "closest metres", trip.closestGround,
                  "longest local idle", trip.groundIdle, trip.note)
            if !ended || !trip.faults.isEmpty { return false }
        }
        return true
    }
    // Repeat the same player inputs with fresh pedestrians and street cats on each visit.
    if let count = ProcessInfo.processInfo.environment["LANDING_RUNS"].flatMap(Int.init), count > 0 {
        for run in 1...count {
            var trip = Trip.newcomer(try Life(data, place: place), ways, 19)
            trip.firstVisit(minutes: 10, pointed: true)
            print("Landing run", run, trip.note, trip.landing)
            if !trip.faults.isEmpty { return false }
        }
        return true
    }
    if let how = ProcessInfo.processInfo.environment["MINUTES"] { // MINUTES=plain or pointed: the table of a first visit
        return try Trip.table({ try Life(data, place: place) }, ways, players: 24, minutes: 10, pointed: how == "pointed")
    }
    if let many = ProcessInfo.processInfo.environment["SPOTS"].flatMap(Int.init) { return stranded(try Life(data, place: place), place, many) } // SPOTS=300: a wide search over the roofs
    var faults: [String: Int] = [:], runs = 0, homes = 0, times: [Float] = [], waits: [Float] = []
    let seeds = ProcessInfo.processInfo.environment["SEEDS"].flatMap(Int.init) ?? 1 // SEEDS=20: a wide search
    for hz in [20, 30, 60, 120] { for pace in [Float(0.45), 0.75, 1] { for down in Trip.Down.allCases { for seed in 0..<seeds {
        var trip = Trip(try Life(data, place: place), ways, hz: hz, pace: pace, down: down, seed: UInt64(hz * 1000 + Int(pace * 100) * 10 + seed), calls: (runs + seed) % 3 != 2)
        let ended = trip.play()
        runs += 1; if ended { homes += 1; times.append(trip.time) }
        waits.append(trip.longest)
        for (fault, n) in trip.faults { faults[fault, default: 0] += n }
        if !ended || !trip.faults.isEmpty { print("  \(hz) Hz, stick \(pace), \(down), seed \(seed): \(ended ? "home" : "NOT HOME, \(trip.where_)") \(trip.faults.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")) \(trip.note)") }
    } } } }
    // the other two, each for itself: up to the northern roof or along the lanes, and home with it by a jump or with the cape
    var brought = 0, brings = 0
    for hz in [20, 30, 60, 120] { for pace in [Float(0.6), 1] { for down in [Trip.Down.jump, .glide] { for seed in 0..<seeds { for i in try Life(data, place: place).kittens.indices where i != (try Life(data, place: place).rooftopKitten) {
        var trip = Trip(try Life(data, place: place), ways, hz: hz, pace: pace, down: down, seed: UInt64(hz * 10 + Int(pace * 10) + seed * 7 + i), calls: false)
        let ended = trip.bring(i)
        brings += 1; if ended { brought += 1 }
        for (fault, n) in trip.faults { faults[fault, default: 0] += n }
        if !ended || !trip.faults.isEmpty { print("  kitten \(i) alone, \(hz) Hz, stick \(pace), \(down), seed \(seed): \(ended ? "home" : "NOT HOME, cat \(trip.hero.position), it \(trip.life.kittens[i].walker.position)") \(trip.faults.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")) \(trip.note)") }
    } } } } }
    // and a whole visit, led by nothing but the wish: every kitten, the golden pomegranate, every secret, down to the last pomegranate, and home with all three
    var whole = 0, wholes = 0, long: [Float] = []
    for (i, hz) in [20, 30, 60, 120].enumerated() { for seed in 0..<seeds {
        let pace: Float = (i + seed) % 2 == 0 ? 1 : 0.7
        var trip = Trip(try Life(data, place: place), ways, hz: hz, pace: pace, down: i < 2 ? .steps : .glide, seed: UInt64(hz * 100 + Int(pace * 10) + seed), calls: i % 2 == 0)
        let ended = trip.play() && trip.everything() && trip.home(with: [0, 1, 2])
        wholes += 1; if ended { whole += 1; long.append(trip.time) }
        for (fault, n) in trip.faults { faults[fault, default: 0] += n }
        if !ended || !trip.faults.isEmpty { print("  whole visit, \(hz) Hz, stick \(pace), seed \(seed): \(ended ? "done" : "NOT DONE, wish \(trip.wishes.last.map { "\($0)" } ?? "none") \(trip.where_)") \(trip.faults.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")) \(trip.note)") }
    } }
    // from the courtyard over a lower roof, its low wall and the next house's wall up to the golden pomegranate
    for (i, hz) in [20, 30, 60, 120].enumerated() {
        var trip = Trip(try Life(data, place: place), ways, hz: hz, pace: 1, down: .steps, seed: UInt64(hz), calls: true)
        let ended = trip.play() && trip.overRoofs()
        wholes += 1; if ended { whole += 1 }
        for (fault, n) in trip.faults { faults[fault, default: 0] += n }
        if !ended || !trip.faults.isEmpty { print("  over the roofs \(i), \(hz) Hz: \(ended ? "done" : "NOT DONE, \(trip.where_)") \(trip.faults.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")) \(trip.note)") }
    }
    // and newcomers who go where they like for ten minutes, led by what they see and by the arrow: over other roofs, onto tanks and under panels, and the kittens after them
    for seed in 0..<seeds { for i in [11, 15, 18, 19] {
        var trip = Trip.newcomer(try Life(data, place: place), ways, seed * 24 + i)
        trip.firstVisit(minutes: 10, pointed: true)
        for (fault, n) in trip.faults { faults[fault, default: 0] += n }
        if !trip.faults.isEmpty { print("  newcomer \(seed * 24 + i): \(trip.faults.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")) \(trip.note)") }
    } }
    print("\(4 * seeds) newcomers for ten minutes each")
    let down = stranded(try Life(data, place: place), place, 200)
    print("\(brought) of \(brings) times one of the other two came home with him alone")
    print("\(whole) of \(wholes) whole visits found all and brought all three home, \(long.min() ?? 0) to \(long.max() ?? 0) s")
    waits.sort()
    print("\(homes) of \(runs) trips came home, \(times.min() ?? 0) to \(times.max() ?? 0) s | the cat waited for the kitten \(waits[waits.count / 2]) s in the middle, \(waits.last!) at most | faults \(faults.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))")
    let laid = trail(try Life(data, place: place), place, ways), corners = try corners({ try Life(data, place: place) }, place)
    return homes == runs && brought == brings && whole == wholes && faults.isEmpty && laid && corners && down
}

/// A kitten set down alone on a roof, a rim, a tank, a garden wall or a flower box finds its own way to him, in the street and on two other roofs.
/// The spots are drawn by dice over the whole place. It cannot say how that looks, nor that a real kitten would go that way.
private func stranded(_ life: Life, _ place: Place, _ many: Int) -> Bool {
    var dice: UInt64 = 77, came = 0, longest: Float = 0, lost = [String]()
    func roll() -> Float { dice = dice &* 6364136223846793005 &+ 1442695040888963407; return Float((dice >> 33) & 0xffffff) / Float(0xffffff) }
    let stands = [life.start, life.golden.at - [0, 0.1, 0], life.kittens[0].walker.position]
    // where kittens once stood for ever: the rim of a roof below another roof, and the flower box of a window
    var spots: [(V3, V3)] = [([-16.27, 8.38, -1.06], stands[1]), ([-16.27, 8.38, -1.06], stands[0]), ([-25.35, 1.59, -9.12], stands[1]), ([-25.35, 1.59, -9.12], stands[0])]
    while spots.count < many {
        let p = V2(roll() * 84 - 42, roll() * 84 - 42), y = place.walkingFloor(p, below: 14)
        if place.edge(p).room > 12, y > place.ground(p) + 1, place.carries(p, at: y), place.room([p.x, y, p.y]) { spots.append(([p.x, y, p.y], stands[spots.count % 3])) }
    }
    for (spot, stand) in spots {
        let dt: Float = 1 / 30
        var hero = Walker(place: place, on: stand, yaw: 0), trail = Trail(), kitten = Kitten(place: place, at: spot), t: Float = 0, high = spot.y, fell: Float = 0
        trail.add(dt, hero); kitten.join(trail)
        func here() -> Bool { kitten.walker.state == .ground && !kitten.clings && simd_length(kitten.walker.position - hero.position) < 3.2 }
        while t < 100, !here() {
            hero.move(dt, wish: .zero, press: false, held: false); trail.add(dt, hero)
            kitten.follow(dt, trail, hero: hero, cats: [hero.position], bodies: [], until: trail.last); t += dt
            let y = kitten.walker.position.y
            if kitten.clings || kitten.walker.state == .climb { high = y } else if kitten.walker.state == .ground { fell = max(fell, high - y); high = y } else { high = max(high, y) }
        }
        if here(), fell < 2.6 { came += 1; longest = max(longest, t) } else { lost.append("  from \(spot) to \(stand): \(here() ? "fell \(fell) m" : "still at \(kitten.walker.position)")") }
    }
    lost.forEach { print($0) }
    print("\(came) of \(spots.count) kittens set down alone on roofs, rims, tanks and garden walls came to him, after \(longest) s at most")
    return lost.isEmpty
}

/// Every pomegranate lies level on something that is really there, clear of everything else, and is reached on foot. On the ground each one comes into
/// the picture of a cat that runs to the one before it, and so does the kitten in the lane; up a wall the voice leads. It cannot say that a person notices them.
func trail(_ life: Life, _ place: Place, _ ways: Ways) -> Bool {
    let poms = life.poms.map(\.at)
    var wrong = poms.count == Album.pomegranates ? [String]() : ["\(poms.count) of them"]
    for (i, p) in poms.enumerated() {
        let round = [V2(p.x, p.z)] + (0..<8).map { V2(p.x + sin(Float($0) * .pi / 4) * 0.06, p.z + cos(Float($0) * .pi / 4) * 0.06) }
        if round.contains(where: { abs(place.walkingFloor($0, below: p.y + 0.3) - p.y) > 0.02 }) { wrong.append("\(i) does not lie level") }
        if place.depth(p + [0, 0.06, 0]) > 0 { wrong.append("\(i) is inside something") }
    }
    // the cat comes from `a` to `b`: does it see `c` before it gets there, or just after
    func shows(_ a: V3, _ b: V3, _ c: V3, _ name: String) {
        guard max(abs(b.y - a.y), abs(c.y - b.y)) < 0.6, max(simd_length(b - a), simd_length(c - b)) < 13 else { return }
        var way = ways.route(from: [a.x, a.z], to: [b.x, b.z]), t: Float = 0, over: Float = 0
        let first = way.first(where: { simd_length($0 - V2(a.x, a.z)) > 0.6 }) ?? [b.x, b.z]
        var cat = Walker(place: place, on: a, yaw: atan2(a.x - first.x, a.z - first.y)), eyes = Eyes(camera: FollowCamera(behind: cat), pointed: false, known: [])
        while over < 0.6 {
            let here = V2(cat.position.x, cat.position.z), goal = way.first ?? [b.x, b.z], d = goal - here, l = simd_length(d), far = simd_length(V2(b.x, b.z) - here)
            if way.count > 1, l < 0.4 { way.removeFirst(); continue }
            if far < 0.3 || over > 0 { over += 1 / 30 }
            cat.move(1 / 30, wish: over > 0 ? .zero : d / max(l, 0.01), press: false, held: false); eyes.camera.update(1 / 30, cat); t += 1 / 30
            if far < 3, eyes.sees(c, 14, place) { return }
            if t > 12 { wrong.append("\(name): \(b) is not reached on foot"); return }
        }
        wrong.append("\(name) is not seen on the way")
    }
    let lane = life.kittens.map(\.walker.position).first { k in k.y < 2 && poms.contains { simd_length($0 - k) < 8 } }
    let last = lane.flatMap { k in poms.indices.min { simd_length(poms[$0] - k) < simd_length(poms[$1] - k) } }   // from there to the kitten and back
    for i in 1..<poms.count - 1 {
        if i == last, let lane { shows(poms[i - 1], poms[i], lane, "the kitten after \(i)"); shows(lane, poms[i], poms[i + 1], "\(i + 1) after the kitten") }
        else { shows(poms[i - 1], poms[i], poms[i + 1], "\(i + 1)") }
    }
    print("\(poms.count) pomegranates \(wrong.isEmpty ? "lie well, and each shows the next" : "| " + wrong.joined(separator: ", "))")
    return wrong.isEmpty
}

/// Wherever a cat stands beside a rug, the pot or the cushion, one press of the button uses it.
private func corners(_ start: () throws -> Life, _ place: Place) rethrows -> Bool {
    var tried = 0, used = 0
    for i in try start().antics.spots.indices { for k in 0..<8 {
        var life = try start()
        let front = life.antics.spots[i].front, at = front + V2(sin(Float(k) * .pi / 4), cos(Float(k) * .pi / 4)) * 1.3
        guard place.open(at, wide: 0.2), place.open(from: at, to: front, wide: 0.14) else { continue }
        var hero = Walker(place: place, at: at, yaw: Float(k)); tried += 1
        _ = life.press(hero)
        for _ in 0..<270 { life.update(1 / 30, hero: &hero, wish: .zero, press: false, held: false) }
        if life.antics.used >> i & 1 == 1 { used += 1 } else { print("  \(life.antics.spots[i].kind) \(i) is not used from \(at)") }
    } }
    print("\(used) of \(tried) times one press used the corner beside the cat")
    return used == tried
}

/// One player on one trip.
struct Trip {
    enum Down: CaseIterable { case steps, jump, glide, slip, away }   // step by step, a leap from the roof, the same with the cape, off the side of a step, and with the cape off any side of the roof
    var life: Life, hero: Walker, time: Float = 0, faults: [String: Int] = [:], note = ""
    let dt: Float, pace: Float, down: Down, calls: Bool
    private var dice: UInt64, still: Float = 0, inside: [Float] = [0, 0, 0], alone: [Float] = [0, 0, 0], last: [V3], rooftop = V3.zero, fetched = [0, 0, 0], heights: [Float] = [0, 0, 0], floats: [Float] = [0, 0, 0], airs: [Float] = [0, 0, 0], sinks: [Float] = [0, 0, 0], idle: [Float] = [0, 0, 0], spot = [V3](repeating: .zero, count: 3)
    /// Closest approach to the reported park delay during the ten-second window around it.
    private(set) var landing = ""
    private var nearest: Float = .infinity

    /// Sample eight seconds of the approach only in the focused whole-visit scenario.
    fileprivate var recordGround = false
    private var history = [[String]](repeating: [], count: 3)
    private var sampleFrame = 0
    private(set) var closestGround: Float = .infinity
    private(set) var groundIdle: Float = 0

    /// Capture the contact geometry without applying the wall correction to the live walker.
    /// - Parameter index: Follower in the current visit.
    /// - Returns: Positions in world metres and contact state for one simulation frame.
    private func contact(_ index: Int) -> String {
        let kitten = life.kittens[index], walker = kitten.walker, at = walker.position
        var corrected = at
        let wall = walker.place.push(&corrected, radius: 0.2, step: 0) != nil
        let floor = walker.place.walkingFloor([at.x, at.z], below: at.y + 0.1)
        let bodies = life.people.filter(\.isOut).map(\.position) + life.cats.map(\.walker.position)
        let nearby = bodies.filter { simd_length($0 - at) < 3 }
        return "t=\(time) trail=\(kitten.at) leads=\(kitten.leads) yaw=\(walker.yaw) kitten=\(index) \(walker.state) clings=\(kitten.clings) idle=\(idle[index]) alone=\(alone[index]) floor=\(floor) wall=\(wall) push=\(corrected - at) hero=\(hero.position) kittens=\(life.kittens.map(\.walker.position)) nearby=\(nearby)"
    }

    private(set) var longest: Float = 0          // that he waited for the kitten
    private(set) var wishes: [Wish] = []         // one after the other
    private var since: [(time: Float, finds: Int)] = [] // when each began, and what had been found until then
    private let ledges = CourtyardLedges(), ways: Ways
    var eyes: Eyes?                              // only a newcomer looks around

    init(_ life: Life, _ ways: Ways, hz: Int, pace: Float, down: Down, seed: UInt64, calls: Bool) {
        self.ways = ways
        (self.life, dt, self.pace, self.down, self.calls, dice) = (life, 1 / Float(hz), pace, down, calls, seed &* 7919 &+ 13)
        hero = Walker(place: life.kittens[0].walker.place, on: life.start, yaw: 0); last = life.kittens.map(\.walker.position)
        rooftop = last[life.rooftopKitten!]
    }
    fileprivate mutating func roll() -> Float { dice = dice &* 6364136223846793005 &+ 1442695040888963407; return Float((dice >> 33) & 0xffffff) / Float(0xffffff) }
    var where_: String { "cat \(hero.position) \(hero.state), kitten \(kitten.walker.position) \(kitten.walker.state) \(life.courtyard.phase)" }
    private var kitten: Kitten { life.kittens[life.rooftopKitten!] }
    fileprivate var here: V2 { [hero.position.x, hero.position.z] }
    fileprivate var step: Int? { let q = CourtyardLedges.local(here); return ledges.tops.firstIndex { $0.kind != .roof && $0.covers(q) && abs($0.height - hero.position.y) < 0.12 } }
    fileprivate var onRoof: Bool { hero.state == .ground && step == nil && ledges.leadsDown(from: hero.position) }

    /// One picture, with what the thumbs ask, and every rule the kitten must keep.
    mutating func frame(_ stick: V2, jump: Bool = false, held: Bool = false) {
        if recordGround {
            if sampleFrame % 10 == 0 {
                for i in life.kittens.indices where life.kittens[i].found {
                    if history[i].count == 16 { history[i].removeFirst() }
                    history[i].append(contact(i))
                }
            }
            sampleFrame += 1
        }
        life.update(dt, hero: &hero, wish: stick, press: jump, held: held)
        life.tickCourtyard(dt)
        time += dt
        notice()
        still = hero.speed < 0.1 && hero.state == .ground ? still + dt : 0
        for (i, k) in life.kittens.enumerated() {
            let c = k.walker, p = V2(c.position.x, c.position.z), was = last[i]; last[i] = c.position
            func fault(_ name: String) { faults[name, default: 0] += 1; if note.isEmpty { note = "| first: \(name) at \(time) s, \(c.position), cat \(hero.position)" } }
            guard c.position.x.isFinite, c.position.y.isFinite, c.position.z.isFinite else { fault("not a number"); continue }
            guard k.found else { continue }
            if min(c.place.depth(c.position + [0, 0.12, 0]), c.place.depth(c.position + [0, Walker.step + 0.02, 0])) > 0.05 { fault("in a wall") } // what is lower than a stair every cat steps over
            let went = c.position - was, flat = simd_length(V2(went.x, went.z))
            if k.clings {
                var near = c.position
                if went.y < 0, flat < 0.001, c.place.push(&near, radius: 0.2, step: 0) == nil { fault("clings to nothing") }
            } else if c.state == .ground {
                func holds(_ q: V2) -> Bool { c.position.y - c.place.walkingFloor(q, below: c.position.y + 0.1) < 0.15 } // up to 14 cm any cat steps down gently
                let way = V2(-sin(c.yaw), -cos(c.yaw)), across = [way, -way].allSatisfy { end in [Float(0.12), 0.2].contains { holds(p + end * $0) } } // over a gap or the corner of a low wall it stands on its front and its hind paws
                airs[i] = holds(p) || across ? 0 : airs[i] + dt
                if airs[i] > 0.11 { fault("walks on air") } // a moment over the edge before it falls is every cat's
                sinks[i] = c.place.walkingFloor(p, below: c.position.y + 0.3) - c.position.y > 0.06 ? sinks[i] + dt : 0
                if sinks[i] > 0.11 { fault("sunk") } // a stair takes a moment, paw after paw
            } else if c.gliding { // the hero's flag: the kitten falls there at its own speed
                floats[i] += went.y > -3 * dt ? dt : 0; if floats[i] > 0.25 { fault("glides without a cape") }
            } else { floats[i] = 0 }
            if c.state == .air || k.clings { heights[i] = k.clings ? c.position.y : max(heights[i], c.position.y) } else { if heights[i] - c.position.y > 2.6 { fault("fell far") }; heights[i] = c.position.y }
            if flat > 8 * dt + 0.1 || abs(went.y) > 17 * dt + 0.06 { fault("thrown") } // the edge of a slab nudges whoever drops along it by up to 9 cm
            if k.fetched > fetched[i] { fetched[i] = k.fetched; fault("lost") }
            let apart = simd_length(V2(hero.position.x, hero.position.z) - p)
            inside[i] = apart < 0.22 && abs(hero.position.y - c.position.y) < 0.25 ? inside[i] + dt : 0
            if inside[i] > 0.35 { fault("inside the cat") }
            // he stands and waits: it stands somewhere else, or is under way for longer than any way round takes
            if still == 0 || simd_length(c.position - hero.position) < 3.2 && c.state == .ground && !k.clings { alone[i] = 0 } else { alone[i] += dt; longest = max(longest, alone[i]) }
            if simd_length(c.position - spot[i]) > 1 || alone[i] == 0 { idle[i] = 0; spot[i] = c.position } else { idle[i] += dt }
            if recordGround {
                let distance = simd_length(c.position - V3(15.0054, -0.1488, 13.0288))
                closestGround = min(closestGround, distance)
                if distance < 1 { groundIdle = max(groundIdle, idle[i]) }
            }
            if eyes != nil, abs(time - 503.10) <= 5 {
                let distance = simd_length(c.position - V3(-5.40, 1.36, -37.05))
                if distance < nearest {
                    nearest = distance
                    landing = contact(i)
                }
            }
            if idle[i] > 6 || alone[i] > 45 {
                let first = faults["left behind"] == nil
                fault("left behind")
                if first {
                    if recordGround { note += "\n" + history[i].joined(separator: "\n") + "\n" }
                    note += " | " + contact(i)
                }
                alone[i] = -60
                idle[i] = -60
            }
        }
        // the wish is steady: it goes on in its order, and to another of the same kind only when one was found or is much nearer
        let wish = life.wish(from: hero.position), rank: [Wish.Kind: Int] = [.kitten: 0, .home: 1, .golden: 3, .corner: 4]
        if let wish, wish.kind != wishes.last?.kind || simd_length(wish.at - wishes.last!.at) > 1 {
            func order(_ w: Wish) -> Int { w.kind == .kitten && simd_length(w.at - rooftop) > 1 ? 2 : rank[w.kind]! }
            if let last = wishes.last, order(wish) < order(last) { faults["the wish went back", default: 0] += 1 }
            let finds = life.taken + life.found + life.antics.used.nonzeroBitCount + (life.golden.taken ? 1 : 0)
            if let i = wishes.lastIndex(where: { $0.kind == wish.kind && simd_length($0.at - wish.at) < 1 }), i + 1 < wishes.count, time - since[i + 1].time < 5, finds == since[i + 1].finds { faults["the wish flickers", default: 0] += 1; if note.isEmpty { note = "| back at \(time) s to \(wish) after \(wishes.suffix(2))" } }
            wishes.append(wish); since.append((time, finds))
        }
    }

    /// Waits as a person does, now and then, and looks around.
    private mutating func pause(_ most: Float) { let long = roll() * most * (1.6 - pace); var t: Float = 0; while t < long { frame(.zero); t += dt } }

    /// Walks a way worked out over the open ground, a little crooked.
    private mutating func walk(to goal: V2, near: Float = 0.35, for most: Float = 60) -> Bool {
        var way = ways.route(from: here, to: goal), t: Float = 0, sway: Float = 0, slow: Float = 0, aside: Float = 0, side: Float = 1
        while t < most {
            t += dt; sway += (roll() - 0.5) * dt * 6; sway *= 1 - dt
            guard let next = way.first ?? Optional(goal) else { return false }
            let d = next - here, l = simd_length(d)
            if simd_length(goal - here) < near || eyes?.stop == true { return true } // something new came into view
            if l < 0.4, !way.isEmpty { way.removeFirst(); continue }
            let a = atan2(d.x, d.y) + sway * 0.4 + (aside > 0 ? side : 0), was = here
            let over = way.count < 2 && simd_length(goal - here) > 2 // out of a closed court one goes over the wall, as any cat does
            frame(V2(sin(a), cos(a)) * pace, jump: over ? Int(t / 0.7) != Int((t - dt) / 0.7) : slow > 1.5 && Int(slow / dt) % max(1, Int(0.7 / dt)) == 0)
            if over, Int(t) != Int(t - dt) { way = ways.route(from: here, to: goal) }
            slow = simd_length(here - was) < 0.25 * dt ? slow + dt : max(0, slow - dt); aside -= dt
            if slow > 0.5, aside < -0.5, !over { aside = 0.5 + roll(); side = (roll() < 0.5 ? 1 : -1) * (1.2 + roll() * 1.6) } // around what stands in the way
            if slow > 3 { way = ways.route(from: here, to: goal); slow = 0 }
        }
        return simd_length(goal - here) < near
    }

    /// From one step to the next: the stick at it, or no stick at all, and a tap.
    private mutating func hop(to top: CourtyardLedges.Top) -> Bool {
        let c = CourtyardLedges.center(top), aim = V2(c.x, c.z)
        for tries in 0..<4 {
            let d = simd_normalize(aim - here), still = step != nil && tries == 0 && roll() < 0.4
            for i in 0..<max(1, Int(0.12 / dt)) { frame(still ? .zero : d * max(0.4, pace), jump: i == 0, held: true) }
            var t: Float = 0
            while hero.state != .ground, t < 2 { frame(still ? .zero : d * max(0.4, pace)); t += dt }
            frame(.zero)
            if hero.state == .ground, abs(hero.position.y - top.height) < 0.12, simd_length(aim - here) < 0.75 { return true }
            for _ in 0..<Int(0.4 / dt) { frame(.zero) }
            if step == nil, !onRoof { return false }
        }
        return false
    }

    private mutating func climb() -> Bool {
        for _ in 0..<6 {
            if step == nil, !onRoof {
                let b = CourtyardLedges.center(ledges.tops[0]) + V3(CourtyardLedges.out.x, 0, CourtyardLedges.out.y) * 0.85
                guard walk(to: [b.x, b.z], near: 0.25) else { continue }
                pause(1)
                guard hop(to: ledges.tops[0]) else { continue }
            }
            while let i = step { pause(1.2); if !hop(to: ledges.tops[i + 1]) { break } }
            if onRoof { return true }
        }
        return onRoof
    }

    mutating func play() -> Bool {
        if calls { pause(2); _ = life.press(hero); pause(2) }
        guard climb() else { note += " never got up"; return false }
        let k = kitten.walker.position
        var t: Float = 0
        while !kitten.found, t < 20 { let d = V2(k.x, k.z) - here; frame(d / max(0.01, simd_length(d)) * pace); t += dt }
        guard kitten.found else { note += " never met the kitten"; return false }
        pause(6)                                                 // a moment together, still on the roof
        if roll() < 0.5 { _ = walkRoof(to: [11 + roll() * 6, -3 - roll() * 8]); pause(3) }
        guard comeDown() else { note += " never got down"; return false }
        pause(5)
        if roll() < 0.4 { _ = walk(to: V2(-1 + roll() * 4, -10 - roll() * 8)); pause(4) }
        guard walk(to: [life.start.x, life.start.z], near: 1.2) else { note += " never got back"; return false }
        t = 0
        while life.courtyard.phase != .home, t < 6 { frame(.zero); t += dt }
        for _ in 0..<Int(5 / dt) { frame(.zero) }
        return life.courtyard.phase == .home
    }

    /// Goes wherever the wish points, up walls and off roofs, and uses what is there, until there is none.
    mutating func everything() -> Bool {
        while wishes.count < 120 {
            guard let wish = life.wish(from: hero.position) else { return life.kittens.allSatisfy(\.found) && life.golden.taken && life.antics.used == 1 << life.antics.spots.count - 1 && life.taken == life.poms.count }
            pause(2); if roll() < 0.5 { _ = life.press(hero) }
            let goal = V2(wish.at.x, wish.at.z), steps = ledges.leadsDown(from: wish.at), high = wish.at.y - hero.place.ground(goal) > 2 && !steps
            if steps, wish.at.y > hero.position.y + 0.5 { guard climb() else { note += " never got up again"; return false } }
            if high {
                // the street below it that is nearest, then up the wall as a cat does
                guard walk(to: street(at: goal), near: 0.4, for: 120) else { note += " never got below"; return false }
                var t: Float = 0
                while t < 25, hero.position.y < wish.at.y - 0.6 || hero.state != .ground { let d = goal - here; frame(d / max(0.01, simd_length(d)), jump: Int(t / dt) % max(1, Int(0.6 / dt)) == 0, held: false); t += dt }
            }
            var t: Float = 0
            while life.wish(from: hero.position) == wish, t < 90 {
                if high || onRoof || step != nil { let d = goal - here; frame(simd_length(d) > 0.15 ? d / simd_length(d) * pace : .zero); t += dt }
                else if !walk(to: goal, near: 0.5, for: 90) { note += " never got there"; return false }
                else if let i = life.antics.near(hero), life.antics.used >> i & 1 == 0, !life.antics.busy { _ = life.press(hero); for _ in 0..<Int(6.5 / dt) { frame(.zero) }; t += 6.5 }
                else { frame(.zero); t += dt }
            }
            guard life.wish(from: hero.position) != wish else { note += " nothing there"; return false }
            pause(4)
            if onRoof || step != nil { _ = comeDown(); pause(4) } else if high { off(cape: true); pause(6) }
        }
        return false
    }

    private func street(at p: V2) -> V2 { hero.place.streets.filter { hero.place.open($0, wide: 0.3) }.min { simd_length($0 - p) < simd_length($1 - p) }! }

    /// Off a roof into the nearest street.
    private mutating func off(cape: Bool) {
        let out = street(at: here)
        var t: Float = 0
        while t < 20, hero.position.y > hero.place.ground(here) + 1 || hero.state != .ground { let d = out - here; frame(simd_length(d) > 0.3 ? d / simd_length(d) * max(0.6, pace) : .zero, jump: hero.state == .ground && Int(t / dt) % max(1, Int(0.7 / dt)) == Int(0.4 / dt), held: cape); t += dt }
        for _ in 0..<Int(0.5 / dt) { frame(.zero) }
    }

    /// Straight at something high, up whatever stands between. `stop`: he stays where he came over the edge.
    private mutating func up(to p: V3, stop: Bool) -> Bool {
        let goal = V2(p.x, p.z)
        var t: Float = 0
        while t < 40, stop ? hero.position.y < p.y - 0.1 || hero.state != .ground : simd_length(goal - here) > 0.4 || hero.position.y < p.y - 0.5 { let d = goal - here; frame(d / max(0.01, simd_length(d)), jump: Int(t / dt) % max(1, Int(0.6 / dt)) == 0); t += dt }
        if t >= 40 { note += " never got up to \(p)" }
        return t < 40
    }

    /// He stands, and these kittens come to him.
    private mutating func gather(_ them: [Int], _ name: String, home: Bool = false) -> Bool {
        var t: Float = 0
        while t < 20 {
            if them.allSatisfy({ let c = life.kittens[$0], p = c.walker.position; return c.found && simd_length(p - hero.position) < 2.7 && c.walker.state == .ground && !c.clings && (!home || Courtyard.inside(p, life.start)) }) { return true }
            frame(.zero); t += dt
        }
        note += " \(name): \(them.map { life.kittens[$0].walker.position }) did not come to \(hero.position)"
        return false
    }

    /// Back to the courtyard, and each of these comes along.
    mutating func home(with them: [Int]) -> Bool {
        guard walk(to: [life.start.x, life.start.z], near: 0.5, for: 150) else { note += " never got back"; return false } // the last of three stands 1.7 m behind him
        return gather(them, "at home", home: true)
    }

    /// One of the other two, before any other was found: up to it or along the lanes, and home with it.
    mutating func bring(_ i: Int) -> Bool {
        let at = life.kittens[i].walker.position, goal = V2(at.x, at.z), high = at.y > hero.place.ground(goal) + 2
        pause(2)
        guard walk(to: high ? street(at: goal) : goal, near: 0.5, for: 150) else { note += " never got there"; return false }
        if high { guard up(to: at, stop: false) else { return false } }
        var t: Float = 0
        while !life.kittens[i].found, t < 5 { let d = goal - here; frame(simd_length(d) > 0.3 ? d / simd_length(d) * pace : .zero); t += dt }
        guard life.kittens[i].found else { note += " never met it"; return false }
        pause(5)
        if high { off(cape: down == .glide); pause(5) }
        return home(with: [i])
    }

    /// Up the wall to the northern kitten, where he stops at the very edge, and then from the courtyard straight at the golden pomegranate, up whatever stands between.
    mutating func overRoofs() -> Bool {
        let north = life.kittens[0].walker.position, with = life.rooftopKitten!
        guard walk(to: [-4.2, north.z + 1.5]), up(to: north, stop: true), gather([with], "at the edge"), up(to: north, stop: false), gather([with], "on the roof") else { return false }
        off(cape: true)
        return walk(to: [life.start.x, life.start.z], near: 1) && up(to: life.golden.at, stop: false) && gather([with], "on the golden roof") && life.golden.taken
    }

    private mutating func walkRoof(to goal: V2) -> Bool {
        var t: Float = 0, slow: Float = 0, aside: Float = 0, side: Float = 1.4
        while simd_length(goal - here) > 0.4, t < 16, hero.position.y > 7.5 {
            let d = goal - here, a = atan2(d.x, d.y) + (aside > 0 ? side : 0), was = here
            frame(V2(sin(a), cos(a)) * pace); t += dt; aside -= dt
            slow = simd_length(here - was) < 0.25 * dt ? slow + dt : 0
            if slow > 0.4 { aside = 0.8; slow = 0; if roll() < 0.3 { side = -side } }
        }
        return simd_length(goal - here) <= 0.4
    }

    private mutating func comeDown() -> Bool {
        let roof = ledges.tops[8], inner = CourtyardLedges.center(roof)
        let out = CourtyardLedges.out
        switch down {
        case .steps, .slip:
            for _ in 0..<4 {
                if step == nil, hero.position.y > 7.5 { guard walkRoof(to: [inner.x, inner.z]) else { return false }; pause(1); if !hop(to: ledges.tops[7]) { continue } }
                let leave = down == .slip ? 2 + Int(roll() * 4) : 0
                while let i = step, i > leave { pause(1.2); if !hop(to: ledges.tops[i - 1]) { break } }
                if let i = step, i <= max(leave, 0) { for _ in 0..<Int(1.2 / dt) { frame(out * max(0.5, pace)) } }
                if hero.position.y < 0.5 { break }
            }
        case .away:
            _ = walkRoof(to: [9 + roll() * 9, -18 + roll() * 20])
            let a = roll() * 2 * .pi, way = V2(sin(a), cos(a))
            var t: Float = 0
            while t < 14, hero.position.y > hero.place.ground(here) + 1 || hero.state != .ground { frame(way, jump: hero.state == .ground && Int(t / dt) % max(1, Int(0.7 / dt)) == Int(0.4 / dt), held: true); t += dt }
            if hero.position.y > hero.place.ground(here) + 1 { off(cape: true) } // and from a ledge on into the street
            for _ in 0..<Int((4 + roll() * 14) / dt) { frame(.zero) }   // and he stands where he came down
        case .jump, .glide:
            let from = CourtyardLedges.point(4 + roll() * 12, -2.5, 0)
            guard walkRoof(to: [from.x, from.z]) else { return false }
            pause(2)
            for i in 0..<Int(0.7 / dt) { frame(out, jump: i == Int(0.38 / dt), held: down == .glide) }
        }
        var t: Float = 0
        while hero.state != .ground, t < 12 { frame(out * 0.6, held: down == .glide); t += dt }
        for _ in 0..<Int(0.5 / dt) { frame(.zero) }
        return hero.state == .ground && hero.position.y < 1.7 // in the street, or on a garden wall
    }
}

// MARK: the newcomer

/// What somebody sees and hears who plays for the first time. The real camera decides what is in the picture.
struct Eyes {
    var camera: FollowCamera, pointed: Bool           // does the screen point at the wish
    var seen: [Int: Float] = [:], known: [Int], news: [(at: Float, what: String)] = [], taken = 0, been: [SIMD2<Int32>: Int] = [:], cell = SIMD2<Int32>(.min, 0), secrets = Set<String>()
    var heard: (at: V3, until: Float)?, lead: (at: V3, until: Float)?, climbs = false, stop = false, clock: Float = 0, toy: Float = 0
    var asked = false, last: Float = 0            // a meow that waits for the arrow, and when something was found last

    /// Is it in the picture, large enough, and with no house before it?
    func sees(_ p: V3, _ far: Float, _ place: Place) -> Bool {
        let d = p - camera.position, l = simd_length(d), ahead = simd_normalize(camera.target - camera.position)
        let right = simd_normalize(simd_cross(ahead, V3(0, 1, 0))), deep = simd_dot(d, ahead)
        guard l < far, deep > 0.1, abs(simd_dot(d, right)) < deep * 0.96, abs(simd_dot(d, simd_cross(right, ahead))) < deep * 0.445 else { return false } // a phone on its side
        return !stride(from: Float(0.4), to: l - 0.3, by: 0.35).contains { place.blocked(camera.position + d / l * $0) }
    }
}

extension Trip {
    /// Ten minutes of a newcomer: reads the first words, meows, follows what the screen, the eyes and the ears offer, and else strolls on.
    /// A rough model, good only to compare one layout of the place with another. It cannot say what a person finds, feels or enjoys.
    mutating func firstVisit(minutes: Float, pointed: Bool) {
        eyes = Eyes(camera: FollowCamera(behind: hero), pointed: pointed, known: life.people.map(\.met))
        pause(6); meow(); pause(2)
        while time < minutes * 60 {
            eyes!.stop = false; frame(.zero)
            if let i = life.antics.near(hero), life.antics.used >> i & 1 == 0, roll() < 0.7, life.press(hero) { // the button shows what it is good for
                for _ in 0..<Int(6.5 / dt) { frame(.zero) }
                frame([0, 1]); continue
            }
            func steps(_ i: Int) -> Bool { let p = life.poms[i].at; return p.y > 0.3 && p.y < 7.7 && ledges.leadsDown(from: p) && p.y - hero.position.y > -0.5 && p.y - hero.position.y < 1.7 } // on the next step of the wall
            if let i = eyes!.seen.filter({ time - $0.value < 25 && !life.poms[$0.key].taken && (abs(life.poms[$0.key].at.y - hero.position.y) < 1 || steps($0.key)) }).min(by: { far($0.key) < far($1.key) })?.key, far(i) < 14 {
                let to = life.poms[i].at
                if steps(i), to.y - hero.position.y > 0.6 { if !climb() { eyes!.seen[i] = -100 }; continue }
                if !walk(to: [to.x, to.z], near: 0.5, for: 14) { eyes!.seen[i] = -100 }
                for _ in 0..<Int(0.4 / dt) { frame(.zero) }   // it comes to the cat
                if !life.poms[i].taken, simd_length(V2(to.x, to.z) - here) < 0.6 { eyes!.seen[i] = -100 }
                continue
            }
            if let lead = eyes!.lead ?? eyes!.heard, lead.until > time { follow(lead.at); continue }
            if roll() < (eyes!.pointed ? 0.5 : 0.12) { meow(); pause(1.5); continue } // where a meow brings the arrow, one meows when one does not know
            stroll()
        }
    }
    private mutating func meow() { _ = life.press(hero); eyes!.asked = true }
    private func far(_ i: Int) -> Float { simd_length(life.poms[i].at - hero.position) }

    private mutating func follow(_ at: V3) {
        let goal = V2(at.x, at.z), ground = hero.place.ground(goal), high = hero.position.y > hero.place.ground(here) + 2
        if at.y - hero.position.y < -2, onRoof || step != nil { _ = comeDown(); pause(1); return }
        if at.y - max(hero.position.y, ground) > 2, !high {
            if CourtyardLedges().leadsDown(from: at) { if climb() { _ = walkRoof(to: goal) } else { eyes!.lead = nil }; return }
            // nobody told how a cat gets up there: the first time it takes a while to find that a jump at a wall becomes a climb
            guard let below = hero.place.streets.filter({ hero.place.open($0, wide: 0.3) }).min(by: { simd_length($0 - goal) < simd_length($1 - goal) }), walk(to: below, near: 0.4, for: 40) else { eyes!.lead = nil; eyes!.heard = nil; stroll(); return }
            if !eyes!.climbs { if roll() < 0.4 { eyes!.climbs = true } else { pause(8); eyes!.heard = nil; eyes!.lead = nil; stroll(); return } }
            var t: Float = 0
            while t < 14, hero.position.y < at.y - 0.6 || hero.state != .ground { let d = goal - here; frame(d / max(0.01, simd_length(d)), jump: Int(t / dt) % max(1, Int(0.6 / dt)) == 0); t += dt }
            t = 0
            while t < 6, simd_length(goal - here) > 0.4 { let d = goal - here; frame(d / simd_length(d) * pace); t += dt }
            pause(2); return
        }
        if high { // over the roofs or off them, around what stands there
            var t: Float = 0, stuck: Float = 0, aside: Float = 0, was = here
            let side: Float = roll() < 0.5 ? 1.5 : -1.5
            while t < 15, hero.position.y > hero.place.ground(here) + 1 || hero.state != .ground, simd_length(goal - here) > 0.4 || abs(at.y - hero.position.y) > 1 {
                let d = goal - here, a = atan2(d.x, d.y) + (aside > 0 ? side : 0)
                frame(V2(sin(a), cos(a)), jump: hero.state == .ground && Int(t / dt) % max(1, Int(0.7 / dt)) == 0, held: true); t += dt
                stuck = simd_length(here - was) < 0.4 * dt ? stuck + dt : 0; was = here; aside -= dt
                if stuck > 0.4 { aside = 0.9; stuck = 0 }
            }
            return
        }
        if !walk(to: goal, near: 0.6, for: 20), simd_length(goal - here) < 1 { eyes!.lead = nil; eyes!.heard = nil }
        frame(.zero)
    }

    /// On along the streets, rather where one has not been and where one looks.
    private mutating func stroll() {
        if hero.position.y > hero.place.ground(here) + 1 { follow([life.start.x, life.start.y, life.start.z]); return }
        let look = V2(-sin(eyes!.camera.yaw), -cos(eyes!.camera.yaw)), from = here
        var best: V2?, score = -Float.infinity
        for p in hero.place.streets where simd_length(p) < 45 {
            let d = p - from, l = simd_length(d)
            guard l > 4, l < 14, hero.place.open(from: from, to: p, wide: 0.2) else { continue }
            let v = simd_dot(d / l, look) - 1.2 * Float(min(6, eyes!.been[cell(p)] ?? 0)) + roll() * 0.8
            if v > score { (best, score) = (p, v) }
        }
        guard let best else { _ = walk(to: [life.start.x, life.start.z], near: 1, for: 8); return }
        _ = walk(to: best, near: 0.8, for: 9)
    }
    fileprivate func cell(_ p: V2) -> SIMD2<Int32> { [Int32((p.x / 4).rounded()), Int32((p.y / 4).rounded())] }

    /// What this picture brought.
    mutating func notice() {
        guard var e = eyes else { return }
        defer { eyes = e }
        e.camera.update(dt, hero); e.clock += dt
        if cell(here) != e.cell { e.cell = cell(here); e.been[e.cell, default: 0] += 1 }
        func tell(_ what: String) { e.news.append((time, what)) }
        if life.taken > e.taken { for _ in e.taken..<life.taken { tell("pomegranate") }; e.taken = life.taken }
        for event in life.events {
            switch event {
            case .kitten: tell("kitten \(life.found)"); e.stop = true; e.last = time
            case .golden: tell("golden"); e.stop = true; e.last = time
            case .pom: e.last = time
            case .antic(.prize): tell("corner used")
            case .hit, .knock: if time > e.toy { e.toy = time + 20; tell("toy") }
            case .call(let at, true) where simd_length(at - hero.position) < 20: e.heard = (at, time + 12)
            default: break
            }
        }
        if life.courtyard.phase == .home, !e.news.contains(where: { $0.what == "home" }) { tell("home"); e.stop = true }
        for s in Album.nearby(hero.position) where e.secrets.insert(s.id).inserted { tell("place \(s.id)") }
        for (i, p) in life.people.enumerated() where p.met > e.known[i] { if e.known[i] == 0 { tell("neighbour") }; e.known[i] = p.met }
        guard e.clock > 0.4 else { return }
        e.clock = 0
        for (i, pom) in life.poms.enumerated() where !pom.taken && e.sees(pom.at, 14, hero.place) { if e.seen[i] == nil { e.stop = true }; e.seen[i] = time }
        if !life.golden.taken, e.sees(life.golden.at, 20, hero.place) { e.lead = (life.golden.at, time + 15) }
        for k in life.kittens where !k.found && e.sees(k.walker.position + [0, 0.1, 0], 18, hero.place) { e.lead = (k.walker.position, time + 15) }
        if e.pointed, e.asked || time - e.last > 40 { // the arrow of the screen: after a meow, and when nothing was found for a while
            e.lead = life.wish(from: hero.position).map { ($0.at, time + 14) }; e.last = time
        }
        e.asked = false
        if let i = life.rooftopKitten, life.courtyard.cue(from: hero.position, yaw: e.camera.yaw, roof: life.kittens[i].walker.position, start: life.start) != nil {
            e.lead = (life.courtyard.phase == .looking ? life.kittens[i].walker.position : life.start, time + 25)
        }
    }

    /// The table: minute by minute, what a crowd of newcomers met.
    static func newcomer(_ life: Life, _ ways: Ways, _ i: Int) -> Trip { Trip(life, ways, hz: 20, pace: [0.6, 0.8, 1][i % 3], down: Down.allCases[i % 4], seed: UInt64(i * 31 + 5), calls: true) }

    static func table(_ life: () throws -> Life, _ ways: Ways, players: Int, minutes: Int, pointed: Bool) rethrows -> Bool {
        var all: [[(at: Float, what: String)]] = [], faults: [String: Int] = [:], met: [String: Int] = [:]
        for i in 0..<players {
            var trip = newcomer(try life(), ways, i)
            trip.firstVisit(minutes: Float(minutes), pointed: pointed)
            for (fault, n) in trip.faults { faults[fault, default: 0] += n }
            if !trip.faults.isEmpty { print("  player \(i): \(trip.faults.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")) \(trip.note)") }
            all.append(trip.eyes!.news)
            let life = trip.life, what = life.poms.indices.map { ("pomegranate \($0)", life.poms[$0].taken) } + life.people.indices.map { ("neighbour \($0)", life.people[$0].met > 0) }
                + life.antics.spots.indices.map { ("\(life.antics.spots[$0].kind) \($0)", life.antics.used >> $0 & 1 == 1) } + Album.secrets.filter { $0.at != nil }.map { ("place \($0.id)", trip.eyes!.secrets.contains($0.id)) } + [("a toy", trip.eyes!.toy > 0)]
            for (name, was) in what { met[name, default: 0] += was ? 1 : 0 }
        }
        func middle(_ v: [Float]) -> Float { let s = v.sorted(); return s.isEmpty ? .nan : s[s.count / 2] }
        let kinds = ["kitten 1", "home", "kitten 2", "kitten 3", "golden", "corner used"]
        print("minute | pomegranates, middle player | new places seen | longest while with nothing new, middle and worst fifth, s | " + kinds.joined(separator: " | "))
        for m in 1...minutes {
            let to = Float(m * 60), from = to - 60
            let poms = middle(all.map { n in Float(n.filter { $0.what == "pomegranate" && $0.at < to }.count) }), places = middle(all.map { n in Float(n.filter { $0.what.hasPrefix("place") && $0.at < to }.count) })
            let quiet = all.map { n -> Float in let t = [from] + n.map(\.at).filter { $0 >= from && $0 < to } + [to]; return zip(t, t.dropFirst()).map { $1 - $0 }.max()! }.sorted()
            print("\(m) | \(Int(poms)) | \(Int(places)) | \(Int(quiet[quiet.count / 2])) / \(Int(quiet[quiet.count * 4 / 5])) | " + kinds.map { k in "\(all.filter { $0.contains { $0.what == k && $0.at < to } }.count * 100 / players)%" }.joined(separator: " | "))
        }
        for k in kinds { let t = all.compactMap { $0.first { $0.what == k }?.at }; print("  \(k): \(t.count) of \(players), in the middle after \(Int(middle(t).isNaN ? -1 : middle(t))) s") }
        let gaps = all.map { n -> Float in let t = [0] + n.map(\.at) + [Float(minutes * 60)]; return zip(t, t.dropFirst()).map { $1 - $0 }.max()! }
        print("  the longest time with nothing new: \(Int(middle(gaps))) s in the middle, \(Int(gaps.max()!)) s at worst")
        print("  met by fewer than a third: " + met.filter { $0.value * 3 < players }.map { "\($0.key) (\($0.value))" }.sorted().joined(separator: ", "))
        return faults.isEmpty
    }
}

/// Ways over the open ground in quarter metres, through every gate, as a person's eye finds them. What is open is looked up once.
final class Ways {
    private let place: Place, side = 440, cell: Float = 0.25
    private var known: [Int8]                     // 0 not looked up, 1 open, 2 not
    init(_ place: Place) { self.place = place; known = Array(repeating: 0, count: side * side) }

    private func key(_ p: V2) -> Int { func i(_ v: Float) -> Int { min(side - 2, max(1, Int((v / cell).rounded()) + side / 2)) }; return i(p.y) * side + i(p.x) }
    private func point(_ k: Int) -> V2 { [Float(k % side - side / 2) * cell, Float(k / side - side / 2) * cell] }
    private func open(_ k: Int) -> Bool {
        if known[k] == 0 { known[k] = place.open(point(k), wide: 0.2) && place.edge(point(k)).room > 1 ? 1 : 2 }
        return known[k] == 1
    }

    func route(from a: V2, to b: V2) -> [V2] {
        let from = key(a), to = key(b)
        var cost = [Float](repeating: .infinity, count: side * side), back = [Int32](repeating: -1, count: side * side), heap: [(Float, Int)] = [(0, from)]
        cost[from] = 0
        while let best = heap.first {
            let last = heap.removeLast()          // a heap: the nearest first
            if !heap.isEmpty {
                var i = 0
                while true {
                    var c = 2 * i + 1; if c >= heap.count { break }
                    if c + 1 < heap.count, heap[c + 1].0 < heap[c].0 { c += 1 }
                    if heap[c].0 >= last.0 { break }
                    heap[i] = heap[c]; i = c
                }
                heap[i] = last
            }
            let k = best.1
            if k == to { break }
            guard best.0 <= cost[k] + simd_length(point(k) - b) + 1e-3 else { continue }
            for y in -1...1 { for x in -1...1 where x != 0 || y != 0 {
                let n = k + y * side + x, row = n / side, column = n % side
                guard row > 0, row < side - 1, column > 0, column < side - 1, n == to || open(n) else { continue }
                let c = cost[k] + (x != 0 && y != 0 ? 1.41421 : 1) * cell
                guard c < cost[n] - 1e-4 else { continue }
                cost[n] = c; back[n] = Int32(k)
                var i = heap.count; heap.append((c + simd_length(point(n) - b), n))
                while i > 0, heap[(i - 1) / 2].0 > heap[i].0 { heap.swapAt(i, (i - 1) / 2); i = (i - 1) / 2 }
            } }
        }
        guard back[to] >= 0 else { return [b] }   // there is none on foot
        var way = [b], k = to
        while back[k] >= 0, Int(back[k]) != from { k = Int(back[k]); way.append(point(k)) }
        return way.reversed()
    }
}
