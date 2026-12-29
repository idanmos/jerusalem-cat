import RealityKit
import SwiftUI

struct GameView: View {
    @State private var game = Game()
    @Environment(\.scenePhase) private var phase

    var body: some View {
        GeometryReader { space in
            ZStack {
                RealityView { content in game.aspect = Float(space.size.width / max(1, space.size.height)); await game.start(&content) } placeholder: { Color.black }
                    .ignoresSafeArea()
                switch game.screen {
                case .loading: ProgressView("ירושלים מתעוררת…").tint(.white).padding(20).background(.black.opacity(0.55), in: .rect(cornerRadius: 14))
                case .failed(let why): Text(why).font(.footnote).padding().background(.red.opacity(0.7)).textSelection(.enabled).padding()
                case .title: TitleView(game: game)
                case .playing: TouchPad(hands: game.hands, mode: mode).ignoresSafeArea(); PlayView(game: game)
                case .paused: MenuView(title: "הפסקה", game: game) { Button("ממשיכים") { game.resume() }.buttonStyle(Big()) }
                case .out: MenuView(title: "החתול צריך לנוח רגע", game: game) { Button("עוד פעם") { game.again() }.buttonStyle(Big()) }
                case .result: ResultView(game: game)
                }
            }
        }
        .foregroundStyle(.white)
        .background(.black)
        .environment(\.layoutDirection, .rightToLeft)
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onChange(of: phase) { _, now in if now != .active { game.rest(); game.pause() } }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private var mode: TouchPad.Mode {
        if game.site == .roaming { return .roam }
        return switch game.save.steering { case .stick: .stick; case .swipe: .swipe; case .tilt: .tilt }
    }
}

// MARK: - over the game

/// The numbers and the few buttons while the cat runs.
struct PlayView: View {
    let game: Game
    @State private var tuning = false
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                numbers
                Spacer()
                if game.site == .roaming { Button { game.lean() } label: { Text(game.tilting ? "הטיה פועלת" : "הטיה").plate() } }
                Button { game.pause() } label: { Image(systemName: "pause.fill").font(.headline).padding(12).background(.black.opacity(0.42), in: .capsule) }
            }
            if let run = game.hud.run { way(run) }
            speed
            if let word = game.word { Text(word).font(.headline).plate().frame(maxWidth: .infinity).padding(.top, 24).allowsHitTesting(false) }
            Spacer()
            Button { game.act() } label: {
                Label(doing.name, systemImage: doing.sign).font(.footnote.bold()).padding(.horizontal, 14).padding(.vertical, 12).background(.black.opacity(0.35), in: .capsule)
            }
            .frame(maxWidth: .infinity, alignment: .trailing).padding(.bottom, 150) // on the left, above the jump
            MapCredit()
        }
        .font(.caption).padding(.horizontal, 14).padding(.vertical, 6)
    }

    private var numbers: some View {
        HStack(spacing: 10) {
            if let run = game.hud.run {
                HStack(spacing: 2) { ForEach(0..<3) { i in Image(systemName: i < run.hearts ? "heart.fill" : "heart").foregroundStyle(.red) } }
                Label("\(run.lanterns)/\(run.allLanterns)", systemImage: "flame.fill").foregroundStyle(.yellow)
            }
            Label(game.hud.allPoms.map { "\(game.hud.poms)/\($0)" } ?? "\(game.hud.poms)", systemImage: "circle.fill").foregroundStyle(.red)
            HStack(spacing: 2) { ForEach(0..<3) { i in Image(systemName: "pawprint.fill").foregroundStyle(.orange).opacity(game.hud.kittens >> i & 1 > 0 ? 1 : 0.3) } }
            if game.hud.golden { Image(systemName: "crown.fill").foregroundStyle(.yellow) }
        }
        .labelStyle(.titleAndIcon).font(.footnote.bold()).monospacedDigit().plate()
    }

    /// how much of the way is behind the cat, and the streak while it lasts
    private func way(_ run: Hud.Run) -> some View {
        HStack(spacing: 8) {
            Bar(part: Double(run.way) / 100, color: .white).frame(width: 120, height: 4)
            if run.streak > 0 {
                Text("רצף \(run.streak)" + (run.worth > 1 ? " · כפול \(run.worth)" : "")).font(.footnote.bold()).foregroundStyle(.yellow)
                Bar(part: Double(run.warm) / 100, color: .yellow).frame(width: 50, height: 4)
            }
        }
        .plate().allowsHitTesting(false)
    }

    /// Pictures a second. A touch copies them, a long one opens the strength of the light
    private var speed: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(copied ? "הנתונים הועתקו" : game.pace.line).monospacedDigit().plate()
                .onTapGesture { UIPasteboard.general.string = ([game.pace.makeReport()] + game.problems).joined(separator: "\n"); copied = true; Task { try? await Task.sleep(for: .seconds(1.5)); copied = false } }
                .onLongPressGesture { tuning.toggle() }
            if !game.problems.isEmpty { Text("לא נטען (נגיעה בשורת הקצב מעתיקה): " + game.problems.joined(separator: " · ")).lineLimit(4).padding(6).background(.red.opacity(0.6)) }
            if tuning {
                Group { slider("שמש", \.sun); slider("אור מהקירות", \.walls); slider("שמיים", \.sky); slider("אובך", \.haze) }
                    .padding(.horizontal, 10).background(.black.opacity(0.4), in: .rect(cornerRadius: 8))
            }
        }
    }

    /// What the button does now
    private var doing: (name: String, sign: String) {
        switch game.hud.use {
        case .rug: ("לשרוט", "hand.raised.fill")
        case .pot: ("לדחוף", "hand.point.left.fill")
        case .nap: ("לנמנם", "moon.zzz.fill")
        case nil: ("מיאו", "speaker.wave.2.fill")
        }
    }

    private func slider(_ name: String, _ value: WritableKeyPath<Look, Float>) -> some View {
        HStack { Text("\(name) \(game.look[keyPath: value], format: .number.precision(.fractionLength(2)))").frame(width: 120, alignment: .leading)
            Slider(value: Binding(get: { game.look[keyPath: value] }, set: { game.look[keyPath: value] = $0 }), in: 0...2.5) }
    }
}

