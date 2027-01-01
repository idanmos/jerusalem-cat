import SwiftUI

/// The iron shutter of a shop comes down before the street, which stands still behind it. Painted on it are the day with a sun to move, the cat and the clock; under them hangs what can be pressed.
/// It is there as long as one plays, and empty until the game stops: a view that has left its place can no longer be pulled up.
struct PauseView: View {
    let game: Game
    @State private var shown = false
    @State private var down = false
    @State private var raised = false              // the sun is moved, and the street is seen in its light
    @State private var settled = false             // it is down, and from now on its edge moves without the painting
    @State private var falls: Task<Void, Never>?
    @Environment(\.layoutDirection) private var words
    @Environment(\.accessibilityReduceMotion) private var calm
    static let fall = Animation.spring(duration: 0.42, bounce: 0.1), pull = Animation.easeIn(duration: 0.3)

    /// Keep the game still behind a short menu and reveal daylight controls on demand.
    var body: some View {
        #if os(iOS)
        if game.screen == .paused {
            CourtyardPause(game: game)
        }
        #else
        shutter
        #endif
    }

    /// Keep the operable shutter on Mac and TV.
    @ViewBuilder private var shutter: some View {
        let paused = game.screen == .paused
        GeometryReader { space in
            if shown {
                let box = max(space.safeAreaInsets.top, 26 * Machine.scale), iron = Iron(space.full, box: box)
                ZStack {
                    Shutter(foot: !down && !calm ? -0.1 : raised ? iron.raised : Iron.foot, rest: settled && (down || raised) ? nil : Iron.foot) { painting(iron) }
                        .opacity(down || !calm ? 1 : 0)
                    if raised { // a touch on the street brings it down at once
                        VStack(spacing: 0) {
                            Spacer(minLength: 0).frame(height: iron.size.height * iron.raised)
                            Color.clear.contentShape(.rect).onTapGesture { drop() }
                        }
                        .ignoresSafeArea().accessibilityHidden(true)
                    }
                }
                .allowsHitTesting(paused).accessibilityHidden(!paused)
                .onAppear { withAnimation(Self.fall) { down = true } }
                .task { try? await Task.sleep(for: .seconds(0.5)); settled = true }
            }
        }
        .onChange(of: paused, initial: true) { _, paused in
            if paused { shown = true; if !down { withAnimation(Self.fall) { down = true } } }
            else { withAnimation(Self.pull) { down = false } completion: { if game.screen != .paused { falls?.cancel(); (shown, raised, settled) = (false, false, false) } } }
        }
    }

    private func painting(_ iron: Iron) -> some View {
        let k = iron.k, wide = iron.wide, turned: CGFloat = words == .rightToLeft ? -1 : 1, side: CGFloat = wide ? 180 * turned : 0
        let way = Way(middle: iron.at(-side, 0).x, foot: iron.at(0, wide ? 172 : 250).y, wide: 146 * k, high: (wide ? 134 : 208) * k)
        return ZStack {
            Coat(eye: CGPoint(x: way.middle, y: way.foot - way.high * 0.45), roofs: iron.at(0, wide ? 236 : 336).y, k: k).allowsHitTesting(false)
            DayArc(game: game, way: way, k: k, stir: stir)
            Group {
                lock(k).frame(width: 326 * k, height: 58 * k).environment(\.layoutDirection, words).position(iron.at(-side, wide ? 258 : 351))
                Button { game.take(.resume) } label: {
                    HStack(spacing: 18 * k) { Image(systemName: "pawprint.fill").font(.system(size: 42 * k)); Bilingual("Keep going", size: 36 * k / Machine.scale) }
                }
                .buttonStyle(Pressed(.amber, picked: game.isPicked(.resume))).frame(width: 338 * k, height: 86 * k).environment(\.layoutDirection, words).position(iron.at(side, wide ? 62 : 432))
                plate(.album, "Album", .album, .cobalt, k).position(iron.at(side - 116 * turned, wide ? 166 : 535))
                plate(.map, "City map", .map, .turquoise, k).position(iron.at(side, wide ? 166 : 535))
                plate(.settings, "Settings", .gear, .red, k).position(iron.at(side + 116 * turned, wide ? 166 : 535))
                Button { game.take(.again) } label: {
                    Label("From the start", systemImage: "arrow.counterclockwise").font(.street(18 * k / Machine.scale)).foregroundStyle(Color.glazed).calm(Paint.coat[3]).padding(.horizontal, 18).fixedSize(horizontal: true, vertical: false).frame(minHeight: 44).contentShape(.rect)
                }
                .buttonStyle(Bare()).ring(game.isPicked(.again), 12).environment(\.layoutDirection, words).position(iron.at(side, wide ? 258 : 615))
            }
            .allowsHitTesting(!raised) // cut away is not out of reach
        }
        .environment(\.layoutDirection, .leftToRight) // morning is on the left in Hebrew too, as on a clock; what has words turns by itself
    }

