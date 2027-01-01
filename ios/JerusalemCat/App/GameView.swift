import RealityKit
import SwiftUI

struct GameView: View {
    @State private var game = Game()
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        GeometryReader { space in
            let aspect = Float(space.full.width / max(1, space.full.height))
            let room = Room(size: space.full)
            ZStack {
                RealityView { content in game.aspect = aspect; await game.start(&content) } update: { content in game.light(&content) } placeholder: { LoadingScreen.dawn }
                    .lighter().ignoresSafeArea()
                    .onChange(of: aspect) { _, now in game.aspect = now }
                if game.screen.isMenu { Color.night.opacity(0.45).ignoresSafeArea().transition(.opacity) }
                switch game.screen {
                case .loading: EmptyView()
                case .failed(let why): Text(why).font(.of(.footnote)).padding().background(.red.opacity(0.7)).padding()
                case .map: MapScreen(game: game).transition(.opacity)
                case .playing: HandsView(game: game).ignoresSafeArea().transition(.identity); PlayView(game: game).transition(.opacity); LessonView(hint: game.hud.hint, by: game.input.used).transition(.opacity)
                case .paused: MenuView(title: "Paused", game: game) { Button { game.take(.resume) } label: { Label("Keep going", systemImage: "play.fill") }.buttonStyle(Big(picked: game.isPicked(.resume))) }.appears()
                case .out: MenuView(title: "\(Name.cat) needs a little rest", game: game) { Button { game.take(.again) } label: { Label("Once more", systemImage: "arrow.counterclockwise") }.buttonStyle(Big(picked: game.isPicked(.again))) }.appears()
                case .result: ResultView(game: game).appears()
                }
                if game.screen == .loading { LoadingScreen(progress: game.progress).transition(.opacity) }
            }
            .animation(.easeInOut(duration: 0.6), value: game.screen == .loading)
            .animation(calm ? .easeInOut(duration: 0.2) : .spring(duration: 0.5, bounce: 0.28), value: game.screen)
            .environment(\.room, room).dynamicTypeSize(room.letters)
        }
        .font(.of(.body)).fontDesign(.rounded).foregroundStyle(Color.stone)
        .background(LoadingScreen.dawn)
        .alone()
        .onReceive(NotificationCenter.default.publisher(for: Machine.leaves)) { _ in game.input.letGo(); game.rest(); game.pause() }
        #if os(tvOS)
        .onChange(of: game.screen.isTop, initial: true) { _, top in Television.bySystem(top) }
        #endif
        .onAppear { Machine.stayAwake(true) }
        .onDisappear { Machine.stayAwake(false) }
    }
}

// MARK: - over the game

