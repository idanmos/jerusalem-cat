import Foundation

/// The rails of the light rail: a line with a height at every metre.
final class Track {
    let p: [D3]
    init(_ q: [Double]) { p = stride(from: 0, to: q.count, by: 3).map { [q[$0], q[$0 + 1], q[$0 + 2]] } }
    func at(_ s: Double) -> D3 {
        let s = max(0, min(Double(p.count - 1) - 0.001, s)), i = Int(s), t = s - Double(i)
        return p[i] + (p[i + 1] - p[i]) * t
    }
    /// where something `long` metres long stands
    func place(_ s: Double, long: Double, _ q: Plat) {
        let a = at(s - long / 2), b = at(s + long / 2), dx = b.x - a.x, dz = b.z - a.z, h = hypot(dx, dz), d = h == 0 ? 1 : h
        (q.x, q.y, q.z) = ((a.x + b.x) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2)
        (q.yaw, q.c, q.s, q.slope) = (atan2(-dx, -dz), -dz / d, -dx / d, (a.y - b.y) / d)
    }
}

/// A train waits, leaves when the cat steps on it, and stops where the next one can be reached.
final class Train {
    static let high = 3.55, half = 1.38, gap = 0.9
    let track: Track, rear, long, travel, top, pull: Double
    let cars: [Plat], offsets: [Double]
    var pos = 0.0, speed = 0.0, hold = 0.0, met = false
    private var load: [(car: Int, plat: Plat)] = [], goods: [(car: Int, item: Course.Item)] = []
    var solo: Bool { cars.count == 1 }

    init(_ track: Track, rear: Double, cars n: Int, long: Double, travel: Double, top: Double, pull: Double) {
        (self.track, self.rear, self.long, self.travel, self.top, self.pull) = (track, rear, long, travel, top, pull)
        offsets = (0..<n).map { long / 2 + Double($0) * (long + Self.gap) }
        cars = (0..<n).map { i in let q = Plat(.car, x: 0, y: 0, z: 0, halfX: Self.half, halfZ: long / 2); q.guarded = true; q.climb = i == 0; return q }
        for q in cars { (q.train, q.car) = (self, q) }
        set()
    }
    func take(_ q: Plat, on car: Int) { (q.train, q.car) = (self, cars[car]); load.append((car, q)) }
    func take(_ o: Course.Item, on car: Int) { goods.append((car, o)) }
    private func set() {
        for (q, off) in zip(cars, offsets) { track.place(rear + off + pos, long: long * 0.7, q); q.bottom = q.y; q.y += Self.high }
    }

    /// The place of a car a moment ago, to carry along what stands on it.
    private struct Was {
        let x, y, z, c, s, slope: Double
        init(_ q: Plat) { (x, y, z, c, s, slope) = (q.x, q.y, q.z, q.c, q.s, q.slope) }
        func carry(_ p: D3, to q: Plat) -> D3 {
            let dx = p.x - x, dz = p.z - z, lx = dx * c - dz * s, lz = dx * s + dz * c
            return [q.x + lx * q.c + lz * q.s, p.y + (q.y + q.slope * lz - y - slope * lz), q.z - lx * q.s + lz * q.c]
        }
    }
    /// `rider` is the cat's place while it stands on the car `on`. Answers its new place.
    func step(_ dt: Double, rider: D3?, on: Plat?) -> D3? {
        hold = rider != nil ? 1.8 : hold - dt
        let left = travel - pos
        if left < 0.02 || hold <= 0 && speed <= 0 { speed = 0; return rider }
        speed = max(0.05, min(top, speed + pull * dt, (2 * 5 * left).squareRoot()))
        let was = cars.map(Was.init)
        pos += min(speed * dt, left)
        set()
        for (i, o) in load {
            let p = was[i].carry([o.x, o.y, o.z], to: cars[i])
            (o.x, o.y, o.z, o.yaw, o.c, o.s, o.bottom) = (p.x, p.y, p.z, cars[i].yaw, cars[i].c, cars[i].s, cars[i].y)
        }
        for (i, o) in goods where !o.got { o.at = was[i].carry(o.at, to: cars[i]) }
        guard let rider, let on, let i = cars.firstIndex(where: { $0 === on }) else { return rider }
        return was[i].carry(rider, to: on)
    }
}
