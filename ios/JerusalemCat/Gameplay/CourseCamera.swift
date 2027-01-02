import Foundation

/// The view on a course: always behind the cat, turning by itself along the way. It follows the way more than the cat,
/// so that a move to the side is seen as one. The same picture as in the web game, at any number of pictures a second.
struct CourseCamera {
    private(set) var position = D3.zero, target = D3.zero
    private(set) var tilt = 0.0                  // the horizon leans a little into a turn
    private(set) var field: Double               // the height of the picture, in degrees
    private var yaw = 0.0, turning = 0.0, height = 0.0, distance: Double, lift = 0.0, lean = 0.0, rush = 0.0, kick = 0.0, push = 0.0, climb = 0.0
    private var off = 0.0, middle = 0.0, across = SIMD2<Double>.zero, shift = SIMD2<Double>.zero, pulled = 1.0   // how far the wall has pulled the eye in, smoothed
    var aspect: Double                           // the width of the picture through its height. It changes when the phone is turned
    private var tall: Double, wide: Double       // 1 on a phone that is held upright, 0 on its side; and the field that goes with it

    private static func field(_ aspect: Double) -> Double { clamp(2 * atan(0.364 / aspect) * 180 / .pi, 46, 66) }

    init(_ cat: Runner, _ pilot: Pilot, aspect: Double) {
        (self.aspect, tall, wide) = (aspect, upright(aspect), Self.field(aspect))
        (field, distance) = (wide, lerp(9.8, 12, tall))
        (yaw, height) = (heading(cat), cat.p.y)
        update(0, cat, pilot)
    }

    /// Damp impact without pushing the landing out of view.
    /// - Parameter v: Speed at ground contact.
    mutating func land(_ v: Double) { push = min(0.48, v * 0.025) }
    /// A glide changes nothing about the view: behind and above, always (Idan, Dec 31:
    /// seeing the cat hover from the side is just annoying).
    mutating func glide(lane: Double) {}

    private func heading(_ cat: Runner) -> Double { let a = cat.along(cat.s - 1.5), b = cat.along(cat.s + 11); return atan2(a.x - b.x, a.z - b.z) }

    /// Tracks the route and follows the height of a rescue with a near-level horizon.
    /// - Parameters:
    ///   - dt: Frame duration in seconds.
    ///   - cat: Runner supplying ground height and route heading.
    ///   - pilot: Player steering offset.
    ///   - shown: Visible position during pose correction.
    mutating func update(_ dt: Double, _ cat: Runner, _ pilot: Pilot, shown: D3? = nil) {
        tall = lerp(tall, upright(aspect), ease(7, dt)); wide = lerp(wide, Self.field(aspect), ease(7, dt))
        let p = shown ?? cat.p, d = (heading(cat) - yaw).remainder(dividingBy: 2 * .pi)
        // capped at 0.85 rad/s: the view swings round gently, never to a side profile (Idan, Dec 31)
        turning = lerp(turning, clamp(d * 1.6, -0.85, 0.85), ease(3.5, dt))
        yaw += turning * dt
        // a jump lifts the picture only a little
        let jumps = cat.state == .air && !cat.climbing && !cat.gliding && p.y > cat.ground - 1 && p.y < cat.ground + 3.4
        let goal = jumps ? cat.ground + (p.y - cat.ground) * 0.35 : p.y
        if cat.state == .carry {
            // Solve the critically damped spring exactly during the steep pickup.
            // This keeps room for the dove without increasing the field of view.
            let response = 35.0
            let error = height - goal
            let velocity = climb + response * error
            let decay = exp(-response * dt)
            height = goal + (error + velocity * dt) * decay
            climb = (climb - response * velocity * dt) * decay
        } else {
            let haste = p.y < cat.ground - 1 ? 9.0 : 6.0
            for _ in 0..<2 {
                climb += (haste * haste * (goal - height) - 2 * haste * climb) * dt / 2
                height += climb * dt / 2
            }
        }
        distance = lerp(distance, lerp(9.8, 12, tall) + (cat.boost > 0 ? 0.25 : 0) + cat.gather * 0.22 + (cat.gliding ? 0.35 : 0), ease(2, dt))
        lift = lerp(lift, cat.state == .line ? 1.7 : 0, ease(2.6, dt))
        let s = sin(yaw), c = cos(yaw)
        off = lerp(off, pilot.side?.off ?? 0, ease(22, dt)); middle = lerp(middle, off * 0.38, ease(5, dt))
        if let q = pilot.side { across = [q.x, q.z] }
        let to = across * clamp(off - middle, -2.6, 2.6) - shift, long = hypot(to.x, to.y)
        shift += to * min(ease(22, dt), 9 * dt / max(long, 1e-9)) // where the way itself jumps aside, as after a fall, the picture only glides there
        let x = p.x - shift.x, z = p.z - shift.y
        position = [x + s * distance, max(height + lerp(4.3, 5.9, tall) + lift, cat.ground + 0.6), z + c * distance] // never under the roof it follows
        target = [x - s * 5, height + lerp(1.2, 1.4, tall), z - c * 5]

        lean = lerp(lean, clamp((cat.v.x * c - cat.v.z * s) / 9, -1, 1), ease(4, dt))
        rush = lerp(rush, cat.boost > 0 ? 1 : cat.gather * 0.45, ease(4, dt))
        push += (-kick * 90 - push * 17) * min(dt, 1 / 30); kick += push * dt // sinks and comes back, never at once
        position.y -= kick
        // Clip the final boom, including the landing motion. Retract immediately, ease back out.
        // During a fall the head can clear a parapet while the body is still hidden.
        // Keep the higher pivot in gaps too narrow for a camera beside the body.
        let airborne = cat.state == .air || cat.state == .carry
        var pivot = p + D3(0, airborne ? 0.5 : 1.6, 0)
        var limit = Self.clearFraction(pivot, position - pivot, roofs: cat.course.roofs, plats: cat.course.plats)
        if airborne && limit * distance < 1.8 {
            pivot.y = p.y + 1.6
            limit = Self.clearFraction(pivot, position - pivot, roofs: cat.course.roofs, plats: cat.course.plats)
        }
        let boom = position - pivot
        pulled = min(limit, lerp(pulled, limit, ease(3, dt)))
        position = pivot + boom * pulled
        // A close camera must aim at the cat, not five metres past it.
        if pulled < 0.65 {
            let focus = p + D3(-s * 0.04, 0.5, -c * 0.04)
            target = focus + (target - focus) * (pulled / 0.65)
        }
        tilt = -lean * 0.002 - turning * 0.004
        field = wide * (1 + 0.015 * rush)
        // Keep the normal aim intact until a sharp turn threatens the safe margin.
        let center = p + D3(0, 0.4, 0)
        if aspect > 0, let projected = seen(center, aspect: aspect) {
            let edge = max(abs(projected.x), abs(projected.y))
            let correction = Double(smooth(0.72, 1.10, Float(edge)))
            target += (center - target) * (0.36 * correction)
        }
    }

