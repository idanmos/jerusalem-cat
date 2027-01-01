import CoreText
import SwiftUI

// Everything that is pressed is a real thing on a Jerusalem wall: a tin plate, a painted shutter, a breaker in its box.
// The pictures carry light and wear and no colour (tools/street-art.py). The colours are here, and tools/contrast.py reads them.

/// What a plate is for. Amber: the one thing to do next. Cobalt: the album, a pause, the way back. Turquoise: the map, the meow. Red: the settings.
/// White: numbers and plain facts. Grey: one of a few, and not lit.
enum Enamel {
    case amber, cobalt, turquoise, red, white, grey
    var tin: Color { switch self { case .amber: .amberTin; case .cobalt: .cobaltTin; case .turquoise: .turquoiseTin; case .red: .redTin; case .white: .whiteTin; case .grey: .greyTin } }
    /// the words on it
    var ink: Color { self == .amber || self == .white ? .night : .glazed }
}
extension Color {
    static let amberTin = Color(red: 1, green: 0.70, blue: 0.20), cobaltTin = Color(red: 0.10, green: 0.27, blue: 0.74), turquoiseTin = Color(red: 0, green: 0.42, blue: 0.44)
    static let redTin = Color(red: 0.78, green: 0.10, blue: 0.11), whiteTin = Color(red: 0.95, green: 0.93, blue: 0.88), greyTin = Color(red: 0.32, green: 0.35, blue: 0.40), cupboard = Color(red: 0.21, green: 0.23, blue: 0.27) // the inside of the electricity box
    static let iron = Color(red: 0.60, green: 0.62, blue: 0.63), patch = Color(red: 0.045, green: 0.055, blue: 0.115) // bare slats, and the calm ground under words that are painted on them
}

// MARK: - letters

extension Font {
    /// Rubik, for tin and iron (Data/Fonts, SIL Open Font License). It follows the player's own size of letters.
    @MainActor static func street(_ size: CGFloat, heavy: Bool = true) -> Font {
        _ = rubik
        return .custom("Rubik", size: size * Machine.scale, relativeTo: .body).weight(heavy ? .bold : .semibold)
    }
    private static let rubik = (try? Files.url("Fonts/Rubik", "ttf")).map { CTFontManagerRegisterFontsForURL($0 as CFURL, .process, nil) }
}

/// A word as the city writes it: large in the language of the phone, and small under it in the other one, which is not read aloud.
struct Bilingual: View {
    private let word: String, other: String?, size: CGFloat
    static let hebrew = Bundle.main.preferredLocalizations.first == "he", across = Bundle.main.path(forResource: hebrew ? "en" : "he", ofType: "lproj").flatMap(Bundle.init(path:))

    init(_ key: String.LocalizationValue, size: CGFloat, second: Bool = true) {
        (word, self.size) = (String(localized: key), size)
        other = second ? Bilingual.across.map { String(localized: key, bundle: $0) } : nil
    }
    var body: some View {
        VStack(spacing: 0) {
            Text(verbatim: word).font(.street(size))
            if let other, other != word { Text(verbatim: other).font(.street(max(11, size * 0.58) + (Bilingual.hebrew ? 0 : 1.5), heavy: false)).accessibilityHidden(true) } // Hebrew has no capitals, and looks smaller beside them
        }
        .fontDesign(nil).lineLimit(1).minimumScaleFactor(0.6)
    }
}

// MARK: - tin

extension View {
    /// A tin plate with four bolts and a worn rim, any size from 40 points. `down`: a finger is on it, and it gives way. `ready`: it catches the light.
    func enamel(_ colour: Enamel, down: Bool = false, ready: Bool = false) -> some View { modifier(Plate(colour: colour, down: down, ready: ready)) }

    /// A short hard tick, each time the number changes. A television has nothing to feel it with.
    @ViewBuilder func ticks(_ number: Int, _ hard: Double = 0.6) -> some View {
        #if os(tvOS)
        self
        #else
        modifier(StreetTick(number: number, hard: hard))
        #endif
    }
}

extension EnvironmentValues {
    /// Shared by shutter and menu feedback, including controls without direct game access.
    @Entry var gameVibration = false
}

#if !os(tvOS)
private struct StreetTick: ViewModifier {
    @Environment(\.gameVibration) private var enabled
    let number: Int
    let hard: Double

    /// Plays a single tick for an enabled, nonzero transition.
    func body(content: Content) -> some View {
        content.sensoryFeedback(.impact(flexibility: .rigid, intensity: hard), trigger: number) { old, new in
            enabled && new != 0 && old != new
        }
    }
}
#endif

