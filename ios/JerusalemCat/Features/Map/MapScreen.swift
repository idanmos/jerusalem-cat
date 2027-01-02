import SwiftUI

/// The whole city from above, opened only when it is asked for: where the lanes lie in it, and the way back into them.
struct MapScreen: View {
    let game: Game
    @State private var dragged = CGSize.zero
    @State private var pinched: CGFloat = 1
    @Environment(\.room) private var room

    var body: some View {
        GeometryReader { space in
            ZStack {
                Dusk()
                pins(space.full).environment(\.layoutDirection, .leftToRight) // these are places on the screen, not words
                VStack(alignment: room.wide ? .leading : .center, spacing: room.low ? 8 : 12) {
                    HStack(spacing: 12) {
                        if !Machine.isTV { back }
                        tabs
                    }
                    .frame(maxWidth: .infinity, alignment: room.wide ? .leading : .center)
                    .besideWindowButtons()
                    Spacer()
                    Group {
                        if let pin = game.race { raceCard(pin) } else { words }
                    }
                    .frame(maxWidth: room.wide ? min(space.size.width * 0.50, room.line) : .infinity, alignment: .leading)
                    if room.wide, !room.low { Spacer() }
                    MapCredit(links: true)
                }
                .padding(.horizontal, room.big ? 56 : 28).padding(.vertical, room.big ? 32 : 8)
            }
        }
    }

    /// Two destinations on the same city map. Selecting a tab never starts a run.
    private var tabs: some View {
        HStack(spacing: 6) {
            tab("Explore", .explore, selected: game.chosen == .roaming)
            tab("Races", .races, selected: game.chosen != .roaming)
        }
        .frame(maxWidth: 290 * Machine.scale)
    }

