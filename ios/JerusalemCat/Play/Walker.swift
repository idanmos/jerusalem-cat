import Foundation
import simd

/// Moves the cat: it goes where the thumb points, jumps, and beside a wall a jump becomes a climb up to the roof.
struct Walker {
    enum State { case ground, air, climb }
    enum Event { case jump, land(Float), climb, top }

    // A real cat: 25 cm at the shoulder, five metres a second at a run, a jump of a metre and a half.
    static let run: Float = 4.8, jump: Float = 5.8, rise: Float = 11, fall: Float = 15
    static let radius: Float = 0.14, step: Float = 0.3, climbing: Float = 3.4, tallest: Float = 14

    let place: Place
    private(set) var position: V3
    private(set) var velocity = V3.zero
    private(set) var yaw: Float            // 0 looks to the north, -z
    private(set) var state = State.ground
    private(set) var events: [Event] = []
    private(set) var wall: Place.Wall?     // the wall it touches, or climbs
    private var asked: Float = 0           // a press waits a moment for the landing
    private var grace: Float = 0           // and is still good a moment after the edge

    var speed: Float { simd_length(V2(velocity.x, velocity.z)) }

    init(place: Place, at start: V2, yaw: Float) {
        self.place = place
        self.yaw = yaw
        position = [start.x, place.ground(start), start.y]
    }

    /// `wish` is the way to go on the ground, up to 1 long. `held` is whether the jump button is down.
    mutating func move(_ dt: Float, wish: V2, press: Bool, held: Bool) {
        events.removeAll(keepingCapacity: true)
        asked = press ? 0.16 : max(0, asked - dt)
        let amount = min(1, simd_length(wish)), way = amount > 0.05 ? wish / simd_length(wish) : .zero
        if state == .climb { climb(dt, amount: amount, way: way, press: press); return }

        let grounded = state == .ground
        let pace = Walker.run * pow(amount, 1.6), grip = ease(grounded ? (amount > 0 ? 9 : 12) : 3.5, dt)
        velocity.x += (way.x * pace - velocity.x) * grip
        velocity.z += (way.y * pace - velocity.z) * grip
        if speed > 0.12 { yaw += turn(from: yaw, to: atan2(-velocity.x, -velocity.z)) * ease(grounded ? 10 : 5, dt) }

        grace = grounded ? 0.12 : max(0, grace - dt)
        if asked > 0, let wall, amount > 0.2, -simd_dot(way, wall.normal) > 0.35, wall.top - position.y > 1.3, wall.top - position.y < Walker.tallest {
            asked = 0; state = .climb; velocity = .zero; events.append(.climb); return
        }
        if asked > 0, grace > 0 { asked = 0; grace = 0; velocity.y = Walker.jump; state = .air; events.append(.jump) }
        if state == .air { velocity.y = max(-14, velocity.y - (velocity.y > 0 ? Walker.rise * (held ? 1 : 1.7) : Walker.fall) * dt) }

        // near the end of the piece the way out gets slower and slower
        let far = simd_length(V2(position.x, position.z)), out = V2(position.x, position.z) / max(far, 0.01), leaving = simd_dot(V2(velocity.x, velocity.z), out)
        if leaving > 0 { let hold = leaving * clamp(1 - (Place.reach - far) / 3); velocity.x -= out.x * hold; velocity.z -= out.y * hold }

        position += velocity * dt
        wall = place.push(&position, radius: Walker.radius, step: Walker.step)
        if let n = wall?.normal { let into = velocity.x * n.x + velocity.z * n.y; if into < 0 { velocity.x -= n.x * into; velocity.z -= n.y * into } }

        let floor = place.floor([position.x, position.z], below: position.y + Walker.step)
        if state == .ground {
            if floor < position.y - Walker.step { state = .air; velocity.y = 0 } else { position.y = lerp(position.y, floor, ease(18, dt)); velocity.y = 0 }
        } else if velocity.y <= 0, position.y <= floor + 0.02 {
            events.append(.land(-velocity.y))
            position.y = floor; velocity.y = 0; state = .ground
        }
    }

    // up a wall, paw over paw. Pulling away or another press lets go of it
    private mutating func climb(_ dt: Float, amount: Float, way: V2, press: Bool) {
        guard let wall else { state = .air; return }
        let n = wall.normal, away = simd_dot(way, n)
        yaw += turn(from: yaw, to: atan2(n.x, n.y)) * ease(14, dt)
        if press && amount > 0.2 && away > -0.2 || amount > 0.3 && away > 0.5 {
            velocity = [n.x * 2.6, 3.6, n.y * 2.6]; state = .air; self.wall = nil; events.append(.jump); return
        }
        velocity = [0, Walker.climbing, 0]
        position.y += Walker.climbing * dt
        if position.y > wall.top - 0.12 { position.y = wall.top - 0.12; velocity = [-n.x * 1.9, 2.6, -n.y * 1.9]; state = .air; self.wall = nil; events.append(.top) }
    }
}