private struct Plate: ViewModifier {
    let colour: Enamel, down: Bool, ready: Bool
    func body(content: Content) -> some View {
        content.foregroundStyle(colour.ink)
            .background {
                RoundedRectangle(cornerRadius: 8, style: .circular).fill(colour.tin.shadow(.drop(color: .black.opacity(0.5), radius: down ? 1.5 : 4, y: down ? 1 : 4)))
                    .overlay { Image(decorative: "Tin").resizable(capInsets: EdgeInsets(top: 20, leading: 20, bottom: 20, trailing: 20), resizingMode: .tile).scaleEffect(x: colour == .cobalt || colour == .white ? -1 : 1) } // neighbours are not chipped alike
                    .overlay { if ready { Glow().transition(.opacity) } }
            }
            .brightness(down ? -0.07 : 0).offset(y: down ? 3 : 0)
            .animation(down ? .easeOut(duration: 0.05) : .spring(duration: 0.3, bounce: 0.5), value: down).animation(.easeOut(duration: 0.2), value: ready)
            .mounted()
    }
}

/// A warm light on the rim of a plate and on its bolts
struct Glow: View {
    var breathes = false
    @State private var low = false
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        Image(decorative: "TinGlow").resizable(capInsets: EdgeInsets(top: 28, leading: 28, bottom: 28, trailing: 28)).padding(-8).opacity(low ? 0.35 : 1).allowsHitTesting(false)
            .onAppear { if breathes && !calm { withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { low = true } } }
    }
}

/// An open electricity box on a stone wall. It fills the screen between the safe areas, and what stands in it keeps clear of its edge.
struct Cupboard: View {
    var body: some View {
        ZStack {
            Image(decorative: "Pavement").resizable(resizingMode: .tile).overlay(Color.night.opacity(0.35)).ignoresSafeArea()
            RoundedRectangle(cornerRadius: 8, style: .circular).fill(Color.cupboard.shadow(.inner(color: .black.opacity(0.55), radius: 9, y: 5)).shadow(.drop(color: .black.opacity(0.6), radius: 7, y: 5)))
                .overlay { Image(decorative: "Tin").resizable(capInsets: EdgeInsets(top: 20, leading: 20, bottom: 20, trailing: 20), resizingMode: .tile) }.padding(6)
        }
        .accessibilityHidden(true)
    }
}
/// A breaker of the box: up and lit is on
struct Breaker: View {
    let on: Bool
    var body: some View {
        Image(decorative: "Breaker").overlay { Image(decorative: "BreakerLever").offset(y: on ? -7 : 9) }
            .overlay {
                Circle().fill(RadialGradient(colors: on ? [Color(red: 1, green: 0.93, blue: 0.75), Color(red: 1, green: 0.38, blue: 0.16)] : [Color(red: 0.42, green: 0.16, blue: 0.13), Color(red: 0.26, green: 0.09, blue: 0.08)], center: .center, startRadius: 0, endRadius: 3))
                    .frame(width: 5, height: 5).shadow(color: Color(red: 1, green: 0.42, blue: 0.16).opacity(on ? 1 : 0), radius: 4).offset(y: 19.4)
            }
            .frame(width: 34, height: 50).scaleEffect(Machine.scale).frame(width: 34 * Machine.scale, height: 50 * Machine.scale)
            .animation(.spring(duration: 0.16, bounce: 0.3), value: on)
    }
}

// MARK: - iron

/// What hangs on a shutter or is written on it, and how much of the slats goes over it
private struct Hung: PreferenceKey {
    static let defaultValue: [(at: Anchor<CGRect>, slats: Double)] = []
    static func reduce(value: inout [(at: Anchor<CGRect>, slats: Double)], nextValue: () -> [(at: Anchor<CGRect>, slats: Double)]) { value += nextValue() }
}
extension View {
    /// It hangs on the iron: no slats go over it. Plates of enamel do so by themselves.
    func mounted() -> some View { transformAnchorPreference(key: Hung.self, value: .bounds) { $0.append(($1, 0)) } }
    /// Words that are painted on the iron, on a calm patch: the slats go over them only faintly, so that they are read at any height.
    func calm(_ ground: Color = .patch) -> some View {
        background { Patch().fill(ground).padding(.horizontal, -Patch.more.width).padding(.vertical, -Patch.more.height) }.transformAnchorPreference(key: Hung.self, value: .bounds) { $0.append(($1, 0.3)) }
    }
}
/// A field rolled on with paint: its edges are not quite straight
private struct Patch: Shape {
    static let more = CGSize(width: 9, height: 3) // beyond the words
    func path(in r: CGRect) -> Path {
        Path { p in
            let across = max(3, Int(r.width / 14)), down = max(2, Int(r.height / 12))
            func off(_ i: Int) -> CGFloat { CGFloat(sin(Double(i) * 2.7) + sin(Double(i) * 1.13 + 2)) * 0.55 }
            var points: [CGPoint] = []
            for i in 0...across { points.append(CGPoint(x: r.minX + r.width * CGFloat(i) / CGFloat(across), y: r.minY + off(i))) }
            for i in 1..<down { points.append(CGPoint(x: r.maxX + off(i + 40), y: r.minY + r.height * CGFloat(i) / CGFloat(down))) }
            for i in 0...across { points.append(CGPoint(x: r.maxX - r.width * CGFloat(i) / CGFloat(across), y: r.maxY + off(i + 70))) }
            for i in 1..<down { points.append(CGPoint(x: r.minX + off(i + 90), y: r.maxY - r.height * CGFloat(i) / CGFloat(down))) }
            p.addLines(points); p.closeSubpath()
        }
    }
}

