import Foundation
public typealias CHHapticTimeImmediate_ = TimeInterval
public let CHHapticTimeImmediate: TimeInterval = 0
public final class CHHapticEventParameter { public enum ID { case hapticIntensity, hapticSharpness }; public init(parameterID: ID, value: Float) {} }
public final class CHHapticDynamicParameter {}
public final class CHHapticEvent { public enum EventType { case hapticTransient, hapticContinuous }; public init(eventType: EventType, parameters: [CHHapticEventParameter], relativeTime: TimeInterval) {} }
public final class CHHapticPattern { public init(events: [CHHapticEvent], parameters: [CHHapticDynamicParameter]) throws {} }
public protocol CHHapticPatternPlayer { func start(atTime: TimeInterval) throws; func stop(atTime: TimeInterval) throws }
public protocol CHHapticAdvancedPatternPlayer: CHHapticPatternPlayer { var loopEnabled: Bool { get nonmutating set } }
public struct CHHapticDeviceCapability { public var supportsHaptics = false }
public final class CHHapticEngine { public var playsHapticsOnly = false; public init() throws {}; public static func capabilitiesForHardware() -> CHHapticDeviceCapability { .init() }; public var isAutoShutdownEnabled = false; public var resetHandler: () -> Void = {}; public func start() async throws {}; public func start() throws {}; public func makePlayer(with: CHHapticPattern) throws -> any CHHapticPatternPlayer { fatalError() }; public func makeAdvancedPlayer(with: CHHapticPattern) throws -> any CHHapticAdvancedPatternPlayer { fatalError() } }
