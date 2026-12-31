import SwiftUI

/// The cat's name, given by Idan. Every text takes it from here, and its Hebrew is beside "Tai Lung" in Localizable.xcstrings.
enum Name { static let cat = String(localized: "Tai Lung") }

/// One look for every screen: an evening in Jerusalem. The night behind, lit stone for words, the yellow of a lantern, and the red of the cape for what comes next.
extension Color {
    static let night = Color(red: 0.055, green: 0.08, blue: 0.16), stone = Color(red: 1, green: 0.95, blue: 0.86)
    static let lamp = Color(red: 1, green: 0.76, blue: 0.36), cape = Color(red: 0.80, green: 0.20, blue: 0.15), capeDark = Color(red: 0.58, green: 0.10, blue: 0.11)
    static let cobalt = Color(red: 0.094, green: 0.243, blue: 0.549), glazed = Color(red: 0.969, green: 0.957, blue: 0.918), clay = Color(red: 0.36, green: 0.31, blue: 0.24) // the ceramic: its paint, its white, and the words in between
    static let ginger = Color(red: 0.96, green: 0.55, blue: 0.20), pomegranate = Color(red: 0.95, green: 0.30, blue: 0.30), sea = Color(red: 0.16, green: 0.45, blue: 0.62)
}

/// The window of an old house in the city: straight sides under a low round arch.
struct Arch: InsettableShape {
    var rise: CGFloat = 0.34, corner: CGFloat = 26, inset: CGFloat = 0    // rise: how high the arch is, as a part of the width
    func inset(by amount: CGFloat) -> Arch { Arch(rise: rise, corner: corner, inset: inset + amount) }
    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset), up = min(r.width * rise, r.height * 0.6), c = max(0, min(corner - inset, r.width / 2, r.height - up)), k: CGFloat = 0.5523
        return Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.maxY - c))
            p.addLine(to: CGPoint(x: r.minX, y: r.minY + up))
            p.addCurve(to: CGPoint(x: r.midX, y: r.minY), control1: CGPoint(x: r.minX, y: r.minY + up * (1 - k)), control2: CGPoint(x: r.midX - r.width / 2 * k, y: r.minY))
            p.addCurve(to: CGPoint(x: r.maxX, y: r.minY + up), control1: CGPoint(x: r.midX + r.width / 2 * k, y: r.minY), control2: CGPoint(x: r.maxX, y: r.minY + up * (1 - k)))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - c))
            p.addQuadCurve(to: CGPoint(x: r.maxX - c, y: r.maxY), control: CGPoint(x: r.maxX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX + c, y: r.maxY))
            p.addQuadCurve(to: CGPoint(x: r.minX, y: r.maxY - c), control: CGPoint(x: r.minX, y: r.maxY))
            p.closeSubpath()
        }
    }
}

extension View {
    /// The night as glass, with the light of a lantern along its rim
    func pane(_ shape: some InsettableShape, strong: Bool = true) -> some View {
        background(LinearGradient(colors: [Color.night.opacity(strong ? 0.66 : 0.40), Color.night.opacity(strong ? 0.86 : 0.52)], startPoint: .top, endPoint: .bottom), in: shape)
            .background(.ultraThinMaterial, in: shape).environment(\.colorScheme, .dark)
            .overlay { shape.strokeBorder(LinearGradient(colors: [Color.lamp.opacity(0.85), Color.lamp.opacity(0.12)], startPoint: .top, endPoint: .bottom), lineWidth: strong ? 1.5 : 1).allowsHitTesting(false) }
    }
    /// A small pane behind words, so that they are read over the sky as well as over leaves
    func plate() -> some View { padding(.horizontal, 12).padding(.vertical, 6).pane(.capsule, strong: false) }
    /// what a key or a controller would press now
    func ring(_ on: Bool, _ corner: CGFloat) -> some View { overlay { if on { RoundedRectangle(cornerRadius: corner).strokeBorder(Color.lamp, lineWidth: 3) } } }
    /// A menu: an arched window with a lantern in its top. On a phone that lies on its side there is no room for an arch.
    func window(_ low: Bool) -> some View {
        VStack(spacing: 10) { if !low { Lantern() }; self }
            .padding(.horizontal, 26).padding(.top, low ? 22 : 24).padding(.bottom, 24)
            .pane(Arch(rise: low ? 0.0001 : 0.30))
            .shadow(color: .black.opacity(0.45), radius: 24, y: 10)
            .padding(20)
    }
    /// how every screen comes and goes: up from below, with a little spring
    func appears() -> some View { transition(.offset(y: 40).combined(with: .scale(scale: 0.94)).combined(with: .opacity)) }
}

