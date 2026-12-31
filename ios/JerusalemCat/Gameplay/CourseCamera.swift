import Foundation

/// The view on a course: always behind the cat, turning by itself along the way. It follows the way more than the cat,
/// so that a move to the side is seen as one. The same picture as in the web game, at any number of pictures a second.
struct CourseCamera {
    private(set) var position = D3.zero, target = D3.zero
    private(set) var tilt = 0.0                  // the horizon leans a little into a turn
    private(set) var field: Double               // the height of the picture, in degrees
    private var yaw = 0.0, turning = 0.0, height = 0.0, distance: Double, lift = 0.0, lean = 0.0, rush = 0.0, kick = 0.0, push = 0.0, climb = 0.0
    private var off = 0.0, middle = 0.0, across = SIMD2<Double>.zero, shift = SIMD2<Double>.zero
    private var peek = 9.0, peekSide = 1.0, peeking = 0.0, peeked = 0.0, rest = 0.0
    var aspect: Double                           // the width of the picture through its height. It changes when the phone is turned
    private var tall: Double, wide: Double       // 1 on a phone that is held upright, 0 on its side; and the field that goes with it

    private static func field(_ aspect: Double) -> Double { clamp(2 * atan(0.364 / aspect) * 180 / .pi, 46, 66) }

    init(_ cat: Runner, _ pilot: Pilot, aspect: Double) {
        (self.aspect, tall, wide) = (aspect, upright(aspect), Self.field(aspect))
        (field, distance) = (wide, lerp(9.8, 12, tall))
        (yaw, height) = (heading(cat), cat.p.y)
        update(0, cat, pilot)
    }

    /// a landing is felt in the picture
    mutating func land(_ v: Double) { push = min(2.6, v * 0.14) }
    /// Now and then, as a glide begins, a short look at the flying cat from the side.
    mutating func glide(lane: Double) { if rest <= 0 { rest = 16; peek = 0; peekSide = lane > 0.5 ? -1 : lane < -0.5 ? 1 : -peekSide } }

    private func heading(_ cat: Runner) -> Double { let a = cat.along(cat.s - 1.5), b = cat.along(cat.s + 11); return atan2(a.x - b.x, a.z - b.z) }

