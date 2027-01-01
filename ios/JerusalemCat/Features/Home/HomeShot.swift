import Foundation
import simd

/// Both cats home, seen from low down before them (HomeScene).
extension HomeScene {
    /// Where the words are before the screen has told it: below on a phone that is held upright, and beside the cats on its side.
    static func free(_ aspect: Float) -> Free {
        let aside: Float = Bundle.main.preferredLocalizations.first == "he" ? -1 : 1 // the words stand where one begins to read
        return aspect < 1 ? Free(middle: [0, -0.25], half: [1, 0.5]) : Free(middle: [0.46 * aside, 0.05], half: [0.46, 0.85])
    }
    func eye(from now: Eye, over s: Float, around at: V3, aspect: Float, free: Free?) -> Eye {
        let v = view(aspect, free ?? HomeScene.free(aspect), from: View(position: now.position, target: now.target, field: now.field), over: s, around: at)
        return Eye(position: v.position, target: v.target, field: v.field)
    }
}
