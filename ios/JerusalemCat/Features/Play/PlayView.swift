import SwiftUI

/// Exploration controls with a local map that yields its corner to notices and pickups.
struct PlayView: View {
    let game: Game
    @Environment(\.layoutDirection) private var words
    @Environment(\.room) private var room
    @State private var card: CGFloat = 0           // how high the words on the tiles are, while they show
    @State private var counted: CGFloat = 0        // how wide the numbers are, while they show

    var body: some View {
        GeometryReader { space in
            let thumbs = Thumbs(space, words, game.controls), top = thumbs.edges.top, bar = top + above + Thumbs.pause, rtl = words == .rightToLeft
            let diameter = min(room.big ? 126 : 96, max(72, min(space.size.width, space.size.height) * 0.23))
            let showMap = game.word == nil && counted <= 40 && !game.controls.numbers
            let mapBox = CGRect(x: rtl ? thumbs.size.width - thumbs.edges.right - 18 - diameter : thumbs.edges.left + 18,
                                y: top + above, width: diameter, height: diameter)
            let occupied = showMap ? [mapBox] : []
            ZStack {
                CallRings(game: game)
                MarkView(game: game, thumbs: thumbs, top: game.word != nil ? top + under + card : room.wide ? top : bar, taken: occupied + (!room.wide ? [] : [ // upright, the whole row is left to the paw and the numbers
                    CGRect(x: rtl ? 0 : thumbs.size.width - 66 - thumbs.edges.right, y: 0, width: 66 + thumbs.edges.right, height: bar),
                    CGRect(x: rtl ? thumbs.size.width - counted : 0, y: 0, width: counted, height: bar)]))
                    .animation(.smooth(duration: 0.3), value: game.word)
                ActButton(game: game, away: rests).scaleEffect(thumbs.bare ? 1 : thumbs.k).position(thumbs.meow)
            }
            .frame(width: thumbs.size.width, height: thumbs.size.height).offset(x: rtl ? thumbs.edges.right : -thumbs.edges.left, y: -thumbs.edges.top) // it hangs at the side where the words begin
            .environment(\.layoutDirection, .leftToRight) // these are places on the picture, not words

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Counters(game: game).onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in withAnimation(.smooth(duration: 0.3)) { counted = width > 0 ? width + 18 + thumbs.edges.left : 0 } }
                    Spacer(minLength: 0)
                    if !Machine.isTV { Button { game.pause() } label: { Image(systemName: "pause.fill") }.buttonStyle(CourtyardControl(size: Thumbs.pause, away: rests)).accessibilityLabel("Pause") }
                }
                .frame(height: Thumbs.pause * Machine.scale).overlay { Way(game: game) }.besideWindowButtons()
                if game.controls.numbers { SpeedLine(game: game) }
            }
            .overlay(alignment: .topLeading) {
                if showMap, let visit = game.exploration {
                    Button { game.openStreetMap() } label: {
                        LaneMap(visit: visit)
                            .frame(width: diameter, height: diameter)
                            .contentShape(Circle())
                    }
                    .buttonStyle(Bare())
                    .accessibilityLabel("City map")
                    .disabled(Machine.isTV)
                    .opacity(rests ? 0.5 : 1)
                    .transition(.opacity)
                }
            }
            .padding(.horizontal, 18).padding(.top, above)
            .overlay(alignment: .top) {
                if let word = game.word {
                    Text(word).font(.of(.title3).bold()).multilineTextAlignment(.center).frame(maxWidth: 320 * Machine.scale).fixedSize(horizontal: false, vertical: true).ceramicCard(side: 16)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { card = $0 }
                        .padding(.horizontal, 16).padding(.top, under).allowsHitTesting(false).transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(.spring(duration: 0.45, bounce: 0.25), value: game.word)
        }
        .animation(.easeOut(duration: rests ? 0.5 : 0.12), value: rests)
        .onAppear { if !game.input.inUse { game.input.touched(lifted: true) } } // a controller in the hand stays in use
    }
    private var rests: Bool { game.controls.quiet && game.input.idle }
    private var above: CGFloat { room.low ? 12 : 6 }                // over the paw and the numbers
    private var under: CGFloat { room.low ? 12 : 68 }               // over the words: below the paw, or beside it on a low picture
}

extension Thumbs {
    @MainActor init(_ space: GeometryProxy, _ words: LayoutDirection, _ controls: Save.Controls) {
        let e = space.safeAreaInsets, rtl = words == .rightToLeft
        self.init(size: space.full, edges: Edges(left: rtl ? e.trailing : e.leading, right: rtl ? e.leading : e.trailing, top: e.top, bottom: e.bottom), controls: controls, bare: Machine.bare != nil)
    }
}

