import SwiftUI

/// The first screen: the place itself, alive, and one button into it.
struct OpeningView: View {
    let game: Game
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Jerusalem Cat").titled(46).foregroundStyle(Color.night)
            Spacer()
            Button { game.take(.enter) } label: { Label("Into the lanes", systemImage: "pawprint.fill") }.buttonStyle(Big(picked: game.isPicked(.enter)))
            HStack {
                Button { game.take(.album) } label: { Text("Album") }.buttonStyle(Plain(picked: game.isPicked(.album)))
                Button { game.take(.map) } label: { Text("City map") }.buttonStyle(Plain(picked: game.isPicked(.map)))
                Button { game.take(.settings) } label: { Text("Settings") }.buttonStyle(Plain(picked: game.isPicked(.settings)))
            }
            MapCredit(links: true)
        }
        .padding(24)
    }
}
