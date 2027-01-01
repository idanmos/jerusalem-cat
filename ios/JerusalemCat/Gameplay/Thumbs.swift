import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// Where the thumbs meet this screen, in points of the whole picture. The touches, the buttons, the arrow that keeps clear of them and the settings all ask here.
struct Thumbs: Equatable {
    struct Edges: Equatable { var left: CGFloat = 0, right: CGFloat = 0, top: CGFloat = 0, bottom: CGFloat = 0 }
    var size: CGSize, edges = Edges(), controls = Save.Controls()
    var bare = false                                               // no fingers: a Mac or a television, and only the small button is there

    static let jump: CGFloat = 92, ring: CGFloat = 112, meow: CGFloat = 60, pause: CGFloat = 48, gap: CGFloat = 18
    static func scale(_ size: Int) -> CGFloat { [0.83, 1, 1.17][size] }
    var k: CGFloat { Thumbs.scale(controls.size) }
    /// both ways of one hand: hold and touch anywhere, and no jump button
    var free: Bool { controls.way != .two }
    private var big: Bool { min(size.width, size.height) >= 600 }  // held by the middle of its sides, as in Room
    private var low: CGFloat { max(edges.bottom + 16, 30) }        // the lowest that a thumb reaches with ease
    private var upright: Bool { size.width < size.height }

    /// The sides are those of the hands, in any language. Beside the island the corners are free, so there it may lie nearer to the edge.
    private func x(_ in_: CGFloat, right: Bool) -> CGFloat {
        let edge = right ? edges.right : edges.left, off = (edge > 30 ? edge - 22 : edge) + in_
        return right ? size.width - off : off
    }
    var jump: CGPoint { CGPoint(x: x(20 + Thumbs.jump / 2 * k, right: !controls.left), y: size.height - (big ? min(210, size.height * 0.18) : low + Thumbs.jump / 2 * k)) }
    var meow: CGPoint {
        if bare { return CGPoint(x: x(20 + Thumbs.meow / 2, right: true), y: size.height - low - Thumbs.meow / 2) }
        return CGPoint(x: jump.x, y: jump.y - (Thumbs.jump / 2 + Thumbs.gap / k + Thumbs.meow / 2) * k)
    }
    func isJump(_ p: CGPoint) -> Bool { hypot(p.x - jump.x, p.y - jump.y) < (big ? 110 : 78) }
    /// where the stick rests until a thumb comes down
    var ring: CGPoint {
        let r = Thumbs.ring / 2 * k
        return CGPoint(x: free && upright ? size.width / 2 : x(44 + r, right: controls.left), y: size.height - (big ? min(210, size.height * 0.18) : low + 2 + r))
    }

    // MARK: the arrow

    /// What the thumbs and their buttons cover, each out to its corner of the picture, and on a picture on its side the whole of its height: there an arrow would slip over them and back
    private var hands: [CGRect] {
        func corner(_ p: CGPoint, _ r: CGFloat, from top: CGFloat) -> CGRect { p.x < size.width / 2 ? CGRect(x: 0, y: top, width: p.x + r, height: size.height - top) : CGRect(x: p.x - r, y: top, width: size.width - p.x + r, height: size.height - top) }
        let small = corner(meow, bare ? Thumbs.meow / 2 : Thumbs.jump / 2 * k, from: bare || upright ? meow.y - Thumbs.meow / 2 * k : 0)
        if bare { return [small] }
        let r = Thumbs.ring / 2 * k, band = upright && (free || size.width < 600) // and so it would in a gap between the thumbs as narrow as on a phone
        return [small, band ? CGRect(x: 0, y: min(ring.y - r, free ? ring.y : jump.y - Thumbs.jump / 2 * k), width: size.width, height: size.height) : corner(ring, r, from: upright ? ring.y - r : 0)]
    }
    /// From the middle of the picture as far towards `p` as an arrow may go: off the edges, under `top`, and beside the buttons and whatever else is `clear`ed for.
    /// Everything it avoids fills a corner or a whole side, so a target that moves smoothly gives an arrow that does.
    func reach(_ p: CGPoint, under top: CGFloat, clear taken: [CGRect]) -> CGPoint {
        let edge: CGFloat = 52, side = (max(edges.left - 10, 0) + edge, max(edges.right - 10, 0) + edge)
        let frame = CGRect(x: side.0, y: top + edge, width: size.width - side.0 - side.1, height: size.height - top - max(edges.bottom - 10, 0) - 2 * edge)
        let full = (taken + hands).filter { $0.width > 0 && $0.height > 0 }.map { $0.insetBy(dx: -42, dy: -42) }
        func free(_ q: CGPoint) -> Bool { frame.contains(q) && !full.contains { $0.contains(q) } }
        if free(p) { return p }
        // where words or thumbs reach the middle, as on a low picture, it starts between them, and a little away from both so that it does not rush along their sides
        let there = full.filter { $0.minX < size.width / 2 && $0.maxX > size.width / 2 && $0.maxY > size.height }.map(\.minY).reduce(frame.maxY, min)
        let middle = CGPoint(x: size.width / 2, y: min(max(size.height / 2, frame.minY + 24), max(there - 24, (frame.minY + there) / 2)))
        func part(_ t: CGFloat) -> CGPoint { CGPoint(x: middle.x + (p.x - middle.x) * t, y: middle.y + (p.y - middle.y) * t) }
        var near: CGFloat = 0, far: CGFloat = 1
        for _ in 0..<14 { let t = (near + far) / 2; if free(part(t)) { near = t } else { far = t } }
        return part(near)
    }
}
