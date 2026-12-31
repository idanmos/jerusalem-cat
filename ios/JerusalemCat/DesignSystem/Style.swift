import CoreText
import SwiftUI

/// The cat's name. Every text takes it from here, and its Hebrew is beside "Tai Lung" in Localizable.xcstrings.
enum Name { static let cat = String(localized: "Tai Lung") }

/// Evening ink for controls, amber for primary intent and limestone for the journal.
extension Color {
    static let night = Color(red: 0.055, green: 0.08, blue: 0.16), stone = Color(red: 1, green: 0.95, blue: 0.86)
    static let lamp = Color(red: 1, green: 0.76, blue: 0.36), lampDeep = Color(red: 0.79, green: 0.54, blue: 0.17) // the face of the amber buttons, and the body under it
    static let dusk = Color(red: 0.15, green: 0.17, blue: 0.24), nightDeep = Color(red: 0.02, green: 0.03, blue: 0.08), cape = Color(red: 0.80, green: 0.20, blue: 0.15), capeDark = Color(red: 0.58, green: 0.10, blue: 0.11)
    static let cobalt = Color(red: 24 / 255, green: 62 / 255, blue: 140 / 255), glazed = Color(red: 247 / 255, green: 244 / 255, blue: 234 / 255), clay = Color(red: 0.36, green: 0.31, blue: 0.24) // the ceramic: its paint, its white, and the words in between
    static let turquoise = Color(red: 38 / 255, green: 150 / 255, blue: 160 / 255), brick = Color(red: 186 / 255, green: 62 / 255, blue: 44 / 255) // painted things only: turquoise words on the glaze would not be read
    static let ginger = Color(red: 0.96, green: 0.55, blue: 0.20), pomegranate = Color(red: 0.95, green: 0.30, blue: 0.30), sea = Color(red: 0.16, green: 0.45, blue: 0.62)
}

extension View {
    /// Titles only: Frank Ruhl Libre at its heaviest, Hebrew and Latin drawn as one. The design around it is cleared, or it would be swapped for the system's round letters.
    func titled(_ size: CGFloat) -> some View { font(.title(size * Machine.scale)).fontDesign(nil) }
}
private extension Font {
    static func title(_ size: CGFloat) -> Font { heavy.map { Font(CTFontCreateWithFontDescriptor($0, size, nil)) } ?? .system(size: size, weight: .black, design: .serif) } // Data/Fonts, SIL Open Font License
    private static let heavy: CTFontDescriptor? = {
        guard let file = try? Files.url("Fonts/FrankRuhlLibre", "ttf"), let font = (CTFontManagerCreateFontDescriptorsFromURL(file as CFURL) as? [CTFontDescriptor])?.first else { return nil }
        return CTFontDescriptorCreateCopyWithVariation(font, 0x77676874 as CFNumber, 900) // wght
    }()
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
    /// An opaque counter against bright streets.
    func plate() -> some View {
        foregroundStyle(Color.stone).padding(.horizontal, 10).padding(.vertical, 6)
            .background(Color.night.opacity(0.93), in: .capsule)
            .overlay { Capsule().strokeBorder(Color.stone.opacity(0.22), lineWidth: 1).allowsHitTesting(false) }
    }
    /// What a key or a controller would press now: brick beside limestone, so that it is seen on light and dark alike.
    func ring(_ on: Bool, _ corner: CGFloat) -> some View {
        overlay { if on { RoundedRectangle(cornerRadius: corner).strokeBorder(Color.brick, lineWidth: 3).background { RoundedRectangle(cornerRadius: corner + 3).stroke(Color.stone, lineWidth: 3).padding(-1.5) }.allowsHitTesting(false) } }
    }
    /// A pause sheet in evening ink. Over the pause menu the cat looks over the top.
    func window(_ low: Bool, cat: Bool = false) -> some View {
        foregroundStyle(Color.stone).padding(low ? 18 : 28)
            .background(Color.night.opacity(0.97), in: .rect(cornerRadius: 24))
            .overlay(alignment: .top) { if cat && !low { Image("CatPeek").resizable().scaledToFit().frame(width: 102 * Machine.scale, height: 74 * Machine.scale).offset(y: -52 * Machine.scale).allowsHitTesting(false).accessibilityHidden(true) } }
            .padding(20)
    }
    /// Words on glazed tiles with a painted border, in cobalt serif. The padding keeps the words off the border.
    func ceramicCard(side: CGFloat = 24) -> some View {
        foregroundStyle(Color.cobalt).fontDesign(.serif)
            .padding(.horizontal, side * Machine.scale + 14).padding(.vertical, side * Machine.scale + 12)
            .background { Ceramic(side: side) }
            .shadow(color: .black.opacity(0.35), radius: 18, y: 8)
    }
    /// how every screen comes and goes: up from below, with a little spring
    func appears() -> some View { transition(.offset(y: 40).combined(with: .scale(scale: 0.94)).combined(with: .opacity)) }
}

