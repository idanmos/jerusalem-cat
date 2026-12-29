import Foundation

/// What the fingers ask for. Written by TouchPad, read once a picture by Game.
@MainActor
final class Hands {
    var stick = V2.zero          // right, down; up to 1 long
    var jumping = false
    private var press = false
    private var dragged = V2.zero

    func jump() { press = true; jumping = true }
    func drag(_ d: V2) { dragged += d }
    func takePress() -> Bool { defer { press = false }; return press }
    func takeDrag() -> V2 { defer { dragged = .zero }; return dragged }
    func letGo() { stick = .zero; jumping = false; press = false; dragged = .zero }
}
