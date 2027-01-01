import Foundation
import simd

private struct Ground: Decodable { struct House: Decodable { let p: [V2]; let top, rim: Float; let tris: [[V3]] }; let houses: [House]; let solids: [[Float]] }

/// What a player would feel at once: a cat that falls from five to seven metres lands on the flat roof below it at any picture rate, and is not thrown out through the wall;
/// and every seat is reached from some side, by walking at it and pressing the jump. It cannot say how either looks.
func feel(_ place: Place, _ file: String) throws -> Bool {
    let ground = try JSONDecoder().decode(Ground.self, from: Data(contentsOf: URL(fileURLWithPath: file)))
    var ok = true
    for hz in [20, 30, 60, 120] {
        var falls = 0, lost = 0, aside: Float = 0
        for h in ground.houses where h.tris.isEmpty {
            let c = h.p.reduce(V2.zero, +) / Float(h.p.count)
            guard simd_length(c) < 44, Place.inside(h.p, c), Place.nearest(h.p, c).distance > 0.6, abs(place.floor(c, below: h.top + 0.1) - h.top) < 0.02 else { continue }
            for height in stride(from: Float(5), through: 7, by: 0.25) {
                var cat = Walker(place: place, on: [c.x, h.top, c.y], yaw: 0)
                cat.shift(by: [0, height, 0])
                for _ in 0..<(3 * hz) { cat.move(1 / Float(hz), wish: .zero, press: false, held: false) }
                falls += 1; aside = max(aside, simd_length(V2(cat.position.x, cat.position.z) - c))
                if cat.position.y < h.top - 0.1 || cat.state != .ground { lost += 1 } // on a heater or a table up there it may stand
            }
        }
        print(lost == 0 && falls > 0 ? "PASS" : "FAIL", "\(hz) pictures a second: \(falls) falls, \(lost) did not end standing up there, \(aside) m aside at the most")
        ok = ok && lost == 0 && falls > 0
    }
    let seats = ground.solids.filter { $0.count > 4 }
    var never = 0
    for s in seats {
        let c = V2(s[0], s[2]), top = s[1] + s[4]
        let up = (0..<8).contains { k in
            let a = Float(k) * .pi / 4, from = c + V2(sin(a), cos(a)) * 1.3
            guard place.open(from, wide: 0.15) else { return false }
            var cat = Walker(place: place, at: from, yaw: a), t: Float = 0, still: Float = 0, wait: Float = 0
            while t < 8 {
                let d = c - V2(cat.position.x, cat.position.z), l = simd_length(d)
                if l <= s[3] + 0.07, abs(cat.position.y - top) < 0.05, cat.state == .ground { return true }
                still = cat.speed < 0.15 ? still + 1 / 60 : 0; wait -= 1 / 60
                let press = cat.state == .ground && wait <= 0 && top - cat.position.y > 0.14 && (still > 0.1 || l < 0.6)
                if press { wait = 0.5 }
                cat.move(1 / 60, wish: d / max(l, 0.01), press: press, held: false, playerStick: d / max(l, 0.01)); t += 1 / 60
            }
            return false
        }
        if !up { never += 1; print("no way onto the seat at", s[0], s[2]) }
    }
    print(never == 0 && !seats.isEmpty ? "PASS" : "FAIL", "\(seats.count - never) of \(seats.count) places of the benches are reached on foot")
    return ok && never == 0 && !seats.isEmpty
}
