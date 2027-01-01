import Foundation
import QuartzCore
import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// What the devices do not have in common. The rest of the game asks here.
@MainActor
enum Machine {
    /// what the player holds as long as nothing else is touched. nil: only fingers
    #if os(macOS)
    static let bare: Device.From? = .keyboard
    static let isPad = false
    static var pictures: Int { NSScreen.main?.maximumFramesPerSecond ?? 60 }     // a second, at the most
    static func copy(_ text: String) { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(text, forType: .string) }
    static var calm: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion } // Reduce Motion, for what is not a view
    private static var awake: (any NSObjectProtocol)?
    static func stayAwake(_ on: Bool) {
        if let awake { ProcessInfo.processInfo.endActivity(awake) }
        awake = on ? ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleDisplaySleepDisabled], reason: "A game") : nil
    }
    #elseif os(tvOS)
    static let bare: Device.From? = .remote
    static let isPad = false
    static var pictures: Int { UIScreen.main.maximumFramesPerSecond }
    static func copy(_ text: String) { print(text) }                             // it has nowhere to paste: Xcode shows it
    static func stayAwake(_ on: Bool) { UIApplication.shared.isIdleTimerDisabled = on }
    #else
    static let bare: Device.From? = nil
    static let isPad = UIDevice.current.userInterfaceIdiom == .pad
    static var pictures: Int { UIScreen.main.maximumFramesPerSecond }
    static func copy(_ text: String) { UIPasteboard.general.string = text }
    static func stayAwake(_ on: Bool) { UIApplication.shared.isIdleTimerDisabled = on }
    #endif

    #if os(tvOS)
    nonisolated static let isTV = true
    #else
    nonisolated static let isTV = false
    #endif
    /// a television is seen from the sofa: what is drawn by hand grows as much as the words do
    static let scale: CGFloat = isTV ? 1.6 : 1
    #if !os(macOS)
    static var calm: Bool { UIAccessibility.isReduceMotionEnabled }
    #endif
    /// The dots that are drawn of those the screen has, along one side: 1080p also on a 4K television, and a little under the finest screens,
    /// whose dots are smaller than an eye can tell. What is left over goes into an even pace.
    static let sharp: CGFloat = {
        #if os(macOS)
        1
        #elseif os(tvOS)
        1 / max(1, UIScreen.main.scale)
        #else
        asked("CATSHARP").flatMap { Double($0) }.map { CGFloat($0) } ?? (UIScreen.main.scale > 2 ? 0.85 : 1)
        #endif
    }()
    /// The Siri Remote plays best where the cat runs by itself: a thumb strokes and presses.
    static let steering: Save.Steering = isTV ? .swipe : .stick
    /// posted when something else comes before the game
    #if os(macOS)
    static let leaves = NSApplication.didResignActiveNotification
    #else
    static let leaves = UIScene.willDeactivateNotification
    #endif

    static var sign: String { isPad ? "ipad" : "iphone.gen3" }

    /// A wish for pictures in the simulator: CATPOS (x,y,z,yaw;... or x,y,z,yaw,pitch,field for a camera alone), CATHOUR, NOHUD. Always nil on a device.
    static func asked(_ name: String) -> String? {
        #if targetEnvironment(simulator)
        ProcessInfo.processInfo.environment[name].flatMap { $0.isEmpty ? nil : $0 }
        #else
        nil
        #endif
    }

    /// Such as iPhone17,3 or Mac16,1, and its system
    static var name: String {
        #if os(macOS)
        let key = "hw.model"
        #else
        let key = "hw.machine"
        #endif
        var size = 0
        sysctlbyname(key, nil, &size, nil, 0)
        var text = [CChar](repeating: 0, count: size + 1)
        sysctlbyname(key, &text, &size, nil, 0)
        return String(cString: text) + ", " + ProcessInfo.processInfo.operatingSystemVersionString
    }
    /// It changes with every new build and with every new system.
    static var build: String { "\(name), \((try? Bundle.main.executableURL?.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate?.timeIntervalSince1970 ?? 0)" }
}

extension Font {
    /// The same words in the same size everywhere. A Mac has smaller ones by itself, for windows full of text, and is read from farther than a phone.
    static func of(_ style: TextStyle) -> Font {
        #if os(macOS)
        let size: CGFloat = switch style {
        case .largeTitle: 40
        case .title: 32
        case .title2: 26
        case .title3: 23
        case .headline, .body: 19
        case .callout: 18
        case .footnote: 15
        default: 14
        }
        return .system(size: size, weight: style == .headline ? .semibold : .regular)
        #else
        return .system(style)
        #endif
    }
}

extension View {
    /// Nothing but the game on the screen.
    func alone() -> some View {
        #if os(macOS)
        buttonStyle(.plain)
        #elseif os(tvOS)
        persistentSystemOverlays(.hidden)
        #else
        statusBarHidden().persistentSystemOverlays(.hidden)
            .defersSystemGestures(on: .all) // a thumb near the edge plays, and does not close the game
        #endif
    }
}

extension View {
    /// The game is drawn with fewer dots than the screen has, and enlarged: `Machine.sharp`. RealityView has no such setting of its own.
    @ViewBuilder func lighter() -> some View {
        #if os(macOS)
        self
        #else
        let k = Machine.sharp
        GeometryReader { space in
            frame(width: space.size.width * k, height: space.size.height * k).scaleEffect(1 / k).frame(width: space.size.width, height: space.size.height)
        }
        #endif
    }
}

// MARK: - moving pictures

#if os(macOS)
/// A view of layers, counted from the top as on a phone.
class LayerView: NSView {
    init() {
        super.init(frame: .zero)
        layer = CALayer() // its own, so that the Mac leaves it as it is
        wantsLayer = true
        layer?.isGeometryFlipped = true
        layer?.masksToBounds = true
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layout() { super.layout(); arrange() }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    var ground: CALayer { layer! }
    func arrange() {}
}
struct Layers: NSViewRepresentable {
    let make: () -> LayerView
    func makeNSView(context: Context) -> LayerView { make() }
    func updateNSView(_ view: LayerView, context: Context) {}
}
#else
class LayerView: UIView {
    init() { super.init(frame: .zero); clipsToBounds = true; isUserInteractionEnabled = false }
    required init?(coder: NSCoder) { fatalError() }
    override func layoutSubviews() { super.layoutSubviews(); arrange() }
    var ground: CALayer { layer }
    func arrange() {}
}
struct Layers: UIViewRepresentable {
    let make: () -> LayerView
    func makeUIView(context: Context) -> LayerView { make() }
    func updateUIView(_ view: LayerView, context: Context) {}
}
#endif
