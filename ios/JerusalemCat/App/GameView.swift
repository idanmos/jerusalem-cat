import RealityKit
import SwiftUI

struct GameView: View {
    @State private var game = Game()

    var body: some View {
        GeometryReader { space in
            let aspect = Float(space.full.width / max(1, space.full.height))
            let room = Room(size: space.full)
            ZStack {
                RealityView { content in game.aspect = aspect; await game.start(&content) } placeholder: { LoadingScreen.dawn }
                    .lighter().ignoresSafeArea()
                    .onChange(of: aspect) { _, now in game.aspect = now }
                switch game.screen {
                case .loading: EmptyView()
                case .failed(let why): Text(why).font(.of(.footnote)).padding().background(.red.opacity(0.7)).padding()
                case .map: MapScreen(game: game)
                case .playing: HandsView(game: game).ignoresSafeArea(); PlayView(game: game); LessonView(hint: game.hud.hint, by: game.input.used)
                case .paused: MenuView(title: "Paused", game: game) { Button("Keep going") { game.take(.resume) }.buttonStyle(Big(picked: game.isPicked(.resume))) }
                case .out: MenuView(title: "The cat needs a little rest", game: game) { Button("Once more") { game.take(.again) }.buttonStyle(Big(picked: game.isPicked(.again))) }
                case .result: ResultView(game: game)
                }
                if game.screen == .loading { LoadingScreen(progress: game.progress).transition(.opacity) }
            }
            .animation(.easeInOut(duration: 0.6), value: game.screen == .loading)
            .environment(\.room, room).dynamicTypeSize(room.letters)
        }
        .font(.of(.body)).foregroundStyle(.white)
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
                if game.site == .roaming { Button { game.lean() } label: { Text(game.tilting ? "Tilt is on" : "Tilt").plate() } }
                if !Machine.isTV { Button { game.pause() } label: { Image(systemName: "pause.fill").font(.of(.headline)).padding(12).background(.black.opacity(0.42), in: .capsule) } }
            }
            .besideWindowButtons()
            if !room.low, let run = game.hud.run { way(run) }
            speed
            Spacer()
            Button { game.act() } label: {
                HStack {
                    Label(doing.name, systemImage: doing.sign)
                    switch game.input.used { // its key
                    case .keyboard: Text(verbatim: "E").padding(.horizontal, 6).background(.white.opacity(0.25), in: .rect(cornerRadius: 5))
                    case .controller: Image(systemName: "x.circle.fill")
                    case .remote: Image(systemName: "playpause.fill")
                    case nil: EmptyView()
                    }
                }
                .font(.of(.footnote).bold()).padding(.horizontal, 14).padding(.vertical, 12).background(.black.opacity(0.35), in: .capsule)
            }
            .buttonStyle(Bare()).disabled(Machine.isTV)
            .frame(maxWidth: .infinity, alignment: words == .rightToLeft ? .trailing : .leading).padding(.bottom, room.thumb + 46) // on the left, above the jump
            MapCredit()
        }
        .overlay(alignment: .top) { if let word = game.word { Text(word).font(.of(.headline)).plate().padding(.top, room.low ? 62 : 128).allowsHitTesting(false) } }
        .font(.of(.caption)).padding(.horizontal, 14).padding(.vertical, 6)
    }

    private var numbers: some View {
        HStack(spacing: 10) {
            if let run = game.hud.run {
                HStack(spacing: 2) { ForEach(0..<3) { i in Image(systemName: i < run.hearts ? "heart.fill" : "heart").foregroundStyle(.red) } }
                count("\(run.lanterns)/\(run.allLanterns)", "flame.fill", .yellow)
            }
            count(game.hud.allPoms.map { "\(game.hud.poms)/\($0)" } ?? "\(game.hud.poms)", "circle.fill", Color(red: 1, green: 0.32, blue: 0.3))
            HStack(spacing: 2) { ForEach(0..<3) { i in Image(systemName: "pawprint.fill").foregroundStyle(.orange).opacity(game.hud.kittens >> i & 1 > 0 ? 1 : 0.3) } }
            if game.hud.golden { Image(systemName: "crown.fill").foregroundStyle(.yellow) }
        }
        .font(.of(.footnote).bold()).monospacedDigit().plate()
    }

    /// a white number is read on any sky; only its sign has a colour
    private func count(_ number: String, _ sign: String, _ color: Color) -> some View { HStack(spacing: 4) { Image(systemName: sign).foregroundStyle(color); Text(number) } }

    /// how much of the way is behind the cat, and the streak while it lasts
    private func way(_ run: Hud.Run) -> some View {
        HStack(spacing: 8) {
            Bar(part: Double(run.way) / 100, color: .white).frame(width: 120 * Machine.scale, height: 4 * Machine.scale)
            if run.streak > 0 {
                Text(run.worth > 1 ? "Streak \(run.streak) · times \(run.worth)" : "Streak \(run.streak)").font(.of(.footnote).bold()).foregroundStyle(.yellow)
                Bar(part: Double(run.warm) / 100, color: .yellow).frame(width: 50 * Machine.scale, height: 4 * Machine.scale)
            }
        }
        .plate().allowsHitTesting(false)
    }

    /// Pictures a second. A touch copies them, a long one opens the strength of the light
    private var speed: some View {
        VStack(alignment: .leading, spacing: 6) {
            (copied ? Text("The numbers were copied") : Text(game.pace.line)).monospacedDigit().plate()
                .onTapGesture { Machine.copy(([game.pace.makeReport()] + game.problems).joined(separator: "\n")); copied = true; Task { try? await Task.sleep(for: .seconds(1.5)); copied = false } }
                #if !os(tvOS)
                .onLongPressGesture { tuning.toggle() }
                #endif
            if !game.problems.isEmpty { Text("Not loaded (touch the speed line to copy): \(game.problems.joined(separator: " · "))").lineLimit(4).padding(6).background(.red.opacity(0.6)) }
            #if !os(tvOS)
            if tuning {
                Group { slider("Sun", \.sun); slider("Light from the walls", \.walls); slider("Sky", \.sky); slider("Haze", \.haze) }
                    .padding(.horizontal, 10).background(.black.opacity(0.4), in: .rect(cornerRadius: 8))
            }
            #endif
        }
    }

    /// What the button does now
    private var doing: (name: LocalizedStringKey, sign: String) {
        switch game.hud.use {
        case .rug: ("Scratch", "hand.raised.fill")
        case .pot: ("Push", "hand.point.left.fill")
        case .nap: ("Nap", "moon.zzz.fill")
        case nil: ("Meow", "speaker.wave.2.fill")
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
        .card()
    }
    private var name: some View { Text(title).font(.of(.title).bold()) }
    @ViewBuilder private var again: some View { if game.screen == .paused { Button("From the start") { game.take(.again) }.buttonStyle(Plain(picked: game.isPicked(.again))) } }
    @ViewBuilder private var steering: some View { if game.site != .roaming { SteeringPicker(game: game) } }
    private var map: some View { Button("To the city map") { game.take(.map) }.buttonStyle(Plain(picked: game.isPicked(.map))) }
}

