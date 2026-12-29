import SwiftUI
import UIKit

/// The whole screen as one touch surface. Right thumb: a stick that appears where it lands. Left thumb: jump. Any finger above them turns the view.
struct TouchPad: UIViewRepresentable {
    let hands: Hands
    func makeUIView(context: Context) -> Pad { Pad(hands: hands) }
    func updateUIView(_ view: Pad, context: Context) {}

    final class Pad: UIView {
        private enum Job { case stick, jump, look }
        private let hands: Hands
        private var jobs: [UITouch: Job] = [:]
        private var home = CGPoint.zero
        private let ring = Pad.disc(120, 0.16), knob = Pad.disc(54, 0.5), button = Pad.disc(86, 0.22)
        private let reach: CGFloat = 52
        private let tick = UIImpactFeedbackGenerator(style: .soft)
        private var full = false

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
            accessibilityLabel = "שליטה בחתול"
        }
        required init?(coder: NSCoder) { fatalError() }

        private static func disc(_ size: CGFloat, _ alpha: CGFloat) -> UIView {
            let v = UIView(frame: CGRect(x: 0, y: 0, width: size, height: size))
            v.backgroundColor = UIColor.white.withAlphaComponent(alpha)
            v.layer.cornerRadius = size / 2
            v.isUserInteractionEnabled = false
            return v
        }

        private var rest: CGPoint { CGPoint(x: bounds.maxX - safeAreaInsets.right - 96, y: bounds.maxY - safeAreaInsets.bottom - 104) }

        override func layoutSubviews() {
            super.layoutSubviews()
            button.center = CGPoint(x: safeAreaInsets.left + 78, y: bounds.maxY - safeAreaInsets.bottom - 92)
            if !jobs.values.contains(.stick) { ring.center = rest; knob.center = rest }
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            for t in touches {
                let p = t.location(in: self), low = p.y > bounds.height * 0.5
                if low, p.x > bounds.width * 0.5, !jobs.values.contains(.stick) {
                    jobs[t] = .stick; home = p; ring.center = p; knob.center = p; full = false; tick.prepare()
                } else if hypot(p.x - button.center.x, p.y - button.center.y) < 78 {
                    jobs[t] = .jump; hands.jump(); button.alpha = 0.6
                } else { jobs[t] = .look }
            }
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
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
                    hands.stick = l < 5 ? .zero : V2(Float(d.x / reach), Float(d.y / reach))
                case .look:
                    let q = t.previousLocation(in: self)
                    hands.drag(V2(Float(p.x - q.x), Float(p.y - q.y)))
                default: break
                }
            }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { end(touches) }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { end(touches) }

        private func end(_ touches: Set<UITouch>) {
            for t in touches {
                switch jobs.removeValue(forKey: t) {
                case .stick: hands.stick = .zero; UIView.animate(withDuration: 0.2) { self.ring.center = self.rest; self.knob.center = self.rest }
                case .jump: hands.jumping = false; button.alpha = 1
                default: break
                }
            }
        }
    }
}
