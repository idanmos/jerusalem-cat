import SwiftUI

/// The first screen: the city from above, a pin for every place, and what there is to know of the one that is picked.
struct MapScreen: View {
    let game: Game
    @State private var steering = false
    @State private var album = false
    @Environment(\.layoutDirection) private var words
    @State private var dragged = CGSize.zero
    @State private var pinched: CGFloat = 1
    @Environment(\.room) private var room

    var body: some View {
        GeometryReader { space in
            ZStack {
                pins(space.full).environment(\.layoutDirection, .leftToRight) // these are places on the screen, not words
                VStack(spacing: 12) {
                    head.besideWindowButtons()
                    if steering { SteeringPicker(game: game).transition(.scale(scale: 0.8, anchor: .top).combined(with: .opacity)).frame(maxWidth: .infinity, alignment: !room.wide ? .center : words == .rightToLeft ? .leading : .trailing) }
                    Spacer()
                    if !room.wide { PlacePanel(game: game) }
                    MapCredit(links: true)
                }
                .overlay(alignment: words == .rightToLeft ? .trailing : .leading) { if room.wide { PlacePanel(game: game).frame(maxWidth: (room.big ? 400 : 300) * Machine.scale) } } // on the left, and the place is seen beside it
                .padding(.horizontal, 16).padding(.vertical, 8)
                if album { Color.night.opacity(0.45).ignoresSafeArea().onTapGesture { album = false; game.wakeForScreen() }; AlbumView(save: game.save) { album = false; game.wakeForScreen() }.transition(.scale(scale: 0.92).combined(with: .opacity)) }
            }
            .animation(.spring(duration: 0.4, bounce: 0.25), value: album)
        }
        #if os(tvOS)
        // the only button that takes the focus is the one that goes there, and the thumb goes from place to place
        .onMoveCommand { way in game.go(way == .up || way == (game.input.device.mirrored ? .right : .left) ? .back : .on) }
        #endif
    }