struct ResultView: View {
    let game: Game
    @Environment(\.room) private var room

    @ViewBuilder var body: some View {
        if let r = game.result {
            Group {
                if room.low { HStack(spacing: 30) { VStack(spacing: 14) { found(r) }; VStack(spacing: 12) { onward } } }
                else { VStack(spacing: 16) { found(r); onward } }
            }
            .card()
        }
    }
    @ViewBuilder private func found(_ r: Game.Result) -> some View {
        Text("The neighborhood is lit").font(.of(.title).bold())
        HStack(spacing: 14) { ForEach(0..<3) { i in Image(systemName: "pawprint.fill").font(.of(.title)).foregroundStyle(.orange).opacity(r.score.kittens >> i & 1 > 0 ? 1 : 0.25) } }
        HStack(spacing: 26) {
            number("\(r.score.lanterns)/\(r.score.lanternsInAll)", "lanterns")
            number("\(r.score.poms)", "pomegranates")
            number(clock(r.score.home ?? 0), r.best && !r.first ? "new record" : "time")
        }
        if r.score.golden { Label("Golden pomegranate", systemImage: "crown.fill").font(.of(.headline)).foregroundStyle(.yellow) }
    }
    @ViewBuilder private var onward: some View {
        Button("To the next place") { game.take(.onward) }.buttonStyle(Big(picked: game.isPicked(.onward)))
        Button("Once more") { game.take(.again) }.buttonStyle(Plain(picked: game.isPicked(.again)))
    }
    private func number(_ value: String, _ name: LocalizedStringKey) -> some View { VStack(spacing: 2) { Text(value).font(.of(.title2).bold()).monospacedDigit(); Text(name).font(.of(.footnote)).opacity(0.8) } }
}

