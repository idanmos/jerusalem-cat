import ImageIO
import simd
import SwiftUI

/// A still printed entrance that preserves the controller order and live save hints.
struct OpeningView: View {
    let game: Game
    @FocusState private var focus: Game.Choice?
    @Environment(\.layoutDirection) private var words
    @Environment(\.dynamicTypeSize) private var letters
    @Environment(\.room) private var room

    /// Use the physical doorway on TV and desktop. Touch screens use the courtyard print.
    var body: some View {
        Group {
            if Machine.bare == nil {
                GeometryReader { space in
                    let size = space.size
                    let split = size.width > size.height * 0.72
                    let printWidth = min(size.width * 0.54, size.height * 0.77)
                    ZStack {
                        CourtyardPrint.paper.ignoresSafeArea()
                        if split {
                            HStack(spacing: 0) {
                                menu.frame(maxWidth: 460).frame(maxWidth: .infinity)
                                CourtyardPrint().frame(width: printWidth).ignoresSafeArea()
                            }
                        } else {
                            CourtyardPrint().ignoresSafeArea()
                            VStack(spacing: 0) {
                                Spacer(minLength: 0)
                                menu.background {
                                    CourtyardPrint.paper.ignoresSafeArea(edges: .bottom)
                                        .overlay(alignment: .top) {
                                            LinearGradient(colors: [CourtyardPrint.paper.opacity(0), CourtyardPrint.paper], startPoint: .top, endPoint: .bottom)
                                                .frame(height: 60).offset(y: -60)
                                        }
                                }
                            }
                        }
                    }
                }
                .defaultFocus($focus, .enter)
            } else {
                doorway
            }
        }
        .allowsHitTesting(!game.veiled)
        .opacity(game.veiled ? 0 : 1)
    }

