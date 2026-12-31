import Foundation

typealias D3 = SIMD3<Double>

func hypot3(_ a: Double, _ b: Double, _ c: Double) -> Double { (a * a + b * b + c * c).squareRoot() }
/// Chance that falls the same way every time
struct Dice { var state: UInt64; mutating func roll() -> Double { state = state &* 6364136223846793005 &+ 1442695040888963407; return Double(state >> 33) / Double(1 << 31) } }

/// Something the cat can run on or bump into. It has its own frame: `x` across, `z` along, and the way goes to -z.
final class Plat {
    enum Kind: String, Decodable { case roof, crate, tramp, slide, steps, stone, dome, deck, car, real }
    let kind: Kind
    var x, y, z: Double                          // the middle of its top
    var yaw = 0.0, c = 1.0, s = 0.0              // c and s: cosine and sine of yaw
    var halfX, halfZ: Double
    var slope = 0.0, bottom: Double
    var peak: Double?, dip = 0.0, radius = 0.0, stop: Double?
    var guarded = false, thin = false, climb = false, side = false
    unowned(unsafe) var train: Train? = nil      // the train it belongs to, or rides on
    unowned(unsafe) var car: Plat? = nil         // the car it stands on; a car is its own

    init(_ kind: Kind, x: Double, y: Double, z: Double, halfX: Double = 99, halfZ: Double = 99, bottom: Double = -99) {
        (self.kind, self.x, self.y, self.z, self.halfX, self.halfZ, self.bottom) = (kind, x, y, z, halfX, halfZ, bottom)
    }
    func turn(_ yaw: Double) { self.yaw = yaw; c = cos(yaw); s = sin(yaw) }
    func local(_ px: Double, _ pz: Double) -> (x: Double, z: Double) { let a = px - x, b = pz - z; return (a * c - b * s, a * s + b * c) }
    func world(_ lx: Double, _ lz: Double) -> (x: Double, z: Double) { (x + lx * c + lz * s, z - lx * s + lz * c) }
    /// how high its top is at a place of its own frame
    func top(_ lx: Double, _ lz: Double) -> Double {
        if kind == .dome { let d = hypot(lx, lz) / radius; return d < 1 ? y + radius * (1 - d * d).squareRoot() * 0.98 : -1e9 }
        return min(peak ?? 1e9, y + slope * lz + dip)
    }
}

/// A rope with a basket that carries the cat down.
final class Rope {
    let a, b: D3, sag, length: Double
    var at = 0.0, wait = 0.0                     // how far down the basket is, and how long it stays before it goes back up
    var swing = 0.0, swingSpeed = 0.0, bob = 0.0, bobSpeed = 0.0
    init(a: D3, b: D3, sag: Double) { (self.a, self.b, self.sag) = (a, b, sag); length = hypot(b.x - a.x, b.z - a.z) }
    func point(_ t: Double) -> D3 { [lerp(a.x, b.x, t), lerp(a.y, b.y, t) - sag * 4 * t * (1 - t), lerp(a.z, b.z, t)] }
}

/// A place that does something to the cat: a carpet, a ring, a wind, a jar that rocks, something solid.
final class Zone {
    let kind: String, at: D3, yaw, halfX, halfZ, radius, high: Double
    var rest = 0.0, inside = false, hot = 0.0, tilt = SIMD2<Double>.zero
    fileprivate init(_ f: Course.File.Zone) {
        (kind, at, yaw, radius, high) = (f.kind, D3(f.at), f.yaw ?? 0, f.radius ?? 0, f.high ?? 0)
        (halfX, halfZ) = (f.half?[0] ?? 0, f.half?[1] ?? 0)
    }
}

/// One place of the game as rules: what there is to run on, the way through it, and what lies beside it. Written by tools/course.js.
final class Course {
    struct Spot { let p: D3, s: Double, around: Bool }                                    // a point of the way, `s` metres from the start
    struct Piece { let corners: [SIMD2<Double>], middle: SIMD2<Double>, radius: Double }  // the ground plan of the way
    struct Roof { let y: Double, outline: Piece, plat: Plat }
    /// Something to collect. `number` counts the things of its kind, so a kitten keeps its place in what is saved.
    final class Item {
        enum Kind: String, Decodable { case pom, lamp, kit, secret }
        let kind: Kind, number: Int, reach: Double
        weak var rope: Rope?
        var at: D3, got = false
        init(_ kind: Kind, _ number: Int, at: D3, reach: Double) { (self.kind, self.number, self.at, self.reach) = (kind, number, at, reach) }
    }

