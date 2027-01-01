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
                    if !Machine.isTV { back.frame(maxWidth: .infinity, alignment: .leading).besideWindowButtons() }
                    Spacer()
                    words.frame(maxWidth: room.wide ? min(space.size.width * 0.44, room.line) : .infinity, alignment: .leading)
                    if room.wide, !room.low { Spacer() }
                    MapCredit(links: true)
                }
                .padding(.horizontal, room.big ? 56 : 28).padding(.vertical, room.big ? 32 : 8)
            }
        }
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
            if let at = game.pins[-1] {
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
