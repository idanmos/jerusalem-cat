import SwiftUI

/// How the game is held, and what is drawn over it. A choice shows at once on a strip of the pavement.
struct SettingsView: View {
    let game: Game
    @Environment(\.room) private var room
    private let hands = Machine.bare == nil        // what is held by thumbs is not asked before a Mac or a television

    /// Native touch controls use the same saved values and controller navigation as the cabinet.
    var body: some View {
        #if os(iOS)
        VStack(spacing: 0) {
            HStack {
                Button { game.sheet = nil } label: {
                    Image(systemName: "chevron.backward").frame(width: 46, height: 46)
                        .background(CourtyardPrint.ink, in: Circle()).foregroundStyle(CourtyardPrint.paper)
                }.accessibilityLabel("Back")
                Text("Settings").titled(32).accessibilityAddTraits(.isHeader)
                Spacer()
            }.padding(.horizontal, 20).padding(.vertical, 10)
            ScrollViewReader { page in
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        row("Auto-rotate camera", "Turn behind the cat while moving", \.autoTurn).reached(.autoTurn, game)
                        Divider()
                        row("Vibration", "Feel taps and purring", \.vibration).reached(.vibration, game)
                        Divider()
                        Picker(says, selection: Binding(get: { game.controls.way }, set: { game.controls.way = $0 })) {
                            ForEach(game.ways, id: \.self) { way in Text(name(way)).tag(way) }
                        }.pickerStyle(.segmented).reached(.way, game)
                        Text(says).font(.subheadline)
                        Strip(controls: game.controls)
                        option("Button size", [(0, "Small"), (1, "Medium"), (2, "Large")],
                               Binding(get: { game.controls.size }, set: { game.controls.size = $0 })).reached(.size, game)
                        option("Camera", [(.close, "Close"), (.middle, "In between"), (.far, "From far")],
                               Binding(get: { game.view }, set: { game.see(from: $0) })).reached(.view, game)
                        Divider()
                        row("Left-handed", "Swaps the stick and the jump", \.left).reached(.left, game)
                        row("Quiet screen", "Buttons fade until you touch", \.quiet).reached(.quiet, game)
                        row("Paw marks", "Show the next step", \.marks).reached(.marks, game)
                        row("Numbers for testing", "Pictures a second, in the corner", \.numbers).reached(.numbers, game)
                    }
                    .padding(24).frame(maxWidth: 620)
                }
                .onChange(of: game.picked) {
                    if case .turn(let row)? = game.pick { page.scrollTo(row, anchor: .center) }
                }
            }
        }
        .environment(\.colorScheme, .light)
        .tint(CourtyardPrint.ink).foregroundStyle(CourtyardPrint.ink)
        .background(CourtyardPrint.paper.ignoresSafeArea())
        .sensoryFeedback(.selection, trigger: game.controls) { _, now in now.vibration }
        .sensoryFeedback(.selection, trigger: game.view) { _, _ in game.controls.vibration }
        #else
        cabinet
        #endif
    }

    #if os(iOS)
    /// A labeled group keeps camera and control size choices distinct for VoiceOver.
    private func option<Value: Hashable>(_ title: LocalizedStringKey, _ values: [(Value, LocalizedStringKey)], _ selected: Binding<Value>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            Picker(title, selection: selected) {
                ForEach(values, id: \.0) { value, label in Text(label).tag(value) }
            }.pickerStyle(.segmented)
        }
    }
    #endif

    /// The hardware-style controls remain on the non-touch platforms.
    private var cabinet: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button { game.sheet = nil } label: { Image(systemName: "chevron.backward") }.buttonStyle(Round(size: 48)).accessibilityLabel("Back")
                HStack(spacing: 8) { Drawing.gear.fill(style: FillStyle(eoFill: true)).frame(width: 24, height: 24); Text("Settings").font(.street(22)) }
                    .padding(.horizontal, 18).frame(height: 48).enamel(.red).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
                Spacer()
            }
            .besideWindowButtons().padding(.horizontal, 20).padding(.top, room.low ? 12 : 8).padding(.bottom, room.low ? 6 : 14).frame(maxWidth: line)
            ScrollViewReader { page in ScrollView {
                VStack(spacing: 18) {
                    VStack(spacing: 2) {
                        row("Auto-rotate camera", "Turn behind the cat while moving", \.autoTurn).reached(.autoTurn, game)
                        row("Vibration", "Feel taps and purring", \.vibration).reached(.vibration, game)
                    }
                    .toggleStyle(Switch())
                    if room.wide && hands { HStack(alignment: .top, spacing: 28) { VStack(spacing: 14) { holding }.frame(maxWidth: .infinity); VStack(spacing: 14) { size; view; switches }.frame(maxWidth: .infinity) } }
                    else { VStack(spacing: 18) { if hands { holding; size }; view; switches } }
                }
                .padding(.horizontal, 22).frame(maxWidth: line).padding(.vertical, 8).frame(maxWidth: .infinity)
            }
            .scrollIndicators(.visible)
            .onChange(of: game.picked) { if case .turn(let row)? = game.pick { withAnimation(.smooth(duration: 0.25)) { page.scrollTo(row) } } }
            .overlay(alignment: .top) { LinearGradient(colors: [Color.cupboard, Color.cupboard.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: 16).allowsHitTesting(false) } // what scrolls away fades
            }
        }
        .fontDesign(nil).padding(6).background { Cupboard() }
        #if !os(tvOS)
        .sensoryFeedback(.selection, trigger: game.controls) { _, now in now.vibration }
        .sensoryFeedback(.selection, trigger: game.view) { _, _ in game.controls.vibration }
        #endif
    }

    private var line: CGFloat { (room.wide && hands ? 960 : 600) * Machine.scale }

    // MARK: the hands

    private typealias Way = Save.Controls.Way

    @ViewBuilder private var holding: some View {
        HStack(spacing: 10) { ForEach(game.ways, id: \.self) { card($0) } }.reached(.way, game)
        Text(says).font(.street(16, heavy: false)).foregroundStyle(Color.stone).multilineTextAlignment(.center).frame(minHeight: 22)
        Strip(controls: game.controls)
    }
    private func card(_ way: Way) -> some View {
        let on = game.controls.way == way
        return Button { game.controls.way = way } label: {
            VStack(spacing: 10) {
                Phone(way: way, left: game.controls.left, moves: on).frame(width: room.low ? 47 : 68, height: room.low ? 72 : 104)
                Text(name(way)).font(.street(16)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 14).padding(.horizontal, 6)
            .card(on)
        }
        .buttonStyle(Bare()).accessibilityAddTraits(on ? .isSelected : []).animation(.easeOut(duration: 0.2), value: on)
    }
    private func name(_ way: Way) -> LocalizedStringKey { switch way { case .one: "One thumb"; case .two: "Two thumbs"; case .tilt: "Tilt" } }
    private var says: LocalizedStringKey {
        switch game.controls.way {
        case .one: "Hold to walk, tap to jump"
        case .two: game.controls.left ? "Stick on the right, jump on the left" : "Stick on the left, jump on the right"
        case .tilt: "Lean the phone, tap to jump"
        }
    }

    // MARK: the rest

    private var size: some View { FewWays<Int>(name: "Button size", all: [(0, "Small"), (1, "Medium"), (2, "Large")], now: game.controls.size) { game.controls.size = $0 }.reached(.size, game) }
    private var view: some View { FewWays<FollowCamera.View>(name: "Camera", all: [(.close, "Close"), (.middle, "In between"), (.far, "From far")], now: game.view) { game.see(from: $0) }.reached(.view, game) }
    private var switches: some View {
        VStack(spacing: 2) {
            if hands {
                row("Left-handed", "Swaps the stick and the jump", \.left).reached(.left, game)
                row("Quiet screen", "Buttons fade until you touch", \.quiet).reached(.quiet, game)
            }
            row("Paw marks", "Show the next step", \.marks).reached(.marks, game)
            row("Numbers for testing", "Pictures a second, in the corner", \.numbers).reached(.numbers, game)
        }
        .toggleStyle(Switch())
    }
    private func row(_ name: LocalizedStringKey, _ note: LocalizedStringKey, _ part: WritableKeyPath<Save.Controls, Bool>) -> some View {
        Toggle(isOn: Binding(get: { game.controls[keyPath: part] }, set: { game.controls[keyPath: part] = $0 })) {
            VStack(alignment: .leading, spacing: 2) { Text(name).font(.street(18)); Text(note).font(.street(15, heavy: false)).foregroundStyle((hands ? CourtyardPrint.ink : Color.stone).opacity(0.85)) }
        }
    }
}

