@_exported import Foundation
public struct CAFrameRateRange { public init(minimum: Float, maximum: Float, preferred: Float?) {} }
public struct Selector { public init(_ s: String) {} }
public final class CADisplayLink { public init(target: Any, selector: Selector) {}; public var preferredFrameRateRange = CAFrameRateRange(minimum: 0, maximum: 0, preferred: 0); public func add(to: RunLoop, forMode: RunLoop.Mode) {}; public func invalidate() {} }
public typealias task_vm_info_data_t = (UInt64, UInt64)
