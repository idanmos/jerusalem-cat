import SwiftUI

/// The first screen: the city from above, a pin for every place, and what there is to know of the one that is picked.
struct MapScreen: View {
    let game: Game
    @State private var steering = false
    @Environment(\.layoutDirection) private var words
    @State private var dragged = CGSize.zero
    @State private var pinched: CGFloat = 1
    @Environment(\.room) private var room

    var body: some View {
        GeometryReader { space in
            ZStack {
                pins(space.full).environment(\.layoutDirection, .leftToRight) // these are places on the screen, not words
                LinearGradient(colors: [.black.opacity(0.6), .clear], startPoint: .top, endPoint: .bottom) // so that the words above are read
                    .frame(height: room.low ? 130 : 210).frame(maxHeight: .infinity, alignment: .top).ignoresSafeArea().allowsHitTesting(false)
                VStack(spacing: 12) {
                    head.besideWindowButtons()
                    if steering { SteeringPicker(game: game).frame(maxWidth: .infinity, alignment: !room.wide ? .center : words == .rightToLeft ? .leading : .trailing) }
                    Spacer()
                    if !room.wide { PlacePanel(game: game) }
                    MapCredit(links: true)
                }
                .overlay(alignment: words == .rightToLeft ? .trailing : .leading) { if room.wide { PlacePanel(game: game).frame(maxWidth: (room.big ? 400 : 300) * Machine.scale) } } // on the left, and the place is seen beside it
                .padding(.horizontal, 16).padding(.vertical, 8)
            }
        }
        #if os(tvOS)
        // the only button that takes the focus is the one that goes there, and the thumb goes from place to place
        .onMoveCommand { way in game.go(way == .up || way == (game.input.device.mirrored ? .right : .left) ? .back : .on) }
        #endif
    }

    private var head: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Jerusalem Cat").font(.of(.largeTitle).bold())
                Text("Where to today?").font(.of(.headline))
            }
            .shadow(color: .black.opacity(0.7), radius: 6)
            Spacer()
            if !Machine.isTV { Button { steering.toggle() } label: { Image(systemName: "slider.horizontal.3").font(.of(.headline)).padding(12).background(.black.opacity(0.42), in: .capsule) }
                .buttonStyle(Bare()).accessibilityLabel("How the cat is steered") }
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

    /// the order of a visit, as a dotted line
    private func way(_ size: CGSize) -> some View {
        Path { line in
            let points = Save.order.compactMap { game.pins[$0] }.map { CGPoint(x: CGFloat($0.x) * size.width, y: CGFloat($0.y) * size.height) }
            line.addLines(points)
        }
        .stroke(.white.opacity(0.65), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [0.1, 9]))
        .allowsHitTesting(false)
    }

    @ViewBuilder private func place(_ site: World.Site, _ number: Int, _ size: CGSize) -> some View {
        if let at = game.pins[number], abs(at.x - 0.5) < 0.7, abs(at.y - 0.5) < 0.6 {
            Button { game.choose(site) } label: {
                PinView(order: Save.order.firstIndex(of: number).map { $0 + 1 }, record: game.save.places[number], ready: site.ready, picked: game.chosen == site)
            }
            .buttonStyle(Bare()).disabled(Machine.isTV)
            .position(x: CGFloat(at.x) * size.width, y: CGFloat(at.y) * size.height - 24) // its tip is on the place
            .zIndex(game.chosen == site ? 100 : Double(at.y))
        }
    }
}

private struct PinView: View {
    let order: Int?, record: Save.Place?, ready, picked: Bool

    var body: some View {
        VStack(spacing: -3) {
            mark.font(.of(.headline)).monospacedDigit().foregroundStyle(home ? .black : .white)
                .frame(width: 40 * Machine.scale, height: 40 * Machine.scale).background(color, in: .circle)
                .overlay { Circle().strokeBorder(.white, lineWidth: picked ? 4 : 2) }
            Image(systemName: "arrowtriangle.down.fill").font(.system(size: 11)).foregroundStyle(.white)
        }
        .scaleEffect(picked ? 1.25 : 1, anchor: .bottom)
        .shadow(color: .black.opacity(0.5), radius: 4, y: 3)
        .animation(.spring(duration: 0.25), value: picked)
    }
    private var home: Bool { record?.time != nil }
    @ViewBuilder private var mark: some View {
        if let order {
            if ready { Text(verbatim: "\(order)") } else { Image(systemName: "hammer.fill").font(.of(.footnote)) }
        } else { Image(systemName: "pawprint.fill") }
    }
    private var color: Color {
        if order == nil { return Color(red: 0.16, green: 0.45, blue: 0.62) }
        return !ready ? Color(white: 0.45) : home ? Color(red: 1, green: 0.76, blue: 0.3) : Color(red: 0.78, green: 0.33, blue: 0.16)
    }
}

/// What there is to know of the picked place, and the way into it.
private struct PlacePanel: View {
    let game: Game

    var body: some View {
        VStack(spacing: 10) {
            Text(pin.map { LocalizedStringKey($0.name) } ?? "Free roaming").font(.of(.title).bold())
            Text(pin.map { LocalizedStringKey($0.hint) } ?? "The alleys of Nahlaot, with no course and no clock").font(.of(.callout))
            if let pin { facts(pin) }
            Button(game.chosen.ready ? (record?.time == nil ? "Off we go" : "Go again") : "Still being built") { game.play(game.chosen) }
                .buttonStyle(Big()).disabled(!game.chosen.ready && !Machine.isTV).opacity(game.chosen.ready ? 1 : 0.5)
        }
        .padding(18).frame(maxWidth: 440 * Machine.scale)
        .background(.black.opacity(0.6), in: .rect(cornerRadius: 24))
    }

    private var pin: City.Pin? {
        guard case .course(let n) = game.chosen else { return nil }
        return game.city?.city.courses.first { $0.number == n }
    }
    private var record: Save.Place? { pin.flatMap { game.save.places[$0.number] } }

    private func facts(_ pin: City.Pin) -> some View {
        HStack(spacing: 14) {
            HStack(spacing: 3) {
                ForEach(0..<3) { i in Capsule().fill(.white.opacity(i < pin.hard ? 1 : 0.3)).frame(width: 5, height: CGFloat(8 + i * 4)) }
                Text(([1: "easy", 2: "medium"] as [Int: LocalizedStringKey])[pin.hard] ?? "hard").padding(.leading, 3)
            }
            HStack(spacing: 2) { ForEach(0..<3) { i in Image(systemName: "pawprint.fill").foregroundStyle(.orange).opacity((record?.kittens ?? 0) >> i & 1 > 0 ? 1 : 0.3) } }
            if let time = record?.time { Label(clock(time), systemImage: "stopwatch").monospacedDigit() }
            if record?.golden == true { Image(systemName: "crown.fill").foregroundStyle(.yellow) }
        }
        .font(.of(.footnote).bold())
    }
}