    private func lock(_ k: CGFloat) -> some View {
        Button { game.take(.hour) } label: {
            HStack(spacing: 12 * k) {
                Bilingual("Stay in this hour", size: 21 * k / Machine.scale, second: 58 * k >= 56).calm(Paint.roofs)
                Spacer(minLength: 0)
                Padlock(shut: game.hourHeld, k: k)
            }
            .foregroundStyle(Color.glazed).padding(.horizontal, 10 * k).frame(maxHeight: .infinity).contentShape(.rect)
        }
        .buttonStyle(Bare()).ring(game.isPicked(.hour), 12).sensoryFeedback(.impact(weight: .heavy), trigger: game.hourHeld) { _, _ in game.controls.vibration }
        .accessibilityRepresentation { Toggle("Stay in this hour", isOn: Binding(get: { game.hourHeld }, set: { _ in game.take(.hour) })) }
    }

    private func plate(_ choice: Game.Choice, _ name: String.LocalizationValue, _ sign: Drawing, _ colour: Enamel, _ k: CGFloat) -> some View {
        Button { game.take(choice) } label: {
            VStack(spacing: 3 * k) { sign.fill(style: FillStyle(eoFill: true)).frame(width: 38 * k, height: 38 * k).environment(\.layoutDirection, .leftToRight); Bilingual(name, size: 17 * k / Machine.scale) }.padding(.horizontal, 6 * k)
        }
        .buttonStyle(Pressed(colour, picked: game.isPicked(choice))).frame(width: 106 * k, height: 94 * k).environment(\.layoutDirection, words)
    }

    /// The edge goes up to the clock while the sun moves, and comes down a second after.
    private func stir(held: Bool) {
        falls?.cancel(); settled = true
        if !raised { withAnimation(calm ? nil : .easeOut(duration: 0.3)) { raised = true } }
        falls = held ? nil : Task { try? await Task.sleep(for: .seconds(1)); if !Task.isCancelled { drop() } }
    }
    private func drop() { falls?.cancel(); withAnimation(calm ? nil : Self.fall) { raised = false } }

    /// Where things are on the iron: measured on a phone 390 wide, upright and on its side, and grown with the screen.
    private struct Iron {
        static let foot: CGFloat = 0.853
        let size: CGSize, wide: Bool, k: CGFloat, top: CGFloat, raised: CGFloat // `raised`: its edge just under the clock
        @MainActor init(_ size: CGSize, box: CGFloat) {
            let bar = 18 * Machine.scale, free = CGSize(width: size.width - 30 * Machine.scale, height: size.height * Self.foot - box - bar)
            (self.size, wide) = (size, size.width > size.height)
            let sheet = wide ? CGSize(width: 716, height: 292) : CGSize(width: 356, height: 642)
            k = min(free.width / sheet.width, free.height / sheet.height, 1.7 * Machine.scale)
            top = box + (free.height - sheet.height * k) / 2
            raised = (top + (wide ? 220 : 318) * k + bar) / size.height
        }
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: size.width / 2 + x * k, y: top + y * k) }
    }
}

// MARK: - the sun

/// The ellipse the sun goes on, 24 hours from its left foot to its right
private struct Way: Equatable {
    static let last: Float = 23.98
    let middle, foot, wide, high: CGFloat
    func place(_ hour: Float, out: CGFloat = 0) -> CGPoint { let a = Double.pi * (1 - Double(hour) / 24); return CGPoint(x: middle + (wide + out) * cos(a), y: foot - (high + out) * sin(a)) }
    func hour(_ p: CGPoint) -> Float {
        let a = atan2(Double((foot - p.y) / high), Double((p.x - middle) / wide))
        return a < 0 ? (p.x < middle ? 0 : Way.last) : min(Way.last, Float(24 * (1 - a / .pi)))
    }
}