    let name, hint, find: String
    let hard: Int, night, open, street: Bool, glide: Double
    let plats: [Plat], goal: Plat, way, line: [Spot], pieces: [Piece], ropes: [Rope], trains: [Train], zones: [Zone], items: [Item], roofs: [Roof]
    var long: Double { way[way.count - 1].s }
    private var ground: [SIMD2<Int>: File.Square] = [:]

    init(_ data: Data) throws {
        let f = try JSONDecoder().decode(File.self, from: data)
        (name, hint, find, hard, night, open, street, glide) = (f.name, f.hint, f.find, f.hard, f.night, f.open, f.street, f.glide)
        let tracks = f.tracks.map(Track.init)
        let trains = f.trains.map { Train(tracks[$0.track], rear: $0.rear, cars: $0.cars, long: $0.long, travel: $0.travel, top: $0.top, pull: $0.pull) }
        var plats: [Plat] = []
        for q in f.plats {
            let o = Plat(q.kind, x: q.at[0], y: q.at[1], z: q.at[2], halfX: q.half[0], halfZ: q.half[1], bottom: q.bottom)
            o.turn(q.yaw)
            (o.slope, o.peak, o.dip, o.radius, o.stop) = (q.slope ?? 0, q.peak, q.dip ?? 0, q.radius ?? 0, q.stop)
            (o.guarded, o.thin, o.climb, o.side) = (q.guard ?? false, q.thin ?? false, q.climb ?? false, q.side ?? false)
            if let on = q.on { trains[on[0]].take(o, on: on[1]) }
            plats.append(o)
        }
        (goal, self.trains) = (plats[f.goal], trains)
        // the benches of a picnic table stand either side of its top (park.js draws them,
        // only the top was a plat): thin, so they are landed on, never walled into
        var benches: [Plat] = []
        for q in plats where q.kind == .roof && abs(q.halfX - 0.85) < 0.01 && (abs(q.halfZ - 3) < 0.01 || abs(q.halfZ - 3.5) < 0.01) {
            for side in [-1.0, 1.0] {
                let at = q.world(side * 1.37, 0)
                let bench = Plat(.roof, x: at.x, y: q.y - 0.43, z: at.z, halfX: 0.19, halfZ: q.halfZ - 0.1, bottom: q.y - 0.43)
                bench.turn(q.yaw); bench.thin = true; bench.side = true
                benches.append(bench)
            }
        }
        self.plats = plats + benches + trains.flatMap(\.cars)
        var s = 0.0
        way = f.way.enumerated().map { i, p in
            if i > 0 { let a = f.way[i - 1]; s += hypot(p[0] - a[0], p[2] - a[2]) }
            return Spot(p: [p[0], p[1], p[2]], s: s, around: p[3] > 0)
        }
        line = way.filter { !$0.around }
        pieces = f.course.map(Self.piece)
        let ropes = f.lines.map { Rope(a: D3($0.a), b: D3($0.b), sag: $0.sag) }
        zones = f.zones.map(Zone.init)
        var count: [Item.Kind: Int] = [:], items: [Item] = []
        for q in f.items {
            let o = Item(q.kind, count[q.kind, default: 0], at: D3(q.at), reach: q.reach)
            count[q.kind, default: 0] += 1
            o.rope = q.line.map { ropes[$0] }
            if let on = q.on { trains[on[0]].take(o, on: on[1]) }
            items.append(o)
        }
        (self.ropes, self.items) = (ropes, items)
        roofs = f.roofs.map { let p = Self.piece($0.p); return Roof(y: $0.y, outline: p, plat: Plat(.real, x: p.middle.x, y: $0.y, z: p.middle.y)) }
        for g in f.ground { ground[[g.x / 32, g.z / 32]] = g }
    }

    private static func piece(_ q: [Double]) -> Piece {
        let p = stride(from: 0, to: q.count, by: 2).map { SIMD2(q[$0], q[$0 + 1]) }, n = Double(p.count)
        let m = SIMD2(p.reduce(0) { $0 + $1.x } / n, p.reduce(0) { $0 + $1.y } / n)
        return Piece(corners: p, middle: m, radius: p.map { hypot($0.x - m.x, $0.y - m.y) }.max()!)
    }

