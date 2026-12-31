import Foundation
import simd

/// What a body needs to know of a cat to be drawn. All of it is measured as if the cat had its real size; `size` says how much larger it is shown.
protocol Mover {
    var position: V3 { get }
    var velocity: V3 { get }
    var yaw: Float { get }
    var state: Walker.State { get }
    var events: [Walker.Event] { get }
    var gliding: Bool { get }
    var crouch: Float? { get }
    var sits: Bool { get }          // sits at once, without waiting
    var swing: Float { get }        // leans to a side, as in a basket
    var haste: Float { get }        // a gallop begins at a lower speed when this is more than 1
    var size: Float { get }
    func floor(_ p: V2, below y: Float) -> Float
}
extension Mover {
    var speed: Float { simd_length(V2(velocity.x, velocity.z)) }
    var crouch: Float? { nil }
    var gliding: Bool { false }
    var sits: Bool { false }
    var swing: Float { 0 }
    var haste: Float { 1 }
    var size: Float { 1 }
}

/// Moves the cat: it goes where the thumb points, jumps, and beside a wall a jump becomes a climb up to the roof.
struct Walker: Mover {
    enum State { case ground, air, climb }
    enum Event { case jump, land(Float), climb, top, glide }

    // A real cat: 25 cm at the shoulder, five metres a second at a run. The jump on the run is that of the web game (roam.js):
    // 1.3 metres high, 0.8 seconds long. From standing it is a hop of 75 cm.
    static let run: Float = 4.8, jump: Float = 5.9, hop: Float = 4.5, rise: Float = 13, fall: Float = 17, cape: Float = 2.3
    static let radius: Float = 0.14, step: Float = 0.24, climbing: Float = 3.6, tallest: Float = 14

    let place: Place
    private(set) var position: V3
    private(set) var velocity = V3.zero
    private(set) var yaw: Float            // 0 looks to the north, -z
    private(set) var state = State.ground
    private(set) var gliding = false       // the kerchief is open like a cape
    private(set) var events: [Event] = []
    private(set) var wall: Place.Wall?     // the wall it touches, or climbs
    private var asked: Float = 0           // a press waits a moment for the landing
    private(set) var crouch: Float?        // seconds until the legs push off
    private var grace: Float = 0           // and is still good a moment after the edge
    private var soar = false               // a second press, in the air: it glides until it lands

    func floor(_ p: V2, below y: Float) -> Float { place.floor(p, below: y) }

    init(place: Place, at start: V2, yaw: Float) { self.init(place: place, on: [start.x, place.ground(start), start.y], yaw: yaw) }
    init(place: Place, on start: V3, yaw: Float) {
        self.place = place
        self.yaw = yaw
        position = [start.x, place.floor([start.x, start.z], below: start.y + 0.5), start.z]
    }

    /// Stands still and quietly turns to a side, and to a place if there is one.
    mutating func settle(_ dt: Float, at p: V2? = nil, yaw to: Float) {
        yaw += turn(from: yaw, to: to) * ease(7, dt)
        if let p { position.x += (p.x - position.x) * ease(8, dt); position.z += (p.y - position.z) * ease(8, dt) }
    }
    /// For a kitten that goes in the hero's steps.
    mutating func shift(by d: V3) { position += d }
    mutating func halt() { velocity = .zero; events.removeAll() }