/// A wall of glazed tiles with a painted border, as on the street signs of the Old City. The pictures are ready (tools/tiles.py); here they are only laid.
/// It is always a whole number of tiles, so that none is cut: they grow or shrink by a little to fit.
/// The tiles settle in one after the other, along the diagonal; with Reduce Motion they are simply there.
struct Ceramic: View {
    var side: CGFloat = 32
    @State private var settled = 0.0
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        Canvas { space, size in
            let side = self.side * Machine.scale, across = max(3, (size.width / side).rounded()), down = max(3, (size.height / side).rounded()), w = size.width / across, h = size.height / down
            let plain = space.resolve(Image("TilePlain")), painted = space.resolve(Image("TilePainted"))
            for x in 0..<Int(across) { for y in 0..<Int(down) {
                let turn = Double(x + y) / Double(across + down), k = calm ? 1 : min(1, max(0, (settled - turn * 0.7) / 0.3))
                if k <= 0 { continue }
                var tile = space
                tile.opacity = k
                let at = CGRect(x: CGFloat(x) * w, y: CGFloat(y) * h + (1 - k) * 7, width: w, height: h)
                let grown = at.insetBy(dx: (1 - k) * w * 0.14, dy: (1 - k) * h * 0.14)
                if x == 0 || y == 0 || x == Int(across) - 1 || y == Int(down) - 1 {
                    tile.draw(painted, in: grown)
                } else {
                    // the plain picture holds four tiles by four: lay the whole block, and keep only this tile of it
                    tile.clip(to: Path(grown))
                    let bx = CGFloat(x / 4 * 4) * w, by = CGFloat(y / 4 * 4) * h + (1 - k) * 7
                    tile.draw(plain, in: CGRect(x: bx, y: by, width: 4 * w, height: 4 * h))
                }
            } }
            space.stroke(Path(CGRect(x: w + 2, y: h + 2, width: size.width - 2 * w - 4, height: size.height - 2 * h - 4)), with: .color(.cobalt.opacity(0.65)), lineWidth: 2)
        }
        .clipShape(.rect(cornerRadius: 3)).padding(4).background(Color.clay, in: .rect(cornerRadius: 5)).accessibilityHidden(true)
        .task {
            if calm { settled = 1; return }
            for step in 1...20 { settled = Double(step) / 20; try? await Task.sleep(for: .milliseconds(35)) }
        }
    }
}

/// Three paw prints, one for each kitten; those that were found are lit
struct Paws: View {
    let found: Int
    var spacing: CGFloat = 3, shown = 3, onCeramic = false
    var body: some View {
        HStack(spacing: spacing) {
            ForEach(0..<3) { i in
                let on = found >> i & 1 > 0 && i < shown
                Image(systemName: "pawprint.fill").foregroundStyle(on ? (onCeramic ? Color.brick : Color.ginger) : (onCeramic ? Color.clay.opacity(0.35) : Color.stone.opacity(0.45))).scaleEffect(on ? 1 : 0.86)
            }
        }
    }
}

// MARK: - buttons