    /// One clear way into the neighborhood, with direct access to all three secondary actions.
    private var menu: some View {
        VStack(spacing: 8) {
            waits.font(.subheadline.weight(.medium)).lineLimit(2).minimumScaleFactor(0.8)
                .multilineTextAlignment(.center).padding(.bottom, 3)
            sign(.enter) {
                Text(game.save.album == nil ? "Into the lanes" : "Back to the lanes")
                    .font(.title2.bold()).lineLimit(1).minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity, minHeight: 58)
            }
            .buttonStyle(CourtyardAction(picked: picked(.enter)))
            HStack(spacing: 4) {
                shortcut(.map, "City map", "map")
                shortcut(.album, "Album", "book.closed")
                shortcut(.settings, "Settings", "slider.horizontal.3")
            }
            MapCredit(links: true).foregroundStyle(.white).background(Color.night, in: Capsule())
        }
        .foregroundStyle(CourtyardPrint.ink)
        .padding(.horizontal, 22).padding(.bottom, 6)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    /// A labeled shortcut with a full-width touch target and visible controller focus.
    private func shortcut(_ choice: Game.Choice, _ title: LocalizedStringKey, _ symbol: String) -> some View {
        sign(choice) {
            VStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: 21, weight: .medium))
                Text(title).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, minHeight: 60).contentShape(.rect)
        }.buttonStyle(.plain).ring(picked(choice), 8)
    }

    /// The original spatial menu remains available to non-touch platforms.
    private var doorway: some View {
        GeometryReader { space in
            let size = space.full, shot = OpeningShot(aspect: Float(size.width / max(1, size.height)))
            TimelineView(.periodic(from: .now, by: 1)) { _ in wall(Lit(shot, size, game.light(at: game.hour)), low: space.safeAreaInsets.bottom) } // a minute there is a second here
                .frame(width: size.width, height: size.height).ignoresSafeArea()
        }
        .dynamicTypeSize(.large) // the signs grow with the wall
        .opacity(game.veiled ? 0 : 1).animation(.easeOut(duration: 0.25), value: game.veiled)
    }
    /// The player has asked for large letters: then each sign has one language, as large as it holds.
    private var large: Bool { letters > (room.big ? .xxLarge : .xLarge) }

    private func wall(_ w: Lit, low: CGFloat) -> some View {
        let k = w.k, cm = CGFloat(w.shot.metre) * w.size.height / 100, wide = w.shot.wide
        return ZStack {
            Color.clear.contentShape(.rect).onTapGesture { game.take(.enter) }.accessibilityHidden(true)
            Group {
                hang(.number, w, deep: 0.5) { Number(cm: cm) }.accessibilityHidden(true)
                hang(.bell, w, deep: 1) { Bell(cm: cm) }.accessibilityHidden(true)
                hang(.post, w, deep: 6) { PostBox(cm: cm) }.accessibilityHidden(true)
                hang(.plaque, w, deep: 9) { Plaque(hour: game.hour, large: large, k: k) }.accessibilitySortPriority(6)
                hang(.note, w, deep: 1) { Note(text: waits, large: large, k: k) }.accessibilitySortPriority(4)
            }
            .allowsHitTesting(false)
            hang(.enter, w, deep: 5) {
                sign(.enter) { name(game.save.album == nil ? "Into the lanes" : "Back to the lanes", 27, k, lines: 2) }.buttonStyle(Pressed(.amber, picked: picked(.enter)))
                    .background(alignment: .top) { Cord().stroke(Color(red: 0.16, green: 0.13, blue: 0.11), lineWidth: 2 * k).frame(width: 130 * k, height: 32 * k).offset(y: -26 * k) }
            }
            .accessibilitySortPriority(5)
            hang(.map, w, deep: 3) { sign(.map) { name("City map", wide ? 28 : 24, k) }.buttonStyle(Pressed(.turquoise, picked: picked(.map))) }.accessibilitySortPriority(3)
            hang(.album, w, deep: 3) {
                sign(.album) { Piece(drawing: AlbumView.wall.last { game.save.has($0.id) }?.id ?? "flower", k: k) { name("Album", 18, k, second: false) } }.buttonStyle(Sinks(picked: picked(.album)))
            }
            .accessibilitySortPriority(2)
            hang(.settings, w, deep: 11) { sign(.settings) { Cabinet(k: k) { name("Settings", 18, k, second: false) } }.buttonStyle(Sinks(picked: picked(.settings))) }.accessibilitySortPriority(1)
            MapCredit(links: true).environment(\.layoutDirection, words).frame(maxWidth: wide ? 264 * k : w.size.width - 16)
                .position(x: wide ? w.at(w.shot.place(.plaque).u, 0).x : w.size.width / 2, y: w.size.height - max(low, 4) - (wide ? 17 : 11) * Machine.scale)
        }
        .environment(\.layoutDirection, .leftToRight).defaultFocus($focus, .enter) // a wall is not turned round in Hebrew; what has words on it turns by itself
    }

    private func picked(_ choice: Game.Choice) -> Bool { game.isPicked(choice) || focus == choice }
    private func sign(_ choice: Game.Choice, @ViewBuilder _ face: () -> some View) -> some View { Button { game.take(choice) } label: { face() }.focused($focus, equals: choice) }
    private func name(_ key: String.LocalizationValue, _ size: CGFloat, _ k: CGFloat, lines: Int = 1, second: Bool = true) -> some View {
        Group {
            if large { Text(String(localized: key)).font(.street(size * 1.3 * k / Machine.scale)).fontDesign(nil).lineLimit(lines).multilineTextAlignment(.center).minimumScaleFactor(0.5) }
            else { Bilingual(key, size: size * k / Machine.scale, second: second) }
        }
        .padding(.horizontal, 10 * k)
    }

    /// A thing on the wall in the light of the hour, with its shadow. `deep`: how far its face stands before the wall
    private func hang(_ thing: OpeningShot.Thing, _ w: Lit, deep: CGFloat, @ViewBuilder _ face: () -> some View) -> some View {
        let p = w.shot.place(thing), sunny = w.before > 0.06 && game.sunny(OpeningShot.on(p.u, p.v, out: 0.1)), falls = w.falls(sunny)
        return face().environment(\.layoutDirection, words).frame(width: CGFloat(p.wide) * w.k, height: CGFloat(p.high) * w.k)
            .background { RoundedRectangle(cornerRadius: min(6, deep) * w.k).fill(.black.opacity(sunny ? 0.55 : 0.35)).blur(radius: (sunny ? 1.2 : min(5, deep)) * w.k).offset(x: falls.width * deep * w.k, y: falls.height * deep * w.k) }
            .colorMultiply(w.tint(sunny)).animation(.easeInOut(duration: 1.5), value: sunny).position(w.at(p.u, p.v, thing == .note ? -0.24 : 0)) // the note is on the leaf, and that lies back in the wall
    }

    /// What there is to do there now
    private var waits: Text {
        let left = Album.secrets.count - game.save.secretsFound
        return !game.save.has(Courtyard.secret) ? Text(game.save.album == nil ? "A kitten is waiting on the roof" : "The kitten is still on the roof") : left > 0 ? Text("\(left) secrets still out there") : Text("You know every corner here")
    }
}

