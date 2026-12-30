import SwiftUI

/// Where the hands meet the picture.
struct HandsView: View {
    let game: Game
    #if os(macOS)
    @State private var last = CGSize.zero
    /// the keys lead the cat, and the mouse turns the view, as in the browser game
    var body: some View {
        Color.clear.contentShape(.rect).gesture(DragGesture(minimumDistance: 1)
            .onChanged { g in game.hands.drag(V2(Float(g.translation.width - last.width), Float(g.translation.height - last.height))); last = g.translation }
            .onEnded { _ in last = .zero })
    }
    #elseif os(tvOS)
    var body: some View { Color.clear }
    #else
    var body: some View { TouchPad(hands: game.hands, mode: mode, quiet: game.input.inUse) { game.input.touched() } }
    private var mode: TouchPad.Mode {
        if game.site == .roaming { return .roam }
        return switch game.save.steering { case .stick: .stick; case .swipe: .swipe; case .tilt: .tilt }
    }
    #endif
}

#if os(iOS)
import UIKit

/// The whole screen as one touch surface. Right thumb: a stick that appears where it lands. Left thumb: jump. Any finger above them turns the view.
/// Where the cat is led by strokes, short strokes go left, right, up and down, and a touch jumps. Where the phone is tilted, every touch jumps.
struct TouchPad: UIViewRepresentable {
    enum Mode { case roam, stick, swipe, tilt }
    let hands: Hands, mode: Mode, quiet: Bool, touched: () -> Void // quiet: a keyboard or a controller is in use, and nothing is drawn
    func makeUIView(context: Context) -> Pad { let pad = Pad(hands: hands); (pad.touched, pad.quiet, pad.mode) = (touched, quiet, mode); return pad }
    func updateUIView(_ view: Pad, context: Context) { (view.quiet, view.mode) = (quiet, mode) }

    final class Pad: UIView {
        private enum Job { case stick, jump, look }
        private let hands: Hands
        private var jobs: [UITouch: Job] = [:]
        private var home = CGPoint.zero
        private let ring = Pad.disc(144, 0.16), knob = Pad.disc(54, 0.5), button = Pad.disc(86, 0.22)
        private let reach: CGFloat = 64
        private let tick = UIImpactFeedbackGenerator(style: .soft)
        private var full = false
        private var shape = CGSize.zero
        var touched: () -> Void = {}
        var quiet = false { didSet { dress() } }
        var mode = Mode.roam { didSet { dress() } }
        private func dress() { [ring, knob, button].forEach { $0.isHidden = quiet || mode == .swipe || mode == .tilt } }
        // strokes, as swipe.js of the web game
        private var finger: UITouch?, from = CGPoint.zero, last = Stroke.none, pressed = Date.distantPast
        private enum Stroke { case none, left, right, up, down }

