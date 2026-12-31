import simd

/// Both cats home, seen from low down before them.
enum HomeShot {
    static func eye(_ cat: Walker, kitten: V3, time: Float, aspect: Float) -> Eye {
        let middle = (cat.position + kitten) / 2 + [0, 0.18, 0], turn = cat.yaw + .pi * 0.82 + sin(time * 0.15) * 0.1
        var at = middle + V3(sin(turn), 0, cos(turn)) * 1.5 + [0, 0.16, 0]
        while cat.place.blocked(at), simd_length(at - middle) > 0.5 { at = middle + (at - middle) * 0.9 }
        return Eye(position: at, target: middle, field: 46)
    }
}
