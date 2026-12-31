import SwiftUI

/// The first screen: the city from above, a single gateway into the neighborhood.
struct MapScreen: View {
    let game: Game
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
    }

    private var head: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Jerusalem Cat").font(.of(room.low ? .title : .largeTitle).weight(.heavy))

            }
            .foregroundStyle(Color.stone).padding(.horizontal, 18).padding(.vertical, 10)
            .background(Color.night.opacity(0.94), in: .rect(cornerRadius: 18))
            Spacer()
            if !Machine.isTV {
                Button { album = true; game.wakeForScreen() } label: { Image(systemName: "book.fill") }.buttonStyle(Round()).accessibilityLabel(LocalizedStringKey(AlbumText.album))
            }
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

private struct PlacePanel: View {
    let game: Game

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Nahlaot", systemImage: "sun.horizon.fill")
                .font(.of(.title).bold()).foregroundStyle(Color.stone)
            Text("Explore the courtyards and rooftops at your own pace")
                .font(.of(.callout)).foregroundStyle(Color.stone)
            Button { game.play(.roaming) } label: {
                Label("Enter the courtyard", systemImage: "pawprint.fill")
                    .font(.of(.headline).bold()).foregroundStyle(Color.night)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(Color.lamp, in: .capsule)
            }
            .buttonStyle(Bare())
        }
        .padding(20).frame(maxWidth: 400 * Machine.scale)
        .background(Color.night.opacity(0.96), in: .rect(cornerRadius: 24))
        .shadow(color: .black.opacity(0.22), radius: 12, y: 4)
    }
}