/// A wall of glazed tiles with a painted border, as on the street signs of the Old City. The pictures are ready (tools/tiles.py); here they are only laid.
/// It is always a whole number of tiles, so that none is cut: they grow or shrink by a little to fit.
struct Ceramic: View {
    static let side: CGFloat = 32
    var body: some View {
        Canvas { space, size in
            let side = Ceramic.side * Machine.scale, across = max(3, (size.width / side).rounded()), down = max(3, (size.height / side).rounded()), w = size.width / across, h = size.height / down
            let plain = space.resolve(Image("TilePlain")), painted = space.resolve(Image("TilePainted"))
            for x in stride(from: 0, to: across, by: 4) { for y in stride(from: 0, to: down, by: 4) { space.draw(plain, in: CGRect(x: x * w, y: y * h, width: 4 * w, height: 4 * h)) } }
            for x in stride(from: 0, to: across, by: 1) { for y in stride(from: 0, to: down, by: 1) where x == 0 || y == 0 || x == across - 1 || y == down - 1 {
                space.draw(painted, in: CGRect(x: x * w, y: y * h, width: w, height: h))
            } }
            space.stroke(Path(CGRect(x: w + 2, y: h + 2, width: size.width - 2 * w - 4, height: size.height - 2 * h - 4)), with: .color(.cobalt), lineWidth: 2)
        }
        .clipShape(.rect(cornerRadius: 3)).padding(4).background(Color.clay, in: .rect(cornerRadius: 5)).accessibilityHidden(true)
    }
}

/// The lantern over a menu. It breathes a little.
struct Lantern: View {
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        Image(systemName: "flame.fill").font(.system(size: 22 * Machine.scale)).foregroundStyle(LinearGradient(colors: [.stone, .lamp, .ginger], startPoint: .top, endPoint: .bottom))
            .background { Circle().fill(RadialGradient(colors: [Color.lamp.opacity(0.55), .clear], center: .center, startRadius: 0, endRadius: 46 * Machine.scale)).frame(width: 92 * Machine.scale, height: 92 * Machine.scale).phaseAnimator(calm ? [1.0] : [0.92, 1.08]) { glow, k in glow.scaleEffect(k) } animation: { _ in .easeInOut(duration: 1.6) } }
            .accessibilityHidden(true)
    }
}

/// Three paw prints, one for each kitten; those that were found are lit
struct Paws: View {
    let found: Int
    var spacing: CGFloat = 3, shown = 3
    var body: some View {
        HStack(spacing: spacing) {
            ForEach(0..<3) { i in
                let on = found >> i & 1 > 0 && i < shown
                Image(systemName: "pawprint.fill").foregroundStyle(on ? Color.ginger : Color.stone.opacity(0.28)).scaleEffect(on ? 1 : 0.86)
            }
        }
    }
}

// MARK: - buttons

/// What comes next: there is one on every screen
struct Big: ButtonStyle {
    var picked = false
    @Environment(\.room) private var room
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.of(.title3).bold()).frame(maxWidth: room.line).padding(.vertical, 15)
            .background(LinearGradient(colors: [.cape, .capeDark], startPoint: .top, endPoint: .bottom), in: .capsule)
            .overlay { Capsule().strokeBorder(LinearGradient(colors: [Color.lamp, Color.lamp.opacity(0.25)], startPoint: .top, endPoint: .bottom), lineWidth: 1.5) }
            .ring(picked, 40).shadow(color: Color.cape.opacity(0.45), radius: 12, y: 5).pressed(configuration.isPressed)
    }
}
struct Plain: ButtonStyle {
    var picked = false
    @Environment(\.room) private var room
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.of(.headline)).frame(maxWidth: room.line).padding(.vertical, 12).background(Color.stone.opacity(0.12), in: .capsule).ring(picked, 40).pressed(configuration.isPressed)
    }
}
/// nothing around it, on any device
struct Bare: ButtonStyle { func makeBody(configuration: Configuration) -> some View { configuration.label.pressed(configuration.isPressed) } }
/// The round buttons over the game and the map: of glass where the system has it
struct Round: ButtonStyle {
    var size: CGFloat = 46, on = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: size * 0.42 * Machine.scale, weight: .semibold))
            .frame(width: size * Machine.scale, height: size * Machine.scale)
            .glass(on)
            .pressed(configuration.isPressed)
            .padding(5).contentShape(.rect).padding(-5) // a finger may miss it by a little
    }
}
extension View {
    /// every button gives way under a finger, and springs back
    fileprivate func pressed(_ now: Bool) -> some View { scaleEffect(now ? 0.92 : 1).brightness(now ? 0.08 : 0).animation(.spring(duration: 0.24, bounce: 0.45), value: now) }

    /// A round piece of glass, a little dark, so that a white sign is read over the sky as well as over sunlit stone
    @ViewBuilder func glass(_ on: Bool = false) -> some View {
        let color = on ? Color.ginger.opacity(0.85) : Color.night.opacity(0.34)
        if #available(iOS 26, macOS 26, tvOS 26, *) { glassEffect(.regular.tint(color), in: .circle).environment(\.colorScheme, .dark) } else { background(color, in: .circle).pane(.circle, strong: false) }
    }
}