// MARK: - the screens

struct TitleView: View {
    let game: Game
    var body: some View {
        VStack(spacing: 14) {
            Spacer()
            Text("חתול ירושלמי").font(.system(size: 44)).bold().shadow(radius: 8)
            Text("על הגגות של ירושלים של היום").font(.headline).shadow(radius: 6)
            Spacer()
            Button { game.play(.course(1)) } label: { PlaceLabel(name: "נחלאות", text: best) }.buttonStyle(Big())
            Button { game.play(.roaming) } label: { PlaceLabel(name: "שיטוט חופשי", text: "הסמטאות של נחלאות, בלי מסלול ובלי שעון") }.buttonStyle(Plain())
            SteeringPicker(game: game).padding(.top, 8)
            MapCredit()
        }
        .padding(24)
    }
    private var best: String {
        guard let p = game.save.places[1], let time = p.time else { return "שלושה גורים אבודים, והבית בסוף הדרך" }
        return "שיא \(clock(time)) · גורים \(p.found)/3"
    }
}

struct MenuView<First: View>: View {
    let title: String, game: Game
    @ViewBuilder let first: First
    var body: some View {
        VStack(spacing: 14) {
            Text(title).font(.title.bold())
            first
            if game.screen == .paused { Button("מההתחלה") { game.again() }.buttonStyle(Plain()) }
            if game.site != .roaming { SteeringPicker(game: game) }
            Button("למסך הראשי") { game.toTitle() }.buttonStyle(Plain())
        }
        .card()
    }
}

struct ResultView: View {
    let game: Game
    @ViewBuilder var body: some View {
        if let r = game.result {
            VStack(spacing: 16) {
                Text("השכונה מוארת").font(.title.bold())
                HStack(spacing: 14) { ForEach(0..<3) { i in Image(systemName: "pawprint.fill").font(.title).foregroundStyle(.orange).opacity(r.score.kittens >> i & 1 > 0 ? 1 : 0.25) } }
                HStack(spacing: 26) {
                    number("\(r.score.lanterns)/\(r.score.lanternsInAll)", "פנסים")
                    number("\(r.score.poms)", "רימונים")
                    number(clock(r.score.home ?? 0), r.best && !r.first ? "שיא חדש" : "זמן")
                }
                if r.score.golden { Label("רימון זהב", systemImage: "crown.fill").font(.headline).foregroundStyle(.yellow) }
                Button("עוד פעם") { game.again() }.buttonStyle(Big())
                Button("למסך הראשי") { game.toTitle() }.buttonStyle(Plain())
            }
            .card()
        }
    }
    private func number(_ value: String, _ name: String) -> some View { VStack(spacing: 2) { Text(value).font(.title2.bold()).monospacedDigit(); Text(name).font(.footnote).opacity(0.8) } }
}

struct SteeringPicker: View {
    let game: Game
    private let all: [(Save.Steering, String, String)] = [(.stick, "ג׳ויסטיק", "circle.circle"), (.swipe, "החלקות", "hand.draw.fill"), (.tilt, "הטיה", "iphone.gen3")]
    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<3) { i in
                Button { game.steer(all[i].0) } label: {
                    VStack(spacing: 4) { Image(systemName: all[i].2).font(.headline); Text(all[i].1).font(.footnote) }
                        .frame(maxWidth: .infinity).padding(.vertical, 8)
                        .background(game.save.steering == all[i].0 ? Color.white.opacity(0.3) : Color.black.opacity(0.35), in: .rect(cornerRadius: 12))
                }
            }
        }
        .frame(maxWidth: 340)
    }
}

// MARK: - small parts

private func clock(_ time: Double) -> String { String(format: "%d:%02d", Int(time) / 60, Int(time) % 60) }

private struct PlaceLabel: View {
    let name, text: String
    var body: some View { VStack(spacing: 2) { Text(name).font(.headline); Text(text).font(.footnote).opacity(0.85) } }
}
private struct MapCredit: View {
    var body: some View { Text("מפה: © OpenStreetMap contributors, Overture Maps Foundation").font(.system(size: 9)).opacity(0.8).frame(maxWidth: .infinity).allowsHitTesting(false) }
}
private struct Bar: View {
    let part: Double, color: Color
    var body: some View { GeometryReader { space in color.opacity(0.25).overlay(alignment: .leading) { color.frame(width: space.size.width * part) } }.clipShape(.capsule) }
}
private struct Big: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.frame(maxWidth: 340).padding(.vertical, 14).background(Color(red: 0.78, green: 0.33, blue: 0.16), in: .rect(cornerRadius: 16)).font(.headline).opacity(configuration.isPressed ? 0.7 : 1) }
}
private struct Plain: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.frame(maxWidth: 340).padding(.vertical, 12).background(.black.opacity(0.42), in: .rect(cornerRadius: 16)).opacity(configuration.isPressed ? 0.7 : 1) }
}
private extension View {
    /// A dark plate behind words, so that they are read over the sky as well as over leaves.
    func plate() -> some View { padding(.horizontal, 9).padding(.vertical, 5).background(.black.opacity(0.42), in: .rect(cornerRadius: 9)) }
    func card() -> some View { padding(24).background(.black.opacity(0.6), in: .rect(cornerRadius: 24)).padding(20) }
}
