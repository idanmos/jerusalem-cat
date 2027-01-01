import SwiftUI

/// Both cats are home, and the place goes on around them. A quiet moment and no prize: who came, the new tile, and on.
struct HomeView: View {
    let game: Game
    @State private var step = 0
    @Environment(\.room) private var room
    @Environment(\.layoutDirection) private var reading
    @Environment(\.accessibilityReduceMotion) private var calm
    private var kittens: Int { game.homecoming?.kittens ?? 1 }

    var body: some View {
        GeometryReader { space in
            VStack(alignment: .leading, spacing: room.low ? 10 : 14) {
                rising(1) { Text(kittens > 2 ? "All three kittens" : kittens > 1 ? "Two of three kittens" : "One of three kittens").kicker() }
                rising(2) { VStack(alignment: .leading, spacing: -14 * Machine.scale) { ForEach(said, id: \.self) { Text(verbatim: $0) } }.titled(room.size.height < 700 ? 42 : 54).lineLimit(1).minimumScaleFactor(0.6).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader) }
                if let new = Album.secrets.first(where: { $0.id == game.homecoming?.tile }) { tile(new) }
                rising(4) { Button { game.take(.resume) } label: { Label("Keep going", systemImage: "pawprint.fill") }.buttonStyle(Big(picked: game.isPicked(.resume))).padding(.top, 4) }
            }
            .foregroundStyle(Dusk.ink).frame(maxWidth: room.wide ? space.size.width * 0.44 : room.line, alignment: .leading)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("home")) } action: { game.show(home: free(beside: $0, space)) }
            .padding(.horizontal, room.big ? 56 : 28).padding(.bottom, room.wide ? 0 : room.big ? 48 : space.safeAreaInsets.bottom > 0 ? 10 : 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: room.wide ? .leading : .bottomLeading)
        }
        .coordinateSpace(.named("home"))
        .background { Dusk().opacity(step > 0 ? 1 : 0).animation(.easeOut(duration: 0.9), value: step > 0) }
        .task {
            for wait in [0.5, 0.25, 0.5, 0.35] { // the button comes last: a thumb that still jumps must not close it
                try? await Task.sleep(for: .seconds(wait))
                if Task.isCancelled { return }
                step += 1
                if step == 3, game.homecoming?.tile != nil { game.stamp() }
            }
        }
    }

    /// The first word stands on a line of its own.
    private var said: [String] {
        let all = kittens > 1 ? String(localized: "Home, all of you.") : String(localized: "Home, both of you.")
        return all.range(of: ", ").map { [all[..<$0.lowerBound] + ",", String(all[$0.upperBound...])] } ?? [all]
    }

    private func rising(_ turn: Int, @ViewBuilder _ row: () -> some View) -> some View {
        row().opacity(step >= turn ? 1 : 0).offset(y: step >= turn || calm ? 0 : 14).animation(.easeOut(duration: 0.7), value: step).allowsHitTesting(step >= turn)
    }

    /// The new tile is pressed into its place, and leads to the wall.
    private func tile(_ secret: Album.Secret) -> some View {
        let set = step >= 3
        return Button { game.take(.album) } label: {
            HStack(spacing: 14) {
                Tile(drawing: secret.id, painted: true).frame(width: 64 * Machine.scale, height: 64 * Machine.scale).shadow(color: .black.opacity(0.4), radius: 8, y: 4)
                    .scaleEffect(set || calm ? 1 : 1.7).animation(.spring(duration: 0.3, bounce: 0.25), value: set)
                VStack(alignment: .leading, spacing: 2) {
                    Text("A new tile in the album:").font(.of(.callout)).opacity(0.9)
                    Text(LocalizedStringKey(secret.name)).font(.of(.body).bold())
                }
                .multilineTextAlignment(.leading)
            }
            .padding(6).contentShape(.rect).ring(game.isPicked(.album), 10).padding(-6)
        }
        .buttonStyle(Bare()).opacity(set ? 1 : 0).animation(.easeOut(duration: 0.18), value: set).allowsHitTesting(set)
    }

    /// What the words leave for the cats: above them, or beside them on a wide screen
    private func free(beside words: CGRect, _ space: GeometryProxy) -> HomeScene.Free {
        let all = space.full, edge = space.safeAreaInsets
        var x = 0...all.width, y = max(edge.top, 16)...max(edge.top + 60, words.minY + edge.top - 14)
        if room.wide { y = 12...all.height - 12; x = reading == .rightToLeft ? 16...max(80, words.minX + edge.leading - 24) : min(all.width - 80, words.maxX + edge.leading + 24)...all.width - 16 }
        func part(_ r: ClosedRange<CGFloat>, of whole: CGFloat) -> (Float, Float) { (Float((r.lowerBound + r.upperBound) / whole - 1), Float((r.upperBound - r.lowerBound) / whole)) }
        let (mx, hx) = part(x, of: all.width), (my, hy) = part(y, of: all.height)
        return HomeScene.Free(middle: [mx, my], half: [hx, hy])
    }
}