/// The numbers and the few buttons while the cat runs.
struct PlayView: View {
    let game: Game
    @State private var tuning = false
    @State private var copied = false
    @Environment(\.layoutDirection) private var words
    @Environment(\.room) private var room

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                numbers
                if room.low, let run = game.hud.run { way(run) }
                Spacer()
                if !Machine.isTV {
                    if game.site == .roaming {
                        if Machine.bare == nil {
                            Button { game.lean() } label: { Image(systemName: Machine.sign).rotationEffect(.degrees(game.tilting ? 24 : 0)) }
                                .buttonStyle(Round(on: game.tilting)).accessibilityLabel(game.tilting ? "Tilt is on" : "Tilt")
                        }
                        Button { game.nextView() } label: { Image(systemName: "camera.fill") }.buttonStyle(Round()).accessibilityLabel("Change the view").accessibilityValue(view)
                    }
                    Button { game.pause() } label: { Image(systemName: "pawprint.fill") }.buttonStyle(Round()).accessibilityLabel("Pause")
                }
            }
            .besideWindowButtons()
            if !room.low, let run = game.hud.run { way(run) }
            speed
            Spacer()
            Button { game.act() } label: {
                ZStack { doing.sign.fill(Color.stone, style: FillStyle(eoFill: true)).id(doing.sign).transition(.scale(scale: 0.3).combined(with: .opacity)) }
                    .frame(width: 36 * Machine.scale, height: 36 * Machine.scale)
                    .animation(.spring(duration: 0.35), value: doing.sign) // something else can be done here
            }
            .buttonStyle(Round(size: 62)).disabled(Machine.isTV).accessibilityLabel(doing.name)
            .overlay(alignment: .bottom) { Text(doing.name).font(.of(.caption2).bold()).foregroundStyle(Color.cobalt).padding(.horizontal, 7).padding(.vertical, 1).background(Color.glazed.opacity(0.92), in: .capsule).offset(y: 10).allowsHitTesting(false) } // what it does, in words
            .overlay(alignment: .bottomTrailing) { key.font(.of(.caption2).bold()).allowsHitTesting(false) }
            .environment(\.layoutDirection, .leftToRight)
            .frame(maxWidth: .infinity, alignment: words == .rightToLeft ? .leading : .trailing) // on the right, above the jump
            .padding(words == .rightToLeft ? .leading : .trailing, Machine.bare == nil ? 29 : 0).padding(.bottom, Machine.bare == nil ? room.thumb + 52 : 8)
        }
        .overlay(alignment: .top) {
            if let cue = game.hud.courtyard {
                courtyardCue(cue).padding(.top, room.low ? 56 : 76).allowsHitTesting(false)
            } else if let word = game.word { Text(word).font(.of(.title3).bold()).multilineTextAlignment(.center).frame(maxWidth: 340 * Machine.scale).ceramicCard(side: 16).padding(.horizontal, 16).padding(.top, room.low ? 64 : 96).allowsHitTesting(false).transition(.move(edge: .top).combined(with: .opacity)) } } // below the bars, never over them, never clipped at the edge
        .font(.of(.caption)).padding(.horizontal, 14).padding(.vertical, 6)
    }

    private func courtyardCue(_ cue: Courtyard.Cue) -> some View {
        let compass: [LocalizedStringKey] = ["Ahead", "Ahead right", "Right", "Behind right",
                                             "Behind", "Behind left", "Left", "Ahead left"]
        let destination: LocalizedStringKey = cue.returning ? "Courtyard" : "Rooftop kitten"
        let height: LocalizedStringKey = cue.level > 0 ? "Above" : "Below"
        return HStack(spacing: 7) {
            if compass.indices.contains(cue.sector) {
                Image(systemName: "arrow.up")
                    .rotationEffect(.degrees(Double(cue.sector) * 45))
                    .accessibilityLabel(Text(compass[cue.sector]))
            }
            Text(destination)
            if cue.level != 0 { Text(height).fontWeight(.regular) }
        }
        .font(.of(.caption).bold()).foregroundStyle(Color.cobalt)
        .padding(.horizontal, 13).padding(.vertical, 7)
        .background(Color.glazed.opacity(0.95), in: .capsule)
        .accessibilityElement(children: .combine)
    }

    /// the key of that button
    @ViewBuilder private var key: some View {
        switch game.input.used {
        case .keyboard: Text(verbatim: "E").padding(.horizontal, 6).background(.black.opacity(0.5), in: .rect(cornerRadius: 5))
        case .controller: Image(systemName: "x.circle.fill")
        case .remote: Image(systemName: "playpause.fill")
        case nil: EmptyView()
        }
    }
    private var view: LocalizedStringKey { switch game.view { case .close: "Close"; case .middle: "In between"; case .far: "From far" } }

    /// Big sign, one bold number, its own pill each: read at a glance, as the big platformers do it.
    private var numbers: some View {
        HStack(spacing: 8) {
            if let run = game.hud.run {
                HStack(spacing: 3) { ForEach(0..<3) { i in Image(systemName: i < run.hearts ? "heart.fill" : "heart").foregroundStyle(i < run.hearts ? Color.pomegranate : Color.cobalt.opacity(0.28)) } }
                    .font(.system(size: 19 * Machine.scale, weight: .heavy)).plate()
                    .accessibilityElement(children: .ignore).accessibilityLabel("hearts").accessibilityValue(Text(verbatim: "\(run.hearts)"))
                count("\(run.lanterns)/\(run.allLanterns)", "flame.fill", .lamp, "lanterns")
            }
            if game.hud.poms > 0 || game.hud.run != nil { count(game.hud.allPoms.map { "\(game.hud.poms)/\($0)" } ?? "\(game.hud.poms)", "circle.fill", .pomegranate, "pomegranates") }
            if game.hud.kittens != 0 || game.hud.run != nil {
                Paws(found: game.hud.kittens).font(.system(size: 17 * Machine.scale, weight: .heavy)).plate()
                .accessibilityElement(children: .ignore).accessibilityLabel("kittens").accessibilityValue(Text(verbatim: "\(game.hud.kittens.nonzeroBitCount)"))
            }
            if game.hud.golden { Image(systemName: "crown.fill").font(.system(size: 19 * Machine.scale, weight: .heavy)).foregroundStyle(Color.lamp).plate().accessibilityLabel("Golden pomegranate") }
        }
        .monospacedDigit().contentTransition(.numericText()).animation(.spring(duration: 0.35, bounce: 0.5), value: game.hud.run?.hearts).animation(.spring(duration: 0.35, bounce: 0.4), value: game.hud.poms).animation(.spring(duration: 0.35, bounce: 0.5), value: game.hud.kittens)
    }

    /// a white number is read on any sky; only its sign has a colour
    private func count(_ number: String, _ sign: String, _ color: Color, _ word: LocalizedStringKey) -> some View {
        HStack(spacing: 6) {
            Image(systemName: sign).font(.system(size: 20 * Machine.scale, weight: .heavy)).foregroundStyle(color)
            Text(number).font(.system(size: 20 * Machine.scale, weight: .heavy))
        }.plate()
        .accessibilityElement(children: .ignore).accessibilityLabel(word).accessibilityValue(number)
    }

    /// how much of the way is behind the cat, and the streak while it lasts: a thick bar, a flame and a number, no words
    private func way(_ run: Hud.Run) -> some View {
        HStack(spacing: 10) {
            Bar(part: Double(run.way) / 100, color: .stone).frame(width: 130 * Machine.scale, height: 8 * Machine.scale)
            if run.streak > 0 {
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill").foregroundStyle(Color.brick)   // brick for the streak, lamp yellow stays the lanterns'
                    Text(run.worth > 1 ? "\(run.streak) x\(run.worth)" : "\(run.streak)").font(.system(size: 17 * Machine.scale, weight: .heavy)).foregroundStyle(Color.brick)
                }
                Bar(part: Double(run.warm) / 100, color: .brick).frame(width: 56 * Machine.scale, height: 8 * Machine.scale)
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 5).background(Color.night.opacity(0.35), in: .capsule).allowsHitTesting(false)
        .accessibilityElement(children: .ignore).accessibilityLabel("The way home").accessibilityValue(Text(verbatim: "\(run.way)%"))
    }

    /// Pictures a second, small in the corner: a touch copies them, a long one opens the strength of the light
    private var speed: some View {
        VStack(alignment: .leading, spacing: 6) {
            (copied ? Text("The numbers were copied") : Text(game.pace.line)).font(.system(size: 10 * Machine.scale)).monospacedDigit().opacity(0.45) // dev numbers, tiny: tap copies, long press tunes
                .onTapGesture { Machine.copy(([game.pace.makeReport()] + game.problems).joined(separator: "\n")); copied = true; Task { try? await Task.sleep(for: .seconds(1.5)); copied = false } }
                #if !os(tvOS)
                .onLongPressGesture { tuning.toggle() }
                #endif
            #if !os(tvOS)
            if tuning {
                Group { slider("Sun", \.sun); slider("Light from the walls", \.walls); slider("Sky", \.sky); slider("Haze", \.haze) }
                    .padding(.horizontal, 10).background(.black.opacity(0.4), in: .rect(cornerRadius: 8))
            }
            #endif
        }
    }

    /// What the button does now
    private var doing: (name: LocalizedStringKey, sign: Drawing) {
        switch game.hud.use {
        case .rug: ("Scratch", .scratch)
        case .pot: ("Push", .push)
        case .nap: ("Nap", .nap)
        case nil: ("Meow", .meow)
        }
    }

    #if !os(tvOS)
    private func slider(_ name: LocalizedStringKey, _ value: WritableKeyPath<Look, Float>) -> some View {
        HStack { HStack(spacing: 4) { Text(name); Text(verbatim: String(format: "%.2f", game.look[keyPath: value])) }.frame(width: 150, alignment: .leading)
            Slider(value: Binding(get: { game.look[keyPath: value] }, set: { game.look[keyPath: value] = $0 }), in: 0...2.5) }
    }
    #endif
}

