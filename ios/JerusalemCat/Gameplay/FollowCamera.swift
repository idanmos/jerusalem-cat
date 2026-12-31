import Foundation
import simd

/// Behind the cat, turning after it without hurry, closer where a house is in the way. The player chooses from how far it looks.
struct FollowCamera {
    enum View: String, Codable, CaseIterable {
        case close, middle, far
        var next: View { switch self { case .close: .middle; case .middle: .far; case .far: .close } }
        /// how far behind a cat that stands and one that runs, in metres
        var back: (stands: Float, runs: Float) { switch self { case .close: (1.45, 2.05); case .middle: (2.3, 2.9); case .far: (3.6, 4.3) } }
        /// how steeply it looks down
        var pitch: Float { switch self { case .close: 0.2; case .middle: 0.25; case .far: 0.33 } }
    }
    var view: View { didSet { held = 0; settling = 1.2 } }
    private(set) var position = V3.zero
    private(set) var target = V3.zero
    private(set) var yaw: Float
    private var pitch: Float
    private var settling: Float = 0    // seconds in which a newly chosen view is taken up, also when the cat stands
    private var height: Float
    private var distance: Float = 1.4
    private var turning: Float = 0
    private var held: Float = 0        // after a finger has turned it, it waits a moment
    private var lead = V2.zero
    private var ahead = V3.zero, step: Float = 0, down = false // on the steps up the wall it also shows the next one
    private var aim: Float = 0         // how far above `height` it looks: up with a jump, so that the cat stays in the picture

    init(behind walker: Walker, _ view: View = .middle) { self.view = view; pitch = view.pitch; distance = view.back.stands; yaw = walker.yaw; height = walker.position.y; update(0, walker) }

    mutating func drag(_ d: V2) {
        guard d != .zero else { return }
        yaw -= d.x * 0.006
        pitch = clamp(pitch + d.y * 0.004, -0.12, 0.9)
        held = 1.6 // seconds that the view stays where the finger left it
    }

    mutating func update(_ dt: Float, _ cat: Walker) {
        let place = cat.place
        let ledge = place.ledges?.surface(V2(cat.position.x, cat.position.z))
        let onFacade = ledge.map { abs($0.height - cat.position.y) < 0.10 } ?? false
        if onFacade, let ledge, ledge.height != step { down = ledge.height < step; step = ledge.height }
        let next = onFacade ? place.ledges?.next(from: cat.position, down: down).map { CourtyardLedges.center($0) - cat.position } : nil
        ahead += ((next ?? .zero) * 0.45 - ahead) * ease(2.5, dt)
        let p = cat.position + ahead, wide: Float = cat.state == .climb ? max(2.2, view.back.stands) : onFacade ? max(3.7, view.back.stands) : lerp(view.back.stands, view.back.runs, clamp(cat.speed / Walker.run)) + (cat.gliding ? 0.6 : 0), eye = height + 0.34 + ahead.y
        func room(_ yaw: Float) -> Float { // how far behind the cat there is air, houses and things and trunks alike
            var t: Float = 0.15
            while t <= wide + 0.2 { if place.blocked([p.x + sin(yaw) * cos(pitch) * t, eye + sin(pitch) * t, p.z + cos(yaw) * cos(pitch) * t]) { return max(0.28, t - 0.22) }; t += 0.07 }
            return wide
        }
        held = max(0, held - dt); settling = max(0, settling - dt)
        var free = room(yaw), want: Float = 0
        if held <= 0 && onFacade {
            // From the alley, the upper and lower neighbors stay in view.
            // A manual drag always takes priority.
            let out = CourtyardLedges.out
            want = clamp(turn(from: yaw, to: atan2(out.x, out.y)) * 2.6, -1.65, 1.65)
            pitch += (0.13 - pitch) * ease(4, dt)
        } else if held <= 0 {
            let d = turn(from: yaw, to: cat.yaw)
            want = sin(d) * (abs(d) > 2.7 ? 0.2 : 1) * clamp(cat.speed / 3) * 1.7
            if free < 1 { let left = room(yaw + 0.7), right = room(yaw - 0.7); if max(left, right) > free { want = want * 0.3 + (left > right ? 1 : -1) * (1 - free) * 1.8 } }
            pitch += ((cat.state == .climb ? -0.1 : view.pitch) - pitch) * (settling > 0 ? ease(5, dt) : ease(0.8, dt) * clamp(cat.speed + (cat.state == .climb ? 3 : 0)))
        }
        turning += (want - turning) * ease(4, dt)
        yaw += turning * dt
        free = min(room(yaw), room(yaw + 0.16) + 0.3, room(yaw - 0.16) + 0.3) // it starts to come closer before the corner is there
        height += (cat.position.y - height) * ease(cat.state == .air ? 3.5 : 8, dt)
        distance = free < distance ? free : lerp(distance, free, ease(settling > 0 ? 5 : 1.8, dt)) // in at once, out gently: never a picture inside a wall
        lead += (V2(cat.velocity.x, cat.velocity.z) * 0.09 - lead) * ease(3, dt)
        aim += ((cat.position.y - height) * 0.6 - aim) * ease(10, dt)
        func put(_ d: Float) -> V3 {
            let lift = clamp((wide - d) / wide) * 0.35 // close to a wall it looks from higher up
            var q = V3(p.x + sin(yaw) * cos(pitch) * d, eye + sin(pitch) * d + lift, p.z + cos(yaw) * cos(pitch) * d)
            q.y = max(q.y, place.ground([q.x, q.z]) + 0.12)
            return q
        }
        position = put(distance)
        while place.blocked(position), distance > 0.14 { distance -= 0.05; position = put(distance) } // the lift and the ground can still push it in
        if place.blocked(position) { position = cat.position + [0, 0.42, 0] } // over the cat's head, where there is always air
        target = [p.x + lead.x - sin(yaw) * 0.35, height + 0.27 + aim + ahead.y, p.z + lead.y - cos(yaw) * 0.35]
    }
}