// MARK: - parts

private extension View {
    /// A row that keys and a controller go to
    func reached(_ row: Game.Row, _ game: Game) -> some View { padding(9).ring(game.isPicked(.turn(row)), 12).padding(-9).id(row) }
}

/// A small phone that shows what the thumbs do. The one that is chosen does it.
private struct Phone: View {
    let way: Save.Controls.Way
    var left = false, moves = false
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        PhaseAnimator(moves && !calm ? [0.0, 1.0] : [0.0]) { k in
            Canvas { space, size in
                let s = (size.width - 24) / 68, thick = StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)
                space.translateBy(x: 12, y: 12); space.scaleBy(x: s, y: s)
                if way == .tilt { space.translateBy(x: 34, y: 52); space.rotate(by: .degrees(9 - 18 * k)); space.translateBy(x: -34, y: -52) }
                func ring(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)) }
                space.stroke(Path(roundedRect: CGRect(x: 5, y: 4, width: 58, height: 96), cornerRadius: 11), with: .color(.stone.opacity(0.6)), lineWidth: 2.5)
                switch way {
                case .one:
                    space.stroke(ring(34, 76, 13), with: .color(.lamp), lineWidth: 3)
                    space.stroke(Path { p in p.move(to: CGPoint(x: 34, y: 76)); p.addLine(to: CGPoint(x: 34, y: 56 - 8 * k)); p.move(to: CGPoint(x: 29, y: 61 - 8 * k)); p.addLine(to: CGPoint(x: 34, y: 55 - 8 * k)); p.addLine(to: CGPoint(x: 39, y: 61 - 8 * k)) }, with: .color(.lamp), style: thick)
                case .two:
                    let (stick, jump): (CGFloat, CGFloat) = left ? (48, 21) : (20, 47)
                    space.stroke(ring(stick, 80, 10), with: .color(.stone), lineWidth: 3)
                    space.fill(ring(stick, 80 - 5 * k, 3.5), with: .color(.stone))
                    space.fill(ring(jump, 80, 10 - 1.5 * k), with: .color(.lamp))
                case .tilt:
                    space.stroke(Path { p in p.move(to: CGPoint(x: 20, y: 48)); p.addCurve(to: CGPoint(x: 48, y: 48), control1: CGPoint(x: 24, y: 38), control2: CGPoint(x: 44, y: 38)); p.move(to: CGPoint(x: 50, y: 40)); p.addLine(to: CGPoint(x: 49, y: 50)); p.addLine(to: CGPoint(x: 40, y: 47)) }, with: .color(.lamp), style: thick)
                }
            }
            .padding(-12) // room for the corners while it leans
        } animation: { _ in .easeInOut(duration: 0.8) }
        .environment(\.layoutDirection, .leftToRight).accessibilityHidden(true)
    }
}

