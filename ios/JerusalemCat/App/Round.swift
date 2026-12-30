import SwiftUI

/// The round buttons over the game: one family, of glass where the system has it.
struct Round: ButtonStyle {
    var size: CGFloat = 46, on = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: size * 0.42 * Machine.scale, weight: .semibold))
            .frame(width: size * Machine.scale, height: size * Machine.scale)
            .glass(on)
            .scaleEffect(configuration.isPressed ? 0.86 : 1).animation(.spring(duration: 0.22), value: configuration.isPressed)
            .padding(5).contentShape(.rect).padding(-5) // a finger may miss it by a little
    }
}

extension View {
    /// A round piece of glass, a little dark, so that a white sign is read over the sky as well as over sunlit stone
    @ViewBuilder func glass(_ on: Bool = false) -> some View {
        let color = on ? Color(red: 0.85, green: 0.42, blue: 0.12).opacity(0.85) : .black.opacity(0.28)
        if #available(iOS 26, macOS 26, tvOS 26, *) { glassEffect(.regular.tint(color), in: .circle).environment(\.colorScheme, .dark) } else {
            background(color, in: .circle).background(.ultraThinMaterial, in: .circle).overlay { Circle().strokeBorder(.white.opacity(0.35)) }.environment(\.colorScheme, .dark)
        }
    }
}
