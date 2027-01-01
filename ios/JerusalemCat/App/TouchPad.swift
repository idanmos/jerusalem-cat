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
    var body: some View {
        TouchPad(hands: game.hands, mode: mode, controls: roaming ? game.controls : Save.Controls(), near: game.hud.near, quiet: game.input.inUse,
                 away: roaming && game.controls.quiet && game.input.idle) { game.input.touched(lifted: $0) }
    }
    private var roaming: Bool { game.site == .roaming }
    private var mode: TouchPad.Mode {
        if roaming { return game.controls.way == .two ? .stick : .hold }
        return switch game.save.steering { case .stick: .stick; case .swipe: .swipe; case .tilt: .tilt }
    }
    #endif
}

#if os(iOS)
import UIKit

/// The whole screen as one touch surface. One thumb: a stick that appears where it lands. The other: jump. Any finger above them turns the view.
/// One hand alone: a finger anywhere is the stick for as long as it is held, a short touch jumps, and a second finger turns the view or jumps.
/// In the runs, where the cat is led by strokes, short strokes go left, right, up and down, and a touch jumps. Where the phone is tilted there, every touch jumps.
struct TouchPad: UIViewRepresentable {
    enum Mode { case stick, hold, swipe, tilt }
    let hands: Hands, mode: Mode, controls: Save.Controls, near: Bool
    let quiet: Bool, away: Bool                 // quiet: a keyboard or a controller is in use, and nothing is drawn. away: the buttons rest until a touch
    let touched: (_ lifted: Bool) -> Void
    func makeUIView(context: Context) -> Pad { let pad = Pad(hands: hands); pad.touched = touched; updateUIView(pad, context: context); return pad }
    func updateUIView(_ view: Pad, context: Context) { (view.quiet, view.mode, view.controls, view.near, view.away) = (quiet, mode, controls, near, away) }

    final class Pad: UIView {
        private enum Job { case stick, jump, look }
        private let hands: Hands
        private var jobs: [UITouch: Job] = [:]
        private var landed: [UITouch: (at: CGPoint, time: TimeInterval)] = [:] // to know a short touch by
        private var home = CGPoint.zero, pull = CGPoint.zero                   // where the stick is held, and how far the thumb is from there
        private let buttons = UIView(), ring = hosted(StickRing()), knob = hosted(StickKnob()), face = hosted(JumpFace()), echo = hosted(TapRing())
        private let reach = CGFloat(Stick.reach)
        private let tick = UIImpactFeedbackGenerator(style: .soft)
        private var full = false, shape = CGSize.zero
        private var shown = false { didSet { if shown != oldValue { dressStick() } } }  // the stick is drawn under the thumb
        private var down = false { didSet { if down != oldValue { dressJump() } } }
        var touched: (Bool) -> Void = { _ in }
        var quiet = false { didSet { if quiet != oldValue { dress() } } }
        var mode = Mode.stick { didSet { if mode != oldValue { cancelTouches(); dress(); setNeedsLayout() } } }
        var controls = Save.Controls() { didSet { if controls != oldValue { cancelTouches(); dress(); setNeedsLayout() } } }
        var near = false { didSet { if near != oldValue { dressJump() } } }
        var away = false { didSet { if away != oldValue { UIView.animate(withDuration: away ? 0.5 : 0.12, delay: 0, options: [.allowUserInteraction, .beginFromCurrentState]) { self.buttons.alpha = self.away ? 0 : 1 } } } }
        // strokes, as swipe.js of the web game
        private var finger: UITouch?, from = CGPoint.zero, last = Stroke.none, pressed = Date.distantPast
        private enum Stroke { case none, left, right, up, down }
        // one hand: the way the cat went before the finger left, for the jump that comes right after
        private var way = V2.zero, left: TimeInterval = 0, keeping = false, turn = 0
        private static let short = 0.22, soon = 0.45, still: CGFloat = 14 // seconds of a short touch, and until the way is forgotten; points that a resting finger moves

        init(hands: Hands) {
            self.hands = hands
            super.init(frame: .zero)
            isMultipleTouchEnabled = true
            buttons.isUserInteractionEnabled = false
            [ring.view, knob.view, face.view].forEach(buttons.addSubview)
            addSubview(buttons)
            echo.view.bounds.size = CGSize(width: 72, height: 72); echo.view.alpha = 0; echo.view.isUserInteractionEnabled = false
            addSubview(echo.view)
            isAccessibilityElement = true
            accessibilityTraits = .allowsDirectInteraction
            accessibilityLabel = String(localized: "Steering \(Name.cat)")
            accessibilityCustomActions = [UIAccessibilityCustomAction(name: String(localized: "Jump")) { [weak self] _ in self?.leap(); return true }]
            dress()
        }
        required init?(coder: NSCoder) { fatalError() }
        private static func hosted<V: View>(_ v: V) -> UIHostingController<V> { let h = UIHostingController(rootView: v); h.safeAreaRegions = []; h.view.backgroundColor = .clear; return h }