// MARK: - the small button

/// A meow, or what the thing beside the cat is good for. Its picture says which.
private struct ActButton: View {
    let game: Game, away: Bool
    var body: some View {
        Button { game.act(); game.input.touched(lifted: true) } label: {
            ZStack { doing.sign.fill(Color.stone, style: FillStyle(eoFill: true)).id(doing.sign).transition(.scale(scale: 0.3).combined(with: .opacity)) }
                .frame(width: 36 * Machine.scale, height: 36 * Machine.scale)
                .animation(.spring(duration: 0.35, bounce: 0.5), value: doing.sign)
        }
        .buttonStyle(CourtyardControl(size: Thumbs.meow, away: away)).disabled(Machine.isTV).accessibilityLabel(doing.name)
        .overlay(alignment: .bottomTrailing) { key.font(.of(.caption2).bold()).allowsHitTesting(false) }
    }
    private var doing: (name: LocalizedStringKey, sign: Drawing) {
        switch game.hud.use {
        case .rug: ("Scratch", .scratch)
        case .pot: ("Push", .push)
        case .nap: ("Nap", .nap)
        case nil: ("Meow", .meow)
        }
    }
    /// the key of that button
    @ViewBuilder private var key: some View {
        switch game.input.used {
        case .keyboard: Text(verbatim: "E").padding(.horizontal, 6).padding(.vertical, 1).background(Color.nightDeep, in: .rect(cornerRadius: 5))
        case .controller: Image(systemName: "x.circle.fill").font(.system(size: 18)).foregroundStyle(Color.stone, Color.nightDeep)
        case .remote: Image(systemName: "playpause.fill")
        case nil: EmptyView()
        }
    }
}

// MARK: - numbers

/// What was found, for a moment after it changed.
private struct Counters: View {
    let game: Game
    var body: some View {
        HStack(spacing: 8) {
            Passing(value: game.hud.poms) {
                Drawing.pomegranate.fill(Color.pomegranate, style: FillStyle(eoFill: true)).frame(width: 28 * Machine.scale, height: 28 * Machine.scale).modifier(Bounce(value: game.hud.poms))
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text(verbatim: "\(game.hud.poms)").font(.bold(24, heavy: true)).contentTransition(.numericText())
                    if let all = game.hud.allPoms { Text(verbatim: "/\(all)").font(.bold(16)).opacity(0.65) }
                }
                .monospacedDigit().environment(\.layoutDirection, .leftToRight).animation(.spring(duration: 0.35, bounce: 0.4), value: game.hud.poms)
            }
            .accessibilityElement(children: .ignore).accessibilityLabel("pomegranates").accessibilityValue(Text(verbatim: "\(game.hud.poms)/\(game.hud.allPoms ?? game.hud.poms)"))
            Passing(value: game.hud.kittens) { Paws(found: game.hud.kittens, spacing: 5, onCeramic: true).font(.bold(22, heavy: true)).modifier(Bounce(value: game.hud.kittens)) }
                .accessibilityElement(children: .ignore).accessibilityLabel("kittens").accessibilityValue(Text(verbatim: "\(game.hud.kittens.nonzeroBitCount)/3"))
            Passing(value: game.hud.golden ? 1 : 0) { Drawing.pomegranate.fill(Color.lampDeep, style: FillStyle(eoFill: true)).frame(width: 30 * Machine.scale, height: 30 * Machine.scale).modifier(Bounce(value: game.hud.golden ? 1 : 0)).accessibilityElement().accessibilityLabel("Golden pomegranate") } // said only once it is found
        }
        .allowsHitTesting(false)
    }
}
/// A plate that comes when its number changes, and leaves about three seconds after the last change.
private struct Passing<Sign: View>: View {
    let value: Int
    @ViewBuilder let sign: Sign
    @State private var seen: Int?
    @State private var here = false
    var body: some View {
        ZStack {
            if here {
                HStack(spacing: 7) { sign }.badge()
                    .transition(.scale(scale: 0.4, anchor: .leading).combined(with: .opacity))
            }
        }
        .task(id: value) {
            defer { seen = value }
            guard let seen, seen != value else { return }
            withAnimation(.spring(duration: 0.4, bounce: 0.45)) { here = true }
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { withAnimation(.easeIn(duration: 0.22)) { here = false } }
        }
    }
}
/// A small hop of a sign when its number grows
private struct Bounce: ViewModifier {
    let value: Int
    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: 1.0, trigger: value) { view, k in view.scaleEffect(k, anchor: .bottom) } keyframes: { _ in
            SpringKeyframe(1.4, duration: 0.12, spring: .snappy); SpringKeyframe(1, duration: 0.4, spring: .bouncy)
        }
    }
}

