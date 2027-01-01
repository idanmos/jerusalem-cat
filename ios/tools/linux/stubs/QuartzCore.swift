@_exported import Foundation
public struct CAFrameRateRange { public init(minimum: Float, maximum: Float, preferred: Float?) {} }
public struct Selector { public init(_ s: String) {} }
public final class CADisplayLink { public init(target: Any, selector: Selector) {}; public var preferredFrameRateRange = CAFrameRateRange(minimum: 0, maximum: 0, preferred: 0); public func add(to: RunLoop, forMode: RunLoop.Mode) {}; public func invalidate() {} }
public typealias task_vm_info_data_t = (UInt64, UInt64)
public struct CGAffineTransform { public static let identity = CGAffineTransform(translationX: 0, y: 0); public init(scaleX: CGFloat, y: CGFloat) {}; public init(translationX: CGFloat, y: CGFloat) {}; public func scaledBy(x: CGFloat, y: CGFloat) -> CGAffineTransform { self } }
public final class CALayer { public init() {}; public var shadowOffset = CGSize.zero, shadowOpacity: Float = 0, shadowRadius: CGFloat = 0, shadowColor: Any?; public var borderWidth: CGFloat = 0, borderColor: Any?; public var cornerRadius: CGFloat = 0, isGeometryFlipped = false, masksToBounds = false; public var contents: Any?; public var sublayers: [CALayer]?; public var frame = CGRect.zero; public func addSublayer(_ l: CALayer) {}; public func setAffineTransform(_ t: CGAffineTransform) {}; public func add(_ a: CABasicAnimation, forKey: String?) {} }
public final class CATransaction { public class func begin() {}; public class func commit() {}; public class func setDisableActions(_ b: Bool) {} }
public struct CAMediaTimingFunctionName { public static let easeInEaseOut = CAMediaTimingFunctionName() }
public final class CAMediaTimingFunction { public init(name: CAMediaTimingFunctionName) {} }
public final class CABasicAnimation { public init(keyPath: String?) {}; public var fromValue: Any?, toValue: Any?; public var duration = 0.0, repeatCount: Float = 0; public var autoreverses = false, isRemovedOnCompletion = true; public var timingFunction: CAMediaTimingFunction? }
