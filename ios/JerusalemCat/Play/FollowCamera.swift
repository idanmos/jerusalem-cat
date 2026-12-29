import Foundation
import simd

/// Behind the cat and low, turning after it without hurry, closer where a house is in the way.
struct FollowCamera {
    private(set) var position = V3.zero
    private(set) var target = V3.zero
    private(set) var yaw: Float
    private var pitch: Float = 0.2
    private var height: Float
    private var distance: Float = 1.4
    private var turning: Float = 0
    private var held: Float = 0        // after a finger has turned it, it waits a moment
    private var lead = V2.zero
    private var aim: Float = 0         // how far above `height` it looks: up with a jump, so that the cat stays in the picture

    init(behind walker: Walker) { yaw = walker.yaw; height = walker.position.y; update(0, walker) }

    mutating func drag(_ d: V2) {
        guard d != .zero else { return }
        yaw -= d.x * 0.006
        pitch = clamp(pitch + d.y * 0.004, -0.12, 0.9)
        held = 1.6 // seconds that the view stays where the finger left it
    }

    mutating func update(_ dt: Float, _ cat: Walker) {
        let p = cat.position, wide: Float = cat.state == .climb ? 2.2 : lerp(1.45, 2.05, clamp(cat.speed / Walker.run)), eye = height + 0.34
        let place = cat.place
        func room(_ yaw: Float) -> Float { // how far behind the cat there is air
            var t: Float = 0.2
            while t <= wide + 0.2 { if place.solid([p.x + sin(yaw) * cos(pitch) * t, eye + sin(pitch) * t, p.z + cos(yaw) * cos(pitch) * t]) { return max(0.3, t - 0.25) }; t += 0.1 }
            return wide
        }
        held = max(0, held - dt)
        var free = room(yaw), want: Float = 0
        if held <= 0 {
            let d = turn(from: yaw, to: cat.yaw)
            want = sin(d) * (abs(d) > 2.7 ? 0.2 : 1) * clamp(cat.speed / 3) * 1.7
            if free < 1 { let left = room(yaw + 0.7), right = room(yaw - 0.7); if max(left, right) > free { want = want * 0.3 + (left > right ? 1 : -1) * (1 - free) * 1.8 } }
            pitch += ((cat.state == .climb ? -0.1 : 0.2) - pitch) * ease(0.8, dt) * clamp(cat.speed + (cat.state == .climb ? 3 : 0))
        }
        turning += (want - turning) * ease(4, dt)
        yaw += turning * dt
        free = min(room(yaw), room(yaw + 0.16) + 0.3, room(yaw - 0.16) + 0.3) // it starts to come closer before the corner is there
        height += (p.y - height) * ease(cat.state == .air ? 3.5 : 8, dt)
        distance = lerp(distance, free, ease(free < distance ? 16 : 1.8, dt))
        lead += (V2(cat.velocity.x, cat.velocity.z) * 0.09 - lead) * ease(3, dt)
        aim += ((p.y - height) * 0.6 - aim) * ease(10, dt)
        let lift = clamp((wide - distance) / wide) * 0.35 // close to a wall it looks from higher up
        position = [p.x + sin(yaw) * cos(pitch) * distance, eye + sin(pitch) * distance + lift, p.z + cos(yaw) * cos(pitch) * distance]
        position.y = max(position.y, place.ground([position.x, position.z]) + 0.12)
        target = [p.x + lead.x - sin(yaw) * 0.35, height + 0.27 + aim, p.z + lead.y - cos(yaw) * 0.35]
    }
}
