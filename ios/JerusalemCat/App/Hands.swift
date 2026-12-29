import Foundation

/// What the fingers ask for. Written by TouchPad, read once a picture by Game.
@MainActor
final class Hands {
    var stick = V2.zero          // right, down; up to 1 long
    var jumping = false
    private var press = false
    private var dragged = V2.zero
    var down = false             // a finger that went down and stays: slower on a roof, a dive in the air
    private var strokes: [V2] = []

    func jump() { press = true; jumping = true }
    func drag(_ d: V2) { dragged += d }
    func takePress() -> Bool { defer { press = false }; return press }
    func takeDrag() -> V2 { defer { dragged = .zero }; return dragged }
    func stroke(_ d: V2) { strokes.append(d) }
    func takeStrokes() -> [V2] { defer { strokes.removeAll() }; return strokes }
    func letGo() { stick = .zero; jumping = false; press = false; down = false; dragged = .zero; strokes.removeAll() }
}