/// What comes next: the one amber button on every screen
struct Big: ButtonStyle {
    var picked = false, height: CGFloat?                        // 68 if nothing else is asked for, and less on a phone on its side
    @Environment(\.room) private var room
    func makeBody(configuration: Configuration) -> some View {
        let high = (height ?? (room.low ? 56 : 68)) * Machine.scale, corner = high * 0.35
        configuration.label.font(.of(.title2).bold()).fontDesign(.rounded).foregroundStyle(Color.night).lineLimit(1).minimumScaleFactor(0.7)
            .padding(.horizontal, 16).frame(maxWidth: room.line, minHeight: high)
            .toy(.rect(cornerRadius: corner), down: configuration.isPressed).ring(picked, corner)
    }
}
/// The others: evening ink with a fine limestone outline
struct Plain: ButtonStyle {
    var picked = false, height: CGFloat = 50
    @Environment(\.room) private var room
    func makeBody(configuration: Configuration) -> some View {
        let high = height * Machine.scale, corner = high * 0.35
        configuration.label.font(.of(.headline)).fontDesign(.rounded).foregroundStyle(Color.stone).lineLimit(1).minimumScaleFactor(0.7)
            .padding(.horizontal, 14).frame(maxWidth: room.line, minHeight: high)
            .overlay { RoundedRectangle(cornerRadius: corner).strokeBorder(Color.stone.opacity(0.24), lineWidth: 1).allowsHitTesting(false) }
            .toy(.rect(cornerRadius: corner), face: .dusk, under: .nightDeep, deep: 3, down: configuration.isPressed).ring(picked, corner)
    }
}
/// nothing around it, on any device
struct Bare: ButtonStyle { func makeBody(configuration: Configuration) -> some View { configuration.label.pressed(configuration.isPressed) } }
/// The round buttons over the game, the map and the menus: amber when active
struct Round: ButtonStyle {
    var size: CGFloat = 44, on = false, away = false            // away: not seen now, and still felt
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: size * 0.42 * Machine.scale, weight: .semibold))
            .foregroundStyle(on ? Color.night : Color.stone)
            .frame(width: size * Machine.scale, height: size * Machine.scale)
            .overlay { Circle().strokeBorder(Color.stone.opacity(on ? 0 : 0.3), lineWidth: 1).allowsHitTesting(false) }
            .toy(.circle, face: on ? .lamp : .night, under: on ? .lampDeep : .nightDeep, deep: 3, down: configuration.isPressed)
            .opacity(away ? 0 : 1).padding(5).contentShape(.rect).padding(-5) // a finger may miss it by a little
    }
}
extension View {
    /// Everything that is pressed is a small toy: a face on a darker body, into which it sinks at once under a finger, and springs back.
    /// Both are opaque: through glass the bushes and lawns turned the buttons green.
    func toy(_ shape: some InsettableShape, face: Color = .lamp, under: Color = .lampDeep, deep: CGFloat = 5, down: Bool) -> some View {
        background(face, in: shape).brightness(down ? -0.05 : 0)
            .scaleEffect(down ? 0.96 : 1).offset(y: down ? deep - 1 : 0)
            .background { shape.fill(under).scaleEffect(down ? 0.98 : 1).offset(y: deep).shadow(color: Color.night.opacity(0.35), radius: 9, y: 7) }
            .animation(down ? .easeOut(duration: 0.05) : .spring(duration: 0.34, bounce: 0.55), value: down)
    }
    /// every button gives way under a finger, and springs back
    fileprivate func pressed(_ now: Bool) -> some View { scaleEffect(now ? 0.92 : 1).brightness(now ? 0.08 : 0).animation(.spring(duration: 0.24, bounce: 0.45), value: now) }

    /// An opaque face keeps the icon legible over the city.
    func glass(_ on: Bool = false) -> some View {
        background(on ? Color.lamp : Color.night, in: .circle)
            .overlay { Circle().strokeBorder(Color.stone.opacity(on ? 0 : 0.4), lineWidth: 1).allowsHitTesting(false) }
            .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
    }
}

// MARK: - what the thumbs hold, and what is told over the game
// Where these are and what they do is in Thumbs, TouchPad, PlayView and SettingsView. Another look for them changes this file only.

/// The one big button. It glows while a jump would land on something.
struct JumpFace: View {
    var size = Thumbs.jump, down = false, near = false
    var body: some View {
        Drawing.leap.fill(Color.night, style: FillStyle(eoFill: true)).frame(width: size * 0.63, height: size * 0.63).frame(width: size, height: size)
            .toy(.circle, deep: size * 0.055, down: down)
            .background { if down { Circle().stroke(Color.lamp.opacity(0.45), lineWidth: 7).padding(-3.5) } else if near { Halo().padding(-4.5).transition(.opacity) } }
            .animation(.easeOut(duration: 0.2), value: near)
            .environment(\.layoutDirection, .leftToRight) // a picture, not a word
    }
}
private struct Halo: View {
    @State private var out = false
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        Circle().stroke(Color.lamp.opacity(0.5), lineWidth: 9).opacity(out ? 0.45 : 1)
            .onAppear { if !calm { withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { out = true } } }
    }
}
/// The stick: a ring where a thumb may come down, and its knob while one holds it. Each fills the room it is given.
struct StickRing: View {
    var held = false
    var body: some View { Circle().fill(Color.night.opacity(held ? 0.34 : 0.13)).overlay { Circle().strokeBorder(held ? Color.lamp : Color.stone.opacity(0.62), lineWidth: 2) } } // without the dark in it the line is lost on bright stone
}
struct StickKnob: View { var body: some View { Circle().fill(Color.stone).shadow(color: Color.night.opacity(0.4), radius: 7, y: 4) } }
/// The answer to a short touch, where it was. It grows and goes.
struct TapRing: View { var body: some View { Circle().strokeBorder(Color.lamp, lineWidth: 4) } }

