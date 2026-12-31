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

struct Eye { var position = V3.zero, target = V3(0, 0, -1), tilt: Float = 0, field: Float = 62 }

/// The numbers on the screen
struct Hud: Equatable {
    var poms = 0, kittens = 0, golden = false            // one bit for each kitten
    var allPoms: Int?                                    // free roaming: how many there are
    var use: Antics.Kind?                                // and what the button does now, a meow if nothing
    var courtyard: Courtyard.Cue?
    var run: Run?
    var hint: Lesson.Hint?                               // what the lesson shows now
    struct Run: Equatable { var hearts = 3, lanterns = 0, allLanterns = 0, worth = 1, streak = 0, warm = 0, way = 0 } // `warm` and `way` in hundredths
}

/// What every stage needs to build its cats.
@MainActor
struct Tools { let world: World, fur: CatFur, feel: Feel }
