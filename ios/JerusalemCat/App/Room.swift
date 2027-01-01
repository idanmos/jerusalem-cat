import SwiftUI

/// How much room the game has: a phone upright or on its side, an iPad, or a window of any size.
/// Every screen asks here, so that all of them turn at the same moment.
struct Room: Equatable {
    var size = CGSize(width: 390, height: 844)
    var wide: Bool { size.width > size.height }                    // the words stand beside the picture, not under it. CityCamera asks the same of `aspect`
    var low: Bool { wide && size.height < 500 }                    // a phone on its side: everything goes in two columns
    var big: Bool { min(size.width, size.height) >= 600 }          // held farther from the eyes, and in two hands
    @MainActor var line: CGFloat { (big ? 440 : 340) * Machine.scale } // the longest button
    /// How high above the bottom the thumbs rest. A large screen is held by the middle of its sides, and before a Mac or a television there are none.
    @MainActor var thumb: CGFloat { Machine.bare != nil ? 0 : big ? min(210, size.height * 0.18) : 82 }
    /// words grow with the screen, and still follow the player's own choice of size
    var letters: ClosedRange<DynamicTypeSize> { big ? .xxLarge ... .accessibility2 : .xSmall ... .xxLarge }
}

private struct RoomKey: EnvironmentKey { static let defaultValue = Room() }
extension EnvironmentValues { var room: Room { get { self[RoomKey.self] } set { self[RoomKey.self] = newValue } } }

extension View {
    /// In a window on an iPad the system's own buttons lie in the upper corner: a row at the top moves aside for them.
    @ViewBuilder func besideWindowButtons() -> some View {
        if #available(iOS 26, macOS 26, *), Machine.isPad { containerCornerOffset(.horizontal, sizeToFit: true) } else { self }
    }
}

#if targetEnvironment(simulator)
extension View {
    /// CATROOM=852x393, for pictures: the whole game in a room of that size, with its island and its home bar, made smaller until it fits.
    @ViewBuilder func inRoom() -> some View {
        if let ask = Machine.asked("CATROOM")?.split(separator: "x").compactMap({ Double($0) }), ask.count == 2 {
            let size = CGSize(width: ask[0], height: ask[1]), pad = min(size.width, size.height) >= 600, tall = max(size.width, size.height) > 740, wide = size.width > size.height
            let edges = pad ? EdgeInsets(top: 24, leading: 0, bottom: 20, trailing: 0) : !tall ? EdgeInsets(top: wide ? 0 : 20, leading: 0, bottom: 0, trailing: 0)
                : wide ? EdgeInsets(top: 0, leading: 59, bottom: 21, trailing: 59) : EdgeInsets(top: 59, leading: 0, bottom: 34, trailing: 0)
            GeometryReader { space in
                let k = min(space.size.width / size.width, space.size.height / size.height)
                safeAreaPadding(edges).frame(width: size.width, height: size.height).clipped().scaleEffect(k).frame(width: space.size.width, height: space.size.height)
            }
            .ignoresSafeArea()
        } else { self }
    }
}
#endif