/// The day as one stroke of paint, midnight at both ends and noon at the top. The sun on it is a toy: it comes to the finger, grows under it, and rolls on a little when it is let go.
private struct DayArc: View {
    let game: Game, way: Way, k: CGFloat, stir: (Bool) -> Void
    @State private var aim: Float?                 // the hour a finger wants, until the sun is there
    @State private var moved = Date.distantPast    // when the finger last did
    @State private var called = false              // a ring goes out from it when the screen opens
    @GestureState private var held = false
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        let hour = game.hour, look = game.light(at: hour)
        TimelineView(.animation(paused: aim == nil)) { now in
            ZStack {
                Band(way: way, k: k, season: game.light(at: 0)).equatable()
                marks(hour)
                Image(decorative: "CatSpray").resizable().scaledToFit().frame(height: way.high * 0.72).position(x: way.middle, y: way.foot + 7 * k - way.high * 0.36)
                Text(verbatim: hour.clock).font(.street(46 * k / Machine.scale)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5).foregroundStyle(Color.glazed)
                    .frame(width: 142 * k, height: 46 * k).calm().position(x: way.middle, y: way.foot + 32 * k)
                sun(look, hour).position(way.place(hour))
            }
            .onChange(of: now.date) { old, new in roll(min(1 / 20, Float(new.timeIntervalSince(old)))) }
        }
        .contentShape(Path(CGRect(x: way.middle - 180 * k, y: way.foot - way.high - 50 * k, width: 360 * k, height: way.high + 114 * k)))
        #if !os(tvOS)
        .gesture(DragGesture(minimumDistance: 0)
            .updating($held) { _, held, _ in held = true }
            .onChanged { let at = way.hour($0.location); if at != aim { (aim, moved) = (at, .now) } }
            .onEnded { g in
                let at = way.hour(g.location), on = moved.timeIntervalSinceNow < -0.08 ? 0 : way.hour(g.predictedEndLocation) - at // a finger that rested means this very hour
                aim = min(Way.last, max(0, at + min(0.75, max(-0.75, on * 0.25))))
            })
        #endif
        .onChange(of: held) { stir(held) }
        .onChange(of: hour) { stir(held) } // by a finger, a key, a controller or VoiceOver
        .sensoryFeedback(trigger: Int(hour)) { _, _ in aim == nil || !game.controls.vibration ? nil : .selection }
        .sensoryFeedback(trigger: look.sunHeight > 0) { _, _ in aim == nil || !game.controls.vibration ? nil : .impact(weight: .medium) } // over the horizon
        .accessibilityElement(children: .ignore).accessibilityLabel("Hour of the day").accessibilityValue(hour.clock)
        .accessibilityAdjustableAction { game.turnDay(to: min(Way.last, max(0, game.hour + ($0 == .increment ? 0.5 : -0.5))), done: true) }
        .onAppear { if !calm { withAnimation(.easeOut(duration: 1.5).delay(0.8).repeatCount(3, autoreverses: false)) { called = true } } }
    }

    /// One picture of its way to the finger: near it at once, and through a whole day in about two seconds.
    private func roll(_ dt: Float) {
        guard let aim else { return }
        let hour = game.hour, far = aim - hour
        let next = calm || abs(far) < 0.005 ? aim : hour + max(-14 * dt, min(14 * dt, far * ease(held ? 24 : 8, dt)))
        let there = next == aim && !held
        if next != hour || there { game.turnDay(to: next, done: there) }
        if there { self.aim = nil }
    }

    /// A white stroke for every second hour, a longer one at six, noon and six. They stretch as the sun goes by.
    private func marks(_ hour: Float) -> some View {
        Canvas { space, _ in
            for h in stride(from: Float(0), through: 24, by: 2) {
                let near = CGFloat(exp(-(h - hour) * (h - hour) / 3)), long = (Int(h) % 6 == 0 ? 10 : 6) * (1 + (held ? 1 : 0.4) * near)
                space.stroke(Path { $0.move(to: way.place(h, out: 12 * k)); $0.addLine(to: way.place(h, out: (12 + long) * k)) }, with: .color(.stone.opacity(0.9)), style: StrokeStyle(lineWidth: 2.6 * k, lineCap: .round))
            }
        }
    }

    private func sun(_ look: Look, _ hour: Float) -> some View {
        let night = Double(1 - smooth(-0.17, -0.01, look.sunHeight)), rays = Rays(tall: 1 - night, turn: calm ? 0 : Double(hour) * 0.5) // it rolls along
        return ZStack {
            Circle().stroke(Color.stone, lineWidth: 2.5).scaleEffect(called ? 1.9 : 0.9).opacity(called || calm ? 0 : 0.9)
            rays.fill(Color.stone).shadow(color: .black.opacity(0.5), radius: (held ? 9 : 3) * k, x: k, y: (held ? 11 : 4) * k)
            rays.fill(Paint.ink).padding(3 * k)
            rays.fill(Paint.ray.mix(with: Paint.night, by: night)).padding(4.4 * k)
            Bitten(bite: night).fill(Paint.sun.mix(with: Paint.moon, by: night)).padding((16 - 4 * night) * k)
            Ellipse().fill(.white.opacity(0.75 * (1 - night))).frame(width: 13 * k, height: 7 * k).rotationEffect(.degrees(-24)).offset(x: -5 * k, y: -9 * k)
        }
        .frame(width: 66 * k, height: 66 * k).scaleEffect(held && !calm ? 1.14 : 1).animation(.spring(duration: 0.35, bounce: calm ? 0 : 0.5), value: held)
    }
}