/// Where a point of the wall is on the screen, and how the hour lights what hangs there
private struct Lit {
    let shot: OpeningShot, size: CGSize, k: CGFloat
    let before: Float // how far the sun stands before the wall, and not behind it
    private let eye: Eye, look: Look, aside: Float
    static let sun = V3(1, 0.92, 0.85), shade = V3(0.87, 0.90, 0.95), lamp = V3(0.97, 0.90, 0.80) // no redder and no darker: the words keep 4.5 to 1 (contrast.py)

    init(_ shot: OpeningShot, _ size: CGSize, _ look: Look) {
        (self.shot, self.size, self.look, k, eye) = (shot, size, look, CGFloat(shot.point) * size.height, shot.eye)
        before = simd_dot(look.toLight, OpeningShot.on(0, 0, out: 1) - OpeningShot.door); aside = simd_dot(look.toLight, OpeningShot.on(1, 0) - OpeningShot.door)
    }
    /// By metres from the door, as in OpeningShot
    func at(_ u: Float, _ v: Float, _ out: Float = 0) -> CGPoint {
        let p = eye.seen(OpeningShot.on(u, v, out: out), aspect: shot.aspect)
        return CGPoint(x: CGFloat(1 + p.x) / 2 * size.width, y: CGFloat(1 + p.y) / 2 * size.height)
    }
    func falls(_ sunny: Bool) -> CGSize { sunny ? CGSize(width: CGFloat(clamp(-aside / before, -2.5, 2.5)), height: CGFloat(clamp(look.toLight.y / before, 0, 2.5))) : CGSize(width: 0, height: 0.7) }
    /// After dark the lamp over the door lights the signs.
    func tint(_ sunny: Bool) -> Color {
        let day = sunny ? simd_max((V3(2, 2, 2) + look.lightColour) / 3, Lit.sun) : Lit.shade, c = day + (Lit.lamp - day) * look.lamps
        return Color(red: Double(c.x), green: Double(c.y), blue: Double(c.z))
    }
}

// MARK: - what hangs there

/// The name, carved into a slab of the city's stone and painted, with the place and its hour
private struct Plaque: View {
    let hour: Float, large: Bool, k: CGFloat
    private static let ink = Color(red: 0.07, green: 0.12, blue: 0.29)
    private static let stone = (try? Files.url("plaster", "jpg")).flatMap { CGImageSourceCreateWithURL($0 as CFURL, nil) }.flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) }

    var body: some View {
        VStack(spacing: 2 * k) {
            Text("Jerusalem Cat").titled(44 * k / Machine.scale).frame(height: 46 * k).accessibilityAddTraits(.isHeader)
            HStack(spacing: 6 * k) {
                if !large, let other = Bilingual.across { Text(verbatim: String(localized: "Jerusalem Cat", bundle: other)).accessibilityHidden(true) }
                if !large { Spacer(minLength: 0) }
                Text("Nahlaot"); Text(verbatim: hour.clock).monospacedDigit()
            }
            .titled((large ? 21 : 16) * k / Machine.scale).frame(height: 20 * k)
        }
        .foregroundStyle(Self.ink.shadow(.inner(color: .black.opacity(0.7), radius: k, y: 1.2 * k))).shadow(color: .white.opacity(0.6), radius: 0, y: 1.2 * k) // the lower edge of each cut catches the light
        .lineLimit(1).minimumScaleFactor(0.5).padding(.horizontal, 20 * k).frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            Color(red: 0.90, green: 0.84, blue: 0.72).overlay { if let stone = Self.stone { Image(decorative: stone, scale: 1).resizable(resizingMode: .tile).blendMode(.multiply).brightness(0.14) } }
                .overlay { RoundedRectangle(cornerRadius: 3 * k).strokeBorder(LinearGradient(colors: [.white.opacity(0.75), .black.opacity(0.4)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 4 * k) }
                .overlay { RoundedRectangle(cornerRadius: 2 * k).strokeBorder(LinearGradient(colors: [.black.opacity(0.35), .white.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.5 * k).padding(9 * k) }
                .clipShape(.rect(cornerRadius: 3 * k))
        }
        .accessibilityElement(children: .combine)
    }
}

/// A word from a neighbour, taped to the door
private struct Note: View {
    let text: Text, large: Bool, k: CGFloat
    var body: some View {
        text.font(.street((large ? 20 : 15) * k / Machine.scale, heavy: false)).fontDesign(nil).foregroundStyle(Color.night).multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.6)
            .padding(7 * k).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(red: 0.98, green: 0.96, blue: 0.90))
            .overlay(alignment: .top) { Color(red: 0.86, green: 0.80, blue: 0.62).frame(width: 34 * k, height: 11 * k).rotationEffect(.degrees(2)).offset(y: -6 * k) }
            .rotationEffect(.degrees(-3))
    }
}