struct SteeringPicker: View {
    let game: Game
    @Environment(\.room) private var room
    private let all: [Game.Choice: (Save.Steering, LocalizedStringKey, String)] = Machine.bare == nil
        ? [.stick: (.stick, "Stick", "circle.circle"), .swipe: (.swipe, "Swipes", "hand.draw.fill"), .tilt: (.tilt, "Tilt", Machine.sign)]
        : [.stick: (.stick, "You lead", "arrowkeys.fill"), .swipe: (.swipe, "The cat runs by itself", "arrow.left.and.right")]
    var body: some View {
        HStack(spacing: 8) {
            ForEach(game.steerings, id: \.self) { c in
                let (way, name, sign) = all[c]!
                Button { game.take(c) } label: {
                    VStack(spacing: 4) { Image(systemName: sign).font(.of(.headline)); Text(name).font(.of(.footnote)) }
                        .frame(maxWidth: .infinity).padding(.vertical, 8)
                        .background(game.save.steering == way ? Color.white.opacity(0.3) : Color.black.opacity(0.35), in: .rect(cornerRadius: 12))
                        .ring(game.isPicked(c), 12)
                }
                .buttonStyle(Bare())
            }
        }
        .frame(maxWidth: room.line)
    }
}

// MARK: - small parts

func clock(_ time: Double) -> String { String(format: "%d:%02d", Int(time) / 60, Int(time) % 60) }

struct MapCredit: View {
    var body: some View { Text("Map: © OpenStreetMap contributors, Overture Maps Foundation").font(.system(size: Machine.bare == nil ? 9 : 12)).opacity(0.8).frame(maxWidth: .infinity).allowsHitTesting(false) }
}
private struct Bar: View {
    let part: Double, color: Color
    var body: some View { GeometryReader { space in color.opacity(0.25).overlay(alignment: .leading) { color.frame(width: space.size.width * part) } }.clipShape(.capsule) }
}
struct Big: ButtonStyle {
    var picked = false
    @Environment(\.room) private var room
    func makeBody(configuration: Configuration) -> some View { configuration.label.frame(maxWidth: room.line).padding(.vertical, 14).background(Color(red: 0.78, green: 0.33, blue: 0.16), in: .rect(cornerRadius: 16)).ring(picked, 16).font(.of(.headline)).opacity(configuration.isPressed ? 0.7 : 1) }
}
/// nothing around it, on any device
struct Bare: ButtonStyle { func makeBody(configuration: Configuration) -> some View { configuration.label.opacity(configuration.isPressed ? 0.7 : 1) } }
struct Plain: ButtonStyle {
    var picked = false
    @Environment(\.room) private var room
    func makeBody(configuration: Configuration) -> some View { configuration.label.frame(maxWidth: room.line).padding(.vertical, 12).background(.black.opacity(0.42), in: .rect(cornerRadius: 16)).ring(picked, 16).opacity(configuration.isPressed ? 0.7 : 1) }
}
extension GeometryProxy {
    /// the whole screen, also what lies under the island and the home bar
    var full: CGSize { CGSize(width: size.width + safeAreaInsets.leading + safeAreaInsets.trailing, height: size.height + safeAreaInsets.top + safeAreaInsets.bottom) }
}
extension View {
    /// A dark plate behind words, so that they are read over the sky as well as over leaves.
    func plate() -> some View { padding(.horizontal, 9).padding(.vertical, 5).background(.black.opacity(0.42), in: .rect(cornerRadius: 9)) }
    /// what a key or a controller would press now
    func ring(_ on: Bool, _ corner: CGFloat) -> some View { overlay { if on { RoundedRectangle(cornerRadius: corner).strokeBorder(.white, lineWidth: 3) } } }
    func card() -> some View { padding(24).background(.black.opacity(0.6), in: .rect(cornerRadius: 24)).padding(20) }
}
