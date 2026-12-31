import SwiftUI

/// The street stands still behind it.
struct PauseView: View {
    let game: Game
    @Environment(\.room) private var room
    var body: some View {
        VStack(spacing: 14) {
            Text("Paused").titled(34)
            Button { game.take(.resume) } label: { Label("Keep going", systemImage: "play.fill") }.buttonStyle(Big(picked: game.isPicked(.resume)))
            Button { game.take(.album) } label: { Text("Album") }.buttonStyle(Plain(picked: game.isPicked(.album)))
            Button { game.take(.map) } label: { Text("City map") }.buttonStyle(Plain(picked: game.isPicked(.map)))
            Button { game.take(.settings) } label: { Text("Settings") }.buttonStyle(Plain(picked: game.isPicked(.settings)))
            Button { game.take(.again) } label: { Text("From the start") }.buttonStyle(Plain(picked: game.isPicked(.again)))
            Button { game.take(.hour) } label: { Text(game.hourHeld ? "Let the day move" : "Stay in this hour") }.buttonStyle(Plain(picked: game.isPicked(.hour)))
        }
        .window(room.low, cat: true)
    }
}
