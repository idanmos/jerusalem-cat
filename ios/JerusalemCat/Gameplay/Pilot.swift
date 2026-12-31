import Foundation

/// The pilot knows the way: it says which direction is ahead. Everything else is the player's. The same rules as pilot.js of the web game.
/// With strokes the cat runs by itself, and the player chooses the lane. With the stick it goes only as far as it is pushed, and stays where it was left.
final class Pilot {
    /// the player's thumb, from -1 to 1. Tilting the phone (`place`) goes straight to a place across the way
    struct Push { var side = 0.0, ahead = 0.0, place = false }

    private static let lanes = 2.1, look = 2.4, edge = 0.42                    // metres: between lanes, how far ahead to look, kept from an edge
    private static let turnMost = 0.85, offMost = 1.15                         // the most the cat turns aside, and when it is far off the way
    private static let run = 8.5, aside = 5.2                                  // full speed ahead, and aside (m/s)

    /// The line the cat follows from lane to lane: it leaves at once, and slows down before it arrives.
    private struct Drift {
        enum How: Double { case ground = 7.8, air = 5.4, glide = 4.2 }         // how soon a new lane is reached
        var ease = How.ground.rawValue, x = 0.0, v = 0.0
        /// how fast to go sideways, for a cat that is `here`
        mutating func to(_ lane: Double, _ here: Double, _ dt: Double, _ how: How) -> Double {
            ease = lerp(ease, how.rawValue, min(1, dt * 12))
            if abs(here - x) > 1.2 { x = here; v = 0 }                         // after a fall or a bump it starts again from the cat
            v += clamp(ease * ease * (lane - x) - 2 * ease * v, -44, 44) * dt
            x += v * dt
            return v + (x - here) * 8
        }
    }

    private let cat: Runner
    private var drift = Drift(), push: Push?, train: Plat?, aim: Plat?
    private var rest = 0.6, leg = 0, t = 0.0, out = 0.0                        // a breath before the run begins; the place on the middle line; a wish to leave the way
    private(set) var lane = 0.0, room = 3.0                                    // metres from the middle, and how far there is something to stand on
    private(set) var side: (off: Double, x: Double, z: Double)?                // how far to the right of the middle, and which way that is
    private(set) var waiting = false                                           // the cat stands and waits for the player's jump

    init(_ cat: Runner) { self.cat = cat }

    /// The player's hand: one lane to the side. From the last lane it means off the way.
    func step(_ d: Double) {
        let to = [-Self.lanes, 0, Self.lanes].filter { ($0 - lane) * d > 0.3 }.min { ($0 - $1) * d < 0 }
        if to == nil || abs(to!) > room + 1 { out = 1.2 }
        if let to { lane = to }
    }
    /// after a fall: a short rest, in the middle
    func restart() { rest = 0.12; lane = 0; train = nil }

    /// Where to run now.
    func steer(_ dt: Double, brake: Bool = false, push: Push? = nil) -> Runner.Wish {
        self.push = push
        waiting = false; side = nil
        rest -= dt; out -= dt
        if cat.state == .line { return lean() }
        if push != nil { slide(dt) } else if rest > 0 || brake && cat.state == .ground { return wish(0, 0) }
        if let car = cat.car { train = car } else if cat.state == .ground { train = nil }
        if let train { return onTrain(dt, train) }
        if cat.on?.side == true { aim = nil; lane = 0; waiting = true; return wish(0, 0) } // on a hidden roof the cat waits for the player's jump
        if let q = sideRoof() { let a = q.x - cat.p.x, b = q.z - cat.p.z, h = hypot(a, b), d = h == 0 ? 1 : h; return wish(a / d, b / d) }
        return onWay(dt)
    }
    private func wish(_ x: Double, _ z: Double) -> Runner.Wish { Runner.Wish(x: x, z: z, hand: push != nil) }