        init(hands: Hands) {
            self.hands = hands
            super.init(frame: .zero)
            isMultipleTouchEnabled = true
            let arrow = UIImageView(image: UIImage(systemName: "chevron.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 30, weight: .bold)))
            arrow.tintColor = .white
            arrow.center = CGPoint(x: 43, y: 41)
            button.addSubview(arrow)
            [ring, knob, button].forEach(addSubview)
            isAccessibilityElement = true
            accessibilityLabel = String(localized: "Steering the cat")
        }
        required init?(coder: NSCoder) { fatalError() }

        private static func disc(_ size: CGFloat, _ alpha: CGFloat) -> UIView {
            let v = UIView(frame: CGRect(x: 0, y: 0, width: size, height: size))
            v.backgroundColor = UIColor.white.withAlphaComponent(alpha)
            v.layer.cornerRadius = size / 2
            v.isUserInteractionEnabled = false
            return v
        }

        private var rest: CGPoint { CGPoint(x: bounds.maxX - safeAreaInsets.right - 96, y: bounds.maxY - safeAreaInsets.bottom - room.thumb) }
        private var room: Room { Room(size: bounds.size) }

        override func layoutSubviews() {
            super.layoutSubviews()
            button.center = CGPoint(x: safeAreaInsets.left + 78, y: bounds.maxY - safeAreaInsets.bottom - room.thumb + 12)
            if shape != bounds.size { shape = bounds.size; carry() }
            if !jobs.values.contains(.stick) { ring.center = rest; knob.center = rest }
        }

        /// The phone was turned under the fingers: the same finger is at another point of the picture now, and it goes on as it was.
        private func carry() {
            if let finger { from = finger.location(in: self) }
            guard let thumb = jobs.first(where: { $0.value == .stick })?.key else { return }
            let p = thumb.location(in: self), d = CGPoint(x: knob.center.x - ring.center.x, y: knob.center.y - ring.center.y)
            home = CGPoint(x: p.x - d.x, y: p.y - d.y); ring.center = home; knob.center = p
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            touched()
            if mode == .swipe || mode == .tilt { if finger == nil, let t = touches.first { put(t) }; return }
            for t in touches {
                let p = t.location(in: self), low = p.y > bounds.height * (room.wide ? 0.3 : 0.5) // on a low picture the thumb rests higher
                if low, p.x > bounds.width * 0.5, !jobs.values.contains(.stick) {
                    jobs[t] = .stick; home = p; ring.center = p; knob.center = p; full = false; tick.prepare()
                } else if hypot(p.x - button.center.x, p.y - button.center.y) < (room.big ? 110 : 78) {
                    jobs[t] = .jump; jump(); button.alpha = 0.6
                } else { jobs[t] = .look }
            }
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let finger { if mode == .swipe, touches.contains(finger) { slide(finger.location(in: self)) }; return }
            for t in touches {
                let p = t.location(in: self)
                switch jobs[t] {
                case .stick:
                    var d = CGPoint(x: p.x - home.x, y: p.y - home.y)
                    let l = hypot(d.x, d.y)
                    if l > reach { d.x *= reach / l; d.y *= reach / l }
                    if l > reach * 1.5 { home = CGPoint(x: p.x - d.x * 1.5, y: p.y - d.y * 1.5); ring.center = home } // the ring comes along with a thumb that goes far
                    if (l >= reach) != full { full = l >= reach; if full { tick.impactOccurred(intensity: 0.4) } }
                    knob.center = CGPoint(x: home.x + d.x, y: home.y + d.y)
                    hands.finger.stick = l < 5 ? .zero : V2(Float(d.x / reach), Float(d.y / reach))
                case .look:
                    let q = t.previousLocation(in: self)
                    hands.drag(V2(Float(p.x - q.x), Float(p.y - q.y)))
                default: break
                }
            }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { end(touches) }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { end(touches) }

        // MARK: one finger

        private func put(_ t: UITouch) {
            finger = t; from = t.location(in: self); last = .none
            if mode == .tilt { return hop() }
            // a finger that stays in place this long is no stroke, so the jump need not wait for it to lift
            Task { [weak self] in try? await Task.sleep(for: .seconds(0.075)); if let self, self.finger === t { self.touch() } }
        }
        private func touch() { if last == .none { last = .up; hop() } }
        private func hop() { pressed = Date(); jump() }
        private func jump() { hands.finger.jump = true; hands.press() }
        private func slide(_ p: CGPoint) {
            let x = p.x - from.x, y = p.y - from.y, flat = abs(x) > abs(y), way: Stroke = flat ? (x < 0 ? .left : .right) : y < 0 ? .up : .down
            if max(abs(x), abs(y)) < (way == last ? 60 : 16) { return } // a second stroke in the same direction has to be a clear one
            last = way; from = p
            switch way {
            case .up: hop()
            case .down: hands.finger.jump = false; hands.finger.down = true
            default: hands.stroke([way == .left ? -1 : 1, 0]); tick.impactOccurred(intensity: 0.4)
            }
        }
        private func lift() {
            touch()
            finger = nil; hands.finger.down = false
            // a short touch still makes a full jump
            let t = pressed
            Task { [weak self] in try? await Task.sleep(for: .seconds(max(0, 0.28 + t.timeIntervalSinceNow))); if let self, self.pressed == t, self.finger == nil { self.hands.finger.jump = false } }
        }

        private func end(_ touches: Set<UITouch>) {
            if let finger { if touches.contains(finger) { lift() }; return }
            for t in touches {
                switch jobs.removeValue(forKey: t) {
                case .stick: hands.finger.stick = .zero; UIView.animate(withDuration: 0.2) { self.ring.center = self.rest; self.knob.center = self.rest }
                case .jump: hands.finger.jump = false; button.alpha = 1
                default: break
                }
            }
        }
    }
}
#endif
