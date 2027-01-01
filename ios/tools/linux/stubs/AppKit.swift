@_exported import Foundation
@_exported import QuartzCore
@_exported import CoreGraphics
public typealias NSPoint = CGPoint
@MainActor open class NSView { public init(frame: CGRect) {}; public required init?(coder: NSCoder) {}; public var layer: CALayer?, wantsLayer = false; public var bounds = CGRect.zero; open func layout() {}; open func hitTest(_ p: NSPoint) -> NSView? { nil } }
@MainActor public final class NSScreen { public static var main: NSScreen?; public var maximumFramesPerSecond = 60 }
public final class NSColor: @unchecked Sendable { public init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {}; public static let white = NSColor(red: 1, green: 1, blue: 1, alpha: 1), lightGray = white }
public final class NSPasteboard { public struct PasteboardType { public static let string = PasteboardType() }; public static let general = NSPasteboard(); @discardableResult public func clearContents() -> Int { 0 }; @discardableResult public func setString(_ s: String, forType: PasteboardType) -> Bool { true } }
public final class NSCursor { public class func setHiddenUntilMouseMoves(_ b: Bool) {} }
public final class NSEvent {
  public enum EventType { case keyDown, keyUp, flagsChanged, scrollWheel }
  public struct EventTypeMask: OptionSet, Sendable { public let rawValue: UInt64; public init(rawValue: UInt64) { self.rawValue = rawValue }; public static let keyDown = EventTypeMask(rawValue: 1), keyUp = EventTypeMask(rawValue: 2), flagsChanged = EventTypeMask(rawValue: 4), scrollWheel = EventTypeMask(rawValue: 8) }
  public struct ModifierFlags: OptionSet, Sendable { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let command = ModifierFlags(rawValue: 1), control = ModifierFlags(rawValue: 2) }
  public var type = EventType.keyDown, modifierFlags = ModifierFlags(), keyCode: UInt16 = 0, scrollingDeltaY: CGFloat = 0, hasPreciseScrollingDeltas = false
  public class func addLocalMonitorForEvents(matching: EventTypeMask, handler: @escaping (NSEvent) -> NSEvent?) -> Any? { nil }
}
extension String { public struct LocalizationValue: ExpressibleByStringInterpolation { public init(stringLiteral: String) {}; public init(_ value: String) {} }; public init(localized: LocalizationValue) { self = "" } }
extension ProcessInfo { public struct ActivityOptions: OptionSet, Sendable { public let rawValue: UInt64; public init(rawValue: UInt64) { self.rawValue = rawValue }; public static let userInitiated = ActivityOptions(rawValue: 1), idleDisplaySleepDisabled = ActivityOptions(rawValue: 2) }; public func beginActivity(options: ActivityOptions, reason: String) -> any NSObjectProtocol { NSObject() }; public func endActivity(_ a: any NSObjectProtocol) {} }
extension ProcessInfo { public enum ThermalState: Int { case nominal, fair, serious, critical }; public var thermalState: ThermalState { .nominal } }
public final class NSApplication { public static let didResignActiveNotification = Notification.Name("r") }
