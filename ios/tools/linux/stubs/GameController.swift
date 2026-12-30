@_exported import Foundation
@_exported import CoreHaptics
public struct GCKeyCode: Hashable, RawRepresentable { public var rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }
  static func k(_ i: Int) -> GCKeyCode { .init(rawValue: i) }
  public static let leftArrow = k(1), rightArrow = k(2), upArrow = k(3), downArrow = k(4), keyC = k(16), keyA = k(5), keyD = k(6), keyW = k(7), keyS = k(8), spacebar = k(9), returnOrEnter = k(10), keypadEnter = k(11), keyE = k(12), keyM = k(13), escape = k(14), keyP = k(15) }
public class GCControllerElement {}
public final class GCControllerButtonInput: GCControllerElement { public var pressedChangedHandler: ((GCControllerButtonInput, Float, Bool) -> Void)?; public var isPressed: Bool { false } }
public final class GCControllerDirectionPad: GCControllerElement { public var valueChangedHandler: ((GCControllerDirectionPad, Float, Float) -> Void)?; public let up = GCControllerButtonInput(), down = GCControllerButtonInput(), left = GCControllerButtonInput(), right = GCControllerButtonInput() }
public final class GCExtendedGamepad { public let leftThumbstick = GCControllerDirectionPad(), rightThumbstick = GCControllerDirectionPad(), dpad = GCControllerDirectionPad(), buttonA = GCControllerButtonInput(), buttonB = GCControllerButtonInput(), buttonY = GCControllerButtonInput(), buttonX = GCControllerButtonInput(), buttonMenu = GCControllerButtonInput() }
public struct GCHapticsLocality { public static let `default` = GCHapticsLocality() }
public final class GCDeviceHaptics { public func createEngine(withLocality: GCHapticsLocality) -> CHHapticEngine? { nil } }
public final class GCController { public class func controllers() -> [GCController] { [] }; public var extendedGamepad: GCExtendedGamepad? { nil }; public var microGamepad: GCMicroGamepad? { nil }; public var haptics: GCDeviceHaptics? { nil } }
public final class GCKeyboardInput { public var keyChangedHandler: ((GCKeyboardInput, GCControllerButtonInput, GCKeyCode, Bool) -> Void)? }
public final class GCKeyboard { public class var coalesced: GCKeyboard? { nil }; public var keyboardInput: GCKeyboardInput? { nil } }
extension Notification.Name { public static let GCControllerDidConnect = Notification.Name("a"), GCControllerDidDisconnect = Notification.Name("b"), GCKeyboardDidConnect = Notification.Name("c"), GCKeyboardDidDisconnect = Notification.Name("d") }
public final class GCMicroGamepad { public let dpad = GCControllerDirectionPad(), buttonA = GCControllerButtonInput(), buttonX = GCControllerButtonInput(), buttonMenu = GCControllerButtonInput() }
