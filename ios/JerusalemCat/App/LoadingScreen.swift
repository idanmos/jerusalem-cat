import SwiftUI
import UIKit

/// What is seen while a place opens: the cat flies over the roofs of the Old City. The pictures are drawn by the game itself (tools/linux/preview.cpp).
struct LoadingScreen: View {
    let progress: Double
    @State private var seen = false

    var body: some View {
        ZStack {
            LoadingScreen.dawn
            FlyingCat().opacity(seen ? 1 : 0)
            LinearGradient(colors: [.clear, .black.opacity(0.65)], startPoint: .center, endPoint: .bottom)
            VStack(spacing: 12) {
                Text("חתול ירושלמי").font(.system(size: 46)).bold().shadow(color: .black.opacity(0.55), radius: 10, y: 2).padding(.top, 86)
                Spacer()
                Text("ירושלים מתעוררת").font(.headline)
                GeometryReader { space in
                    Capsule().fill(.white.opacity(0.28))
                        .overlay(alignment: .leading) { Capsule().fill(Color(red: 1, green: 0.76, blue: 0.3)).frame(width: max(6, space.size.width * progress)) }
                }
                .frame(width: 220, height: 6)
                .animation(.easeOut(duration: 0.25), value: progress)
            }
            .padding(.bottom, 64)
        }
        .ignoresSafeArea()
        .onAppear { withAnimation(.easeOut(duration: 0.35)) { seen = true } }
        .accessibilityLabel("ירושלים מתעוררת")
    }

    /// the colour of the launch screen (LaunchColor in the assets), so that nothing flashes
    static let dawn = Color(red: 0.66, green: 0.77, blue: 0.84)
}

/// Three pictures, one behind the other, that move by themselves: Core Animation goes on also while the game is busy opening a place.
private struct FlyingCat: UIViewRepresentable {
    func makeUIView(context: Context) -> Pictures { Pictures() }
    func updateUIView(_ view: Pictures, context: Context) {}

    final class Pictures: UIView {
        private static let canvas = CGSize(width: 1000, height: 2167)
        private let stage = CALayer(), sky = CALayer(), city = CALayer(), cat = CALayer()

        init() {
            super.init(frame: .zero)
            clipsToBounds = true
            isUserInteractionEnabled = false
            for (part, name, kind, frame) in [(sky, "sky", "jpg", CGRect(x: -170, y: 0, width: 1340, height: 1500)), (city, "city", "png", CGRect(x: -40, y: 0, width: 1080, height: 0)), (cat, "cat", "png", CGRect(x: 150, y: 1110, width: 640, height: 0))] {
                guard let url = try? Files.url("Loading/" + name, kind), let picture = UIImage(contentsOfFile: url.path)?.cgImage else { continue }
                part.contents = picture
                part.frame = frame
                if frame.height == 0 { part.frame.size.height = frame.width * CGFloat(picture.height) / CGFloat(picture.width) }
                if name == "city" { part.frame.origin.y = Pictures.canvas.height + 30 - part.frame.height }
                stage.addSublayer(part)
            }
            layer.addSublayer(stage)
        }
        required init?(coder: NSCoder) { fatalError() }

        /// fills the screen, and on a wide one keeps the cat in the middle
        override func layoutSubviews() {
            super.layoutSubviews()
            let k = max(bounds.width / Pictures.canvas.width, bounds.height / Pictures.canvas.height), wide = bounds.width > bounds.height
            CATransaction.begin(); CATransaction.setDisableActions(true)
            stage.setAffineTransform(CGAffineTransform(translationX: bounds.midX - 500 * k, y: wide ? bounds.midY - 1330 * k : bounds.maxY - Pictures.canvas.height * k).scaledBy(x: k, y: k))
            CATransaction.commit()
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { return }
            sway(sky, "transform.translation.x", -90, 90, 26)
            sway(city, "transform.scale", 1, 1.05, 11)
            sway(cat, "transform.translation.y", -24, 20, 1.9)
            sway(cat, "transform.translation.x", -26, 30, 3.7)
            sway(cat, "transform.rotation.z", -0.025, 0.03, 2.6)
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
