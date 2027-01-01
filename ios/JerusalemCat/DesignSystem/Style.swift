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
    @MainActor func titled(_ size: CGFloat) -> some View { font(.title(size * Machine.scale)).fontDesign(nil) }
}
@MainActor private extension Font {
    static func title(_ size: CGFloat) -> Font { heavy.map { Font(CTFontCreateWithFontDescriptor($0, size, nil)) } ?? .system(size: size, weight: .black, design: .serif) } // Data/Fonts, SIL Open Font License
    private static let heavy: CTFontDescriptor? = {
        guard let file = try? Files.url("Fonts/FrankRuhlLibre", "ttf"), let font = (CTFontManagerCreateFontDescriptorsFromURL(file as CFURL) as? [CTFontDescriptor])?.first else { return nil }
        return CTFontDescriptorCreateCopyWithVariation(font, 0x77676874 as CFNumber, 900) // wght
    }()
}

// MARK: - the words of home, album and map. With the letters above and the buttons below, another look is put on them in this file alone

/// Under words that stand over the place: evening, and clear air over the rest. Below on a phone that is held upright, on a wide screen at the side where one begins to read.
struct Dusk: View {
    static let ink = Color.stone, light = Color.lamp            // the words on it, and the few that shine
    @Environment(\.room) private var room
    @Environment(\.layoutDirection) private var reading
    var body: some View {
        let start: UnitPoint = !room.wide ? .bottom : reading == .rightToLeft ? .trailing : .leading // a gradient does not turn round by itself in Hebrew
        LinearGradient(stops: [.init(color: .night.opacity(0.95), location: 0), .init(color: .night.opacity(0.74), location: 0.26), .init(color: .night.opacity(0), location: 0.56)], startPoint: start, endPoint: UnitPoint(x: 1 - start.x, y: 1 - start.y))
            .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }
}
extension View {
    /// The small line above a title. Not lit: what it tells has not happened yet.
    func kicker(_ lit: Bool = true) -> some View { font(.of(.callout).weight(.semibold)).foregroundStyle(lit ? Dusk.light : Dusk.ink.opacity(0.75)) }
    /// Words on a sheet of the same evening that rises from below
    func sheet() -> some View {
        foregroundStyle(Dusk.ink).background { UnevenRoundedRectangle(topLeadingRadius: 34, topTrailingRadius: 34).fill(Color.night).ignoresSafeArea(edges: [.bottom, .horizontal]) }
    }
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

/// What comes next: the one amber plate on every screen
struct Big: ButtonStyle {
    var picked = false, height: CGFloat?                        // 68 if nothing else is asked for, and less on a phone on its side
    @Environment(\.room) private var room
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.street(24)).fontDesign(nil).lineLimit(1).minimumScaleFactor(0.7)
            .padding(.horizontal, 18).frame(maxWidth: room.line, minHeight: (height ?? (room.low ? 56 : 68)) * Machine.scale)
            .enamel(.amber, down: configuration.isPressed).ring(picked, 8).ticks(configuration.isPressed ? 1 : 0)
    }
}
/// The others: cobalt, unless they lead somewhere that has a colour of its own
struct Plain: ButtonStyle {
    var picked = false, height: CGFloat = 50, colour = Enamel.cobalt
    @Environment(\.room) private var room
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.street(18)).fontDesign(nil).lineLimit(1).minimumScaleFactor(0.7)
            .padding(.horizontal, 16).frame(maxWidth: room.line, minHeight: height * Machine.scale)
            .enamel(colour, down: configuration.isPressed).ring(picked, 8).ticks(configuration.isPressed ? 1 : 0)
    }
}
/// nothing around it, on any device
struct Bare: ButtonStyle { func makeBody(configuration: Configuration) -> some View { configuration.label.pressed(configuration.isPressed) } }
/// The small square plates over the game, the map and the menus: amber when active
struct Round: ButtonStyle {
    var size: CGFloat = 44, on = false, away = false, colour = Enamel.cobalt // away: not seen now, and still felt
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: size * 0.46 * Machine.scale, weight: .heavy))
            .frame(width: size * Machine.scale, height: size * Machine.scale)
            .enamel(on ? .amber : colour, down: configuration.isPressed).ticks(configuration.isPressed ? 1 : 0)
            .opacity(away ? 0 : 1).padding(5).contentShape(.rect).padding(-5) // a finger may miss it by a little
    }
}
extension View {
    /// Tin of any other shape, with its rolled rim. Under a finger it sinks at once, and springs back.
    /// It is opaque: through glass the bushes and lawns turned the buttons green.
    func toy(_ shape: some Shape, face: Color = .amberTin, down: Bool = false) -> some View {
        background {
            shape.fill(face.shadow(.drop(color: .black.opacity(0.5), radius: down ? 1.5 : 4, y: down ? 1 : 4)))
                .overlay { shape.stroke(.white.opacity(0.5), lineWidth: 1.5).padding(1.5) }.overlay { shape.stroke(.black.opacity(0.2), lineWidth: 1).padding(5) }
        }
        .brightness(down ? -0.07 : 0).offset(y: down ? 3 : 0).animation(down ? .easeOut(duration: 0.05) : .spring(duration: 0.3, bounce: 0.5), value: down)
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

/// The one big button. Its rim and bolts are lit while a jump would land on something.
struct JumpFace: View {
    var size = Thumbs.jump, down = false, near = false
    /// Leave room for the landing surface around the touch target.
    var body: some View {
        Drawing.leap.fill(CourtyardPrint.ink, style: FillStyle(eoFill: true))
            .frame(width: size * 0.59, height: size * 0.59)
            .frame(width: size, height: size)
            .background(down ? Color.lamp : CourtyardPrint.paper, in: Circle())
            .overlay { Circle().strokeBorder(CourtyardPrint.ink.opacity(0.65), lineWidth: 1.5).padding(4) }
            .overlay { if near && !down { Circle().strokeBorder(Color.lamp, lineWidth: 4) } }
            .shadow(color: .black.opacity(0.3), radius: 4, y: 2)
            .scaleEffect(down ? 0.93 : 1)
            .environment(\.layoutDirection, .leftToRight)
    }
}

/// Translucent movement boundary with a visible center when the stick is idle.
struct StickRing: View {
    var held = false
    var body: some View {
        Circle().fill(CourtyardPrint.ink.opacity(held ? 0.34 : 0.2))
            .overlay { Circle().strokeBorder(.white.opacity(0.78), lineWidth: 2) }
            .overlay { if !held { Circle().fill(.white.opacity(0.48)).scaleEffect(0.37) } }
            .shadow(color: .black.opacity(0.28), radius: 2)
    }
}

/// The knob tracks the same thumb displacement as the movement calculation.
struct StickKnob: View {
    var body: some View { Circle().fill(CourtyardPrint.paper).shadow(radius: 3) }
}

/// Compact action surface with the same hit area as the original controls.
struct CourtyardControl: ButtonStyle {
    let size: CGFloat
    let away: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: size * 0.4, weight: .semibold))
            .foregroundStyle(CourtyardPrint.paper)
            .frame(width: size, height: size)
            .background(CourtyardPrint.ink.opacity(configuration.isPressed ? 1 : 0.84), in: Circle())
            .overlay { Circle().strokeBorder(CourtyardPrint.paper.opacity(0.8), lineWidth: 1.5) }
            .scaleEffect(configuration.isPressed ? 0.93 : 1)
            .ticks(configuration.isPressed ? 1 : 0)
            .opacity(away ? 0 : 1).padding(5).contentShape(.rect).padding(-5)
    }
}

