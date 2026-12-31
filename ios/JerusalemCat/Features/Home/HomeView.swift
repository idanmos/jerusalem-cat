import SwiftUI

/// Both cats are home, and the place goes on around them.
struct HomeView: View {
    let game: Game
    var body: some View {
        VStack(spacing: 14) {
            Spacer()
            Text("Home, both of you.").titled(36)
            Button { game.take(.resume) } label: { Text("Keep going") }.buttonStyle(Big(picked: game.isPicked(.resume)))
        }
        .padding(24)
    }
}
