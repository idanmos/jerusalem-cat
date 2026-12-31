import ImageIO
import SwiftUI

/// What is seen while a place opens: the cat flies over the roofs of the Old City. The pictures are drawn by the game itself (tools/linux/preview.cpp).
struct LoadingScreen: View {
    let progress: Double
    @State private var seen = false
    @Environment(\.layoutDirection) private var words
    @Environment(\.room) private var room

    var body: some View {
        ZStack {
            LoadingScreen.dawn
            Layers { FlyingCat() }.opacity(seen ? 1 : 0)
            LinearGradient(colors: [.clear, Color.night.opacity(0.8)], startPoint: .center, endPoint: .bottom)
            VStack(spacing: 12) {
                Text("Jerusalem Cat").font(.system(size: 48 * Machine.scale, weight: .heavy)).foregroundStyle(LinearGradient(colors: [.stone, .lamp], startPoint: .top, endPoint: .bottom)).shadow(color: .black.opacity(0.55), radius: 10, y: 2).frame(maxWidth: .infinity, alignment: !room.wide ? .center : words == .rightToLeft ? .leading : .trailing).padding(.top, room.low ? 26 : 86).padding(.horizontal, room.wide ? 100 : 0) // beside the tower
                Spacer()
                Text("Jerusalem is waking up").font(.of(.headline))
                HStack(spacing: 11) { // a cat walks by: one print after the other is lit, left, right, left
                    ForEach(0..<9) { i in
                        let on = progress * 9 > Double(i) + 0.3
                        Image(systemName: "pawprint.fill").font(.system(size: 17 * Machine.scale)).rotationEffect(.degrees(words == .rightToLeft ? -90 : 90)).offset(y: i % 2 == 0 ? -5 : 5)
                            .foregroundStyle(on ? Color.lamp : Color.stone.opacity(0.3)).scaleEffect(on ? 1 : 0.8)
                    }
                }
                .padding(.vertical, 6).animation(.spring(duration: 0.35, bounce: 0.5), value: progress)
                MapCredit().padding(.top, 8)
            }
            .padding(.bottom, room.low ? 32 : 64)
        }
        .ignoresSafeArea()
        .onAppear { withAnimation(.easeOut(duration: 0.35)) { seen = true } }
        .accessibilityLabel("Jerusalem is waking up")
    }

    /// the colour of the launch screen (LaunchColor in the assets), so that nothing flashes
    static let dawn = Color(red: 0.66, green: 0.77, blue: 0.84)
}

/// Three pictures, one behind the other, that move by themselves: Core Animation goes on also while the game is busy opening a place.
private final class FlyingCat: LayerView {
    private struct Part { let name, kind: String, x, y, width: CGFloat } // `y` of the city is counted from below
    private let stage = CALayer()
    private var lying: Bool?

    override init() { super.init(); ground.addSublayer(stage) }
    required init?(coder: NSCoder) { fatalError() }

    /// A phone on its side has a picture of its own. Both fill the screen.
    override func arrange() {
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
            guard let url = try? Files.url("Loading/" + p.name, p.kind), let file = CGImageSourceCreateWithURL(url as CFURL, nil), let picture = CGImageSourceCreateImageAtIndex(file, 0, nil) else { continue }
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