// MARK: - the screens

struct MenuView<First: View>: View {
    let title: LocalizedStringKey, game: Game
    @ViewBuilder let first: First
    @Environment(\.room) private var room

    var body: some View {
        Group {
            if room.low {
                HStack(spacing: 26) {
                    VStack(spacing: 18) { name; steering }
                    VStack(spacing: 12) { first; again; map }
                }
            } else { VStack(spacing: 14) { name; first; again; steering; map } }
        }
        .window(room.low, cat: game.screen == .paused)
    }
    private var name: some View { Text(title).font(.of(.title).bold()).multilineTextAlignment(.center) }
    @ViewBuilder private var again: some View { if game.screen == .paused { Button { game.take(.again) } label: { Label("From the start", systemImage: "arrow.counterclockwise") }.buttonStyle(Plain(picked: game.isPicked(.again))) } }
    @ViewBuilder private var steering: some View { if game.site != .roaming { SteeringPicker(game: game) } else if game.screen == .paused {
        Button { game.take(.hour) } label: { Label(game.hourHeld ? "Let the day move" : "Stay in this hour", systemImage: game.hourHeld ? "play.circle" : "pause.circle") }.buttonStyle(Plain(picked: game.isPicked(.hour)))
    } }
    private var map: some View { Button { game.take(.map) } label: { Label("To the city map", systemImage: "map.fill") }.buttonStyle(Plain(picked: game.isPicked(.map))) }
}