extension Font {
    /// numbers and titles over the game and the settings
    static func bold(_ size: CGFloat, heavy: Bool = false) -> Font { .system(size: size * Machine.scale, weight: heavy ? .heavy : .bold) }
}
extension View {
    /// A number that comes for a moment
    func badge() -> some View {
        foregroundStyle(Color.stone).padding(.horizontal, 14).frame(height: Thumbs.pause * Machine.scale)
            .background(Color.night, in: .capsule).overlay { Capsule().strokeBorder(Color.stone.opacity(0.3), lineWidth: 1) }.shadow(color: Color.night.opacity(0.3), radius: 8, y: 5)
    }
    /// The body of the arrow, whose tip points to the right. `strong`: it wants to be seen first.
    func pointer(strong: Bool) -> some View { background { Drop().fill(strong ? Color.lamp : Color.stone).shadow(color: Color.night.opacity(0.45), radius: 10, y: 5) } }
    /// A card that is chosen or not
    func card(_ on: Bool) -> some View {
        background(on ? Color.lamp.opacity(0.16) : Color.stone.opacity(0.07), in: .rect(cornerRadius: 22))
            .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(on ? Color.lamp : Color.stone.opacity(0.16), lineWidth: on ? 2.5 : 1) }
    }
}
/// A round drop whose tip points to the right
private struct Drop: Shape {
    func path(in r: CGRect) -> Path {
        let c = CGPoint(x: r.midX, y: r.midY), s = r.width / 2, a = s * 0.5.squareRoot(), tip = CGPoint(x: c.x + s * 2.squareRoot(), y: c.y)
        return Path { p in
            p.move(to: CGPoint(x: c.x + a, y: c.y + a))
            p.addArc(center: c, radius: s, startAngle: .degrees(45), endAngle: .degrees(315), clockwise: false)
            p.addArc(tangent1End: tip, tangent2End: CGPoint(x: c.x + a, y: c.y + a), radius: s * 0.2)
            p.closeSubpath()
        }
    }
}
/// One of a few, side by side, under its name
struct FewWays<T: Hashable>: View {
    let name: LocalizedStringKey, all: [(T, LocalizedStringKey)], now: T, pick: (T) -> Void
    @Namespace private var place
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(name).font(.of(.headline)).accessibilityHidden(true)
            HStack(spacing: 6) {
                ForEach(all, id: \.0) { value, word in
                    let on = value == now
                    Button { pick(value) } label: {
                        Text(word).font(.of(.subheadline).weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(on ? Color.night : Color.stone)
                            .frame(maxWidth: .infinity, minHeight: 44 * Machine.scale)
                            .background { if on { RoundedRectangle(cornerRadius: 14).fill(Color.stone).matchedGeometryEffect(id: 0, in: place) } }
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(5).background(Color.stone.opacity(0.1), in: .rect(cornerRadius: 19)).animation(.spring(duration: 0.32, bounce: 0.3), value: now)
            .accessibilityElement(children: .contain).accessibilityLabel(name)
        }
    }
}
/// A switch in amber, as large as a thumb, and the whole row turns it
struct Switch: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 16) {
                configuration.label.multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Capsule().fill(configuration.isOn ? Color.lampDeep : Color.stone.opacity(0.24)).frame(width: 54 * Machine.scale, height: 32 * Machine.scale)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) { Circle().fill(Color.stone).padding(3).shadow(color: .black.opacity(0.25), radius: 2, y: 1) }
            }
            .frame(minHeight: 60).contentShape(.rect).animation(.spring(duration: 0.28, bounce: 0.35), value: configuration.isOn)
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}