        // MARK: what is seen. The looks are in Style

        private var thumbs: Thumbs {
            let e = safeAreaInsets
            return Thumbs(size: bounds.size, edges: .init(left: e.left, right: e.right, top: e.top, bottom: e.bottom), controls: controls)
        }
        private var none: Bool { quiet || mode == .swipe || mode == .tilt }
        private func dress() {
            dressStick(); dressJump()
            accessibilityHint = switch mode { // the words of the settings
            case .stick: controls.left ? String(localized: "Stick on the right, jump on the left") : String(localized: "Stick on the left, jump on the right")
            case .hold: controls.way == .tilt ? String(localized: "Lean the phone, tap to jump") : String(localized: "Hold to walk, tap to jump")
            case .swipe, .tilt: nil
            }
        }
        private func dressStick() {
            let k = thumbs.k
            ring.view.bounds.size = CGSize(width: 128 * k, height: 128 * k); knob.view.bounds.size = CGSize(width: 56 * k, height: 56 * k)
            ring.view.transform = shown ? .identity : CGAffineTransform(scaleX: Thumbs.ring / 128, y: Thumbs.ring / 128) // it grows under the thumb
            ring.view.isHidden = none; knob.view.isHidden = none; knob.view.alpha = shown ? 1 : 0
            ring.rootView = StickRing(held: shown)
        }
        private func dressJump() {
            let size = Thumbs.jump * thumbs.k
            face.view.isHidden = none || mode == .hold; face.view.bounds.size = CGSize(width: size, height: size)
            face.rootView = JumpFace(size: size, down: down, near: near)
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            buttons.frame = bounds
            face.view.center = thumbs.jump
            if shape != bounds.size { // the phone was turned under the fingers: they are at another point of the picture now, and go on as they were
                shape = bounds.size
                if let finger { from = finger.location(in: self) }
                if let p = jobs.first(where: { $0.value == .stick })?.key.location(in: self) { home = CGPoint(x: p.x - pull.x, y: p.y - pull.y) }
            }
            shown ? lay() : rest()
        }
        private func rest() { ring.view.center = thumbs.ring; knob.view.center = thumbs.ring }
        /// The whole ring stays on the picture, and the knob goes less far than the thumb.
        private func lay() {
            let r = 64 * thumbs.k + 4, part = 48 * thumbs.k / reach
            let at = CGPoint(x: min(max(home.x, r), bounds.width - r), y: min(max(home.y, r), bounds.height - r))
            ring.view.center = at; knob.view.center = CGPoint(x: at.x + pull.x * part, y: at.y + pull.y * part)
        }
        private func show() { if !shown { shown = true; lay() } }
        private func hide() {
            guard shown else { return }
            UIView.animate(withDuration: 0.22, delay: 0, options: [.allowUserInteraction, .beginFromCurrentState, .curveEaseOut]) { self.shown = false; self.rest() }
        }

