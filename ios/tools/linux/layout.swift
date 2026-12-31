import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// The buttons of the free roaming on small and large screens, for every way of holding: all of them on the picture, none over another, and the arrow over none of them wherever its target is.
/// This is the layout alone. It does not show how the screen looks, and it cannot tell whether a real thumb is comfortable there.
func layout(_ place: Place, _ file: String) throws -> Bool {
    typealias Edges = Thumbs.Edges
    func both(_ name: String, _ w: CGFloat, _ h: CGFloat, _ upright: Edges, _ lying: Edges) -> [(String, CGSize, Edges)] { [(name, CGSize(width: w, height: h), upright), (name + " on its side", CGSize(width: h, height: w), lying)] }
    let plain = Edges(top: 20), pad = Edges(top: 24, bottom: 20), island = Edges(top: 62, bottom: 34), beside = Edges(left: 62, right: 62, bottom: 21)
    let screens = both("the smallest", 320, 568, plain, Edges()) + both("SE", 375, 667, plain, Edges()) + both("mini", 375, 812, Edges(top: 50, bottom: 34), Edges(left: 50, right: 50, bottom: 21))
        + both("Pro", 402, 874, island, beside) + both("Pro Max", 440, 956, island, beside) + both("iPad mini", 744, 1133, pad, pad) + both("iPad 13", 1032, 1376, pad, pad)
        + [("a third of an iPad", CGSize(width: 375, height: 1133), pad), ("half an iPad", CGSize(width: 507, height: 1032), pad)]
    var bad = 0, held = 0, arrows = 0, fast: CGFloat = 0, where_ = ""
    func fault(_ s: String) { bad += 1; if bad < 20 { print("BAD ", s) } }
    for (name, size, edges) in screens { for buttons in 0...2 { for left in [false, true] { for way in Save.Controls.Way.allCases {
        var controls = Save.Controls(); (controls.way, controls.size, controls.left) = (way, buttons, left)
        let t = Thumbs(size: size, edges: edges, controls: controls), lying = size.width > size.height, low = lying && size.height < 500, id = "\(name), \(way), size \(buttons)\(left ? ", left" : "")"
        held += 1
        // the paw may be at either side, as the language wants it
        let row = edges.top + (low ? 12 : 6), paws = [size.width - edges.right - 42, edges.left + 42].map { CGPoint(x: $0, y: row + 24) }
        var round: [(what: String, at: CGPoint, r: CGFloat)] = [("the meow", t.meow, Thumbs.meow / 2 * t.k), ("the ring", t.ring, Thumbs.ring / 2 * t.k)]
        if !t.free { round.append(("the jump", t.jump, Thumbs.jump / 2 * t.k)) }
        for b in round where b.at.x - b.r < 8 || b.at.x + b.r > size.width - 8 || b.at.y + b.r > size.height - max(8, edges.bottom) { fault("\(id): \(b.what) leaves the picture") }
        for (i, a) in round.enumerated() {
            for b in round.dropFirst(i + 1) where hypot(a.at.x - b.at.x, a.at.y - b.at.y) < a.r + b.r + 8 { fault("\(id): \(a.what) and \(b.what) touch") }
            for p in paws where hypot(a.at.x - p.x, a.at.y - p.y) < a.r + 24 + 8 { fault("\(id): \(a.what) and the paw touch") }
        }
        if !t.free, (t.ring.x < size.width / 2) == left || (t.jump.x < size.width / 2) != left { fault("\(id): a button is at the wrong hand") }
        for words in [CGFloat(0), 78, 130] { for counted in [CGFloat(0), 120, 210] {
            let bar = row + Thumbs.pause, top = words > 0 ? edges.top + (low ? 12 : 68) + words : lying ? edges.top : bar
            let corners = !lying ? [] : [CGRect(x: size.width - 66 - edges.right, y: 0, width: 66 + edges.right, height: bar), CGRect(x: 0, y: 0, width: counted, height: bar)]
            var last: CGPoint?
            for degrees in 0...360 {
                let a = CGFloat(degrees) * .pi / 180, at = t.reach(CGPoint(x: size.width * (0.5 + cos(a)), y: size.height * (0.5 + sin(a))), under: top, clear: corners), r: CGFloat = 31
                arrows += 1
                for b in round where hypot(b.at.x - at.x, b.at.y - at.y) < b.r + r { fault("\(id): the arrow covers \(b.what) at \(at)") }
                if at.x < r || at.x > size.width - r || at.y > size.height - r || at.y < top + r || corners.contains(where: { $0.width > 0 && $0.insetBy(dx: -r, dy: -r).contains(at) }) { fault("\(id): the arrow is over the edge or the words at \(at)") }
                if let last, hypot(at.x - last.x, at.y - last.y) > fast { fast = hypot(at.x - last.x, at.y - last.y); where_ = id }
                last = at
            }
        } }
    } } } }
    if fast > 70 { fault("the arrow rushes") }
    print("\(screens.count) screens, \(held) ways of holding, \(arrows) arrows, \(bad) faults; the arrow moves \(Int(fast)) points at the most while its target goes one degree (\(where_))")
    return bad == 0
}