    /// Pushes a drawn point (the cape's free cloth, in cat-metres) out of the walls it
    /// would clip, by the same wall rule the runner uses, moving only the point.
    func pushOut(_ p: inout V3) {
        let size = Double(CourseCat.size)
        var q = D3(Double(p.x) * size, Double(p.y) * size, Double(p.z) * size)
        for plat in plats {
            if plat.thin || plat.kind == .dome || plat.kind == .deck { continue }
            if abs(q.x - plat.x) > 12 + plat.halfZ || abs(q.z - plat.z) > 12 + plat.halfZ { continue }
            var l = plat.local(q.x, q.z)
            let t = plat.top(l.x, clamp(l.z, -plat.halfZ, plat.halfZ)) - plat.dip
            if q.y > t - 0.12 || q.y + 0.6 < plat.bottom { continue }
            let hx = plat.halfX + 0.05, hz = plat.halfZ + 0.05
            if abs(l.x) >= hx || abs(l.z) >= hz { continue }
            if hx - abs(l.x) < hz - abs(l.z) { l.x = (l.x < 0 ? -hx : hx) } else { l.z = (l.z < 0 ? -hz : hz) }
            (q.x, q.z) = plat.world(l.x, l.z)
        }
        p = V3(Float(q.x / size), Float(q.y / size), Float(q.z / size))
    }

    // MARK: the ground, a height every two metres

    private func square(_ x: Double, _ z: Double) -> File.Square? { ground[[Int((x / 32).rounded(.down)), Int((z / 32).rounded(.down))]] }
    func height(_ x: Double, _ z: Double) -> Double {
        guard let g = square(x, z) else { return -99 }
        let u = (x - Double(g.x)) / 2, v = (z - Double(g.z)) / 2, i = min(15, Int(u)), j = min(15, Int(v)), a = u - Double(i), b = v - Double(j)
        func h(_ i: Int, _ j: Int) -> Double { g.h[j * 17 + i] / 100 }
        return (h(i, j) * (1 - a) + h(i + 1, j) * a) * (1 - b) + (h(i, j + 1) * (1 - a) + h(i + 1, j + 1) * a) * b
    }
    /// how high the water is there, or nil on dry land
    func water(_ x: Double, _ z: Double) -> Double? {
        guard let g = square(x, z), let w = g.w?[Int((z - Double(g.z)) / 2 + 0.5) * 17 + Int((x - Double(g.x)) / 2 + 0.5)] else { return nil }
        return w / 100
    }

    // MARK: the edge of the way

    /// How far a point is outside the course, and which way is out. Nil when it is inside.
    func outside(_ x: Double, _ z: Double) -> (d: Double, x: Double, z: Double)? {
        var best: (d: Double, x: Double, z: Double)?, d = 1e9
        for q in pieces {
            if hypot(x - q.middle.x, z - q.middle.y) - q.radius > min(d, 30) { continue }
            var sign = 0.0, within = true
            for i in 0..<4 {
                let a = q.corners[i], b = q.corners[(i + 1) % 4], ux = b.x - a.x, uz = b.y - a.y, l = ux * ux + uz * uz
                if l < 1e-6 { continue }
                let side = ux * (z - a.y) - uz * (x - a.x)
                if side * sign < 0 { within = false }
                if sign == 0 { sign = side }
                let t = max(0, min(1, ((x - a.x) * ux + (z - a.y) * uz) / l)), ox = x - a.x - ux * t, oz = z - a.y - uz * t, e = hypot(ox, oz)
                if e < d { d = e; best = (e, ox / (e == 0 ? 1 : e), oz / (e == 0 ? 1 : e)) }
            }
            if within { return nil }
        }
        return best
    }

    static func inside(_ p: [SIMD2<Double>], _ x: Double, _ z: Double) -> Bool {
        var c = false, j = p.count - 1
        for i in p.indices {
            if (p[i].y > z) != (p[j].y > z), x < (p[j].x - p[i].x) * (z - p[i].y) / (p[j].y - p[i].y) + p[i].x { c.toggle() }
            j = i
        }
        return c
    }

    // MARK: the file

    fileprivate struct File: Decodable {
        struct Plat: Decodable { let kind: PlatKind, at: [Double], yaw: Double, half: [Double], bottom: Double, slope, peak, dip, radius, stop: Double?, `guard`, thin, climb, side: Bool?, on: [Int]? }
        struct Line: Decodable { let a, b: [Double], sag: Double }
        struct Ride: Decodable { let track: Int, rear: Double, cars: Int, long, travel, top, pull: Double }
        struct Item: Decodable { let kind: Course.Item.Kind, at: [Double], reach: Double, line: Int?, on: [Int]? }
        struct Zone: Decodable { let kind: String, at: [Double], yaw: Double?, half: [Double]?, radius, high: Double? }
        struct Roof: Decodable { let y: Double, p: [Double] }
        struct Square: Decodable { let x, z: Int, h: [Double], w: [Double?]? }
        let name, hint, find: String, hard: Int, night: Bool, glide: Double, open, street: Bool, goal: Int
        let plats: [Plat], way, course: [[Double]], lines: [Line], tracks: [[Double]], trains: [Ride], items: [Item], zones: [Zone], roofs: [Roof], ground: [Square]
    }
}
private typealias PlatKind = Plat.Kind   // inside `File` the name Plat is taken
