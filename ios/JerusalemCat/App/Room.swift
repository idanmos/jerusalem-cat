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