    /// `shown`: where the cat is seen, when that is not where the rules have it
    mutating func update(_ dt: Double, _ cat: Runner, _ pilot: Pilot, shown: D3? = nil) {
        func ease(_ rate: Double) -> Double { 1 - exp(-rate * dt) }
        tall = lerp(tall, upright(aspect), ease(7)); wide = lerp(wide, Self.field(aspect), ease(7))
        let p = shown ?? cat.p, d = (heading(cat) - yaw).remainder(dividingBy: 2 * .pi)
        turning = lerp(turning, clamp(d * 1.9, -1.3, 1.3), ease(3.5))
        yaw += turning * dt
        // a jump lifts the picture only a little
        let jumps = cat.state == .air && !cat.climbing && !cat.gliding && p.y > cat.ground - 1 && p.y < cat.ground + 3.4
        let goal = jumps ? cat.ground + (p.y - cat.ground) * 0.35 : p.y, haste = p.y < cat.ground - 1 ? 9.0 : 6.0
        for _ in 0..<2 { climb += (haste * haste * (goal - height) - 2 * haste * climb) * dt / 2; height += climb * dt / 2 } // starts and stops softly, also where the next roof is a storey higher
        distance = lerp(distance, lerp(9.8, 12, tall) + (cat.boost > 0 ? 0.9 : 0) + cat.gather * 0.75 + (cat.gliding ? 0.8 : 0), ease(2))
        lift = lerp(lift, cat.state == .line ? 1.7 : 0, ease(2.6))
        let s = sin(yaw), c = cos(yaw)
        off = lerp(off, pilot.side?.off ?? 0, ease(22)); middle = lerp(middle, off * 0.38, ease(5))
        if let q = pilot.side { across = [q.x, q.z] }
        let to = across * clamp(off - middle, -2.6, 2.6) - shift, long = hypot(to.x, to.y)
        shift += to * min(ease(22), 9 * dt / max(long, 1e-9)) // where the way itself jumps aside, as after a fall, the picture only glides there
        let x = p.x - shift.x, z = p.z - shift.y
        position = [x + s * distance, max(height + lerp(4.3, 5.9, tall) + lift, cat.ground + 0.6), z + c * distance] // never under the roof it follows
        target = [x - s * 5, height + lerp(1.2, 1.4, tall), z - c * 5]

        rest -= dt; peek += dt
        peeking = lerp(peeking, peek < 0.8 && cat.gliding ? 1 : 0, ease(6)); peeked = lerp(peeked, peeking, ease(6))
        if peeked > 0.002 {
            let a = yaw + peekSide * 0.66 * peeked, far = distance * (1 - 0.36 * peeked)
            position += ([p.x + sin(a) * far, position.y - peeked * 2.3, p.z + cos(a) * far] - position) * peeked
            target += (D3(p.x - s * 2.6, p.y + 0.7, p.z - c * 2.6) - target) * peeked
        }
        // never inside a wall: walk from the cat to the eye and stop before the first solid roof or plat
        func blocked(_ q: D3) -> Bool {
            for r in cat.course.roofs where q.y < r.y - 0.2 && q.y > r.y - 14 {
                let dx = q.x - r.outline.middle.x, dz = q.z - r.outline.middle.y
                if dx * dx + dz * dz < r.outline.radius * r.outline.radius {
                    var inside = false, j = r.outline.corners.count - 1
                    for i in r.outline.corners.indices {
                        let a = r.outline.corners[i], b = r.outline.corners[j]
                        if (a.y > q.z) != (b.y > q.z), q.x < (b.x - a.x) * (q.z - a.y) / (b.y - a.y) + a.x { inside.toggle() }
                        j = i
                    }
                    if inside { return true }
                }
            }
            for q2 in cat.course.plats where q2.kind == .real || q2.kind == .roof || q2.kind == .stone || q2.kind == .crate {
                let l = q2.local(q.x, q.z)
                if abs(l.x) < q2.halfX + 0.3, abs(l.z) < q2.halfZ + 0.3, q.y < q2.top(l.x, l.z) - 0.2, q.y > q2.bottom { return true }
            }
            return false
        }
        if blocked(position) {
            var lo = 0.12, hi = 1.0
            for _ in 0..<7 { let mid = (lo + hi) / 2; if blocked(p + (position - p) * mid) { hi = mid } else { lo = mid } }
            position = p + (position - p) * lo + D3(0, (1 - lo) * 1.6, 0) // closer and a little higher, still looking at the cat
        }
        lean = lerp(lean, clamp((cat.v.x * c - cat.v.z * s) / 9, -1, 1), ease(4))
        rush = lerp(rush, cat.boost > 0 ? 1 : cat.gather * 0.45, ease(4))
        push += (-kick * 90 - push * 17) * min(dt, 1 / 30); kick += push * dt // sinks and comes back, never at once
        position.y -= kick
        tilt = -lean * 0.014 - turning * 0.035
        field = wide * (1 + 0.09 * rush)
    }

    /// whether something small there may be seen, itself or its shadow
    func mayShow(_ q: D3) -> Bool {
        let f = target - position, flat = hypot(f.x, f.z), x = q.x - position.x, z = q.z - position.z
        let ahead = (x * f.x + z * f.z) / flat, right = abs(-x * f.z + z * f.x) / flat
        return ahead > -3 && right < max(0, ahead) * tan(field * .pi / 360) * aspect * 1.15 + 4
    }

    /// where a point is in the picture: 0 is the middle, 1 the edge. Nil behind the camera
    func seen(_ q: D3, aspect: Double) -> SIMD2<Double>? {
        let f = target - position, l = hypot3(f.x, f.y, f.z), flat = hypot(f.x, f.z), d = q - position
        let depth = (d.x * f.x + d.y * f.y + d.z * f.z) / l, right = (-d.x * f.z + d.z * f.x) / flat, up = (d.y * flat * flat - f.y * (d.x * f.x + d.z * f.z)) / (l * flat), k = tan(field * .pi / 360)
        return depth > 0 ? [right / depth / k / aspect, up / depth / k] : nil
    }
}
