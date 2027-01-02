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
                    .offset(y: game.screen == .paused ? game.sunk * space.full.height : 0).animation(game.screen == .paused ? PauseView.fall : PauseView.pull, value: game.screen == .paused) // the cat is seen under the shutter
                    .onChange(of: aspect) { _, now in game.aspect = now }
                if game.screen.isMenu { Color.night.opacity(0.45).ignoresSafeArea().transition(.opacity) }
                Group { switch game.screen {
                case .loading: EmptyView()
                case .failed(let why): Text(why).font(.of(.footnote)).padding().background(.red.opacity(0.7)).padding()
                case .opening: OpeningView(game: game).transition(.opacity)
                case .map: MapScreen(game: game).transition(.opacity)
                case .playing where game.site == .roaming: if Machine.asked("NOHUD") == nil { HandsView(game: game).ignoresSafeArea().transition(.identity); PlayView(game: game).transition(.opacity) }
                case .paused where game.site == .roaming: EmptyView()
                case .home: HomeView(game: game).transition(.opacity)
                case .playing: HandsView(game: game).ignoresSafeArea().transition(.identity); RunView(game: game).transition(.opacity); LessonView(hint: game.hud.hint, by: game.input.used).transition(.opacity)
                case .paused: MenuView(title: "Paused", game: game) { Button { game.take(.resume) } label: { Label("Keep going", systemImage: "play.fill") }.buttonStyle(Big(picked: game.isPicked(.resume))) }.appears()
                case .out: MenuView(title: "\(Name.cat) needs a little rest", game: game) { Button { game.take(.again) } label: { Label("Once more", systemImage: "arrow.counterclockwise") }.buttonStyle(Big(picked: game.isPicked(.again))) }.appears()
                case .result: ResultView(game: game).appears()
                }
                    if game.site == .roaming, game.screen == .playing || game.screen == .paused { PauseView(game: game).transition(.opacity) }
                }.accessibilityHidden(game.sheet != nil) // it lies under the sheet
                switch game.sheet {
                case .album: AlbumView(game: game).transition(.move(edge: .bottom).combined(with: .opacity))
                case .settings: SettingsView(game: game).transition(.move(edge: .bottom).combined(with: .opacity))
                case nil: EmptyView()
                }
                LoadingScreen(progress: game.progress, closed: game.screen == .loading)
                if game.veiled { Color.night.ignoresSafeArea().transition(.opacity) }
                #if targetEnvironment(simulator)
                if Machine.asked("CATSCREEN") == "look" { KitPage() } // the parts of the look, for pictures
                #endif
            }
            .animation(.easeInOut(duration: 0.6), value: game.screen == .loading)
            .animation(calm ? .easeInOut(duration: 0.2) : .spring(duration: 0.5, bounce: 0.28), value: game.screen)
            .animation(calm ? .easeInOut(duration: 0.2) : .spring(duration: 0.45, bounce: 0.12), value: game.sheet)
            .animation(.easeInOut(duration: 0.3), value: game.veiled)
            .environment(\.gameVibration, game.controls.vibration)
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

/// Race counters keep their intrinsic widths, shrinking together on narrow screens.
struct RunView: View {
    let game: Game
    @Environment(\.layoutDirection) private var words
    @Environment(\.room) private var room