    private var head: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Jerusalem Cat").font(.of(room.low ? .title : .largeTitle).weight(.heavy))
                Text("Where to today?").font(.of(.headline)).foregroundStyle(Color.clay)
            }
            .ceramicCard(side: 16)
            Spacer()
            if !Machine.isTV {
                Button { album = true; game.wakeForScreen() } label: { Image(systemName: "book.fill") }.buttonStyle(Round()).accessibilityLabel(LocalizedStringKey(AlbumText.album))
                Button { withAnimation(.spring(duration: 0.35, bounce: 0.3)) { steering.toggle() }; game.wakeForScreen() } label: { Image(systemName: "slider.horizontal.3") }.buttonStyle(Round(on: steering)).accessibilityLabel("How \(Name.cat) is steered")
            }
        }
    }

    // MARK: the city

    private func pins(_ size: CGSize) -> some View {
        ZStack {
            Color.clear.contentShape(.rect)
            way(size)
            if let city = game.city?.city {
                ForEach(city.courses) { pin in place(.course(pin.number), pin.number, size) }
                place(.roaming, -1, size)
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

    /// the way of every course, and the order of a visit as a dotted line along the streets
    @ViewBuilder private func way(_ size: CGSize) -> some View {
        if let map = game.city, !game.pins.isEmpty {          // the pins change when the camera moves, and the lines with them
            let all = map.city.courses, picked = all.filter { .course($0.number) == game.chosen }
            Group {
                Path { line in for pin in all { curve(pin.path, map, size, &line) } }.stroke(Color.cobalt.opacity(0.55), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                let roads = Path { line in for pin in all { curve(pin.road ?? [], map, size, &line) } }
                roads.stroke(Color.glazed.opacity(0.9), style: StrokeStyle(lineWidth: 6, lineCap: .round, dash: [0.1, 10])) // a pale edge, so that the dots are seen on dark roofs
                roads.stroke(Color.brick, style: StrokeStyle(lineWidth: 3.6, lineCap: .round, dash: [0.1, 10]))
                Path { line in for pin in picked { curve(pin.path, map, size, &line) } }.stroke(Color.brick, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            }
            .allowsHitTesting(false)
        }
    }

    /// A soft line through points of the city. What is far off the screen is left out
    private func curve(_ points: [V3], _ map: CityMap, _ size: CGSize, _ line: inout Path) {
        var last: CGPoint?
        for p in points {
            guard let at = map.camera.seen(p), abs(at.x - 0.5) < 0.8, abs(at.y - 0.5) < 0.8 else {
                if let last { line.addLine(to: last) }
                last = nil
                continue
            }
            let here = CGPoint(x: CGFloat(at.x) * size.width, y: CGFloat(at.y) * size.height)
            if let last { line.addQuadCurve(to: CGPoint(x: (last.x + here.x) / 2, y: (last.y + here.y) / 2), control: last) } else { line.move(to: here) }
            last = here
        }
        if let last { line.addLine(to: last) }
    }

    @ViewBuilder private func place(_ site: World.Site, _ number: Int, _ size: CGSize) -> some View {
        if let at = game.pins[number], abs(at.x - 0.5) < 0.7, abs(at.y - 0.5) < 0.6 {
            Button { game.choose(site) } label: {
                PinView(order: Save.order.firstIndex(of: number).map { $0 + 1 }, record: game.save.places[number], ready: site.ready, picked: game.chosen == site)
            }
            .buttonStyle(Bare()).disabled(Machine.isTV)
            .accessibilityLabel(Text(LocalizedStringKey(number < 0 ? "Free roaming" : game.city?.city.courses.first { $0.number == number }?.name ?? "Free roaming")))
            .accessibilityAddTraits(game.chosen == site ? .isSelected : [])
            .position(x: CGFloat(at.x) * size.width, y: CGFloat(at.y) * size.height - 24) // its tip is on the place
            .zIndex(game.chosen == site ? 100 : Double(at.y))
        }
    }
}

private struct PinView: View {
    let order: Int?, record: Save.Place?, ready, picked: Bool

    var body: some View {
        VStack(spacing: -3) {
            mark.font(.of(.headline)).monospacedDigit().foregroundStyle(home ? Color.glazed : Color.cobalt).padding(.top, 5)
                .frame(width: 38 * Machine.scale, height: 46 * Machine.scale).background(color, in: Arch(rise: 0.5, corner: 9))
                .overlay { Arch(rise: 0.5, corner: 9).strokeBorder(picked ? Color.brick : Color.cobalt, lineWidth: picked ? 3.5 : 2) }
            Image(systemName: "arrowtriangle.down.fill").font(.system(size: 11)).foregroundStyle(picked ? Color.brick : Color.cobalt)
        }
        .scaleEffect(picked ? 1.32 : 1, anchor: .bottom)
        .shadow(color: .black.opacity(0.5), radius: 4, y: 3)
        .animation(.spring(duration: 0.38, bounce: 0.5), value: picked)
    }
    private var home: Bool { record?.time != nil }
    @ViewBuilder private var mark: some View {
        if let order {
            if ready { Text(verbatim: "\(order)") } else { Image(systemName: "hammer.fill").font(.of(.footnote)) }
        } else { Image(systemName: "pawprint.fill") }
    }
    private var color: Color {
        if order == nil { return .turquoise }
        return !ready ? Color(white: 0.82) : home ? .cobalt : .glazed
    }
}

/// What there is to know of the picked place, and the way into it.
private struct PlacePanel: View {
    let game: Game

    var body: some View {
        VStack(spacing: 10) {
            Text(pin.map { LocalizedStringKey($0.name) } ?? "Free roaming").font(.of(.title).bold())
            Text(pin.map { LocalizedStringKey($0.hint) } ?? "The alleys of Nahlaot, with no course and no clock").font(.of(.callout)).foregroundStyle(Color.clay)
            if let pin { facts(pin) }
            Button { game.play(game.chosen) } label: { Label(game.chosen.ready ? (record?.time == nil ? "Off we go" : "Go again") : "Still being built", systemImage: game.chosen.ready ? "pawprint.fill" : "hammer.fill") }
                .buttonStyle(Big()).disabled(!game.chosen.ready && !Machine.isTV).opacity(game.chosen.ready ? 1 : 0.5)
        }
        .multilineTextAlignment(.center).frame(maxWidth: 440 * Machine.scale)
        .ceramicCard(side: 24)
        .animation(.spring(duration: 0.4, bounce: 0.25), value: game.chosen)
    }

    private var pin: City.Pin? {
        guard case .course(let n) = game.chosen else { return nil }
        return game.city?.city.courses.first { $0.number == n }
    }
    private var record: Save.Place? { pin.flatMap { game.save.places[$0.number] } }

    private func facts(_ pin: City.Pin) -> some View {
        HStack(spacing: 14) {
            HStack(spacing: 3) {
                ForEach(0..<3) { i in Capsule().fill(Color.brick.opacity(i < pin.hard ? 1 : 0.25)).frame(width: 5, height: CGFloat(8 + i * 4)) }
                Text(([1: "easy", 2: "medium"] as [Int: LocalizedStringKey])[pin.hard] ?? "hard").padding(.leading, 3)
            }
            Paws(found: record?.kittens ?? 0, onCeramic: true)
            if let time = record?.time { Label(clock(time), systemImage: "stopwatch").monospacedDigit() }
            if record?.golden == true { Image(systemName: "crown.fill").foregroundStyle(Color.brick) }
        }
        .font(.of(.footnote).bold())
    }
}