/// What the cat brought home is shown one thing after the other. The buttons are there from the start.
struct ResultView: View {
    let game: Game
    @State private var step = 0
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.room) private var room

    @ViewBuilder var body: some View {
        if let r = game.result {
            Group {
                if room.low { HStack(spacing: 30) { VStack(spacing: 14) { found(r) }; VStack(spacing: 12) { onward } } }
                else { VStack(spacing: 16) { found(r); onward } }
            }
            .window(room.low)
            .task {
                if calm { step = 6; return }
                try? await Task.sleep(for: .seconds(0.35))
                for i in 1...6 { withAnimation(.spring(duration: 0.4, bounce: 0.55)) { step = i }; try? await Task.sleep(for: .seconds(0.16)) }
            }
        }
    }
    @ViewBuilder private func found(_ r: Game.Result) -> some View {
        Text("The neighborhood is lit").font(.of(.title).bold())
        Paws(found: r.score.kittens, spacing: 16, shown: step, onCeramic: true).font(.of(.largeTitle))
        HStack(spacing: 26) {
            number("\(r.score.lanterns)/\(r.score.lanternsInAll)", "lanterns", "flame.fill", .brick, 4)
            number("\(r.score.poms)", "pomegranates", "circle.fill", .pomegranate, 5)
            number(clock(r.score.home ?? 0), r.best && !r.first ? "new record" : "time", r.best && !r.first ? "trophy.fill" : "stopwatch.fill", r.best && !r.first ? .brick : .cobalt, 6)
        }
        if r.score.golden { Label("Golden pomegranate", systemImage: "crown.fill").font(.of(.headline)).foregroundStyle(Color.brick).opacity(step > 5 ? 1 : 0) }
    }
    @ViewBuilder private var onward: some View {
        Button { game.take(.onward) } label: { Label("To the next place", systemImage: "map.fill") }.buttonStyle(Big(picked: game.isPicked(.onward)))
        Button { game.take(.again) } label: { Label("Once more", systemImage: "arrow.counterclockwise") }.buttonStyle(Plain(picked: game.isPicked(.again)))
    }
    private func number(_ value: String, _ name: LocalizedStringKey, _ sign: String, _ color: Color, _ turn: Int) -> some View {
        VStack(spacing: 4) { Image(systemName: sign).foregroundStyle(color); Text(value).font(.of(.title2).bold()).monospacedDigit(); Text(name).font(.of(.footnote)).opacity(0.8) }
            .scaleEffect(step >= turn ? 1 : 0.6).opacity(step >= turn ? 1 : 0)
    }
}