    /// Measured before scaling so digit changes and the bonus icon cannot cover Pause.
    @State private var counterWidth: CGFloat = 540 * Machine.scale

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                GeometryReader { bounds in
                    numbers.fixedSize()
                        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { counterWidth = $0 }
                        .scaleEffect(min(1, bounds.size.width / max(1, counterWidth)))
                        .frame(width: bounds.size.width, height: bounds.size.height)
                }
                .frame(maxWidth: 410 * Machine.scale, maxHeight: 48 * Machine.scale)
                if room.low, let run = game.hud.run { way(run) }
                Spacer()
                if !Machine.isTV {
                    Button { game.pause() } label: {
                        Image(systemName: "pause.fill").font(.of(.headline)).foregroundStyle(Color.stone)
                            .frame(width: 46, height: 46).background(Color.night.opacity(0.92), in: Circle())
                    }.buttonStyle(Bare()).accessibilityLabel("Pause")
                }
            }
            .besideWindowButtons()
            if !room.low, let run = game.hud.run { way(run) }
            if game.controls.numbers { SpeedLine(game: game) }
            Spacer()
            Button { game.act() } label: {
                ZStack { doing.sign.fill(Color.stone, style: FillStyle(eoFill: true)).id(doing.sign).transition(.scale(scale: 0.3).combined(with: .opacity)) }
                    .frame(width: 36 * Machine.scale, height: 36 * Machine.scale)
                    .animation(.spring(duration: 0.35), value: doing.sign) // something else can be done here
                    .frame(width: 60 * Machine.scale, height: 60 * Machine.scale)
                    .background(Color.night.opacity(0.9), in: Circle())
                    .overlay(Circle().strokeBorder(Color.lamp.opacity(0.8)))
            }
            .buttonStyle(Bare()).disabled(Machine.isTV).accessibilityLabel(doing.name)
            .overlay(alignment: .bottom) { Text(doing.name).font(.of(.caption2).bold()).foregroundStyle(Color.cobalt).padding(.horizontal, 7).padding(.vertical, 1).background(Color.glazed.opacity(0.92), in: .capsule).offset(y: 10).allowsHitTesting(false) } // what it does, in words
            .overlay(alignment: .bottomTrailing) { key.font(.of(.caption2).bold()).allowsHitTesting(false) }
            .environment(\.layoutDirection, .leftToRight)
            .frame(maxWidth: .infinity, alignment: words == .rightToLeft ? .leading : .trailing) // on the right, above the jump
            .padding(words == .rightToLeft ? .leading : .trailing, Machine.bare == nil ? 29 : 0).padding(.bottom, Machine.bare == nil ? room.thumb + 52 : 8)
        }
        .overlay(alignment: .top) {
            // Sprint steering instructions leave the timed objective visible.
            if game.hud.run?.tenths != nil, let word = game.word {
                Text(verbatim: word).font(.of(.callout).bold())
                    .multilineTextAlignment(.center).frame(maxWidth: 340 * Machine.scale)
                    .plate().padding(.horizontal, 16).padding(.top, room.low ? 64 : 96)
                    .allowsHitTesting(false).transition(.opacity)
            }
        }
        .task(id: game.word) {
            if #available(iOS 17, macOS 14, tvOS 17, watchOS 10, *), let word = game.word, !Task.isCancelled {
                AccessibilityNotification.Announcement(word).post()
            }
        }
        .font(.of(.caption)).padding(.horizontal, 14).padding(.vertical, 6)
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

    /// Sprint clocks replace collection counters that only count towards full records.
    private var numbers: some View {
        HStack(spacing: 8) {
            if let run = game.hud.run {
                HStack(spacing: 3) { ForEach(0..<3) { i in Image(systemName: i < run.hearts ? "heart.fill" : "heart").foregroundStyle(i < run.hearts ? Color.pomegranate : Color.stone.opacity(0.65)) } }
                    .font(.system(size: 19 * Machine.scale, weight: .heavy)).plate()
                    .accessibilityElement(children: .ignore).accessibilityLabel("hearts").accessibilityValue(Text(verbatim: "\(run.hearts)"))
                if let ticks = run.tenths {
                    count(String(format: "%d:%02d.%d", ticks / 600, ticks / 10 % 60, ticks % 10), "stopwatch.fill", .lamp, "time")
                    if run.bonus > 0, run.marketCue != nil {
                        count("−2", "basket.fill", .lamp, "Full basket ride · −2 s")
                    } else if run.bonus > 0 { count("−5", "crown.fill", .lamp, "Golden detour · −5 s") }
                } else {
                    count("\(run.lanterns)/\(run.allLanterns)", "flame.fill", .lamp, "lanterns")
                }
            }
            if game.hud.run?.tenths == nil, game.hud.poms > 0 || game.hud.run != nil { count(game.hud.allPoms.map { "\(game.hud.poms)/\($0)" } ?? "\(game.hud.poms)", "circle.fill", .pomegranate, "pomegranates") }
            if game.hud.run?.tenths == nil, game.hud.kittens != 0 || game.hud.run != nil {
                Paws(found: game.hud.kittens).font(.system(size: 17 * Machine.scale, weight: .heavy)).plate()
                .accessibilityElement(children: .ignore).accessibilityLabel("kittens").accessibilityValue(Text(verbatim: "\(game.hud.kittens.nonzeroBitCount)"))
            }
            if game.hud.run?.tenths == nil, game.hud.golden { Image(systemName: "crown.fill").font(.system(size: 19 * Machine.scale, weight: .heavy)).foregroundStyle(Color.lamp).plate().accessibilityLabel("Golden pomegranate") }
        }
        .monospacedDigit().contentTransition(game.hud.run?.tenths == nil ? .numericText() : .identity).animation(.spring(duration: 0.35, bounce: 0.5), value: game.hud.run?.hearts).animation(.spring(duration: 0.35, bounce: 0.4), value: game.hud.poms).animation(.spring(duration: 0.35, bounce: 0.5), value: game.hud.kittens)
    }

    /// a white number is read on any sky; only its sign has a colour
    private func count(_ number: String, _ sign: String, _ color: Color, _ word: LocalizedStringKey) -> some View {
        HStack(spacing: 6) {
            Image(systemName: sign).font(.system(size: 20 * Machine.scale, weight: .heavy)).foregroundStyle(color)
            Text(verbatim: number).font(.system(size: 18 * Machine.scale, weight: .heavy)).lineLimit(1)
        }.plate()
        .accessibilityElement(children: .ignore).accessibilityLabel(word).accessibilityValue(number)
    }

    /// Keep full-course messages and distance in the same strip through jumps and rescues.
    /// - Parameters:
    ///   - message: Localized score event or steering instruction.
    ///   - progress: Percentage of the route completed.
    /// - Returns: A compact update with a stable reading order for VoiceOver.
    private func raceNotice(_ message: String, progress: Int) -> some View {
        HStack(spacing: 8) {
            Text(verbatim: message)
                .font(.of(.callout).bold())
                .lineLimit(2).minimumScaleFactor(0.8)
                .multilineTextAlignment(.leading)
            Capsule().fill(Color.stone.opacity(0.4)).frame(width: 1, height: 14)
            Text(verbatim: "\(progress)%")
                .font(.of(.callout).bold()).monospacedDigit()
                .foregroundStyle(Color.lamp).fixedSize()
        }
        .plate().allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: message))
        .accessibilityValue(Text(verbatim: "\(progress)%"))
    }

    /// Show one active message or the route objective in the space below the counters.
    /// - Parameter run: Current course counters.
    /// - Returns: A single status strip that never covers the middle of the course.
    @ViewBuilder private func way(_ run: Hud.Run) -> some View {
        if run.tenths == nil, let message = game.word {
            raceNotice(message, progress: run.way)
        } else {
            routeProgress(run)
        }
    }

    /// Name the bonus roof before steering and show cable progress while aboard.
    /// - Parameter run: Current course counters.
    /// - Returns: A compact progress strip.
    private func routeProgress(_ run: Hud.Run) -> some View {
        HStack(spacing: 10) {
            if case .ride(let percent) = run.marketCue {
                ViewThatFits(in: .horizontal) {
                    Label(routeLabel(run), systemImage: "basket.fill").fixedSize()
                    Label("Stay in the basket", systemImage: "basket.fill")
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                .font(.of(.callout).bold()).foregroundStyle(Color.stone)
                Bar(part: Double(percent) / 100, color: .lamp)
                    .frame(width: 62 * Machine.scale, height: 7 * Machine.scale)
            } else if let cue = run.marketCue {
                Label(routeLabel(run), systemImage: cue == .awnings ? "arrow.up.forward" : (cue == .land ? "flag.checkered" : "basket.fill"))
                    .font(.of(.callout).bold()).foregroundStyle(Color.stone)
                Text(verbatim: "\(run.way)%").monospacedDigit().foregroundStyle(Color.lamp)
            } else if let direction = run.detour {
                if direction == .rejoin {
                    Label("Jump back", systemImage: "arrow.up.forward").foregroundStyle(Color.stone)
                } else {
                    Text(routeLabel(run))
                        .font(.of(.callout).bold()).foregroundStyle(Color.stone)
                        .lineLimit(1).minimumScaleFactor(0.75)
                    HStack(spacing: 5) {
                        if direction == .left { Image(systemName: "arrow.left") }
                        Image(systemName: "crown.fill")
                        Text(verbatim: "−5 s").monospacedDigit()
                        if direction == .right { Image(systemName: "arrow.right") }
                    }
                    .environment(\.layoutDirection, .leftToRight)
                    .foregroundStyle(Color.lamp).font(.of(.headline).bold()).fixedSize()
                }
            } else if run.tenths != nil, game.site == .course(4) {
                Label(run.way == 0 ? LocalizedStringKey("First tram") : LocalizedStringKey("Change trams"), systemImage: "tram.fill")
                    .font(.of(.callout).bold()).foregroundStyle(Color.stone)
                Text(verbatim: "\(run.way / 50)/2").monospacedDigit().foregroundStyle(Color.lamp)
            } else {
                Bar(part: Double(run.way) / 100, color: .stone).frame(width: (run.tenths == nil ? 94 : 130) * Machine.scale, height: 8 * Machine.scale)
                Text(verbatim: "\(run.way)%").monospacedDigit().foregroundStyle(Color.lamp).fixedSize()
            }
            if run.tenths == nil, run.streak > 0 {
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill").foregroundStyle(Color.lamp)
                    Text(run.worth > 1 ? "\(run.streak) x\(run.worth)" : "\(run.streak)").font(.system(size: 17 * Machine.scale, weight: .heavy)).foregroundStyle(Color.stone)
                }
                Bar(part: Double(run.warm) / 100, color: .lamp).frame(width: 56 * Machine.scale, height: 8 * Machine.scale)
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 5).background(Color.night.opacity(0.9), in: .capsule).allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(routeLabel(run))
        .accessibilityValue(routeValue(run))
    }

    /// Match the spoken percentage to the visible progress indicator.
    /// - Parameter run: Current race counters.
    /// - Returns: Cable progress while riding, route progress otherwise, or an empty detour value.
    private func routeValue(_ run: Hud.Run) -> Text {
        if case .ride(let percent) = run.marketCue { return Text(verbatim: "\(percent)%") }
        return Text(verbatim: run.detour == nil ? "\(run.way)%" : "")
    }

    /// - Parameter run: Visible objective counters.
    /// - Returns: The current action, including any reward for completing the ride.
    private func routeLabel(_ run: Hud.Run) -> LocalizedStringKey {
        if let cue = run.marketCue {
            switch cue {
            case .awnings: return "Across the awnings"
            case .board: return "Catch the basket"
            case .ride: return "Stay aboard to save 2 s"
            case .land: return "Land on the roof"
            }
        }
        switch run.detour {
        case .right: return "Golden roof on the right"
        case .left: return "Golden roof on the left"
        case .rejoin: return "Jump back"
        case nil:
            if run.tenths != nil, game.site == .course(4) { return run.way == 0 ? "First tram" : "Change trams" }
            return "The way home"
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
    private var steering: some View { SteeringPicker(game: game) }
    private var map: some View { Button { game.take(.map) } label: { Label("To the city map", systemImage: "map.fill") }.buttonStyle(Plain(picked: game.isPicked(.map))) }
}

/// Format rounded hundredths with a carry at the minute boundary.
/// - Parameter seconds: Race duration.
/// - Returns: Minutes, seconds and two fractional digits.
func sprintClock(_ seconds: Double) -> String {
    let ticks = Int((seconds * 100).rounded())
    return String(format: "%d:%02d.%02d", ticks / 6000, ticks / 100 % 60, ticks % 100)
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
        if let sprint = r.score.sprint {
            Label("Sprint complete", systemImage: "flag.checkered").font(.of(.headline).bold())
            Text(verbatim: sprintClock(r.score.home ?? 0))
                .font(.system(size: 50 * Machine.scale, weight: .bold, design: .rounded))
                .monospacedDigit().foregroundStyle(Color.lamp).lineLimit(1).minimumScaleFactor(0.6)
            if r.best && !r.first {
                Label("new record", systemImage: "trophy.fill").foregroundStyle(Color.lamp)
            } else if let best = game.save.sprintBest(sprint.number) {
                Label { Text("Personal best") + Text(verbatim: "  " + sprintClock(best)) } icon: { Image(systemName: "stopwatch") }
                    .font(.of(.callout)).monospacedDigit()
            }
            if sprint.bonus > 0, sprint.number == Sprint.market {
                Label("Full basket ride · −2 s", systemImage: "basket.fill")
            } else if sprint.bonus > 0 { Label("Golden detour · −5 s", systemImage: "crown.fill") }
        } else {
            Text("The neighborhood is lit").font(.of(.title).bold())
            Paws(found: r.score.kittens, spacing: 16, shown: step, onCeramic: true).font(.of(.largeTitle))
            HStack(spacing: 26) {
                number("\(r.score.lanterns)/\(r.score.lanternsInAll)", "lanterns", "flame.fill", .brick, 4)
                number("\(r.score.poms)", "pomegranates", "circle.fill", .pomegranate, 5)
                number(clock(r.score.home ?? 0), r.best && !r.first ? "new record" : "time", r.best && !r.first ? "trophy.fill" : "stopwatch.fill", r.best && !r.first ? .brick : .cobalt, 6)
            }
            if r.score.golden { Label("Golden pomegranate", systemImage: "crown.fill").font(.of(.headline)).foregroundStyle(Color.brick).opacity(step > 5 ? 1 : 0) }
        }
    }
    @ViewBuilder private var onward: some View {
        Button { game.take(.again) } label: {
            Label("Once more", systemImage: "arrow.counterclockwise")
                .font(.of(.headline).bold()).foregroundStyle(Color.night)
                .frame(maxWidth: .infinity, minHeight: 54 * Machine.scale)
                .background(Color.lamp, in: .rect(cornerRadius: 16))
        }
        .buttonStyle(Bare()).ring(game.isPicked(.again), 16)
        Button { game.take(.onward) } label: {
            Label("To the next place", systemImage: "map.fill").foregroundStyle(Color.stone)
                .frame(maxWidth: .infinity, minHeight: 48 * Machine.scale)
                .background(Color.dusk, in: .rect(cornerRadius: 16))
        }
        .buttonStyle(Bare()).ring(game.isPicked(.onward), 16)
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