    /// Intersect a camera segment with roof prisms and rotated platforms. Both endpoints
    /// can be clear even when a wall crosses the middle of the segment.
    static func clearFraction(_ origin: D3, _ delta: D3, roofs: [Course.Roof], plats: [Plat]) -> Double {
        var best = 1.0, hit = false
        let end = origin + delta
        let minX = min(origin.x, end.x), maxX = max(origin.x, end.x)
        let minZ = min(origin.z, end.z), maxZ = max(origin.z, end.z)
        for roof in roofs {
            let outline = roof.outline, mid = outline.middle, r = outline.radius
            if mid.x + r < minX || mid.x - r > maxX || mid.y + r < minZ || mid.y - r > maxZ { continue }
            var span = Span(last: best)
            guard span.clip(origin.y, delta.y, roof.y - 14, roof.y - 0.2) else { continue }
            let start = origin + delta * span.first
            if Course.inside(outline.corners, start.x, start.z) {
                best = span.first; hit = true; continue
            }
            guard var a = outline.corners.last else { continue }
            for b in outline.corners {
                let edge = b - a, dx = a.x - origin.x, dz = a.y - origin.z
                a = b
                let det = delta.x * edge.y - delta.z * edge.x
                if abs(det) < 1e-10 { continue }
                let t = (dx * edge.y - dz * edge.x) / det
                if t < span.first || t > span.last || t > best { continue }
                let u = (dx * delta.z - dz * delta.x) / det
                if u >= 0 && u <= 1 { best = t; hit = true }
            }
        }
        for q in plats where q.kind == .real || q.kind == .roof || q.kind == .stone || q.kind == .crate {
            let radius = q.halfX + q.halfZ + 0.6
            if q.x + radius < minX || q.x - radius > maxX || q.z + radius < minZ || q.z - radius > maxZ { continue }
            let a = q.local(origin.x, origin.z), b = q.local(end.x, end.z)
            let x = q.halfX + 0.3, z = q.halfZ + 0.3
            var span = Span(last: best)
            guard span.clip(a.x, b.x - a.x, -x, x), span.clip(a.z, b.z - a.z, -z, z),
                  span.clip(origin.y, delta.y, q.bottom, (q.peak ?? 1e9) - 0.2),
                  span.clip(origin.y - q.slope * a.z, delta.y - q.slope * (b.z - a.z), -1e9, q.y + q.dip - 0.2) else { continue }
            best = span.first; hit = true
        }
        return hit ? max(0, best - 0.28 / max(0.001, hypot3(delta.x, delta.y, delta.z))) : 1
    }

    private struct Span {
        var first = 0.0
        var last: Double
        mutating func clip(_ value: Double, _ change: Double, _ low: Double, _ high: Double) -> Bool {
            guard low < high else { return false }
            if abs(change) < 1e-10 { return value > low && value < high }
            let a = (low - value) / change, b = (high - value) / change
            first = max(first, min(a, b))
            last = min(last, max(a, b))
            return first <= last
        }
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