    /// the stick moves the line itself, so the cat stays where the thumb left it
    private func slide(_ dt: Double) {
        guard let push else { return }
        if push.place { if abs(push.side) > 0.97 { out = 0.3 }; lane = lerp(lane, push.side * room, min(1, dt * 8)); return }
        if abs(push.side) > 0.5, abs(lane) > room - 0.1, push.side * lane > 0 { out = 0.3 }
        // let go, it comes to rest soon after
        lane = clamp(push.side != 0 ? lane + push.side * Self.aside * dt : lerp(lane, drift.x + drift.v * 0.1, min(1, dt * 14)), -room, room)
    }

    // MARK: roofs, terraces, stones

    private func onWay(_ dt: Double) -> Runner.Wish {
        let line = cat.course.line, p = cat.p
        // the nearest place on the middle line, never far from the last one
        while leg < line.count - 2, line[leg + 1].s <= cat.s { leg += 1 }
        var best = 1e9, at = 0
        for i in max(0, leg - 3)..<min(line.count - 1, leg + 6) {
            let a = line[i].p, c = line[i + 1].p, x = c.x - a.x, z = c.z - a.z, l = x * x + z * z, u = clamp(((p.x - a.x) * x + (p.z - a.z) * z) / (l == 0 ? 1 : l))
            let d = hypot(p.x - a.x - x * u, p.z - a.z - z * u) + abs(p.y - lerp(a.y, c.y, u)) * 0.3
            if d < best { best = d; at = i; t = u }
        }
        leg = at
        // always forward along the way, turned a little towards the lane: never at a point, which the cat could circle
        let a = ahead(0.2), q = ahead(Self.look), dx = q.x - a.x, dz = q.y - a.y, h = hypot(dx, dz), l = h == 0 ? 1 : h, fx = dx / l, fz = dz / l
        room = lerp(room, width(q), min(1, dt * 9))
        if cat.state == .ground, abs(lane) > room + 0.05 { lane = lane < 0 ? -room : room } // on a narrow roof the line comes in with the roof
        let n = line[at].p, m = line[at + 1].p, here = (p.x - lerp(n.x, m.x, t)) * -fz + (p.z - lerp(n.z, m.z, t)) * fx
        let miss = clamp(lane, -room, room) - here, most = abs(miss) > 3.2 ? Self.offMost : Self.turnMost, speed = max(6, cat.v.x * fx + cat.v.z * fz)
        let turn = clamp(atan(drift.to(here + miss, here, dt, cat.gliding ? .glide : cat.state == .air ? .air : .ground) / speed), -most, most), c = cos(turn), k = sin(turn)
        side = (here, -fz, fx)
        if let push { return drive(push, fx, fz, speed * tan(turn)) }
        var w = wish(fx * c - fz * k, fz * c + fx * k)
        w.pace = min(1.5, 1 / c); w.ahead = [fx, fz] // the speed ahead stays the same while the cat crosses over
        return w
    }
    /// the stick's share of the speed ahead, and what is needed aside
    private func drive(_ push: Push, _ fx: Double, _ fz: Double, _ aside: Double) -> Runner.Wish {
        let on = (push.ahead > 0 ? push.ahead : push.ahead * 0.45) * Self.run, l = hypot(on, aside)
        if l < 0.15 { return wish(0, 0) }
        var w = wish((fx * on - fz * aside) / l, (fz * on + fx * aside) / l)
        w.speed = min(1.3, l / Self.run)
        if push.ahead >= 0 { w.ahead = [fx, fz] }
        return w
    }
    private func ahead(_ metres: Double) -> SIMD2<Double> {
        let line = cat.course.line
        var i = leg, t = t, d = metres
        while true {
            let a = line[i].p, c = line[i + 1].p, long = hypot(c.x - a.x, c.z - a.z), left = long * (1 - t)
            if d <= left || i == line.count - 2 { let k = t + d / (long == 0 ? 1 : long); return [lerp(a.x, c.x, k), lerp(a.z, c.z, k)] }
            d -= left; i += 1; t = 0
        }
    }
    /// half the width of what lies at a point of the way
    private func width(_ p: SIMD2<Double>) -> Double {
        var best = 4.0, room = room
        for q in cat.course.plats {
            if q.kind == .crate || q.kind == .dome || q.side || abs(q.x - p.x) + abs(q.z - p.y) > 40 { continue }
            let l = q.local(p.x, p.y), d = max(abs(l.z) - q.halfZ, 0) + max(abs(l.x) - q.halfX, 0)
            if d < best { best = d; room = max(0.3, q.halfX - Self.edge) }
        }
        return room
    }

