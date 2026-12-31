import Foundation
import simd

/// How the loose things are drawn: one that is pushed falls the way it was pushed and lies on its side on the ground, and a cord that swings stays on its arm.
/// It cannot see the shapes themselves: tools/check-models.py holds them to the outlines used here.
func models(_ place: Place, _ file: String) throws -> Bool {
    var good = true
    func check(_ name: String, _ worst: Float, below limit: Float, _ unit: String) { good = good && worst < limit; print("\(worst < limit ? "PASS" : "FAIL") \(name): \(String(format: "%.2f", worst)) \(unit)") }
    let round = (0..<24).map { Float($0) / 24 * 2 * .pi }
    for kind in Loose.Thing.Kind.allCases where !kind.fixed {
        let o = kind.outline
        func ring(_ size: V2, _ up: Float) -> [V3] { o.round ? round.map { [size.x * cos($0), up, size.x * sin($0)] } : [[size.x, up, size.y], [-size.x, up, size.y], [size.x, up, -size.y], [-size.x, up, -size.y]] }
        let foot = ring(o.foot, 0), wide = ring(o.wide, o.up)
        var astray: Float = 0, off: Float = 0, held = 9
        for yaw in [0, -0.6, 1.57, 2.1] as [Float] { for a in round { for angle in stride(from: Float(0), through: 1.35, by: 0.135) {
            var thing = Loose.Thing(kind, .zero, yaw: yaw); (thing.lean, thing.angle) = ([cos(a), sin(a)], angle)
            let (at, turned) = thing.shown, high = (foot + wide).map { (at + turned.act($0)).y }, top = turned.act([0, 1, 0])
            off = max(off, abs(high.min()!))
            if angle > 0.1 { astray = max(astray, acos(min(1, simd_dot(simd_normalize(V2(top.x, top.z)), thing.lean)))) }
            if angle > 1.34 { held = min(held, high.filter { $0 < 0.004 }.count) }
        } } }
        check("a \(kind.rawValue) falls the way it is pushed" + (o.round ? "" : ", on its nearest side"), astray * 57.3, below: o.round ? 1 : 46, "degrees off")
        check("a \(kind.rawValue) keeps to the ground as it tips", off * 100, below: 0.3, "cm off")
        check("a \(kind.rawValue) lies still", o.round ? 2 - Float(held) : 4 - Float(held), below: 0.5, "points short of resting")
    }
    var loose: Float = 0
    for swing in [V2(0.3, 0), V2(0, 0.3), V2(-0.25, 0.2), V2(0.5, -0.4)] { for yaw in [0, 1.57, -0.8] as [Float] {
        var hung = Loose.Hanging(.jug, anchor: [1, 2, 3], length: 0.55, yaw: yaw); hung.swing = swing
        loose = max(loose, simd_length(hung.shown.at + hung.shown.turned.act([0, hung.length, 0]) - hung.anchor))
    } }
    check("a cord that swings ends at its arm", loose * 100, below: 0.1, "cm off")
    return good
}
