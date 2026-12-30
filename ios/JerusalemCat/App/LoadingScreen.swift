import SwiftUI
import UIKit

/// What is seen while a place opens: the cat flies over the roofs of the Old City. The pictures are drawn by the game itself (tools/linux/preview.cpp).
struct LoadingScreen: View {
    let progress: Double
    @State private var seen = false
    @Environment(\.layoutDirection) private var words
    @Environment(\.verticalSizeClass) private var height
    private var low: Bool { height == .compact } // the phone lies on its side

    var body: some View {
        ZStack {
            LoadingScreen.dawn
            FlyingCat().opacity(seen ? 1 : 0)
            LinearGradient(colors: [.clear, .black.opacity(0.65)], startPoint: .center, endPoint: .bottom)
            VStack(spacing: 12) {
                Text("Jerusalem Cat").font(.system(size: 46)).bold().shadow(color: .black.opacity(0.55), radius: 10, y: 2).frame(maxWidth: .infinity, alignment: !low ? .center : words == .rightToLeft ? .leading : .trailing).padding(.top, low ? 26 : 86).padding(.horizontal, low ? 100 : 0) // beside the tower
                Spacer()
                Text("Jerusalem is waking up").font(.headline)
                GeometryReader { space in
                    Capsule().fill(.white.opacity(0.28))
                        .overlay(alignment: .leading) { Capsule().fill(Color(red: 1, green: 0.76, blue: 0.3)).frame(width: max(6, space.size.width * progress)) }
                }
                .frame(width: 220, height: 6)
                .animation(.easeOut(duration: 0.25), value: progress)
            }
            .padding(.bottom, low ? 32 : 64)
        }
        .ignoresSafeArea()
        .onAppear { withAnimation(.easeOut(duration: 0.35)) { seen = true } }
        .accessibilityLabel("Jerusalem is waking up")
    }

    /// the colour of the launch screen (LaunchColor in the assets), so that nothing flashes
    static let dawn = Color(red: 0.66, green: 0.77, blue: 0.84)
}

/// Three pictures, one behind the other, that move by themselves: Core Animation goes on also while the game is busy opening a place.
private struct FlyingCat: UIViewRepresentable {
    func makeUIView(context: Context) -> Pictures { Pictures() }
    func updateUIView(_ view: Pictures, context: Context) {}

    final class Pictures: UIView {
        private struct Part { let name, kind: String, x, y, width: CGFloat } // `y` of the city is counted from below
        private let stage = CALayer()
        private var lying: Bool?

        init() {
            super.init(frame: .zero)
            clipsToBounds = true
            isUserInteractionEnabled = false
            layer.addSublayer(stage)
        }
        required init?(coder: NSCoder) { fatalError() }

        /// A phone on its side has a picture of its own. Both fill the screen.
        override func layoutSubviews() {
            super.layoutSubviews()
            let wide = bounds.width > bounds.height, canvas = wide ? CGSize(width: 2167, height: 1000) : CGSize(width: 1000, height: 2167)
            CATransaction.begin(); CATransaction.setDisableActions(true)
            if wide != lying { lying = wide; compose(wide, canvas) }
            let k = max(bounds.width / canvas.width, bounds.height / canvas.height)
            stage.setAffineTransform(CGAffineTransform(translationX: bounds.midX - canvas.width / 2 * k, y: bounds.maxY - canvas.height * k).scaledBy(x: k, y: k))
            CATransaction.commit()
        }

        private func compose(_ wide: Bool, _ canvas: CGSize) {
            stage.sublayers = nil
            let parts = wide
                ? [Part(name: "sky_wide", kind: "jpg", x: -116, y: -160, width: 2400), Part(name: "city_wide", kind: "png", x: -46, y: 22, width: 2260), Part(name: "cat", kind: "png", x: 1010, y: 440, width: 560)]
                : [Part(name: "sky", kind: "jpg", x: -170, y: 0, width: 1340), Part(name: "city", kind: "png", x: -40, y: 30, width: 1080), Part(name: "cat", kind: "png", x: 150, y: 1110, width: 640)]
            for (i, p) in parts.enumerated() {
                guard let url = try? Files.url("Loading/" + p.name, p.kind), let picture = UIImage(contentsOfFile: url.path)?.cgImage else { continue }
                let part = CALayer(), high = p.width * CGFloat(picture.height) / CGFloat(picture.width)
                part.contents = picture
                part.frame = CGRect(x: p.x, y: i == 1 ? canvas.height + p.y - high : p.y, width: p.width, height: high)
                stage.addSublayer(part)
                switch i {
                case 0: sway(part, "transform.translation.x", -90, 90, 26)
                case 1: sway(part, "transform.scale", 1, 1.04, 11)
                default:
                    sway(part, "transform.translation.y", -24, 20, 1.9)
                    sway(part, "transform.translation.x", -26, 30, 3.7)
                    sway(part, "transform.rotation.z", -0.025, 0.03, 2.6)
                }
            }
        }
        private func sway(_ part: CALayer, _ what: String, _ from: Double, _ to: Double, _ seconds: Double) {
            let a = CABasicAnimation(keyPath: what)
            a.fromValue = from; a.toValue = to; a.duration = seconds
            a.autoreverses = true; a.repeatCount = .infinity
            a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            a.isRemovedOnCompletion = false
            part.add(a, forKey: what)
        }
    }
}
