import Foundation
import simd

/// The arrow comes when it helps and leaves again. It cannot say whether a player finds it helpful, nor how it looks.
func guide(_ place: Place, _ file: String) throws -> Bool {
    let life = try Life(Data(contentsOf: URL(fileURLWithPath: file).deletingLastPathComponent().appendingPathComponent("Life.json")), place: place)
    let dt: Float = 1 / 60, roof = life.kittens[life.rooftopKitten!].walker.position, step = V3(7.6, 0.4, 5.3)
    var ok = true
    func check(_ name: String, _ passed: Bool, _ note: String = "") { print(passed ? "PASS" : "FAIL", name, note); ok = ok && passed }
    /// Seconds in which something is shown, by kind. A lost kitten calls every three seconds the whole time, as it does in the street.
    func play(_ g: inout Guide, _ seconds: Float, climbing: Bool = false, far: Bool = true, home: V3? = nil, step: V3? = step) -> [Guide.Kind: Float] {
        var shown: [Guide.Kind: Float] = [:], t: Float = 0
        while t < seconds {
            let calls = Int(t / 3) != Int((t + dt) / 3)
            g.update(dt, events: calls ? [.call(roof, kitten: true)] : [], wish: life.wish(from: life.start), step: step, climbing: climbing, far: far, home: home)
            if let goal = g.goal { shown[goal.kind, default: 0] += dt }
            t += dt
        }
        return shown
    }
    var g = Guide()
    let first = play(&g, 39)
    check("standing in the street, nobody meows", first[.kitten] == nil && first[.step, default: 0] < 5.1, "39 s: \(first)")
    let lost = play(&g, 12)
    check("nothing found for 40 s: shown once, for a moment", lost[.kitten, default: 0] > 2.3 && lost.values.reduce(0, +) < 6.6, "12 s: \(lost)")
    g.ask()
    let answer = play(&g, 20)
    check("a meow: the kitten, then the way there, then nothing", abs(answer[.kitten, default: 0] - 2.4) < 0.1 && abs(answer[.step, default: 0] - 4) < 0.1 && g.goal == nil, "20 s: \(answer)")
    let out = play(&g, 10, climbing: true), back = play(&g, 1, climbing: true, far: false)
    check("on the climb, the next step out of the picture", out[.step, default: 0] > 9.3 && back[.step, default: 0] < 0.35, "10 s: \(out), back in it: \(back)")
    var h = Guide(); _ = play(&h, 6, home: life.start, step: nil)
    let quiet = play(&h, 30, home: life.start, step: nil)
    h.ask(); let asked = play(&h, 10, home: life.start, step: nil)
    check("on the way home it is quiet until the player asks", quiet.isEmpty && !asked.isEmpty, "30 s: \(quiet), after a meow: \(asked)")
    return ok
}