        // MARK: touches

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            defer { touched(false) }
            if mode == .swipe || mode == .tilt { if finger == nil, let t = touches.first { put(t) }; return }
            let thumbs = thumbs
            for t in touches {
                let p = t.location(in: self), free = !jobs.values.contains(.stick)
                let low = p.y > bounds.height * (bounds.width > bounds.height ? 0.3 : 0.5) // on a low picture the thumb rests higher
                landed[t] = (p, t.timestamp)
                if mode == .hold {
                    if free { take(t, p); hold(t.timestamp) } else { jobs[t] = .look }
                } else if low, (p.x < bounds.width / 2) != controls.left, free {
                    take(t, p); show()
                } else if thumbs.isJump(p) {
                    if !jobs.values.contains(.jump) { jobs[t] = .jump; hop(); down = true }
                } else { jobs[t] = .look }
            }
        }
        private func take(_ t: UITouch, _ p: CGPoint) { jobs[t] = .stick; (home, pull, full) = (p, .zero, false); if controls.vibration { tick.prepare() } }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let finger { if mode == .swipe, touches.contains(finger) { slide(finger.location(in: self)) }; return }
            for t in touches {
                let p = t.location(in: self)
                switch jobs[t] {
                case .stick:
                    pull = CGPoint(x: p.x - home.x, y: p.y - home.y)
                    let l = hypot(pull.x, pull.y)
                    if l > reach { pull.x *= reach / l; pull.y *= reach / l; home = CGPoint(x: p.x - pull.x, y: p.y - pull.y) } // past the edge the base follows, so the thumb stays at the rim and the way never jumps
                    let now = Stick.shaped(V2(Float(pull.x / reach), Float(pull.y / reach)))
                    if now != .zero { keeping = false }
                    if !keeping { hands.finger.stick = now }
                    if (l >= reach) != full { full = l >= reach; if full && controls.vibration { tick.impactOccurred(intensity: 0.4) } }
                    if hypot(pull.x, pull.y) > Pad.still { show() }
                    if shown { lay() }
                case .look:
                    let q = t.previousLocation(in: self)
                    hands.drag(V2(Float(p.x - q.x), Float(p.y - q.y)))
                default: break
                }
            }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { end(touches) }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let finger, touches.contains(finger) { cancelTouches() } else { end(touches, cancelled: true) }
        }

        private func cancelTouches() {
            finger = nil; last = .none; pressed = .distantPast; (way, left, keeping) = (.zero, 0, false); turn += 1
            jobs.removeAll(); landed.removeAll(); hands.finger = Hands.Held()
            full = false; shown = false; down = false; rest()
        }

        private func end(_ touches: Set<UITouch>, cancelled: Bool = false) {
            if let finger { if touches.contains(finger) { lift() }; return }
            for t in touches {
                let q = t.location(in: self), first = landed.removeValue(forKey: t) ?? (q, 0)
                let tap = mode == .hold && !cancelled && t.timestamp - first.time < Pad.short && hypot(q.x - first.at.x, q.y - first.at.y) < Pad.still
                switch jobs.removeValue(forKey: t) {
                case .stick where mode == .hold: release(tap, t.timestamp); hide()
                case .stick: hands.finger.stick = .zero; hide()
                case .jump: hands.finger.jump = false; down = false
                case .look where tap: leap()
                default: break
                }
                if tap { ripple(q) }
            }
            if jobs.isEmpty { touched(true) }
        }

        // MARK: one hand

        /// Held, it is a stick, and in the air it holds the cape open. A finger that is back at once lets the cat go on as it went: a run, a lift and a touch are one long leap.
        private func hold(_ now: TimeInterval) {
            turn += 1
            keeping = way != .zero && now - left < Pad.soon
            hands.finger = Hands.Held(stick: keeping ? way : .zero, jump: true)
            after(0.12) { $0.show() }                                                              // a short touch shows no stick
            after(Pad.short) { if $0.keeping { $0.keeping = false; $0.hands.finger.stick = .zero } } // it rests in place
        }
        private func release(_ tap: Bool, _ now: TimeInterval) {
            turn += 1
            if tap {
                if !keeping { way = .zero }
                hands.finger.stick = way
                leap()
                if keeping { after(0.6) { $0.hands.finger.stick = .zero } }                         // about as long as the leap
            } else { way = hands.finger.stick; hands.finger = Hands.Held() }
            left = now; keeping = false
        }
        /// unless another finger comes first
        private func after(_ seconds: Double, _ what: @escaping (Pad) -> Void) {
            let now = turn
            Task { [weak self] in try? await Task.sleep(for: .seconds(seconds)); if let self, self.turn == now { what(self) } }
        }
        /// The picture answers where it was touched.
        private func ripple(_ p: CGPoint) {
            guard let r = echo.view else { return }
            r.layer.removeAllAnimations(); r.center = p; r.alpha = 1; r.transform = CGAffineTransform(scaleX: 0.35, y: 0.35)
            UIView.animate(withDuration: 0.38, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) { r.transform = CGAffineTransform(scaleX: 1.35, y: 1.35); r.alpha = 0 }
        }

        // MARK: jumps, and the strokes of the runs

        private func hop() { pressed = Date(); hands.finger.jump = true; hands.press() }
        /// A short touch still makes a full jump.
        private func leap() { hop(); letGo() }
        private func letGo() {
            let t = pressed
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(max(0, 0.28 + t.timeIntervalSinceNow)))
                if let self, self.pressed == t, self.finger == nil, !(self.mode == .hold && self.jobs.values.contains(.stick)) { self.hands.finger.jump = false }
            }
        }
        private func put(_ t: UITouch) {
            finger = t; from = t.location(in: self); last = .none
            if mode == .tilt { touch(); return }
            // a finger that stays in place this long is no stroke, so the jump need not wait for it to lift
            Task { [weak self] in try? await Task.sleep(for: .seconds(0.075)); if let self, self.finger === t { self.touch() } }
        }
        private func touch() { if last == .none { last = .up; hop() } }
        private func slide(_ p: CGPoint) {
            let x = p.x - from.x, y = p.y - from.y, flat = abs(x) > abs(y), way: Stroke = flat ? (x < 0 ? .left : .right) : y < 0 ? .up : .down
            if max(abs(x), abs(y)) < (way == last ? 60 : 16) { return } // a second stroke in the same direction has to be a clear one
            last = way; from = p
            switch way {
            case .up: hop()
            case .down: hands.finger.jump = false; hands.finger.down = true
            default: hands.stroke([way == .left ? -1 : 1, 0]); if controls.vibration { tick.impactOccurred(intensity: 0.4) }
            }
        }
        private func lift() { touch(); finger = nil; hands.finger.down = false; letGo() }
    }
}
#endif
