import SwiftUI
import UIKit

/// How much room the game has: a phone upright or on its side, an iPad, or a window of any size on it.
/// Every screen asks here, so that all of them turn at the same moment.
struct Room: Equatable {
    var size = CGSize(width: 390, height: 844)
    var wide: Bool { size.width > size.height }                    // the words stand beside the picture, not under it. CityCamera asks the same of `aspect`
    var low: Bool { wide && size.height < 500 }                    // a phone on its side: everything goes in two columns
    var big: Bool { min(size.width, size.height) >= 600 }          // held farther from the eyes, and in two hands
    var line: CGFloat { big ? 440 : 340 }                          // the longest button
    /// How high above the bottom the thumbs rest. A large screen is held by the middle of its sides.
    var thumb: CGFloat { big ? min(240, size.height * 0.2) : 104 }
    /// words grow with the screen, and still follow the player's own choice of size
    var letters: ClosedRange<DynamicTypeSize> { big ? .xxLarge ... .accessibility2 : .xSmall ... .xxLarge }

    @MainActor static let isPad = UIDevice.current.userInterfaceIdiom == .pad
    @MainActor static var device: String { isPad ? "ipad" : "iphone.gen3" } // its sign
}

private struct RoomKey: EnvironmentKey { static let defaultValue = Room() }
extension EnvironmentValues { var room: Room { get { self[RoomKey.self] } set { self[RoomKey.self] = newValue } } }

extension View {
    /// In a window on an iPad the system's own buttons lie in the upper corner: a row at the top moves aside for them.
    @ViewBuilder func besideWindowButtons() -> some View {
        if #available(iOS 26, *), Room.isPad { containerCornerOffset(.horizontal, sizeToFit: true) } else { self }
    }
}