/// Painted iron that hangs from the top and fills the screen, safe areas too. `foot`: how far down it reaches, 0 to 1 of the height; its slats run with it. Below 0 its box leaves the screen as well.
/// The painting is laid out over the whole screen, stays where it is and is cut by the lower edge. With `rest` it goes up and down with the iron, as real paint does, from the place where it is right.
struct Shutter<Paint: View>: View, Animatable {
    nonisolated private var foot: CGFloat
    private let rest: CGFloat?, paint: Paint
    /// Interpolation reads and writes only the scalar on this view value.
    nonisolated var animatableData: CGFloat { get { foot } set { foot = newValue } }
    @Environment(\.room) private var room
    @Environment(\.accessibilityReduceMotion) private var calm

    init(foot: CGFloat, rest: CGFloat? = nil, @ViewBuilder paint: () -> Paint) { (self.foot, self.rest, self.paint) = (foot, rest, paint()) }

    var body: some View {
        GeometryReader { space in
            let k = Machine.scale, size = space.full, edge = max(0, size.height * foot), rail = 15 * k, bar = 18 * k, case_ = max(space.safeAreaInsets.top, 26 * k)
            let moved = rest.map { size.height * (max(0, foot) - $0) } ?? 0 // the sheet, with all that is painted on it. In its own places nothing changes meanwhile, so nothing is drawn again
            ZStack(alignment: .top) {
                Color.iron.frame(height: edge)
                paint.frame(width: size.width, height: size.height)
                    .overlayPreferenceValue(Hung.self) { hung in GeometryReader { here in slats(size, edge - bar - moved, hung.map { (here[$0.at], $0.slats) }) }.allowsHitTesting(false) }
                    .clipShape(Upper(height: edge - moved)).contentShape(Upper(height: edge - moved)).modifier(Lift(y: moved).ignoredByLayout())
                Group {
                    if foot < 1 { shade(0.55).frame(height: 30 * k).offset(y: edge) } // it hangs a little before the wall
                    HStack { Repeated(name: "Rail").frame(width: rail); Spacer(); Repeated(name: "Rail").frame(width: rail) }.frame(height: edge)
                    Repeated(name: "ShutterBar").frame(height: bar).overlay { Image(decorative: "ShutterHandle").scaleEffect(k).offset(y: 3 * k) }.padding(.horizontal, rail).offset(y: edge - bar)
                    shade(0.6).frame(height: 14 * k).offset(y: case_)
                    Repeated(name: "ShutterBox").frame(height: 72 * k).offset(y: case_ - 72 * k)
                }
                .allowsHitTesting(false).accessibilityHidden(true)
            }
            .frame(width: size.width, height: size.height, alignment: .top).clipped()
            .modifier(Lift(y: size.height * min(0, foot)).ignoredByLayout()).ignoresSafeArea()
            .ticks(calm ? 0 : Int(edge / (2 * slat)), 0.35)
        }
        .fontDesign(nil)
    }

    private var slat: CGFloat { 23 * Machine.scale * (room.big ? 1.3 : 1) }
    private func shade(_ dark: Double) -> some View { LinearGradient(colors: [.black.opacity(dark), .clear], startPoint: .top, endPoint: .bottom) }

    /// The light on the slats, over all that is painted. They hang on the bar, so they move with it, and whatever hangs on them keeps them off itself.
    private func slats(_ size: CGSize, _ foot: CGFloat, _ hung: [(at: CGRect, slats: Double)]) -> some View {
        let block = slat * 12, tall = (size.height / block).rounded(.up) * block + block
        return Repeated(name: "Slats", scale: slat / 23).frame(width: size.width, height: tall).offset(y: foot - tall)
            .frame(width: size.width, height: size.height, alignment: .top)
            .mask {
                Canvas { space, size in
                    space.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black))
                    space.blendMode = .destinationOut
                    for h in hung { space.fill(h.slats > 0 ? Patch().path(in: h.at.insetBy(dx: -Patch.more.width, dy: -Patch.more.height)) : Path(roundedRect: h.at, cornerRadius: 8), with: .color(.black.opacity(1 - h.slats))) }
                }
            }
    }
}
/// Up and down only for the eye: the layout, and with it the safe areas and the places of what hangs on the iron, does not see it
private struct Lift: GeometryEffect {
    let y: CGFloat
    func effectValue(size: CGSize) -> ProjectionTransform { ProjectionTransform(CGAffineTransform(translationX: 0, y: y)) }
}
private struct Upper: Shape {
    let height: CGFloat
    func path(in r: CGRect) -> Path { Path(CGRect(x: r.minX, y: r.minY, width: r.width, height: height)) }
}
/// A picture laid side by side, as large as all else on this screen
private struct Repeated: View {
    let name: String
    var scale = Machine.scale
    var body: some View {
        GeometryReader { space in
            Image(decorative: name).resizable(resizingMode: .tile).frame(width: space.size.width / scale, height: space.size.height / scale).scaleEffect(scale, anchor: .topLeading)
        }
    }
}
