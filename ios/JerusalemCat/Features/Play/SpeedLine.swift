import SwiftUI

/// Pictures a second, small in the corner: a touch copies them, a long one opens the strength of the light
struct SpeedLine: View {
    let game: Game
    @State private var tuning = false
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            (copied ? Text("The numbers were copied") : Text(game.pace.line)).font(.system(size: 11 * Machine.scale)).monospacedDigit().padding(.horizontal, 9).padding(.vertical, 4).background(Color.night.opacity(0.6), in: .capsule).contentShape(.rect) // tap copies, long press tunes
                .onTapGesture { Machine.copy(([game.pace.makeReport()] + game.problems).joined(separator: "\n")); copied = true; Task { try? await Task.sleep(for: .seconds(1.5)); copied = false } }
                #if !os(tvOS)
                .onLongPressGesture { tuning.toggle() }
                #endif
            #if !os(tvOS)
            if tuning {
                Group { slider("Sun", \.sun); slider("Light from the walls", \.walls); slider("Sky", \.sky); slider("Haze", \.haze) }
                    .padding(.horizontal, 10).background(.black.opacity(0.4), in: .rect(cornerRadius: 8))
            }
            #endif
        }
    }

    #if !os(tvOS)
    private func slider(_ name: LocalizedStringKey, _ value: WritableKeyPath<Look, Float>) -> some View {
        HStack { HStack(spacing: 4) { Text(name); Text(verbatim: String(format: "%.2f", game.look[keyPath: value])) }.frame(width: 150, alignment: .leading)
            Slider(value: Binding(get: { game.look[keyPath: value] }, set: { game.look[keyPath: value] = $0 }), in: 0...2.5) }
    }
    #endif
}