    /// `wish` is the way to go on the ground, up to 1 long. `held` is whether the jump button is down.
    mutating func move(_ dt: Float, wish: V2, press: Bool, held: Bool) {
        events.removeAll(keepingCapacity: true)
        asked = press ? 0.16 : max(0, asked - dt)
        let amount = min(1, simd_length(wish)), way = amount > 0.05 ? wish / simd_length(wish) : .zero
        if state == .climb { climb(dt, amount: amount, way: way, press: press); return }

        let grounded = state == .ground
        let pace = Walker.run * pow(amount, 1.6) * (gliding ? 1.15 : 1), grip = ease(grounded ? (amount > 0 ? 9 : 12) : 3.5, dt)
        velocity.x += (way.x * pace - velocity.x) * grip
        velocity.z += (way.y * pace - velocity.z) * grip
        if speed > 0.12 { yaw += turn(from: yaw, to: atan2(-velocity.x, -velocity.z)) * ease(grounded ? 10 : 5, dt) }

        grace = grounded ? 0.12 : max(0, grace - dt)
        if asked > 0, let wall, amount > 0.2, -simd_dot(way, wall.normal) > 0.35, wall.top - position.y > 0.8, wall.top - position.y < Walker.tallest {
            asked = 0; crouch = nil; state = .climb; gliding = false; soar = false; velocity = .zero; events.append(.climb); return
        }
        if asked > 0, grace > 0, crouch == nil { asked = 0; crouch = grounded ? lerp(0.075, 0.03, clamp(speed / 3)) : 0 }
        if let left = crouch { // it gathers itself, then the legs push
            crouch = left - dt
            if left - dt <= 0 { crouch = nil; grace = 0; velocity.y = lerp(Walker.hop, Walker.jump, clamp(max(speed, amount * 3) / 2.4)); state = .air; events.append(.jump) }
        }
        if state != .air { soar = false; gliding = false } else {
            // as on a course: the button held while the cat falls, or a second press in the air. A jump on level ground (1.3 m) is too low for holding to open the cape
            let high = position.y - place.floor([position.x, position.z], below: position.y + 0.1), was = gliding
            if press, !grounded, crouch == nil, high > 0.7 { soar = true }
            gliding = (soar || held && (was || high > 1.5)) && velocity.y < -1.2
            if gliding, !was { events.append(.glide) }
            velocity.y -= (velocity.y > 0 ? Walker.rise * (held ? 1 : 1.35) : Walker.fall) * dt
            if gliding { velocity.y = max(velocity.y, lerp(velocity.y, -Walker.cape, ease(8, dt))) }
            velocity.y = max(velocity.y, -16)
        }

        // near the end of the place the way out gets slower and slower. The place is a rectangle
        // in its file (Nahlaot joined to the market), so the edge is the nearest side of it.
        let (out, room) = place.edge([position.x, position.z]), leaving = simd_dot(V2(velocity.x, velocity.z), out)
        if leaving > 0 { let hold = leaving * clamp(1 - room / 3); velocity.x -= out.x * hold; velocity.z -= out.y * hold }

        position += velocity * dt
        wall = place.push(&position, radius: Walker.radius, step: Walker.step)
        let ends = keepOut()                                        // it stops when its nose is there, not its middle
        wall = wall ?? ends
        if let n = wall?.normal { let into = velocity.x * n.x + velocity.z * n.y; if into < 0 { velocity.x -= n.x * into; velocity.z -= n.y * into } }

        let floor = place.floor([position.x, position.z], below: position.y + Walker.step)
        if state == .ground {
            if floor < position.y - Walker.step { state = .air; velocity.y = 0 } else { position.y = lerp(position.y, floor, ease(18, dt)); velocity.y = 0 }
        } else if velocity.y <= 0, position.y <= floor + 0.02 {
            events.append(.land(-velocity.y))
            position.y = floor; velocity.y = 0; state = .ground; gliding = false; soar = false
        }
    }

    /// The whole length of the body stays out of things: the head before the middle and the hind legs behind it.
    private mutating func keepOut() -> Place.Wall? {
        var hit: Place.Wall?
        for (along, wide) in [(Float(-0.2), Float(0.09)), (0.21, 0.09)] {   // the head last, since it is what one looks at
            let end = position + V3(-sin(yaw), 0, -cos(yaw)) * along
            var free = end
            if let wall = place.push(&free, radius: wide, step: Walker.step), along > 0 { hit = wall }
            position.x += free.x - end.x; position.z += free.z - end.z
        }
        _ = place.push(&position, radius: Walker.radius, step: Walker.step) // and never the middle, however narrow it is
        return hit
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
        if position.y < wall.top - 0.4 { // upright it is closer to the wall than on four legs
            position.x -= n.x * dt * 2; position.z -= n.y * dt * 2
            _ = place.push(&position, radius: Walker.radius, step: Walker.step)
        }
        position.y += Walker.climbing * dt
        if position.y > wall.top - 0.12 { position.y = wall.top - 0.12; velocity = [-n.x * 2, 3, -n.y * 2]; state = .air; self.wall = nil; events.append(.top) }
    }
}
