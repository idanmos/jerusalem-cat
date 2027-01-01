import SwiftUI

/// The album is a wall of painted tiles, one for each small secret of the lanes, and a flower that completes it. What is not found yet is bare clay.
/// A touch, an arrow or a controller lifts a tile, and its words are read below; on a wide screen, beside it.
struct AlbumView: View {
    /// Each has its own place for good. The first way home paints the upper row.
    static let wall: [Album.Secret] = {
        let first = ["courtyard", Courtyard.secret, "roof"]
        return first.compactMap { id in Album.secrets.first { $0.id == id } } + Album.secrets.filter { !first.contains($0.id) }
    }()

    let game: Game
    @FocusState private var focus: Int?
    @Environment(\.room) private var room
    @Environment(\.accessibilityReduceMotion) private var calm
    private var lifted: Album.Secret { Self.wall[min(game.lifted, Self.wall.count - 1)] }

    var body: some View {
        Group {
            if room.wide {
                HStack(spacing: 0) {
                    VStack(spacing: 10) { head; if !room.low { Spacer() }; panel }.frame(width: max(270, min(420, room.size.width * 0.34)) * Machine.scale)
                    wall(across: 4)
                }
                .padding(.top, room.low ? 12 : 24)
            } else { VStack(spacing: 12) { head; wall(across: 3); panel }.padding(.top, 8) }
        }
        .background { LinearGradient(colors: [Color(red: 234 / 255, green: 219 / 255, blue: 192 / 255), Color(red: 216 / 255, green: 195 / 255, blue: 156 / 255)], startPoint: .top, endPoint: .bottom).ignoresSafeArea() }
    }

    private var head: some View {
        HStack(spacing: 12) {
            Button { game.sheet = nil } label: { Image(systemName: "chevron.backward") }.buttonStyle(Round(size: 48)).accessibilityLabel(LocalizedStringKey(AlbumText.close))
            Text(LocalizedStringKey(AlbumText.album)).titled(room.low ? 32 : 38).foregroundStyle(Color.cobalt).accessibilityAddTraits(.isHeader)
            Spacer()
            Text("\(game.save.secretsFound) of \(Self.wall.count)").font(.of(.headline)).monospacedDigit().foregroundStyle(Color.clay)
        }
        .lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 20).besideWindowButtons()
    }

    // MARK: the wall

    /// As large as there is room for, in whole points, so that the drawings of two tiles meet without a gap.
    private func wall(across: Int) -> some View {
        GeometryReader { space in
            let down = (Self.wall.count + across) / across
            let side = max(44, min((space.size.width - 24 - 40) / CGFloat(across), (space.size.height - 24 - 20) / CGFloat(down)).rounded(.down))
            VStack(spacing: 0) { // a lazy grid does not lay a tile over its neighbours once it stands
                ForEach(0..<down, id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(row * across..<(row + 1) * across, id: \.self) { i in
                            if i < Self.wall.count { piece(i, side) } else { Tile(drawing: "flower", painted: true).frame(width: side, height: side) }
                        }
                    }
                    .zIndex(game.lifted / across == row ? 1 : 0)
                }
            }
            .accessibilityElement(children: .contain) // read as a wall by itself, in its own order
            .padding(5).background(Color.cobalt).padding(4).background(Color.glazed).padding(3)
            .background { Color.cobalt.shadow(color: Color.clay.opacity(0.45), radius: 15, y: 12) }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func piece(_ i: Int, _ side: CGFloat) -> some View {
        let secret = Self.wall[i], found = game.save.has(secret.id), up = secret.id == lifted.id
        return Button { game.lifted = i } label: {
            Tile(drawing: secret.id, painted: found).frame(width: side, height: side)
                .background { Color.clay.shadow(color: Color.night.opacity(up ? 0.6 : 0), radius: 10, y: up ? 9 : 0) } // from the tile and not from every shape on it
                .overlay { if up { Rectangle().stroke(Color.lamp, lineWidth: 4).padding(-2) } }
                .scaleEffect(up ? 1.08 : 1)
        }
        .buttonStyle(Bare()).zIndex(up ? 1 : 0).focused($focus, equals: i)
        .onChange(of: focus) { _, now in if now == i { game.lifted = i } } // a television moves the focus by itself
        .animation(calm ? nil : .spring(duration: 0.28, bounce: 0.35), value: up)
        .accessibilityLabel(LocalizedStringKey(secret.name)).accessibilityValue(LocalizedStringKey(found ? "Found" : AlbumText.notYet)).accessibilityHint(LocalizedStringKey(found ? secret.note : secret.hint))
        .accessibilityAddTraits(up ? .isSelected : []).accessibilitySortPriority(Double(-i)) // the lifted one keeps its place
    }

    // MARK: its words

    private var panel: some View {
        Group {
            if room.low {
                ViewThatFits(in: .vertical) { words(lifted); ScrollView { words(lifted) } }.frame(maxHeight: .infinity, alignment: .top)
            } else {
                ZStack(alignment: .topLeading) { // as high as the longest of them, so that the wall stays where it is
                    ForEach(Self.wall) { words($0).hidden() }
                    words(lifted)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, room.low ? 20 : 26).padding(.top, room.low ? 18 : 26).padding(.bottom, room.low ? 4 : 18)
        .frame(maxWidth: room.wide ? nil : 680 * Machine.scale).frame(maxWidth: .infinity)
        .sheet()
    }

    private func words(_ secret: Album.Secret) -> some View {
        let found = game.save.has(secret.id)
        return VStack(alignment: .leading, spacing: 8) {
            Text(LocalizedStringKey(found ? "Found" : AlbumText.notYet)).kicker(found)
            Text(LocalizedStringKey(secret.name)).titled(28)
            Text(LocalizedStringKey(found ? secret.note : secret.hint)).font(.of(.callout)).lineSpacing(4).opacity(0.9)
            if found, secret.id == Courtyard.secret, let best = game.save.album?.courtyardBest {
                Text("Best return: \(String(format: "%.1f", best)) s").kicker().monospacedDigit()
            }
        }
        .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
    }
}
