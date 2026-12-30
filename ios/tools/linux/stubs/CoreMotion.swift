@_exported import Foundation
public struct CMAcceleration { public var x = 0.0, y = 0.0, z = 0.0 }
public struct CMRotationRate { public var x = 0.0, y = 0.0, z = 0.0 }
public final class CMDeviceMotion { public var gravity = CMAcceleration(); public var rotationRate = CMRotationRate(); public var timestamp: TimeInterval = 0 }
public final class CMMotionManager { public init() {}; public var isDeviceMotionActive = false; public var isDeviceMotionAvailable = true; public var deviceMotionUpdateInterval: TimeInterval = 0; public var deviceMotion: CMDeviceMotion?; public func startDeviceMotionUpdates() {}; public func stopDeviceMotionUpdates() {} }