    // MARK: a small roof beside the way, reached by a jump from the edge

    private func sideRoof() -> Plat? {
        if cat.state != .air { aim = nil; return nil }
        if out <= 0 || aim != nil { return aim }
        let p = cat.p
        aim = cat.course.plats.first { q in
            if !q.side || hypot(q.x - p.x, q.z - p.z) > 11 { return false }
            let a = q.x - p.x, b = q.z - p.z, across = a * q.c - b * q.s, along = -(a * q.s + b * q.c)
            return Self.sign(across) == Self.sign(lane) && along > -2 && along < 8
        }
        return aim
    }
    private static func sign(_ v: Double) -> Int { v > 0 ? 1 : v < 0 ? -1 : 0 }

    // MARK: trains: run to the front, wait there, and jump when the next one can be reached

    private func onTrain(_ dt: Double, _ on: Plat) -> Runner.Wish {
        var car = on
        let ride = car.train!, cars = ride.cars, air = cat.state == .air
        var l = car.local(cat.p.x, cat.p.z)
        // a crate on a car is not in the list of cars, and neither is what comes after it
        if air, l.z < -car.halfZ, car !== cars.last! { car = cars[(cars.firstIndex { $0 === car } ?? -1) + 1]; train = car; l = car.local(cat.p.x, cat.p.z) }
        room = lerp(room, car.halfX - 0.3, min(1, dt * 9))
        let front = car === cars.last!, next = ride.pos > ride.travel - 14 ? nextCar(ride) : nil, there = ride.pos > ride.travel - 0.6
        if air, front, next != nil || there && follows(ride) == nil {
            guard let next else { return onWay(dt) }
            // over to the next train: to its middle, and on in its direction, never round and back
            let q = next.local(cat.p.x, cat.p.z)
            return inCar(next, -q.x / 1.2, q.z > next.halfZ ? -1 : q.z > 1 - next.halfZ ? -0.8 : -0.1)
        }
        // in the frame of the car: to the side the player chose, and ahead until the front
        let left = l.z + car.halfZ - 1.3, end = front && left < 1.6
        waiting = front && !air && left < 1.5 && (next != nil || there)
        side = (l.x, car.c, -car.s)
        return inCar(car, end ? 0 : drift.to(clamp(lane, -room, room), l.x, dt, air ? .air : .ground) / 8.5, (end ? -clamp(left / 1.6) : -1) * (push?.ahead ?? 1))
    }
    /// a way to run, given in the frame of a car
    private func inCar(_ car: Plat, _ x: Double, _ z: Double) -> Runner.Wish { let l = max(1, hypot(x, z)); return wish((x * car.c + z * car.s) / l, (-x * car.s + z * car.c) / l) }
    /// the next train of this ride, if there is one
    private func follows(_ ride: Train) -> Train? {
        let all = cat.course.trains
        guard let i = all.firstIndex(where: { $0 === ride }), i + 1 < all.count, !all[i + 1].solo else { return nil }
        let a = ride.cars.last!, b = all[i + 1].cars[0]
        return hypot(a.x - b.x, a.z - b.z) < 60 ? all[i + 1] : nil
    }
    private func nextCar(_ ride: Train) -> Plat? {
        guard !ride.solo, let t = follows(ride) else { return nil }
        let p = cat.p, near = t.cars.map { ($0, hypot($0.x - p.x, $0.z - p.z)) }.min { $0.1 < $1.1 }!
        return near.1 < 11 ? near.0 : nil
    }

    // MARK: in the basket the same movement swings it

    private func lean() -> Runner.Wish {
        let l = cat.rope!, k = push?.side ?? clamp(lane / 1.7, -1, 1)
        room = 2.4
        return wish(-(l.b.z - l.a.z) / l.length * k, (l.b.x - l.a.x) / l.length * k)
    }
}
