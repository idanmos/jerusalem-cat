import simd

/// Where the cat waits when the game opens, and the eye on it: a flat roof over the start, the lanes behind.
enum OpeningShot {
    static let spot = V3(9.4, 7.9, 1.2), yaw: Float = 1.9
    static func eye(_ cat: Walker, time: Float, aspect: Float) -> Eye {
        let sway = sin(time * 0.12) * 0.12, wide = clamp(aspect - 0.46, 0, 1)
        let back = V3(sin(cat.yaw + sway), 0, cos(cat.yaw + sway)), side = V3(back.z, 0, -back.x)
        return Eye(position: cat.position + back * 2.1 + [0, 0.62, 0] + side * wide * 0.5, target: cat.position - back * 0.6 + [0, 0.42, 0] + side * wide * 0.7, field: 52 - 10 * wide)
    }
}
