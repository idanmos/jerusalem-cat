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
    var perched: Bool { get }       // sitting in the fork of a tree
    func floor(_ p: V2, below y: Float) -> Float
    func clear(_ p: V3) -> Bool     // is there air at this point, for a tail or a paw?
}
extension Mover {
    var speed: Float { simd_length(V2(velocity.x, velocity.z)) }
    var crouch: Float? { nil }
    var gliding: Bool { false }
    var sits: Bool { false }
    var swing: Float { 0 }
    var haste: Float { 1 }
    var size: Float { 1 }
    var perched: Bool { false }
    func clear(_ p: V3) -> Bool { true }
}

/// Moves the cat: it goes where the thumb points, jumps, and beside a wall a jump becomes a climb up to the roof.
struct Walker: Mover {
    enum State { case ground, air, climb }
    enum Event { case jump, land(Float), climb, top, glide }

    // A real cat: 25 cm at the shoulder, five metres a second at a run. The jump on the run is that of the web game (roam.js):
    // 1.3 metres high, 0.8 seconds long. From standing it is a hop of 75 cm.
    static let run: Float = 4.8, jump: Float = 5.9, hop: Float = 4.5, rise: Float = 13, fall: Float = 17, cape: Float = 2.3
    static let radius: Float = 0.14, step: Float = 0.24, climbing: Float = 3.6, tallest: Float = 14 // step: a stair. Anything taller is hopped onto, so it stays solid for the nose
    static let leap: Float = 1.8           // as high as a real cat gets onto something in one jump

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
    private struct Hop {
        let start, goal: V3
        let compact: Bool, clearance: Float
        var crest: Float? = nil
        let duration: Float, initialYaw: Float, yawChange: Float
        var elapsed: Float = 0
        var settling: Bool { crest == nil && abs(start.y - goal.y) < 0.02 }

        /// Where the feet are, `t` of the way through.
        func at(_ t: Float) -> V3 {
            let travel: Float = settling ? 0 : (compact ? 0.46 : 0.28)
            let horizontal = crest == nil ? smooth(travel, 1, t) : smooth(0.24, 0.87, t)
            let p = start + (goal - start) * horizontal
            let lift = smooth(0, compact ? 0.50 : 0.72, t)
            let extra = clearance * lift * (1 - smooth(0.80, 1, t))
            let y: Float
            if let crest {
                // Lift before crossing the lip, clear the parapet in either direction,
                // then lower the paws only after they are above the destination.
                let up = lerp(start.y, crest, smooth(0, 0.43, t))
                y = lerp(up, goal.y, smooth(0.73, 1, t))
            } else {
                y = lerp(start.y, goal.y, lift) + extra + (settling ? 0 : 0.075 * sin(Float.pi * t))
            }
            return V3(p.x, y, p.z)
        }
    }
    private var activeHop: Hop?
    private var approach = V2.zero
    // The camera can turn during flight. Track the player's unrotated stick.
    private var mountInput: V2?
    private var holdingSeat = false
    private var landingBrake: Float = 0
    private var girth = Walker.radius      // on a sill it keeps closer to the wall, and between a pot and a wall it makes itself thin
    private var jammed = false             // it asks to go and hardly moves
    private var calm = V2(1, 1), last = V3.zero, asks = V2.zero // how much of a step and of a turn it makes, the step and the turn before, and the way it was asked to go
    private var whirl: (from: Float, most: Float)? // what it brushes against turns it no further in one picture, and moves it instead
    private var rest: (at: V2, facing: V2)?, looked = false // where it gathers itself after it stopped
    var mounting: Bool { activeHop != nil }
    private var tree: Place.Tree?          // the tree it climbs, or sits in
    private var descending = false         // down a trunk backwards, as cats do
    /// Sitting in the fork of a tree, looking about.
    var perched: Bool { tree != nil && state == .ground && abs(position.y - (tree!.base + tree!.fork)) < 0.1 }
    var sits: Bool { perched && speed < 0.1 }