struct SteeringPicker: View {
    let game: Game
    @Environment(\.room) private var room
    private let all: [Game.Choice: (Save.Steering, LocalizedStringKey, String)] = Machine.bare == nil
        ? [.stick: (.stick, "Stick", "circle.circle"), .swipe: (.swipe, "Swipes", "hand.draw.fill"), .tilt: (.tilt, "Tilt", Machine.sign)]
        : [.stick: (.stick, "You lead", "arrowkeys.fill"), .swipe: (.swipe, "\(Name.cat) runs alone", "arrow.left.and.right")]
    var body: some View {
        HStack(spacing: 8) {
            ForEach(game.steerings, id: \.self) { c in
                let (way, name, sign) = all[c]!
                Button { game.take(c) } label: {
                    VStack(spacing: 4) { Image(systemName: sign).font(.of(.headline)); Text(name).font(.of(.footnote)) }
                        .frame(maxWidth: .infinity).padding(.vertical, 9).foregroundStyle(game.save.steering == way ? Color.glazed : Color.cobalt)
                        .background(game.save.steering == way ? Color.cobalt : Color.glazed.opacity(0.6), in: .rect(cornerRadius: 15))
                        .ring(game.isPicked(c), 15)
                }
                .buttonStyle(Bare())
            }
        }
        .padding(4).background(Color.glazed.opacity(0.5), in: .rect(cornerRadius: 19)).animation(.spring(duration: 0.3, bounce: 0.3), value: game.save.steering)
        .frame(maxWidth: room.line)
    }
}

// MARK: - small parts

func clock(_ time: Double) -> String { String(format: "%d:%02d", Int(time) / 60, Int(time) % 60) }

struct MapCredit: View {
    var links = false
    var body: some View {
        Group {
            if links { Text("Map: © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), [Overture Maps Foundation](https://overturemaps.org)").tint(Color.stone) }
            else { Text("Map: © OpenStreetMap contributors, Overture Maps Foundation").allowsHitTesting(false) }
        }
        .font(.system(size: 11 * Machine.scale)).multilineTextAlignment(.center).padding(.horizontal, 8).padding(.vertical, 3).background(Color.night.opacity(0.35), in: .capsule)
    }
}
private struct Bar: View {
    let part: Double, color: Color
    var body: some View { GeometryReader { space in color.opacity(0.25).overlay(alignment: .leading) { color.frame(width: space.size.width * part) } }.clipShape(.capsule) }
}
extension GeometryProxy {
    /// the whole screen, also what lies under the island and the home bar
    var full: CGSize { CGSize(width: size.width + safeAreaInsets.leading + safeAreaInsets.trailing, height: size.height + safeAreaInsets.top + safeAreaInsets.bottom) }
}
