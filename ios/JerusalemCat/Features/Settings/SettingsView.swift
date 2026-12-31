import SwiftUI

/// How the game is held, and what is drawn over it.
struct SettingsView: View {
    let game: Game
    private func on(_ part: WritableKeyPath<Save.Controls, Bool>) -> Binding<Bool> { Binding(get: { game.controls[keyPath: part] }, set: { game.controls[keyPath: part] = $0 }) }
    var body: some View {
        VStack(spacing: 12) {
            Text("Settings").titled(34)
            Toggle("Left-handed", isOn: on(\.left))
            Toggle("Quiet screen", isOn: on(\.quiet))
            Toggle("Paw marks", isOn: on(\.marks))
            Toggle("Numbers for testing", isOn: on(\.numbers))
            Button { game.sheet = nil } label: { Text("Back") }.buttonStyle(Big())
        }
        .padding(24).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.night.ignoresSafeArea())
    }
}