    func floor(_ p: V2, below y: Float) -> Float { place.walkingFloor(p, below: y) }
    func clear(_ p: V3) -> Bool { place.depth(p) <= 0.01 }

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
        _ = keepOut() // turning on the spot beside a wall, the nose and the rump stay out of it
    }
    /// People and other cats are solid too: the whole body keeps out of theirs, nose first.
    /// `bodies` is where each stands and how wide it is there (a person about 0.24, a cat about 0.18).
    mutating func keepOut(of bodies: [(V3, Float)]) {
        guard state != .climb else { return }
        for _ in 0..<3 {
            var moved: Float = 0
            for (along, wide) in [(Float(-0.2), Float(0.09)), (0, Walker.radius), (0.21, 0.09)] {
                let ahead = V2(-sin(yaw), -cos(yaw)), end = V2(position.x, position.z) + ahead * along
                for (at, r) in bodies where position.y < at.y + 1.1 && position.y > at.y - 0.6 {
                    let d = end - V2(at.x, at.z), l = simd_length(d), out = r + wide - l
                    guard out > 0 else { continue }
                    // Coincident centres have no normal; choose the cat's side rather than a zero push.
                    let normal = l > 1e-5 ? d / l : V2(-cos(yaw), sin(yaw))
                    let push = normal * out
                    moved = max(moved, out)
                    if along != 0 {
                        let side = V2(-cos(yaw), sin(yaw))
                        yaw += clamp(simd_dot(push, side) / along, -0.35, 0.35) * 0.55
                        position.x += push.x * 0.55; position.z += push.y * 0.55
                    } else { position.x += push.x; position.z += push.y }
                }
            }
            if moved < 0.0005 { break }
        }
        _ = keepOut() // and not into a wall either, for having stepped aside
    }
    /// For a kitten that goes in the hero's steps.
    mutating func shift(by d: V3) { position += d }
    mutating func halt() { velocity = .zero; events.removeAll() }

    /// `wish` is the way to go on the ground, up to 1 long. `held` is whether the jump button is down.
    mutating func move(_ dt: Float, wish: V2, press: Bool, held: Bool, playerStick: V2? = nil) {
        advance(dt, wish: wish, press: press, held: held, playerStick: playerStick, mounting: .assisted)
    }

    /// Direct control requires a fresh jump request for any assisted leap. Ordinary stairs remain walkable.
    /// - Parameters:
    ///   - dt: Simulation step in seconds.
    ///   - wish: World-space direction and speed.
    ///   - press: Jump button down edge.
    ///   - held: Current button state for gliding.
    ///   - stick: Original input before camera rotation.
    mutating func movePlayer(_ dt: Float, wish: V2, press: Bool, held: Bool, stick: V2) {
        advance(dt, wish: wish, press: press, held: held, playerStick: stick, mounting: .onPress)
    }

    /// Followers can negotiate low obstacles independently of the player's jump button.
    private enum MountPolicy { case assisted, onPress }

    /// Integrates both kinds of movement with the same collision solver and landing rules.
    private mutating func advance(_ dt: Float, wish: V2, press: Bool, held: Bool, playerStick: V2?, mounting policy: MountPolicy) {
        events.removeAll(keepingCapacity: true)
        asked = press ? Stick.buffer : max(0, asked - dt)
        let amount = min(1, simd_length(wish)), way = amount > 0.05 ? wish / simd_length(wish) : .zero
        if state == .climb {
            climb(dt, amount: amount, way: way, press: press)
            if perched || mounting, let stick = playerStick, simd_length(stick) > 0.12 {
                mountInput = stick / simd_length(stick)
                holdingSeat = perched
            }
            return
        }

        if let original = mountInput {
            let stick = playerStick ?? .zero
            let magnitude = simd_length(stick)
            if press || magnitude <= 0.12 || simd_dot(stick, original) < 0.70 * magnitude {
                mountInput = nil
                holdingSeat = false
                landingBrake = 0
            }
        }
        if activeHop != nil { advanceHop(dt); return }
        if holdingSeat {
            let y = floor([position.x, position.z], below: position.y + 0.04)
            let here = V2(position.x, position.z)
            let facing = V2(-sin(yaw), -cos(yaw))
            let goesOn = amount > 0.12 && y < place.ground(here) + 0.6 && place.ledges?.surface(here) == nil && stride(from: Float(0.2), through: 0.6, by: 0.1).allSatisfy { abs(floor(here + way * $0, below: y + 0.04) - y) < 0.03 } // along a bench it walks on; high up and on the way to a roof it waits for the thumb
            if !goesOn, abs(y - position.y) < 0.04, perched || place.supportsPaws(at: here, top: y, facing: facing) {
                position.y = y
                velocity = .zero
                return
            }
            holdingSeat = false
            mountInput = nil
            if !goesOn { state = .air } // The object moved or tipped. Lose support immediately.
        }
        // A touch player often releases the stick to tap jump. Aim along the face then.
        let aim = amount > 0.12 ? way : V2(-sin(yaw), -cos(yaw))
        if landingBrake > 0 {
            if press || amount <= 0.12 || simd_dot(aim, approach) < 0.7 {
                landingBrake = 0
            } else {
                landingBrake = max(0, landingBrake - dt)
            }
        }
        if state == .ground, tree == nil, (policy == .assisted && amount > 0.12) || asked > 0, crouch == nil, landingBrake == 0,
           let target = landing(aim, deliberate: asked > 0, standing: amount <= 0.12, player: playerStick != nil) {
            let rise = target.goal.y - position.y
            let direction = atan2(-target.facing.x, -target.facing.y)
            let duration: Float = target.crest == nil
                ? 0.14 + 0.17 * (rise + target.clearance) + lerp(0.15, 0.08, clamp(speed / 4)) * simd_length(target.goal - position) // no run-up, a slower leap
                : 0.35 + 0.14 * abs(rise) + 0.06 * simd_length(target.goal - position) + (target.compact ? 0 : 0.55 * max(0, target.crest! - max(position.y, target.goal.y) - 0.2))
            let hop = Hop(start: position, goal: target.goal, compact: target.compact, clearance: target.clearance,
                          crest: target.crest, duration: duration,
                          initialYaw: yaw, yawChange: turn(from: yaw, to: direction))
            // Out of a narrow gap it goes thin. What stands in the way, like the back of a bench, asks for a real jump.
            if let thin = [min(girth, place.girth([target.goal.x, target.goal.z], at: target.goal.y)), 0.09, 0.06].first(where: { flies(hop, $0) }) {
                girth = thin; activeHop = hop; approach = aim; mountInput = nil
                if target.compact, let stick = playerStick, simd_length(stick) > 0.12 { mountInput = stick / simd_length(stick) }
                state = .air; asked = 0; grace = 0; wall = nil; gliding = false; soar = false
                events.append(.jump)
                advanceHop(dt)
                return
            }
        }
        let grounded = state == .ground
        let pace = Walker.run * (landingBrake > 0 ? 0 : amount) * (gliding ? 1.15 : 1) // the stick curve already shaped amount once (Stick.shaped); a second curve here made half a push crawl
        let grip = ease(grounded ? (amount > 0 ? Stick.accel : Stick.brake) : Stick.air, dt)
        // Stopped on a bench or a wall, it steps back until nothing of it is past the edge.
        let here = V2(position.x, position.z), facing = yaw
        if grounded {
            let full = place.girth(here, at: position.y); var p = position
            if jammed { girth = max(0.09, min(full, girth) - 0.3 * dt) }
            else if girth < full { place.push(&p, radius: full, step: Walker.step, cat: true); if simd_length(p - position) < 0.002 { girth = min(full, girth + 0.3 * dt) } }
            else { girth = full }
        }
        if !grounded || amount > 0.05 || asked > 0 || crouch != nil || tree != nil { rest = nil; looked = false }
        else if !looked, speed < 0.3 { looked = true; if position.y > place.ground(here) + 0.14 { rest = place.rest(from: here, top: position.y, facing: V2(-sin(yaw), -cos(yaw))) } }
        var aimed = way * pace
        // near the end of the place the way out gets slower and slower. The place is a rectangle
        // in its file (Nahlaot joined to the market), so the edge is the nearest side of it.
        let (out, room) = place.edge(here), raised = grounded && room < 3 && position.y > place.ground(here) + 0.14
        if raised { aimed *= lerp(1, clamp(room / 3), clamp(2 * simd_dot(way, out))) } // on a sill it keeps its way, or it would slide off
        if let rest {
            let d = rest.at - here, l = simd_length(d)
            aimed = d / max(l, 0.001) * min(0.6, l * 6)
            yaw += clamp(turn(from: yaw, to: atan2(-rest.facing.x, -rest.facing.y)) * ease(6, dt), -4 * dt, 4 * dt)
        }
        velocity.x += (aimed.x - velocity.x) * grip
        velocity.z += (aimed.y - velocity.z) * grip
        if rest == nil, speed > 0.12 { let want = turn(from: yaw, to: atan2(-velocity.x, -velocity.z)); yaw += clamp(want * ease(grounded ? Stick.turn : 5, dt), -(grounded ? Stick.turnCap : 5) * dt, (grounded ? Stick.turnCap : 5) * dt) } // capped: the body swings round, it never snaps

        if grounded, !place.carries(here, at: position.y), astride == nil, let off = place.slip(here, at: position.y, facing: V2(-sin(yaw), -cos(yaw))) { // the rim of a pot, a gas bottle: off to the nearest side
            let push = (1.3 - simd_dot(V2(velocity.x, velocity.z), off)) * ease(16, dt)
            if push > 0 { velocity.x += off.x * push; velocity.z += off.y * push }
        }

        grace = grounded ? Stick.coyote : max(0, grace - dt)
        // up a tree: a press facing a trunk that would carry it, with its claws as on a wall;
        // and from the fork, a press facing the trunk again is the way down backwards.
        // A press facing away is a jump, down to the ground.
        if asked > 0, grounded, amount > 0.2, let t = tree ?? place.tree(near: V2(position.x, position.z), reach: 0.74) {
            let to = t.at - V2(position.x, position.z), l = max(simd_length(to), 0.01)
            if simd_dot(way, to / l) > 0.35, perched || (tree == nil && l < t.trunk + 0.74 && t.fork > 0.8) {
                // perched requires .ground, so capture it before entering .climb.
                descending = perched
                asked = 0; crouch = nil; state = .climb; gliding = false; soar = false; velocity = .zero
                tree = t; events.append(.climb); return
            }
        }
        if let t = tree, state != .climb, position.y < t.base + t.fork - 0.35 { tree = nil } // it has left the fork
        if asked > 0, let w = wall, w.thing, w.top - position.y <= 0.45, let house = place.wall(behind: position, w.normal) { wall = house } // pots or gas bottles before a house: it climbs past them
        if asked > 0, let wall, amount > 0.2, -simd_dot(way, wall.normal) > 0.35, wall.top - position.y > 0.45, wall.top - position.y < Walker.tallest, place.clear(position, wall.normal, radius: Walker.radius, tall: 0.8, to: wall.top - 0.4) {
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

        let leaving = simd_dot(V2(velocity.x, velocity.z), out)
        if leaving > 0, !raised { let hold = leaving * clamp(1 - room / 3); velocity.x -= out.x * hold; velocity.z -= out.y * hold }

        if velocity.y > 0 { // its head meets a shelf, and its nose or its rump does
            let ahead = V2(-sin(yaw), -cos(yaw)), lid = min(place.lid(here, over: position.y + 0.1), place.lid(here + ahead * 0.25, over: position.y + 0.23, within: 0.05), place.lid(here - ahead * 0.2, over: position.y + 0.23, within: 0.05)) // round the rim of a pot they find their way
            velocity.y = min(velocity.y, max(0, lid - Place.tall - position.y) / dt)
        }

        // in small slices, so that at a run the head never sweeps through a corner between two pictures
        let previousY = position.y, fall = min(0, velocity.y) * dt
        let slices = max(1, min(4, Int((speed * dt / 0.03).rounded(.up))))
        var shove = V2.zero; whirl = (facing, 15 * dt)
        for _ in 0..<slices {
            position += V3(velocity.x, max(0, velocity.y), velocity.z) * (dt / Float(slices))
            wall = place.push(&position, radius: girth, step: Walker.step, cat: true)
            let ends = keepOut()                                    // it stops when its nose is there, not its middle
            wall = wall ?? ends.wall; shove += ends.shove
        }
        let far = gently(from: here, most: (speed + 3) * dt)
        position.y += fall // last, so a roof it falls onto is never taken for a wall
        if let n = wall?.normal { let into = velocity.x * n.x + velocity.z * n.y; if into < 0 { velocity.x -= n.x * into; velocity.z -= n.y * into } }
        // pressed against something and still asking to go that way: slip along it towards the open side,
        // as a cat does, instead of standing nose to the wall
        let pushed = simd_length(shove)
        if grounded, amount > 0.3, pushed > 0.004 {
            let n = shove / pushed
            if simd_dot(way, n) < -0.55 {
                let side = V2(-n.y, n.x), here = V2(position.x, position.z)
                func free(_ p: V2) -> Bool { place.open(p, wide: 0.13) && place.walkingFloor(p, below: position.y + Walker.step) > position.y - 0.3 } // from a sill it does not slip into the street
                let left = free(here + side * 0.45), right = free(here - side * 0.45)
                if left != right { let go = side * (left ? Float(1) : -1); velocity.x += go.x * dt * 7; velocity.z += go.y * dt * 7 }
            }
        }

        whirl = nil
        // it walks off a sill only where the player sends it: neither what shoves it nor its own swing takes it over the edge
        func drop(_ p: V2) -> Bool { place.walkingFloor(p, below: previousY + 0.1) < previousY - 0.3 }
        if grounded, place.carries(here, at: previousY), drop([position.x, position.z]), !drop(here + way * 0.1) {
            let along = here + way * max(0, simd_dot(V2(position.x, position.z) - here, way)); var free = V3(along.x, position.y, along.y)
            place.push(&free, radius: girth, step: Walker.step, cat: true)
            if !drop(along), simd_length(V2(free.x, free.z) - along) < 0.005 { let go = way * max(0, simd_dot(V2(velocity.x, velocity.z), way)); position.x = along.x; position.z = along.y; velocity.x = go.x; velocity.z = go.y }
            else { position.x = here.x; position.z = here.y; yaw = facing }
        }
        // pushed to and fro between two things it comes to rest there, it does not tremble
        let step = V3(position.x - here.x, turn(from: facing, to: yaw), position.z - here.y)
        // A steady stick against two surfaces can alternate which surface wins each frame.
        // Preserve damping while blocked, and release it immediately on steering away.
        let braced = policy == .onPress && grounded && jammed && amount > 0.3 && simd_length(way - asks) < 0.18
        if !braced && (pushed < 0.0005 || simd_length(way - asks) > 0.4 || !place.carries(here, at: previousY)) { calm = V2(1, 1); asks = way } // a new wish, or on its way off a pot
        calm.x = step.x * last.x + step.z * last.z < 0 ? max(0.05, calm.x * 0.6) : min(1, calm.x + 3 * dt)
        calm.y = step.y * last.y < 0 ? max(0.05, calm.y * 0.6) : min(1, calm.y + 3 * dt)
        if braced && (step.x * last.x + step.z * last.z < 0 || step.y * last.y < 0) {
            calm = simd_min(calm, V2(0.12, 0.16))
        }
        if grounded { position.x = here.x + step.x * calm.x; position.z = here.y + step.z * calm.x; yaw = facing + step.y * calm.y }
        last = step
        let slower = simd_length(V2(position.x, position.z) - here) / max(speed * dt, 1e-6)
        if grounded, slower < 1 { velocity.x *= slower; velocity.z *= slower } // in a corner its legs stand still, they do not run on the spot
        jammed = grounded && amount > 0.3 && simd_length(V2(position.x, position.z) - here) < 0.15 * pace * dt

        // A drop from a seat is a fall, never a grounded blend through the edge.
        // At 20 Hz a fast fall can travel 80 cm, beyond the old 50 cm query.
        let ceiling = max(position.y + Walker.step, previousY + 0.02)
        var floor = place.walkingFloor([position.x, position.z], below: ceiling)
        if state == .ground {
            if floor < position.y - 0.05 || !place.carries([position.x, position.z], at: floor), let between = astride { floor = between }
            if floor < position.y - 0.14 {
                state = .air
                velocity.y = 0
            } else {
                // up and down a door step or the edge of a panel paw after paw, and with a slope
                let most = simd_length(V2(position.x, position.z) - here) * 1.2 + 0.9 * dt
                position.y += clamp(floor - position.y, -most, most)
                velocity.y = 0
            }
        } else if velocity.y <= 0, position.y <= floor + 0.02 {
            // A free jump can also arrive here without the assisted takeoff.
            // Catch only a compact surface that the feet crossed from above.
            if let stick = playerStick, previousY >= floor - 0.02,
               let seat = place.furnitureLanding(from: position, approach: aim, deliberate: false, touchdown: floor)
                   ?? (place.supportsPaws(at: [position.x, position.z], top: floor, facing: V2(-sin(yaw), -cos(yaw))) ? nil
                       : place.furnitureLanding(from: position, approach: aim, deliberate: false, touchdown: floor, narrow: true)) {
                let direction = atan2(-seat.facing.x, -seat.facing.y)
                position.y = floor
                if simd_length(stick) > 0.12 { mountInput = stick / simd_length(stick) }
                girth = min(girth, place.girth([seat.goal.x, seat.goal.z], at: floor))
                activeHop = Hop(start: position, goal: seat.goal, compact: true, clearance: 0,
                                duration: 0.14, initialYaw: yaw, yawChange: turn(from: yaw, to: direction))
                events.append(.land(-velocity.y))
                velocity = .zero
                gliding = false; soar = false; wall = nil
                return
            }
            events.append(.land(-velocity.y))
            position.y = min(floor, max(position.y, previousY + max(0.05, min(6 * dt, far * 1.2 + 0.9 * dt)))) // paws on an edge above it: it pulls itself up
            velocity.y = 0; state = .ground; gliding = false; soar = false
        }
    }

    /// Across a narrow gap, as between two panels, it stands on its front and its hind paws, whatever is under its belly.
    private var astride: Float? {
        let way = V2(-sin(yaw), -cos(yaw)), ends = [way, -way].compactMap { end -> Float? in
            [Float(0.12), 0.2].lazy.map { reach -> (y: Float, holds: Bool) in
                let p = V2(position.x, position.z) + end * reach, y = place.walkingFloor(p, below: position.y + 0.1)
                return (y, y > position.y - 0.1 && place.carries(p, at: y))
            }.first { $0.holds }?.y
        }
        return ends.count == 2 ? (ends[0] + ends[1]) / 2 : nil
    }

    /// Resume falling when a follower has lost both central and straddled support.
    mutating func releaseUnsupportedGround() {
        guard state == .ground, !perched, !mounting,
              floor([position.x, position.z], below: position.y + 0.1) < position.y - 0.14,
              astride == nil else { return }
        state = .air
        velocity.y = min(0, velocity.y)
    }

    /// Keeps a follower outside solid edges after a turn or a lateral crowd correction.
    /// - Parameter dt: Simulation interval in seconds.
    mutating func clearFollowerContact(_ dt: Float) {
        guard state == .ground, !perched, !mounting else { return }
        let chest = V3(0, 0.12, 0)
        let back = V3(0, Place.tall, 0)
        guard place.blocked(position + chest), place.blocked(position + back) else { return }
        var clear = position
        place.push(&clear, radius: 0.03, step: Walker.step, cat: true)
        let delta = clear - position
        let length = simd_length(delta)
        guard length > 0.001, floor([clear.x, clear.z], below: position.y + Walker.step) >= position.y - 0.14 else { return }
        position += delta * min(1, 3 * dt / length)
    }

    /// Restores paw height after a follower moves sideways onto a low step.
    /// - Parameter dt: Simulation interval in seconds.
    mutating func settleFollowerStep(_ dt: Float) {
        guard state == .ground, !perched, !mounting else { return }
        let here = V2(position.x, position.z)
        let top = floor(here, below: position.y + Walker.step)
        let rise = top - position.y
        guard rise > 0, rise <= Walker.step, place.carries(here, at: top),
              place.lid(here, over: position.y + Place.tall) >= top + Place.tall else { return }
        position.y += min(rise, 1.8 * dt)
    }

    /// Probe from the front of the body. Reserve ordinary jumps for gaps and tall walls.
    private func landing(_ way: V2, deliberate: Bool, standing: Bool, player: Bool) -> Place.Landing? {
        if player, let landing = place.ledges?.landing(from: position, aim: way, press: deliberate,
                                                      standing: standing, place: place) { return landing }
        if let target = place.furnitureLanding(from: position, approach: way, deliberate: deliberate, speed: speed) {
            return target
        }
        let here = V2(position.x, position.z)
        let ceiling = position.y + (deliberate ? Walker.leap : 0.5)
        // The previous single 38 cm gate missed close seats and let a running
        // chest hit movable furniture before the next low-frame-rate update.
        let side = V2(-way.y, way.x) * 0.055
        let inset = way * 0.09
        let count = deliberate ? 7 + Int((speed * 0.5).rounded()) : 3 // 1.2 m from where it stands, 1.6 m at a run
        let lid = place.lid(here, over: position.y + 0.1)
        for i in 0..<count {
            let p = here + way * (0.16 + Float(i) * 0.18)
            let top = floor(p, below: ceiling)
            guard top > position.y + 0.14, top <= ceiling, top + 0.2 < lid, top < position.y + 1.2 || place.tree(near: p, reach: 0.3) == nil else { continue } // up a tree it climbs
            // As steep as what it lands on: a roof of tiles is probed flat, a panel at its slope.
            let slope = place.tilt(p, at: top), up = simd_dot(slope, inset)
            func flat(_ q: V2, _ within: Float) -> Bool { let more = simd_dot(slope, q - p); return abs(floor(q, below: ceiling + abs(more)) - top - more) < within }
            guard flat(p + side, 0.06), flat(p - side, 0.06), place.carries(p, at: top) else { continue }
            let nose = p + way * 0.30, high = simd_dot(slope, way) * 0.30
            guard !place.blocked([nose.x, top + 0.2 + high, nose.y]),
                  !place.blocked([p.x, top + 0.12, p.y]) else { continue }
            let goal = V3(p.x, top, p.y)
            let deeper = p + inset
            if flat(deeper + inset, 0.05), flat(deeper, 0.05), flat(deeper + side, 0.05), flat(deeper - side, 0.05),
               place.supportsPaws(at: deeper, top: top + up, facing: way),
               !place.blocked([nose.x + inset.x, top + 0.2 + high + up, nose.y + inset.y]) {
                return Place.Landing(goal: V3(deeper.x, top + up, deeper.y), facing: way, compact: false)
            }
            // Prefer support under front and rear paws over the very first lip.
            if flat(p - inset, 0.05), flat(p + inset, 0.05),
               place.supportsPaws(at: p, top: top, facing: way) { return Place.Landing(goal: goal, facing: way, compact: false) }
        }
        if deliberate, let target = place.furnitureLanding(from: position, approach: way, deliberate: true, speed: speed, narrow: true) { return target }
        // In a gap between two things, with no room for the whole cat, it hops out over what stands around it.
        guard jammed || deliberate, !place.room(position) else { return nil }
        var crest = position.y
        for i in 1...12 {
            let p = here + way * (Float(i) * 0.1), top = floor(p, below: ceiling)
            crest = max(crest, top, floor(p + side, below: ceiling), floor(p - side, below: ceiling))
            if i > 2, top > position.y - 0.5, place.carries(p, at: top), place.room([p.x, top, p.y]) {
                return Place.Landing(goal: [p.x, top, p.y], facing: way, compact: false, crest: crest + 0.06)
            }
        }
        return nil
    }

    /// Whether a jump now, this way, would land on something higher or across: the jump button glows. Cheap enough for ten times a second.
    func reaches(_ way: V2) -> Bool {
        guard state == .ground, crouch == nil else { return false }
        var cat = self, low = position.y, left = false // a copy jumps, with a short press, as the real one then would
        for i in 0..<150 {
            cat.move(1 / 60, wish: way, press: i == 0, held: i < 9, playerStick: way)
            if cat.state == .climb { return !cat.descending }
            let p = V2(cat.position.x, cat.position.z), under = cat.floor(p, below: cat.position.y + 0.1)
            low = min(low, under)
            if cat.state == .air { left = true } else if left {
                // on a thing, not farther along the street, however it slopes
                return place.carries(p, at: under) && under > place.ground(p) + 0.14 && (under > position.y + 0.14 || low < min(position.y, under) - Walker.step)
            } else if i > 6 { return false }
        }
        return false
    }

    /// Whether nothing stands in the way of a hop.
    private func flies(_ h: Hop, _ girth: Float) -> Bool {
        stride(from: Float(0), through: 1, by: 0.05).allSatisfy { let p = h.at($0); var q = p; place.push(&q, radius: girth, step: Walker.step, cat: true); return simd_length(q - p) <= 0.02 }
    }

    /// Rise before advancing the chest. Recheck the support in case it moved.
    private mutating func advanceHop(_ dt: Float) {
        guard var h = activeHop else { return }
        h.elapsed += dt
        let t = clamp(h.elapsed / h.duration)
        let p = h.at(t); var next = p
        let goal = V2(h.goal.x, h.goal.z)
        let support = floor(goal, below: h.goal.y + 0.04)
        _ = place.push(&next, radius: girth, step: Walker.step, cat: true)
        let finalYaw = h.initialYaw + h.yawChange
        let unstable = h.compact && !place.supportsPaws(at: goal, top: h.goal.y, facing: V2(-sin(finalYaw), -cos(finalYaw)))
        if unstable || abs(support - h.goal.y) > 0.05 || simd_length(V2(next.x - p.x, next.z - p.z)) > 0.02 {
            activeHop = nil; mountInput = nil; velocity = .zero
            return
        }
        let was = position, line = h.at(clamp((h.elapsed - dt) / h.duration))
        yaw = h.initialYaw + h.yawChange * smooth(0, 0.8, t)
        position = next
        whirl = (yaw, 0); _ = keepOut(); whirl = nil // it turns beside a wall, not through it
        gently(from: [next.x + was.x - line.x, next.z + was.z - line.z], most: 3 * dt) // it sways out and back at three metres a second
        gently(from: [next.x, next.z], most: 3 * max(0, h.duration - h.elapsed))       // and lands where it meant to
        velocity = (position - was) / max(dt, 0.0001)
        activeHop = h
        if t >= 1 {
            position.y = support
            activeHop = nil; state = .ground; velocity = .zero; asked = 0
            // A held approach is one action. Release, turn or jump to leave.
            holdingSeat = h.compact && mountInput != nil
            looked = h.compact // it was set in the middle
            landingBrake = h.compact ? 0 : 0.18
            if !h.settling { events.append(.land(0.8)) }
        }
    }

    /// The whole length of the body stays out of things: the head before the middle and the hind legs behind it.
    /// Round after round, because in a gap narrower than the body one push makes the next; and the body bends:
    /// a head or a rump pushed sideways turns the cat a little, as a real spine does, instead of shoving it whole.
    /// Gives back the wall the head touched, and how far the whole body was shoved.
    private mutating func keepOut() -> (wall: Place.Wall?, shove: V2) {
        var hit: Place.Wall?, shove = V2.zero
        for _ in 0..<3 {
            var moved: Float = 0
            for (part, wide) in [(Float(-0.2), Float(0.09)), (0, girth), (0.21, 0.09)] {   // the head last, since it is what one looks at
                let ahead = V2(-sin(yaw), -cos(yaw))
                var along = part, end = position + V3(ahead.x, 0, ahead.y) * along, free = end
                if let wall = place.push(&free, radius: wide, step: Walker.step, cat: true), along > 0 { hit = wall }
                guard simd_length(free - end) > 1e-5 else { continue }
                // Round a corner or beyond a railing the nose would be pushed to the wrong side: then what is nearer to the middle counts.
                func out(_ q: V3) -> V3 { var r = q; place.push(&r, radius: wide, step: Walker.step, cat: true); return r }
                let to = free - position
                if part != 0, [Float(0.35), 0.7].contains(where: { let q = position + to * $0; return simd_length(out(q) - q) > 0.03 }) {
                    for share in [Float(0.35), 0.7] {
                        let q = position + V3(ahead.x, 0, ahead.y) * (part * share), r = out(q)
                        if simd_length(r - q) > 1e-5 { along = part * share; end = q; free = r; break }
                    }
                }
                let d = V2(free.x - end.x, free.z - end.z)
                moved = max(moved, simd_length(d)); shove += d
                if along != 0 {
                    let side = V2(-cos(yaw), sin(yaw))              // where the head goes when the yaw grows
                    var bend = clamp(simd_dot(d, side) / along, -0.35, 0.35) * 0.55, share: Float = 0.55
                    if let whirl {
                        let so = turn(from: whirl.from, to: yaw), able = clamp(so + bend, min(so, -whirl.most), max(so, whirl.most)) - so
                        if abs(bend) > 1e-4 { share = 1 - 0.45 * able / bend }
                        bend = able
                    }
                    yaw += bend; position.x += d.x * share; position.z += d.y * share
                } else { position.x += d.x; position.z += d.y }
            }
            if moved < 0.0005 { break }
        }
        return (hit, shove)
    }

    /// What it falls or climbs beside moves it aside, never at once. Says how far it went.
    @discardableResult private mutating func gently(from here: V2, most: Float) -> Float {
        let gone = V2(position.x, position.z) - here, far = simd_length(gone)
        if far > most { position.x = here.x + gone.x * most / far; position.z = here.y + gone.y * most / far }
        return min(far, most)
    }

    // up a wall, paw over paw. Pulling away or another press lets go of it
    private mutating func climb(_ dt: Float, amount: Float, way: V2, press: Bool) {
        if let t = tree { climbTree(dt, t, amount: amount, way: way, press: press); return }
        guard let wall else { state = .air; return }
        let n = wall.normal, away = simd_dot(way, n)
        yaw += clamp(turn(from: yaw, to: atan2(n.x, n.y)) * ease(14, dt), -15 * dt, 15 * dt)
        if press && amount > 0.2 && away > -0.2 || amount > 0.3 && away > 0.5 {
            velocity = [n.x * 2.6, 3.6, n.y * 2.6]; state = .air; self.wall = nil; events.append(.jump); return
        }
        if wall.thing, position.y > wall.top - 0.5, landing(-n, deliberate: true, standing: true, player: false) != nil { // the last of a garden wall or a cabinet is a hop onto it, not past it
            state = .ground; asked = Stick.buffer; self.wall = nil; return
        }
        velocity = [0, Walker.climbing, 0]
        if position.y < wall.top - 0.4 { // upright it is closer to the wall than on four legs
            let here = V2(position.x, position.z), move = place.berth(position, n, radius: Walker.radius, tall: 0.8).map { $0 > 0 ? $0 * ease(14, dt) : max($0, -dt * 2) } ?? -dt * 2 // round a sill, and back to the wall
            position.x += n.x * move; position.z += n.y * move
            _ = place.push(&position, radius: Walker.radius, step: Walker.step, cat: true); gently(from: here, most: 3 * dt)
        }
        position.y += Walker.climbing * dt
        if position.y > wall.top - 0.12 { position.y = wall.top - 0.12; velocity = [-n.x * 2, 3, -n.y * 2]; state = .air; self.wall = nil; events.append(.top) }
    }
}

