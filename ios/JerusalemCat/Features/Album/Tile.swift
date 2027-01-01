import SwiftUI

/// One tile of the album's wall: painted and glazed, or bare clay with only its drawing on it, which waits for its colours.
/// The drawings are shapes, made by tools/album.py, so they are sharp at any size.
struct Tile: View {
    let drawing: String, painted: Bool

    var body: some View {
        ZStack {
            painted ? Color.glazed : Color.bisque
            Image("tile-corners").resizable().foregroundStyle(painted ? Color.cobalt : Color.umber)
            Image("secret-\(drawing)").resizable().grayscale(painted ? 0 : 1).opacity(painted ? 1 : 0.3)
        }
        .aspectRatio(1, contentMode: .fit).accessibilityHidden(true)
    }
}

private extension Color {
    static let bisque = Color(red: 217 / 255, green: 199 / 255, blue: 166 / 255), umber = Color(red: 183 / 255, green: 159 / 255, blue: 120 / 255) // clay before its glaze, and a line drawn on it
}