/// The answer to a short touch, where it was. It grows and goes.
struct TapRing: View { var body: some View { Circle().strokeBorder(Color.night.opacity(0.85), lineWidth: 8).overlay { Circle().inset(by: 2).strokeBorder(Color.whiteTin, lineWidth: 4) } } } // white with a dark rim: it is seen on sunlit stone and on asphalt

extension Font {
    /// numbers and titles over the game and the settings
    @MainActor static func bold(_ size: CGFloat, heavy: Bool = false) -> Font { .system(size: size * Machine.scale, weight: heavy ? .heavy : .bold) }
}
extension View {
    /// A number that comes for a moment, on a small white plate
    func badge() -> some View { padding(.horizontal, 15).frame(height: Thumbs.pause * Machine.scale).enamel(.white) }
    /// The body of the arrow, whose tip points to the right: a tin sign, amber when it wants to be seen first and white for the next step
    func pointer(strong: Bool) -> some View { toy(Drop(), face: strong ? .amberTin : .whiteTin) }
    /// One of a few large choices, and the one that is chosen is lit
    func card(_ on: Bool) -> some View { enamel(on ? .cobalt : .grey, ready: on) }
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
/// One of a few, side by side under its name: small plates, and the one that is chosen is lit
struct FewWays<T: Hashable>: View {
    let name: LocalizedStringKey, all: [(T, LocalizedStringKey)], now: T, pick: (T) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(name).font(.street(18)).accessibilityHidden(true)
            HStack(spacing: 9) {
                ForEach(all, id: \.0) { value, word in
                    Button { pick(value) } label: { Text(word) }.buttonStyle(Few(on: value == now)).accessibilityAddTraits(value == now ? .isSelected : [])
                }
            }
            .accessibilityElement(children: .contain).accessibilityLabel(name)
        }
        .fontDesign(nil)
    }
}
private struct Few: ButtonStyle {
    let on: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.street(16)).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 46 * Machine.scale)
            .enamel(on ? .cobalt : .grey, down: configuration.isPressed, ready: on).contentShape(.rect)
    }
}
/// A breaker of the electricity box, and the whole row turns it
struct Switch: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 16) {
                configuration.label.multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Breaker(on: configuration.isOn).frame(minHeight: 62).background { LinearGradient(colors: [.black.opacity(0.35), .white.opacity(0.28), .black.opacity(0.35)], startPoint: .leading, endPoint: .trailing).frame(width: 20).padding(.vertical, -8) } // on the rail that all of them hang on
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain).ticks(configuration.isOn ? 1 : 2, 0.8)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}