// MARK: - the call and its answer

/// Rings that go out from a call: from the cat, and from whoever answers
struct Rings: View {
    var color = Color.stone, size: CGFloat = 100, long = 0.9, times = 1
    @State private var out = false
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        ZStack { ForEach(0..<2) { i in
            Circle().strokeBorder(color, lineWidth: 3).frame(width: size, height: size)
                .scaleEffect(calm ? 1 : out ? 2.1 : 0.4).opacity(out ? 0 : 0.9)
                .animation(.easeOut(duration: long).delay(Double(i) * long * 0.2).repeatCount(times, autoreverses: false), value: out)
        } }
        .onAppear { out = true }.allowsHitTesting(false).accessibilityHidden(true)
    }
}
private struct CallRings: View {
    let game: Game
    @State private var call: (number: Int, at: V2)?
    var body: some View {
        GeometryReader { space in
            if let call { Rings().id(call.number).position(x: space.size.width * (1 + CGFloat(call.at.x)) / 2, y: space.size.height * (1 + CGFloat(call.at.y)) / 2) }
        }
        .onChange(of: game.hud.calls) { old, new in if new > old { call = (new, game.hud.call) } } // a new visit counts from nothing
    }
}

/// The arrow in words, for a player who listens: said when a call was answered, and there to be read again while it holds.
private struct Way: View {
    let game: Game
    var body: some View {
        ZStack {
            if let cue = game.hud.courtyard {
                Color.clear.frame(width: 130, height: 44).accessibilityElement().accessibilityLabel(Text(verbatim: goal(cue))).accessibilityValue(Text(verbatim: way(cue)))
            }
        }
        .allowsHitTesting(false)
        .onChange(of: game.hud.courtyard?.returning) { if let cue = game.hud.courtyard { AccessibilityNotification.Announcement("\(goal(cue)): \(way(cue))").post() } }
    }
    private func goal(_ cue: Courtyard.Cue) -> String { cue.returning ? String(localized: "Courtyard") : String(localized: "Rooftop kitten") }
    private func way(_ cue: Courtyard.Cue) -> String {
        let round: [String.LocalizationValue] = ["Ahead", "Ahead right", "Right", "Behind right", "Behind", "Behind left", "Left", "Ahead left"]
        let turn = round.indices.contains(cue.sector) ? String(localized: round[cue.sector]) : nil, height = cue.level == 0 ? nil : cue.level > 0 ? String(localized: "Above") : String(localized: "Below")
        return [turn, height].compactMap { $0 }.joined(separator: ", ")
    }
}

/// The arrow to what comes next. It goes from the middle of the picture as far towards its target as nothing is in the way, and hangs over a target that is in the picture.
struct MarkView: View, Animatable {
    let game: Game, thumbs: Thumbs
    nonisolated var top: CGFloat                               // under the island, the paw, or the words while they show
    let taken: [CGRect]
    @Environment(\.accessibilityReduceMotion) private var calm
    /// Interpolation reads and writes only the scalar on this view value.
    nonisolated var animatableData: CGFloat { get { top } set { top = newValue } }