/// The buttons as they will be, on the stones of the lane: they can be tried here.
private struct Strip: View {
    let controls: Save.Controls
    @State private var pull = CGSize.zero
    private var k: CGFloat { Thumbs.scale(controls.size) }
    var body: some View {
        ZStack {
            if controls.way == .two {
                HStack {
                    stick
                    Spacer()
                    Button {} label: { Color.clear }.buttonStyle(Try(size: Thumbs.jump * k))
                }
                .environment(\.layoutDirection, controls.left ? .rightToLeft : .leftToRight).padding(.horizontal, 18)
                .transition(.opacity)
            } else { Shown(tilt: controls.way == .tilt, k: k).transition(.opacity) }
        }
        .frame(maxWidth: .infinity).frame(height: 148)
        .background { Image("Pavement").resizable().scaledToFill().overlay(Color.night.opacity(0.12)) }
        .clipShape(.rect(cornerRadius: 8)).contentShape(.rect)
        .animation(.spring(duration: 0.35, bounce: 0.3), value: controls)
        .accessibilityHidden(true)
    }
    private var stick: some View {
        let held = pull != .zero, size = Thumbs.ring * k
        return StickRing(held: held)
            .overlay { StickKnob().frame(width: size / 2, height: size / 2).offset(pull).opacity(held ? 1 : 0) }
            .frame(width: size, height: size).contentShape(.circle)
            #if !os(tvOS)
            .highPriorityGesture(DragGesture(minimumDistance: 2).onChanged { g in
                let l = hypot(g.translation.width, g.translation.height), most = 40 * k, part = min(1, most / max(l, 1)) * 0.67
                pull = CGSize(width: g.translation.width * part, height: g.translation.height * part)
            }.onEnded { _ in withAnimation(.spring(duration: 0.3, bounce: 0.4)) { pull = .zero } })
            #endif
    }
    private struct Try: ButtonStyle {
        let size: CGFloat
        func makeBody(configuration: Configuration) -> some View { JumpFace(size: size, down: configuration.isPressed).contentShape(.circle) }
    }
}
/// One hand, shown: it holds and leads, lets go, and a short touch jumps.
private struct Shown: View {
    let tilt: Bool, k: CGFloat
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        PhaseAnimator(calm ? [1] : [0, 1, 2, 3, 4]) { step in
            let held = step == 1
            ZStack {
                if tilt { Phone(way: .tilt).rotationEffect(.degrees(held ? -18 : 0)).frame(width: 68, height: 104) }
                else {
                    StickRing(held: held).frame(width: Thumbs.ring * k, height: Thumbs.ring * k)
                    StickKnob().frame(width: 56 * k, height: 56 * k).offset(x: held ? 26 * k : 0, y: held ? -30 * k : 0).opacity(held ? 1 : 0)
                }
                TapRing().frame(width: 72, height: 72).scaleEffect(step == 4 ? 1.35 : 0.35).opacity(step == 3 ? 1 : 0)
            }
        } animation: { step in
            switch step { case 1: .spring(duration: 0.5, bounce: 0.2).delay(0.5); case 2: .easeOut(duration: 0.25).delay(1.1); case 3: .linear(duration: 0.05).delay(0.5); case 4: .easeOut(duration: 0.4); default: .linear(duration: 0.01).delay(0.4) }
        }
    }
}