// MARK: - the paint

/// The colours of the painting. What hangs on the iron has its own from the kit.
private enum Paint {
    static let ink = Color(red: 0.05, green: 0.07, blue: 0.13), ray = Color(red: 1, green: 0.60, blue: 0.14), sun = Color(red: 1, green: 0.86, blue: 0.34), moon = Color(red: 0.97, green: 0.95, blue: 0.86), night = Color(red: 0.13, green: 0.20, blue: 0.48)
    static let coat = [Color(red: 0.05, green: 0.30, blue: 0.42), Color(red: 0.05, green: 0.43, blue: 0.49), Color(red: 0.09, green: 0.32, blue: 0.51), Color(red: 0.12, green: 0.13, blue: 0.38)], blown = Color(red: 0.35, green: 0.80, blue: 0.78), roofs = Color(red: 0.05, green: 0.17, blue: 0.33)
    /// The stroke of the day, by how high the sun stands
    static func day(_ height: Float) -> Color {
        let steps: [(Float, Color)] = [(-0.3, night), (-0.1, Color(red: 0.42, green: 0.26, blue: 0.62)), (0, Color(red: 0.96, green: 0.38, blue: 0.42)), (0.16, Color(red: 1, green: 0.68, blue: 0.27)), (0.5, Color(red: 1, green: 0.93, blue: 0.62))]
        guard let i = steps.firstIndex(where: { $0.0 > height }) else { return steps[4].1 }
        return i == 0 ? night : steps[i - 1].1.mix(with: steps[i].1, by: Double((height - steps[i - 1].0) / (steps[i].0 - steps[i - 1].0)))
    }
}

/// The base coat, rays blown on with a wide can, and the roofs of the city under them
private struct Coat: View {
    let eye: CGPoint, roofs: CGFloat, k: CGFloat
    /// Along, and how high: flat roofs with their tanks
    private static let steps: [(CGFloat, CGFloat)] = [(34, 0), (6, -14), (28, -14), (0, 8), (30, 8), (16, -10), (16, 10), (22, 10), (0, -22), (5, -22), (0, -31), (12, -31), (0, -22), (24, -22), (0, 2), (40, 2), (20, -16), (20, 2), (30, 2), (0, -9), (44, -9), (0, 5)]
    var body: some View {
        Canvas { space, size in
            space.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: Paint.coat), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height * 0.85)))
            let far = max(size.width, size.height), light = GraphicsContext.Shading.radialGradient(Gradient(colors: [Paint.blown.opacity(0.38), Paint.blown.opacity(0)]), center: eye, startRadius: 30 * k, endRadius: 430 * k)
            for i in 0..<17 {
                let a = Double(i) / 17 * 2 * .pi + 0.05
                space.fill(Path { p in p.move(to: eye); for b in [a - 0.09, a + 0.09] { p.addLine(to: CGPoint(x: eye.x + far * cos(b), y: eye.y + far * sin(b))) } }, with: light)
            }
            let city = Path { p in
                var x = -20 * k
                p.move(to: CGPoint(x: x, y: size.height)); p.addLine(to: CGPoint(x: x, y: roofs))
                while x < size.width { for (along, high) in Self.steps { x += along * k; p.addLine(to: CGPoint(x: x, y: roofs + high * k)) } }
                p.addLine(to: CGPoint(x: x, y: size.height)); p.closeSubpath()
            }
            space.fill(city, with: .linearGradient(Gradient(colors: [Paint.roofs, Paint.coat[3]]), startPoint: CGPoint(x: 0, y: roofs), endPoint: CGPoint(x: 0, y: roofs + 200 * k)))
        }
        .accessibilityHidden(true)
    }
}

