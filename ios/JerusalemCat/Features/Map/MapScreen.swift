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

    /// A selected segment keeps a contrasting outline for controller focus.
    private func tab(_ title: LocalizedStringKey, _ choice: Game.Choice, selected: Bool) -> some View {
        Button { if !selected { game.take(choice) } } label: {
            Text(title).font(.of(.callout).bold()).lineLimit(1).minimumScaleFactor(0.72)
                .foregroundStyle(selected ? Color.night : Color.stone)
                .frame(maxWidth: .infinity, minHeight: 44 * Machine.scale)
                .background(selected ? Color.stone : Color.night.opacity(0.88), in: Capsule())
                .overlay(Capsule().strokeBorder(Color.stone.opacity(0.32)))
        }
        .buttonStyle(Bare()).ring(game.isPicked(choice), 22)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// Short-race goals describe the required contact before the player commits.
    private func objective(_ pin: City.Pin) -> LocalizedStringKey {
        if game.raceFormat == .full { return LocalizedStringKey(pin.hint) }
        if pin.number == Sprint.market { return "Cross the awnings and land beyond the cable. Full basket ride · −2 s" }
        return pin.number == 4 ? "Land on two trams. Golden detour · −5 s" : "Land beyond the first 20% of the route"
    }

    /// Browse a single race and choose its scoring format.
    private func raceCard(_ pin: City.Pin) -> some View {
        VStack(spacing: room.low ? 5 : 12) {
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
                if let best = game.raceFormat == .sprint ? game.save.sprintBest(pin.number) : game.save.places[pin.number]?.time {
                    Label { Text("Personal best") + Text(verbatim: "  " + sprintClock(best)) } icon: { Image(systemName: "stopwatch") }
                }
            }
            Button { game.take(.enter) } label: {
                Label(game.raceFormat == .sprint ? LocalizedStringKey("Start sprint") : LocalizedStringKey("Start race"), systemImage: "flag.checkered")
                .font(.of(.title3).bold()).foregroundStyle(Color.night)
                .frame(maxWidth: .infinity, minHeight: (room.low ? 46 : 56) * Machine.scale)
                .background(Color.lamp, in: .rect(cornerRadius: 16))
                .contentShape(.rect)
            }
            .buttonStyle(Bare()).ring(game.isPicked(.enter), 16)
            .disabled(!game.chosen.ready)
        }
        .foregroundStyle(Dusk.ink)
        .padding(room.low ? 8 : 16)
        .background(Color.night.opacity(0.94), in: .rect(cornerRadius: 26))
        .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(Color.lamp.opacity(0.4)))
    }

    /// A directional action that follows the interface language.
    private func arrow(_ choice: Game.Choice, _ symbol: String, _ title: LocalizedStringKey) -> some View {
        Button { game.take(choice) } label: {
            Image(systemName: symbol).font(.of(.headline).bold()).foregroundStyle(Color.lamp)
                .frame(width: 44, height: 44).background(Color.dusk, in: Circle())
        }
        .buttonStyle(Bare()).ring(game.isPicked(choice), 22).accessibilityLabel(title)
    }

    private var back: some View {
        Button { game.go(.leave) } label: {
            Image(systemName: "chevron.backward").font(.of(.headline).bold()).foregroundStyle(Color.stone)
                .frame(width: 46, height: 46).background(Color.night.opacity(0.94), in: Circle())
        }.buttonStyle(Bare()).accessibilityLabel("Back").padding(.horizontal, room.big ? 0 : -8)
    }
    /// Shows the two connected destinations and how to reach the market.
    private var words: some View {
        VStack(alignment: .leading, spacing: room.low ? 8 : 12) {
            Group {
                Text("City map").kicker()
                Text("Nahlaot").titled(room.size.height < 700 ? 42 : 54).lineLimit(1).minimumScaleFactor(0.6).padding(.vertical, -8).accessibilityAddTraits(.isHeader)
                Text("Follow the gold path across Agrippas to Mahane Yehuda").font(.of(.body)).fixedSize(horizontal: false, vertical: true)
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
                    // Show the approach to the trams. Their exact crossing point moves during play.
                    let short = game.raceFormat == .sprint
                    let fraction: CGFloat = pin.number == Sprint.market ? CGFloat(Sprint.marketMapFraction) : (pin.number == 4 ? 0.28 : 0.20)
                    let preview = route.trimmedPath(from: 0, to: short ? fraction : 1)
                    route.stroke(Color.stone.opacity(0.58), style: StrokeStyle(lineWidth: 2, dash: [3, 4]))
                    preview.stroke(Color.lamp, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                    Circle().fill(Color.glazed).frame(width: 17, height: 17)
                        .overlay(Circle().stroke(Color.night, lineWidth: 3)).position(start)
                    Image(systemName: short && pin.number == Sprint.market ? "basket.fill" : (short && pin.number == 4 ? "tram.fill" : "flag.checkered"))
                        .font(.body.bold()).foregroundStyle(Color.lamp)
                        .padding(8).background(Color.night, in: Circle()).accessibilityHidden(true)
                        .position(preview.currentPoint ?? finish)
                }
            } else if game.race == nil, let at = game.pins[-1], let map = game.city {
                let points = City.marketWalk.compactMap { map.camera.seen(map.city.streetPoint($0)) }
                    .map { CGPoint(x: CGFloat($0.x) * size.width, y: CGFloat($0.y) * size.height) }
                if points.count == City.marketWalk.count, let end = points.last {
                    let walk = Path { path in path.addLines(points) }
                    walk.stroke(Color.night, style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
                    walk.stroke(Color.lamp, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    Image(systemName: "basket.fill").font(.body.bold()).foregroundStyle(Color.lamp)
                        .padding(9).background(Color.night, in: Circle()).position(end)
                        .accessibilityLabel("Mahane Yehuda")
                }
                Button { game.choose(.roaming) } label: { Image(systemName: "pawprint.fill") }
                    .buttonStyle(Round(on: true)).disabled(Machine.isTV)
                    .accessibilityLabel("Nahlaot")
                    .position(x: CGFloat(at.x) * size.width, y: CGFloat(at.y) * size.height)
                if let local = game.pausedStreetPoint, let here = map.camera.seen(map.city.streetPoint(local)) {
                    Circle().fill(Color.lamp).frame(width: 13, height: 13)
                        .overlay(Circle().stroke(Color.night, lineWidth: 3))
                        .position(x: CGFloat(here.x) * size.width, y: CGFloat(here.y) * size.height)
                        .allowsHitTesting(false).accessibilityLabel("Your cat")
                }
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