/// A tile out of the album's wall, the last one found or the flower, and its name on a small plate
private struct Piece<Name: View>: View {
    let drawing: String, k: CGFloat
    @ViewBuilder let name: Name
    var body: some View {
        Tile(drawing: drawing, painted: true).padding(3 * k).background(Color.cobalt).padding(3 * k).background(Color.glazed).padding(2 * k).background(Color.cobalt).frame(width: 104 * k, height: 104 * k)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .overlay(alignment: .bottom) { name.frame(width: 126 * k, height: 34 * k).enamel(.cobalt) }
    }
}

/// The electricity box of the house: painted steel, with a window on its breakers
private struct Cabinet<Name: View>: View {
    let k: CGFloat
    @ViewBuilder let name: Name
    var body: some View {
        VStack(spacing: 6 * k) {
            HStack(spacing: 4 * k) { ForEach(0..<3) { i in Breaker(on: i != 1).scaleEffect(0.84 * k / Machine.scale).frame(width: 29 * k, height: 42 * k) } }
                .padding(.horizontal, 7 * k).padding(.vertical, 5 * k).background(Color.cupboard.shadow(.inner(color: .black.opacity(0.7), radius: 3 * k, y: 2 * k)), in: .rect(cornerRadius: 3 * k))
            name.frame(width: 108 * k, height: 34 * k).enamel(.red)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            Steel(colour: .iron, k: k).overlay { RoundedRectangle(cornerRadius: 4 * k).stroke(.black.opacity(0.4), lineWidth: 1.2 * k).padding(4.5 * k) }
                .overlay(alignment: .leading) { VStack { hinge; Spacer(); hinge }.padding(.vertical, 16 * k).offset(x: -1.5 * k) }
        }
    }
    private var hinge: some View { Capsule().fill(Color.iron.mix(with: .black, by: 0.35).gradient).frame(width: 5 * k, height: 15 * k) }
}

/// A sheet of painted steel with a folded rim
private struct Steel: View {
    let colour: Color, k: CGFloat
    var body: some View { RoundedRectangle(cornerRadius: 4 * k).fill(colour.gradient.shadow(.inner(color: .white.opacity(0.6), radius: k, x: k, y: 1.5 * k)).shadow(.inner(color: .black.opacity(0.45), radius: k, x: -k, y: -1.5 * k))) }
}

/// From a nail to both ends of the board
private struct Cord: Shape {
    func path(in r: CGRect) -> Path { Path { $0.move(to: CGPoint(x: r.minX, y: r.maxY)); $0.addLine(to: CGPoint(x: r.midX, y: r.minY)); $0.addLine(to: CGPoint(x: r.maxX, y: r.maxY)) } }
}

// The small things of a house have their true sizes, in centimetres.

/// The number of the house
private struct Number: View {
    let cm: CGFloat
    var body: some View {
        Text(verbatim: "\(OpeningShot.number)").font(.street(13 * cm / Machine.scale)).fontDesign(nil).foregroundStyle(.white).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { RoundedRectangle(cornerRadius: 0.8 * cm).fill(Color(red: 0.08, green: 0.17, blue: 0.45)).strokeBorder(.white, lineWidth: 0.8 * cm) }
    }
}