extension Walker {
    // up a trunk to its fork, there to sit and look about; down backwards, or a jump from low down.
    // Sideways on the stick walks it round the trunk.
    private mutating func climbTree(_ dt: Float, _ t: Place.Tree, amount: Float, way: V2, press: Bool) {
        var out = V2(position.x, position.z) - t.at
        let l = simd_length(out)
        out = l > 1e-5 ? out / l : V2(sin(yaw), cos(yaw))
        yaw += clamp(turn(from: yaw, to: atan2(out.x, out.y)) * ease(14, dt), -15 * dt, 15 * dt) // facing the trunk
        if press, amount > 0.2, simd_dot(way, out) > 0.2 {
            velocity = [out.x * 2.2, 2.4, out.y * 2.2]; state = .air; tree = nil; events.append(.jump); return
        }
        let round = simd_dot(way, V2(-out.y, out.x))
        if amount > 0.3, abs(round) > 0.4 {
            let a = round * dt * 1.1 / max(t.trunk, 0.2), c = cos(a), s = sin(a)
            out = [out.x * c - out.y * s, out.x * s + out.y * c]
        }
        let grip = t.at + out * (t.trunk + 0.1)                          // upright, close to the bark
        position.x += (grip.x - position.x) * ease(10, dt)
        position.z += (grip.y - position.z) * ease(10, dt)
        if descending {
            velocity = [0, -1.15, 0]
            position.y -= 1.15 * dt
            if position.y <= t.base + 0.03 {
                position.y = place.ground([position.x, position.z]); state = .ground; tree = nil; descending = false
                velocity = [out.x * 0.7, 0, out.y * 0.7]; events.append(.land(0.4))
            }
        } else {
            velocity = [0, 2.0, 0]
            position.y += 2.0 * dt
            if position.y >= t.base + t.fork - 0.04 {                    // into the fork, and sit
                let seat = t.at + out * 0.12
                activeHop = Hop(start: position, goal: [seat.x, t.base + t.fork, seat.y], compact: true, clearance: 0.04, duration: 0.32, initialYaw: yaw, yawChange: 0)
                state = .air; velocity = .zero; events.append(.top)
            }
        }
    }
}
