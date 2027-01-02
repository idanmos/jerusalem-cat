import Foundation
import RealityKit

/// What is on now: the free roaming, or a course. Game owns one at a time, moves it, looks through its eye and shows its numbers.
@MainActor
protocol Stage: AnyObject {
    var root: Entity { get }
    var hud: Hud { get }
    var eye: Eye { get }
    var aspect: Float { get set }                        // the width of the picture through its height; it changes when the phone is turned
    /// a line for the middle of the screen, once
    func takeWord() -> (line: String, seconds: Float)?
    /// one picture. `lean` is how the phone is tilted, if it steers
    func update(_ dt: Float, _ hands: Hands, lean: V2?)
    func act()
}

struct Eye {
    var position = V3.zero, target = V3(0, 0, -1), tilt: Float = 0, field: Float = 62
    var cat: Float = 0 // how far away it is: what stands before it opens up

    /// Where a point lies from the middle of the picture, right and down, with the edges at 1.
    /// Out of the picture it is measured by angles, so that it also holds behind the eye.
    func seen(_ p: V3, aspect: Float) -> V2 {
        let ahead = simd_normalize(target - position), side = simd_normalize(simd_cross(ahead, [0, 1, 0])), up = simd_cross(side, ahead), d = p - position
        let x = simd_dot(d, side), y = -simd_dot(d, up), z = simd_dot(d, ahead), tall = tan(field * .pi / 360), wide = tall * aspect
        if z > 0.05 { let at = V2(x / (z * wide), y / (z * tall)); if max(abs(at.x), abs(at.y)) <= 1 { return at } }
        let at = V2(atan2(x, z) / atan(wide), atan2(y, simd_length(V2(x, z))) / atan(tall)), far = max(abs(at.x), abs(at.y))
        return far > 1 ? at : at / max(far, 1e-4) * 1.001
    }
}

/// The arrow to what comes next: which picture it wears, and where its target lies from the middle of the screen (Eye.seen).
struct Mark: Equatable {
    typealias Kind = Guide.Kind
    let kind: Kind, at: V2
    var inside: Bool { max(abs(at.x), abs(at.y)) <= 1 }
}

/// The numbers on the screen
struct Hud: Equatable {
    var poms = 0, kittens = 0, golden = false            // one bit for each kitten
    var allPoms: Int?                                    // free roaming: how many there are
    var use: Antics.Kind?                                // and what the button does now, a meow if nothing
    var courtyard: Courtyard.Cue?                        // the way to the kitten in words, for a player who listens
    var near = false                                     // a jump now would land on something
    var calls = 0, call = V2.zero                        // the meows so far, and where the last came from (Eye.seen)
    var run: Run?
    var hint: Lesson.Hint?                               // what the lesson shows now
    /// Sprint timing is quantized to tenths to avoid redrawing the HUD every frame.
    struct Run: Equatable {
        /// Next action for the daytime market sprint.
        var marketCue: Sprint.MarketCue? = nil
        var detour: Sprint.Detour? = nil, tenths: Int? = nil, bonus = 0, hearts = 3, lanterns = 0, allLanterns = 0, worth = 1, streak = 0, warm = 0, way = 0 } // `warm` and `way` in hundredths
}

/// What every stage needs to build its cats.
@MainActor
struct Tools { let world: World, fur: CatFur, feel: Feel }
