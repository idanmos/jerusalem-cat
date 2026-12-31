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

/// The whole screen as one touch surface. Left thumb: a stick that appears where it lands. Right thumb: jump. Any finger above them turns the view.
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
        private let ring = Pad.disc(112, 0.30), knob = Pad.disc(44, 0.92) // read over sky and stone alike; a ghost stick was half the annoyance
        private let leap = UIHostingController(rootView: Leap())
        private var button: UIView { leap.view }
        private let reach: CGFloat = CGFloat(Stick.reach), shown: CGFloat = 0.47 // knob travel: at full push its edge just meets the ring (56 - 22 = 34 = 72 * 0.47)
        private let tick = UIImpactFeedbackGenerator(style: .soft)
        private var full = false
        private var shape = CGSize.zero
        var touched: () -> Void = {}
        var quiet = false { didSet { dress() } }
        var mode = Mode.roam { didSet { if mode != oldValue { cancelTouches() }; dress() } }
        private func dress() { [ring, knob, button].forEach { $0.isHidden = quiet || mode == .swipe || mode == .tilt } }
        // strokes, as swipe.js of the web game
        private var finger: UITouch?, from = CGPoint.zero, last = Stroke.none, pressed = Date.distantPast
        private enum Stroke { case none, left, right, up, down }

        init(hands: Hands) {
            self.hands = hands
            super.init(frame: .zero)
            isMultipleTouchEnabled = true
            button.frame = CGRect(x: 0, y: 0, width: 84, height: 84)
            button.backgroundColor = .clear
            button.isUserInteractionEnabled = false
            leap.safeAreaRegions = []
            [ring, knob, button].forEach(addSubview)
            isAccessibilityElement = true
            accessibilityLabel = String(localized: "Steering \(Name.cat)")
        }
        required init?(coder: NSCoder) { fatalError() }

        private static func disc(_ size: CGFloat, _ alpha: CGFloat) -> UIView {
            let v = UIView(frame: CGRect(x: 0, y: 0, width: size, height: size))
            v.backgroundColor = UIColor(red: 247 / 255, green: 244 / 255, blue: 234 / 255, alpha: alpha) // glazed, as the other buttons in play
            v.layer.cornerRadius = size / 2
            v.layer.borderWidth = 1.5
            v.layer.borderColor = UIColor(red: 24 / 255, green: 62 / 255, blue: 140 / 255, alpha: 0.85).cgColor
            v.layer.shadowColor = UIColor.black.cgColor; v.layer.shadowOpacity = 0.25; v.layer.shadowRadius = 6; v.layer.shadowOffset = CGSize(width: 0, height: 2)
            v.isUserInteractionEnabled = false
            return v
        }
        /// a cat in a leap, on the same glass as the other buttons (Style.swift)
        private struct Leap: View { var body: some View { Drawing.leap.fill(Color.cobalt, style: FillStyle(eoFill: true)).frame(width: 52, height: 52).frame(width: 84, height: 84).glass() } }
        private func press(_ down: Bool) {
            UIView.animate(withDuration: down ? 0.06 : 0.3, delay: 0, usingSpringWithDamping: down ? 1 : 0.5, initialSpringVelocity: 0, options: [.allowUserInteraction, .beginFromCurrentState]) {
                self.button.transform = down ? CGAffineTransform(scaleX: 0.84, y: 0.84) : .identity
            }
        }

        private var rest: CGPoint { CGPoint(x: safeAreaInsets.left + 84, y: bounds.maxY - safeAreaInsets.bottom - room.thumb) }
        private var room: Room { Room(size: bounds.size) }

        override func layoutSubviews() {
            super.layoutSubviews()
            button.center = CGPoint(x: bounds.maxX - safeAreaInsets.right - 74, y: bounds.maxY - safeAreaInsets.bottom - room.thumb)
            if shape != bounds.size { shape = bounds.size; carry() }
            if !jobs.values.contains(.stick) { ring.center = rest; knob.center = rest }
        }

        /// The phone was turned under the fingers: the same finger is at another point of the picture now, and it goes on as it was.
        private func carry() {
            if let finger { from = finger.location(in: self) }
            guard let thumb = jobs.first(where: { $0.value == .stick })?.key else { return }
            let p = thumb.location(in: self), d = CGPoint(x: (knob.center.x - ring.center.x) / shown, y: (knob.center.y - ring.center.y) / shown)
            home = CGPoint(x: p.x - d.x, y: p.y - d.y); ring.center = home; knob.center = CGPoint(x: home.x + d.x * shown, y: home.y + d.y * shown)
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            touched()
            if mode == .swipe || mode == .tilt { if finger == nil, let t = touches.first { put(t) }; return }
            for t in touches {
                let p = t.location(in: self), low = p.y > bounds.height * (room.wide ? 0.3 : 0.5) // on a low picture the thumb rests higher
                if low, p.x < bounds.width * 0.5, !jobs.values.contains(.stick) {
                    jobs[t] = .stick; home = CGPoint(x: min(max(p.x, 60), bounds.width - 60), y: min(max(p.y, 60), bounds.height - 60)); ring.center = home; knob.center = home; full = false; tick.prepare() // the whole ring on the picture
                } else if hypot(p.x - button.center.x, p.y - button.center.y) < (room.big ? 110 : 78) {
                    if !jobs.values.contains(.jump) { jobs[t] = .jump; jump(); press(true) }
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
                    if l > reach { home = CGPoint(x: p.x - d.x, y: p.y - d.y); ring.center = home } // past the edge the base follows, so the thumb stays at the rim and the way never jumps
                    if (l >= reach) != full { full = l >= reach; if full { tick.impactOccurred(intensity: 0.4) } }
                    knob.center = CGPoint(x: home.x + d.x * shown, y: home.y + d.y * shown)
                    hands.finger.stick = Stick.shaped(V2(Float(d.x / reach), Float(d.y / reach)))
                case .look:
                    let q = t.previousLocation(in: self)
                    hands.drag(V2(Float(p.x - q.x), Float(p.y - q.y)))
                default: break
                }
            }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { end(touches) }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let finger, touches.contains(finger) { cancelTouches() } else { end(touches) }
        }

        private func cancelTouches() {
            finger = nil; last = .none; pressed = .distantPast
            jobs.removeAll(); hands.finger = Hands.Held()
            full = false; ring.center = rest; knob.center = rest; press(false)
        }

        // MARK: one finger

        private func put(_ t: UITouch) {
            finger = t; from = t.location(in: self); last = .none
            if mode == .tilt { touch(); return }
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
                case .jump: hands.finger.jump = false; press(false)
                default: break
                }
            }
        }
    }
}
#endif