/// The bell, and beside it the name, which is not known
private struct Bell: View {
    let cm: CGFloat
    var body: some View {
        VStack(spacing: 1.2 * cm) {
            Circle().fill(RadialGradient(colors: [Color(red: 0.98, green: 0.87, blue: 0.58), Color(red: 0.55, green: 0.38, blue: 0.14)], center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: 3.4 * cm)).frame(width: 4.6 * cm, height: 4.6 * cm).shadow(color: .black.opacity(0.6), radius: 0.3 * cm, y: 0.4 * cm)
            Color.white.frame(width: 4.8 * cm, height: 2.2 * cm).border(.black.opacity(0.4), width: 0.3 * cm)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity).background(Steel(colour: Color(red: 0.84, green: 0.81, blue: 0.74), k: 0.35 * cm))
    }
}

/// The letter box: a flap over the slot, with a letter in it, a window and a lock
private struct PostBox: View {
    let cm: CGFloat
    private let paint = Color(red: 0.47, green: 0.49, blue: 0.47)
    var body: some View {
        VStack(spacing: 0) {
            Color(red: 0.96, green: 0.94, blue: 0.88).frame(width: 13 * cm, height: 3 * cm).rotationEffect(.degrees(-4)).offset(x: 2 * cm, y: 1.4 * cm)
            RoundedRectangle(cornerRadius: 0.5 * cm).fill(paint.mix(with: .white, by: 0.22).gradient).frame(height: 6.5 * cm).shadow(color: .black.opacity(0.7), radius: 0.4 * cm, y: 0.8 * cm)
            Spacer(minLength: 0)
            HStack(spacing: 0) {
                Color(red: 0.12, green: 0.13, blue: 0.14).frame(width: 11 * cm, height: 4.5 * cm).border(paint.mix(with: .black, by: 0.4), width: 0.5 * cm)
                Spacer(minLength: 0)
                Circle().fill(Color(red: 0.78, green: 0.70, blue: 0.48)).overlay { Color.black.opacity(0.8).frame(width: 0.5 * cm, height: 1.6 * cm) }.frame(width: 3 * cm, height: 3 * cm)
            }
        }
        .padding(.horizontal, 3 * cm).padding(.top, 2 * cm).padding(.bottom, 5 * cm).background(Steel(colour: paint, k: 0.5 * cm))
    }
}

/// What is not a plate gives way under a finger as plates do.
private struct Sinks: ButtonStyle {
    let picked: Bool
    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed
        configuration.label.contentShape(.rect).ring(picked, 6).brightness(down ? -0.07 : 0).offset(y: down ? 3 : 0).ticks(down ? 1 : 0)
            .animation(down ? .easeOut(duration: 0.05) : .spring(duration: 0.3, bounce: 0.5), value: down)
    }
}

/// The central screen-print panel is framed independently of system reading direction.
struct CourtyardPrint: View {
    @Environment(\.layoutDirection) private var reading
    static let ink = Color(red: 0, green: 0.26, blue: 0.31)
    static let paper = Color(red: 1, green: 0.92, blue: 0.78)

    var body: some View {
        GeometryReader { space in
            let w = space.size.width, h = space.size.height
            let height = max(h, w * 1.65)
            ZStack {
                Image(decorative: "CourtyardPoster").resizable()
                    .frame(width: max(3.025 * w, 1.51 * height), height: height)
                Text(verbatim: String(localized: "Jerusalem Cat").replacingOccurrences(of: " ", with: "\n"))
                    .font(.system(size: min(w * 0.122, height * 0.061), weight: .black, design: .rounded))
                    .lineLimit(2).minimumScaleFactor(0.65)
                    .accessibilityLabel("Jerusalem Cat")
                    .fontDesign(nil).multilineTextAlignment(.center)
                    .foregroundStyle(Self.paper).shadow(color: Self.ink, radius: 2, y: 3)
                    .frame(width: min(w * 0.55, height * 0.265))
                    .offset(x: w * (reading == .rightToLeft ? -0.14 : 0.14), y: -height * 0.26)
                    .accessibilityAddTraits(.isHeader)
            }
            .frame(width: w, height: height)
            .frame(width: w, height: h, alignment: .top)
            .clipped()
        }
    }
}

/// A glazed teal sign with an inset line, a strong pressed state and no ambient animation.
struct CourtyardAction: ButtonStyle {
    let picked: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.foregroundStyle(CourtyardPrint.paper)
            .background(CourtyardPrint.ink, in: RoundedRectangle(cornerRadius: 10))
            .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(CourtyardPrint.paper.opacity(0.8)).padding(4) }
            .brightness(configuration.isPressed ? 0.15 : 0)
            .ring(picked, 10)
    }
}