    var body: some View {
        ZStack {
            if let mark = game.mark {
                let half = CGSize(width: thumbs.size.width / 2, height: thumbs.size.height / 2)
                let target = CGPoint(x: half.width * (1 + CGFloat(mark.at.x)), y: half.height * (1 + CGFloat(mark.at.y)))
                let at = thumbs.reach(CGPoint(x: target.x, y: target.y - 54), under: top, clear: taken)
                Arrow(kind: mark.kind, angle: .radians(atan2(target.y - at.y, target.x - at.x))).id(mark.kind).position(at)
                    .transition(calm ? .opacity : .scale(scale: 0.3, anchor: UnitPoint(x: at.x / thumbs.size.width, y: at.y / thumbs.size.height)).combined(with: .opacity)) // about itself, and not about the middle of the picture
            }
        }
        .animation(.spring(duration: 0.3, bounce: 0.4), value: game.mark?.kind)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}
private struct Arrow: View {
    let kind: Mark.Kind, angle: Angle
    @State private var out = false
    @Environment(\.accessibilityReduceMotion) private var calm
    private var size: CGFloat { (kind == .step ? 62 : 58) * Machine.scale }
    var body: some View {
        sign.foregroundStyle(Color.night).rotationEffect(-angle).frame(width: size, height: size)
            .pointer(strong: kind != .step && kind != .corner)
            .offset(x: out ? 7 : 0).rotationEffect(angle)
            .background { if kind == .kitten { Rings(color: .lamp, size: 92, long: 1.1, times: 2) } }
            .onAppear { if !calm { withAnimation(.easeInOut(duration: 0.75).repeatForever(autoreverses: true)) { out = true } } }
    }
    @ViewBuilder private var sign: some View {
        switch kind {
        case .step: Image(systemName: "pawprint.fill").font(.system(size: 29 * Machine.scale))
        case .kitten: drawn(.meow)
        case .home: drawn(.home)
        case .golden: drawn(.pomegranate)
        case .corner: drawn(.yarn)
        }
    }
    private func drawn(_ d: Drawing) -> some View { d.fill(style: FillStyle(eoFill: true)).frame(width: 34 * Machine.scale, height: 34 * Machine.scale) }
}

/// Static street geometry in metres. Built once per visit from the playable world.
struct StreetPlan {
    /// Bearings are radians relative to north, with west positive.
    struct Pose {
        let center: V2
        let camera: Float
        let heading: Float
    }

    let buildings: [Path]
    let route: Path

    /// Builds the outlines and the same walk shown on the city map.
    /// - Parameter place: The current collision map.
    init(place: Place) {
        func line(_ vertices: [V2]) -> Path {
            Path { path in
                path.addLines(vertices.map { CGPoint(x: CGFloat($0.x), y: CGFloat($0.y)) })
            }
        }
        buildings = place.houses.compactMap { house in
            guard house.top - place.ground(house.centre) > 1.5 else { return nil }
            var outline = line(house.p)
            outline.closeSubpath()
            return outline
        }
        route = line(City.marketWalk)
    }
}

/// A view of the next street corner. Only this small view samples movement.
private struct LaneMap: View {
    let visit: Roaming
    @Environment(\.accessibilityReduceMotion) private var reducedMotion

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0 / 12)) { _ in
            let pose = visit.mapPose
            let plan = visit.streetPlan
            let angle = reducedMotion ? 0 : Double(pose.camera)
            Canvas { context, size in
                let radius = size.width / 2
                let scale = radius / 29
                let center = CGPoint(x: CGFloat(pose.center.x), y: CGFloat(pose.center.y))
                let visible = CGRect(x: center.x - 30, y: center.y - 30, width: 60, height: 60)
                context.translateBy(x: radius, y: radius)
                context.rotate(by: .radians(angle))
                var street = context
                street.scaleBy(x: scale, y: scale)
                street.translateBy(x: -center.x, y: -center.y)
                for block in plan.buildings where block.boundingRect.intersects(visible) {
                    street.fill(block, with: .color(.stone.opacity(0.46)))
                    street.stroke(block, with: .color(.stone.opacity(0.68)), lineWidth: 0.48)
                }
                street.stroke(plan.route, with: .color(.night.opacity(0.78)), style: StrokeStyle(lineWidth: 4 / scale, lineCap: .round, lineJoin: .round))
                street.stroke(plan.route, with: .color(.lamp), style: StrokeStyle(lineWidth: 2 / scale, lineCap: .round, lineJoin: .round))
                let north = Path { path in
                    path.move(to: CGPoint(x: -3, y: 7 - radius))
                    path.addLine(to: CGPoint(x: 0, y: 1 - radius))
                    path.addLine(to: CGPoint(x: 3, y: 7 - radius))
                    path.closeSubpath()
                }
                context.fill(north, with: .color(.stone))
                context.rotate(by: .radians(-Double(pose.heading)))
                let arrow = Path { path in
                    path.move(to: CGPoint(x: 0, y: -8))
                    path.addLine(to: CGPoint(x: 6, y: 6))
                    path.addLine(to: CGPoint(x: 0, y: 3))
                    path.addLine(to: CGPoint(x: -6, y: 6))
                    path.closeSubpath()
                }
                context.stroke(arrow, with: .color(.night), style: StrokeStyle(lineWidth: 3, lineJoin: .round))
                context.fill(arrow, with: .color(.stone))
            }
            .background(Color.night.opacity(0.85))
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(Color.stone.opacity(0.9), lineWidth: 1.6))
            .shadow(color: .black.opacity(0.28), radius: 3, y: 2)
            .environment(\.layoutDirection, .leftToRight)
        }
    }
}