    /// An enamel tab with explicit selection for VoiceOver and controller focus.
    private func tab(_ title: LocalizedStringKey, _ choice: Game.Choice, selected: Bool) -> some View {
        Button { if !selected { game.take(choice) } } label: {
            Text(title).frame(maxWidth: .infinity)
        }
        .buttonStyle(Plain(picked: game.isPicked(choice), height: 46, colour: selected ? .turquoise : .grey))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// Short-race goals describe the required contact before the player commits.
    private func objective(_ pin: City.Pin) -> LocalizedStringKey {
        if game.raceFormat == .full { return LocalizedStringKey(pin.hint) }
        return pin.number == 4 ? "Land on two trams. Golden detour · −5 s" : "Land beyond the first 20% of the route"
    }

    /// Browse a single race and choose its scoring format.
    private func raceCard(_ pin: City.Pin) -> some View {
        VStack(spacing: room.low ? 6 : 14) {
            HStack(spacing: 12) {
                arrow(.previousRace, "chevron.backward", "Previous race")
                VStack(spacing: 4) {
                    HStack(spacing: 10) {
                        Text(verbatim: "\((Save.order.firstIndex(of: pin.number) ?? 0) + 1) / \(Save.order.count)").kicker()
                        Text(pin.hard == 1 ? LocalizedStringKey("Easy course") : pin.hard == 2 ? LocalizedStringKey("Intermediate course") : LocalizedStringKey("Advanced course"))
                            .font(.of(.caption).bold()).foregroundStyle(Color.stone)
                    }
                    Text(LocalizedStringKey(pin.name)).font(.street(room.low ? 22 : 27)).lineLimit(2).minimumScaleFactor(0.7)
                        .multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
                }
                .frame(maxWidth: .infinity)
                arrow(.nextRace, "chevron.forward", "Next race")
            }
            HStack(spacing: 6) {
                tab("Sprint", .sprint, selected: game.raceFormat == .sprint)
                tab("Full route", .full, selected: game.raceFormat == .full)
            }
            if !room.low {
                Text(objective(pin)).font(.of(.body)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                if let best = game.raceFormat == .sprint ? game.save.sprintTimes[pin.number] : game.save.places[pin.number]?.time {
                    Label { Text("Personal best") + Text(verbatim: String(format: "  %d:%05.2f", Int(best) / 60, best.truncatingRemainder(dividingBy: 60))) } icon: { Image(systemName: "stopwatch") }
                }
            }
            Button { game.take(.enter) } label: { Label(game.raceFormat == .sprint ? LocalizedStringKey("Start sprint") : LocalizedStringKey("Start race"), systemImage: "flag.checkered") }
                .buttonStyle(Big(picked: game.isPicked(.enter)))
                .disabled(!game.chosen.ready)
        }
        .foregroundStyle(Dusk.ink)
    }

    /// A directional action that follows the interface language.
    private func arrow(_ choice: Game.Choice, _ symbol: String, _ title: LocalizedStringKey) -> some View {
        Button { game.take(choice) } label: { Image(systemName: symbol) }
            .buttonStyle(Round(size: 44)).ring(game.isPicked(choice), 8).accessibilityLabel(title)
    }

    private var back: some View {
        Button { game.go(.leave) } label: { Image(systemName: "chevron.backward") }.buttonStyle(Round(size: 48)).accessibilityLabel("Back").padding(.horizontal, room.big ? 0 : -8)
    }
    private var words: some View {
        VStack(alignment: .leading, spacing: room.low ? 8 : 12) {
            Group {
                Text("City map").kicker()
                Text("Nahlaot").titled(room.size.height < 700 ? 42 : 54).lineLimit(1).minimumScaleFactor(0.6).padding(.vertical, -8).accessibilityAddTraits(.isHeader)
                Text("Explore the courtyards and rooftops at your own pace").font(.of(.body)).fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(Dusk.ink).allowsHitTesting(false) // a finger on the words moves the city as well
            Button { game.take(.enter) } label: { Label(game.goesOn ? "Back to the lanes" : "Into the lanes", systemImage: "pawprint.fill") }.buttonStyle(Big(picked: game.isPicked(.enter)))
        }
    }

    // MARK: the city

    private func pins(_ size: CGSize) -> some View {
        ZStack {
            Color.clear.contentShape(.rect)
            if let pin = game.race, game.pins[pin.number] != nil, let camera = game.city?.camera {
                // Project the authored route with the same camera as the city, even during a pinch.
                let points = pin.path.compactMap { camera.seen($0) }.map { CGPoint(x: CGFloat($0.x) * size.width, y: CGFloat($0.y) * size.height) }
                if let start = points.first, let finish = points.last, points.count == pin.path.count {
                    let route = Path { path in path.addLines(points) }
                    route.stroke(Color.night, style: StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round))
                    route.stroke(Color.lamp, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                    Circle().fill(Color.glazed).frame(width: 17, height: 17)
                        .overlay(Circle().stroke(Color.night, lineWidth: 3)).position(start)
                    Image(systemName: "flag.checkered").font(.body.bold()).foregroundStyle(.white)
                        .padding(8).background(Color.night, in: Circle()).accessibilityHidden(true)
                        .position(finish)
                }
            } else if game.race == nil, let at = game.pins[-1] {
                Button { game.choose(.roaming) } label: { Image(systemName: "pawprint.fill") }
                    .buttonStyle(Round(on: true)).disabled(Machine.isTV)
                    .accessibilityLabel("Nahlaot")
                    .position(x: CGFloat(at.x) * size.width, y: CGFloat(at.y) * size.height)
            }
        }
        .ignoresSafeArea()
        #if !os(tvOS)
        .simultaneousGesture(DragGesture(minimumDistance: 6)
            .onChanged { g in
                game.city?.held = true
                game.city?.pan(V2(Float((g.translation.width - dragged.width) / size.height), Float((g.translation.height - dragged.height) / size.height)))
                dragged = g.translation
            }
            .onEnded { _ in dragged = .zero; game.city?.held = false })
        .simultaneousGesture(MagnifyGesture()
            .onChanged { g in
                game.city?.held = true
                game.city?.zoom(Float(g.magnification / pinched), from: V2(Float((g.startLocation.x - size.width / 2) / size.height), Float(g.startLocation.y / size.height - 0.5)))
                pinched = g.magnification
            }
            .onEnded { _ in pinched = 1; game.city?.held = false })
        #endif
    }
}