/// The stroke along the way of the sun, in the colours its light has here in this season. It is drawn once.
private struct Band: View, Equatable {
    let way: Way, k: CGFloat
    /// Snapshot the season before drawing so Canvas never calls back into Game.
    let season: Look
    nonisolated static func == (a: Band, b: Band) -> Bool { a.way == b.way && a.k == b.k && a.season == b.season }
    var body: some View {
        Canvas { space, _ in
            func stroke(_ c: GraphicsContext, _ width: CGFloat, _ fade: Double) {
                for i in 0..<96 {
                    let h = Float(i) / 4
                    var light = season
                    light.hour = h + 0.125
                    c.stroke(Path { $0.move(to: way.place(h)); $0.addLine(to: way.place(h + 0.27)) }, with: .color(Paint.day(light.sunHeight).opacity(fade)), style: StrokeStyle(lineWidth: width * k, lineCap: i == 0 || i == 95 ? .round : .butt))
                }
            }
            space.drawLayer { $0.addFilter(.blur(radius: 7 * k)); stroke($0, 24, 0.5) }
            stroke(space, 13, 1)
            let stars: [(Float, CGFloat)] = [(0.9, 22), (2.6, -20), (3.4, 25), (20.9, 24), (21.8, -21), (23.3, 23)]
            for (h, out) in stars {
                let p = way.place(h, out: out * k), r = 1.6 * k
                space.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)), with: .color(.stone.opacity(0.85)))
            }
        }
    }
}

/// A round disc with ten soft points: a sun at 1, the plate of the moon at 0
private struct Rays: Shape {
    let tall, turn: Double
    func path(in r: CGRect) -> Path {
        Path { p in
            for i in 0..<120 {
                let a = Double(i) / 120 * 2 * .pi, far = r.width / 2 * (0.86 + 0.14 * tall * cos((a - turn) * 10)), at = CGPoint(x: r.midX + far * cos(a), y: r.midY + far * sin(a))
                i == 0 ? p.move(to: at) : p.addLine(to: at)
            }
            p.closeSubpath()
        }
    }
}
/// A whole disc at 0, a thin moon at 1
private struct Bitten: Shape {
    let bite: Double
    func path(in r: CGRect) -> Path {
        let disc = Path(ellipseIn: r)
        return bite < 0.02 ? disc : disc.subtracting(Path(ellipseIn: r.offsetBy(dx: r.width * (1.04 - 0.74 * bite), dy: -r.height * 0.12)))
    }
}
// MARK: - what hangs on it

/// A tin plate that is pressed
struct Pressed: ButtonStyle {
    let colour: Enamel, picked: Bool
    init(_ colour: Enamel, picked: Bool) { (self.colour, self.picked) = (colour, picked) }
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(.rect).enamel(colour, down: configuration.isPressed, ready: picked).ring(picked, 8).ticks(configuration.isPressed ? 1 : 0)
    }
}

/// A brass padlock on its hasp. It is shut while the hour is held.
private struct Padlock: View {
    let shut: Bool, k: CGFloat
    private static let steel = Color(red: 0.74, green: 0.76, blue: 0.79), brass = Color(red: 0.90, green: 0.66, blue: 0.27)
    var body: some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 4 * k).fill(Self.steel.mix(with: .black, by: 0.35).gradient.shadow(.drop(color: .black.opacity(0.6), radius: 2, y: 3))).frame(width: 62 * k, height: 16 * k).mounted().offset(y: -28 * k)
            Bow().stroke(Self.steel.gradient, lineWidth: 5.5 * k).frame(width: 21 * k, height: 27 * k).shadow(color: .black.opacity(0.5), radius: 1.5, y: 1.5)
                .rotationEffect(.degrees(shut ? 0 : -26), anchor: .bottomLeading).offset(y: (shut ? -24 : -28) * k)
            RoundedRectangle(cornerRadius: 5 * k).fill(Self.brass.gradient.shadow(.inner(color: .white.opacity(0.55), radius: 1, y: 1.5)).shadow(.drop(color: .black.opacity(0.6), radius: 2.5, y: 3))).frame(width: 38 * k, height: 31 * k).mounted()
                .overlay { VStack(spacing: -1.5 * k) { Circle().frame(width: 7 * k, height: 7 * k); Rectangle().frame(width: 3 * k, height: 7 * k) }.foregroundStyle(Color.patch) }
        }
        .frame(width: 64 * k, height: 58 * k, alignment: .bottom).environment(\.layoutDirection, .leftToRight).animation(.spring(duration: 0.28, bounce: 0.45), value: shut)
    }
}
/// Its two legs and the bend between them
private struct Bow: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.maxY))
            p.addArc(center: CGPoint(x: r.midX, y: r.minY + r.width / 2), radius: r.width / 2, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        }
    }
}

