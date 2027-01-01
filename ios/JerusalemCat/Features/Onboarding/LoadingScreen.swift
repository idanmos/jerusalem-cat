import SwiftUI

/// What is seen while a place opens: the closed shutter of a shop, and painted on it our cat before the sun. The sun is filled in as the loading goes on.
/// Nothing waits for it: when all is there the game goes on at once, and the iron is pulled up from before it. It stays in its place and is empty then,
/// because a view that has left can no longer be pulled up.
struct LoadingScreen: View {
    let progress: Double, closed: Bool
    @State private var down = true
    @State private var there = true
    @Environment(\.accessibilityReduceMotion) private var calm

    /// Match the printed entrance on touch screens while the world loads.
    var body: some View {
        if Machine.bare == nil {
            if closed {
                ZStack {
                    CourtyardPrint.ink.ignoresSafeArea()
                    VStack(spacing: 18) {
                        Text("Jerusalem Cat").titled(38)
                        ProgressView(value: min(max(progress, 0), 1))
                            .tint(CourtyardPrint.paper).frame(maxWidth: 205)
                            .accessibilityLabel("Jerusalem is waking up")
                    }
                    .foregroundStyle(CourtyardPrint.paper)
                    VStack {
                        Spacer()
                        MapCredit().foregroundStyle(Color.stone).padding(.bottom, 10)
                    }
                }.transition(.opacity)
            }
        } else {
            shutter
        }
    }

    /// Preserve the original animated shutter on desktop and television.
    private var shutter: some View {
        GeometryReader { space in
            if there {
                let box = max(space.safeAreaInsets.top, 26 * Machine.scale)
                Shutter(foot: down || calm ? 1 : -0.1, rest: 1) { Painting(sheet: Sheet(space.full, box: box), progress: progress) }.opacity(down || !calm ? 1 : 0)
            }
        }
        .allowsHitTesting(false).accessibilityElement(children: .ignore).accessibilityLabel("Jerusalem is waking up").accessibilityHidden(!closed)
        .onChange(of: closed) { _, closed in
            if closed { there = true }
            withAnimation(closed ? nil : .easeInOut(duration: calm ? 0.3 : 0.65).delay(0.35)) { down = closed } completion: { if !down { there = false } } // what is behind it is drawn first, or the shutter would jump
        }
    }

    /// the colour of the launch screen (LaunchColor in the assets), so that nothing flashes
    static let dawn = Color(red: 0.38, green: 0.37, blue: 0.46)
}

/// Where things are on the iron: measured on a phone 390 wide, upright and on its side, and grown with the screen
private struct Sheet {
    let size: CGSize, wide: Bool, k: CGFloat, top: CGFloat
    @MainActor init(_ size: CGSize, box: CGFloat) {
        let free = CGSize(width: size.width - 30 * Machine.scale, height: size.height - box - 18 * Machine.scale)
        (self.size, wide) = (size, size.width > size.height)
        let sheet = wide ? CGSize(width: 760, height: 320) : CGSize(width: 360, height: 660)
        k = min(free.width / sheet.width, free.height / sheet.height); top = box + (free.height - sheet.height * k) / 2
    }
    func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: size.width / 2 + x * k, y: top + y * k) }
    var sun: CGPoint { wide ? at(0, 150) : at(0, 292) }
}

private struct Painting: View {
    let sheet: Sheet, progress: Double
    @Environment(\.layoutDirection) private var words
    private static let yellow = Color(red: 1, green: 0.80, blue: 0.32)
    private static let sky = [Color(red: 0.05, green: 0.17, blue: 0.46), Color(red: 0.07, green: 0.36, blue: 0.62), Color(red: 0.55, green: 0.40, blue: 0.66), Color(red: 0.93, green: 0.45, blue: 0.45), Color(red: 0.42, green: 0.22, blue: 0.44), Color(red: 0.13, green: 0.11, blue: 0.31)]

    var body: some View {
        let k = sheet.k, wide = sheet.wide, he = words == .rightToLeft, side: CGFloat = he ? 1 : -1
        ZStack {
            coat
            sun.frame(width: 236 * k, height: 236 * k).position(sheet.sun)
            Image(decorative: "CatSpray").resizable().scaledToFit().frame(width: 325 * k * (wide ? 1.04 : 0.92)).position(wide ? sheet.at(0, 178) : sheet.at(0, 300))
            Image(decorative: he ? "NameOneHe" : "NameOneEn").resizable().scaledToFit().frame(width: (wide ? 232 : he ? 288 : 340) * k).position(wide ? sheet.at(side * 252, 112) : sheet.at(0, he ? 92 : 104))
            Image(decorative: he ? "NameTwoHe" : "NameTwoEn").resizable().scaledToFit().frame(width: (wide ? 236 : he ? 336 : 236) * k).position(wide ? sheet.at(side * -252, 112) : sheet.at(0, 446))
            Bilingual("Jerusalem is waking up", size: 21 * k).foregroundStyle(Color.stone).calm().position(wide ? sheet.at(side * 252, 250) : sheet.at(0, 566))
            MapCredit().foregroundStyle(Color.stone).calm().frame(maxWidth: 240 * k).position(wide ? sheet.at(side * -252, 250) : sheet.at(0, 634))
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    /// The base coat from night to morning, and rays blown on with a wide can
    private var coat: some View {
        Canvas { space, size in
            space.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(stops: zip(Self.sky, [0, 0.22, 0.44, 0.62, 0.78, 1]).map { Gradient.Stop(color: $0, location: $1) }), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            let eye = sheet.sun, far = size.width + size.height
            let light = GraphicsContext.Shading.radialGradient(Gradient(colors: [Color(red: 1, green: 0.86, blue: 0.50).opacity(0.42), Color(red: 1, green: 0.86, blue: 0.50).opacity(0)]), center: eye, startRadius: 90 * sheet.k, endRadius: 460 * sheet.k)
            for i in 0..<15 {
                let a = (Double(i) + 0.25) / 15 * 2 * .pi
                space.fill(Path { p in p.move(to: eye); for b in [a - 0.105, a + 0.105] { p.addLine(to: CGPoint(x: eye.x + far * cos(b), y: eye.y + far * sin(b))) }; p.closeSubpath() }, with: light)
            }
        }
    }
    /// A ring, filled from below as far as the loading is
    private var sun: some View {
        ZStack {
            Circle().fill(Self.yellow.opacity(0.24)); Circle().strokeBorder(Self.yellow, lineWidth: 4 * sheet.k)
            GeometryReader { space in
                Circle().fill(Self.yellow).background { Circle().fill(RadialGradient(colors: [Self.yellow.opacity(0.6), Self.yellow.opacity(0)], center: .center, startRadius: space.size.height / 2, endRadius: space.size.height / 2 + 20 * sheet.k)).padding(-20 * sheet.k) }
                    .mask { // the edge of the paint is soft, as from a can
                        VStack(spacing: 0) { LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 14 * sheet.k); Color.black }
                            .padding(-20 * sheet.k).offset(y: space.size.height * (1 - progress) + (progress < 1 ? 20 : 0) * sheet.k)
                    }
            }
        }
        .animation(.easeOut(duration: 0.5), value: progress)
    }
}