extension Float {
    /// An hour of the day as a clock writes it: 16.6 is 16:36
    var clock: String { let m = Int(self * 60 + 0.01) % 1440; return String(format: "%02d:%02d", m / 60, m % 60) }
}

#if os(iOS)
/// A single-language pause sheet with a live hour preview and a deliberate restart.
private struct CourtyardPause: View {
    @Bindable var game: Game
    @State private var adjustingTime = false

    var body: some View {
        GeometryReader { space in
            let wide = space.size.width > space.size.height
            ZStack(alignment: wide ? .trailing : .bottom) {
                Color.black.opacity(adjustingTime ? 0 : 0.16).ignoresSafeArea()
                    .contentShape(.rect).onTapGesture { adjustingTime = false }
                ViewThatFits(in: .vertical) {
                    content
                    ScrollView { content }
                }
                .frame(maxWidth: wide ? 380 : 540)
                .background(CourtyardPrint.paper, in: RoundedRectangle(cornerRadius: 25))
                .padding(.horizontal, 12).padding(.vertical, 8)
            }
        }
        .foregroundStyle(CourtyardPrint.ink)
        .confirmationDialog("From the start", isPresented: $game.confirmingRestart, titleVisibility: .visible) {
            Button("From the start", role: .destructive) { game.again() }
        }
    }

    /// Keep resume first and separate destructive actions from navigation.
    private var content: some View {
        VStack(spacing: 4) {
            HStack {
                Text("Paused").titled(31)
                Spacer()
                Button { adjustingTime.toggle() } label: {
                    HStack {
                        Image(systemName: game.hourHeld ? "lock.fill" : "sun.max")
                        Text(verbatim: game.hour.clock).monospacedDigit()
                        Image(systemName: adjustingTime ? "chevron.up" : "chevron.down")
                    }.frame(minHeight: 44)
                }
                .accessibilityLabel("Hour of the day").accessibilityValue(game.hour.clock)
            }
            if adjustingTime || game.isPicked(.hour) {
                Slider(value: Binding(get: { game.hour }, set: { game.turnDay(to: $0, done: false) }),
                       in: 0...23.98, onEditingChanged: { editing in
                    if !editing { game.turnDay(to: game.hour, done: true) }
                }) { Text("Hour of the day") }
                Toggle("Stay in this hour", isOn: Binding(get: { game.hourHeld }, set: { _ in game.take(.hour) }))
                    .frame(minHeight: 44)
            }
            Button { game.take(.resume) } label: {
                Label("Keep going", systemImage: "play.fill").font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 54)
            }
            .buttonStyle(CourtyardAction(picked: game.isPicked(.resume)))
            if !adjustingTime {
                item(.album, "Album", "book.closed")
                Divider()
                item(.map, "City map", "map")
                Divider()
                item(.settings, "Settings", "slider.horizontal.3")
                Divider()
                item(.again, "From the start", "arrow.counterclockwise")
                    .foregroundStyle(Color(red: 0.53, green: 0.17, blue: 0.1))
            }
        }
        .tint(CourtyardPrint.ink).padding(.horizontal, 22).padding(.vertical, 14)
    }

    /// A full-width row keeps text and symbol on one accessible button.
    private func item(_ choice: Game.Choice, _ key: LocalizedStringKey, _ symbol: String) -> some View {
        Button {
            game.take(choice)
        } label: {
            HStack {
                Image(systemName: symbol).frame(width: 26)
                Text(key).font(.body.weight(.medium))
                Spacer()
                Image(systemName: "chevron.forward").font(.caption)
            }.frame(minHeight: 46).contentShape(.rect)
        }.buttonStyle(.plain).ring(game.isPicked(choice), 8)
    }
}
#endif
