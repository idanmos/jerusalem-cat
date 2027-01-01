@_exported import Foundation
@_exported import QuartzCore
@_exported import CoreGraphics
@MainActor open class UIResponder { public init() {}
  open func touchesBegan(_ t: Set<UITouch>, with e: UIEvent?) {}; open func touchesMoved(_ t: Set<UITouch>, with e: UIEvent?) {}; open func touchesEnded(_ t: Set<UITouch>, with e: UIEvent?) {}; open func touchesCancelled(_ t: Set<UITouch>, with e: UIEvent?) {} }
public final class UIEvent {}
@MainActor public final class UIWindow { public init(windowScene: UIWindowScene) {}; public var rootViewController: UIViewController?; public func makeKeyAndVisible() {} }
@MainActor open class UIViewController: UIResponder { public override init() { super.init() }; public var view: UIView! = UIView(frame: .zero); public func addChild(_ c: UIViewController) {}; public func didMove(toParent: UIViewController?) {} }
@MainActor public protocol UIApplicationDelegate {}
extension UIApplicationDelegate { public static func main() {} }
@MainActor public protocol UIWindowSceneDelegate {}
@MainActor public final class UISceneSession { public struct Role {}; public var role = Role() }
@MainActor public final class UISceneConfiguration { public init(name: String?, sessionRole: UISceneSession.Role) {}; public var delegateClass: AnyClass? }
public struct UIEdgeInsets { public var top: CGFloat = 0, left: CGFloat = 0, bottom: CGFloat = 0, right: CGFloat = 0 }
@MainActor open class UIView: UIResponder { public init(frame: CGRect) { super.init() }; public required init?(coder: NSCoder) { super.init() }
  public var isMultipleTouchEnabled = false, isUserInteractionEnabled = true, isHidden = false, isAccessibilityElement = false; public var accessibilityLabel: String?; public var clipsToBounds = false; public var window: UIWindow?; open func didMoveToWindow() {}; public var center = CGPoint.zero, bounds = CGRect.zero, frame = CGRect.zero; public var alpha: CGFloat = 1; public var backgroundColor: UIColor?; public let layer = CALayer(); public var safeAreaInsets = UIEdgeInsets(); public var tintColor: UIColor?
  public struct AutoresizingMask: OptionSet, Sendable { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let flexibleWidth = AutoresizingMask(rawValue: 1), flexibleHeight = AutoresizingMask(rawValue: 2) }; public var autoresizingMask = AutoresizingMask(); public func addSubview(_ v: UIView) {}; open func layoutSubviews() {}; public class func animate(withDuration: TimeInterval, animations: @escaping () -> Void) {}; public var transform = CGAffineTransform.identity; public struct AnimationOptions: OptionSet, Sendable { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let allowUserInteraction = AnimationOptions(rawValue: 2), beginFromCurrentState = AnimationOptions(rawValue: 4) }; public class func animate(withDuration: TimeInterval, delay: TimeInterval, usingSpringWithDamping: CGFloat, initialSpringVelocity: CGFloat, options: AnimationOptions = [], animations: @escaping () -> Void, completion: ((Bool) -> Void)? = nil) {} }
@MainActor public final class UITouch: @preconcurrency Hashable { public nonisolated static func == (a: UITouch, b: UITouch) -> Bool { a === b }; public nonisolated func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }; public func location(in v: UIView?) -> CGPoint { .zero }; public func previousLocation(in v: UIView?) -> CGPoint { .zero } }
@MainActor public final class UIImageView: UIView { public init(image: UIImage?) { super.init(frame: .zero) }; public required init?(coder: NSCoder) { nil } }
public class UIImage { public init?(systemName: String, withConfiguration: Configuration?) {}; public init?(contentsOfFile: String) {}; public var cgImage: CGImage?; public class Configuration {}; public final class SymbolConfiguration: Configuration { public enum Weight { case bold }; public init(pointSize: CGFloat, weight: Weight) {} } }
public final class UIColor: @unchecked Sendable { public init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {}; public static let black = UIColor(red: 0, green: 0, blue: 0, alpha: 1); public static let lightGray = UIColor(red: 0, green: 0, blue: 0, alpha: 1); public static let clear = UIColor(red: 0, green: 0, blue: 0, alpha: 0); public static let white = UIColor(red: 1, green: 1, blue: 1, alpha: 1); public func withAlphaComponent(_ a: CGFloat) -> UIColor { self } }
@MainActor public final class UIImpactFeedbackGenerator { public enum FeedbackStyle { case soft }; public init(style: FeedbackStyle) {}; public func prepare() {}; public func impactOccurred(intensity: CGFloat) {} }
@MainActor public final class UIScreen { public static let main = UIScreen(); public var maximumFramesPerSecond = 60; public var scale: CGFloat = 1 }
@MainActor public final class UIDevice { public static let current = UIDevice(); public var model = "", systemVersion = "", userInterfaceIdiom = UIUserInterfaceIdiom.phone }
@MainActor public final class UIPasteboard { public static let general = UIPasteboard(); public var string: String? }
@MainActor public final class UIApplication { public static let shared = UIApplication(); public var isIdleTimerDisabled = false; public var connectedScenes: Set<UIScene> = [] }
@MainActor public class UIScene: @preconcurrency Hashable { public final class ConnectionOptions {}; public nonisolated static let willDeactivateNotification = Notification.Name("w"); public nonisolated static func == (a: UIScene, b: UIScene) -> Bool { a === b }; public nonisolated func hash(into h: inout Hasher) {} }
@MainActor public final class UIWindowScene: UIScene { public var interfaceOrientation = UIInterfaceOrientation.portrait }
public enum UIInterfaceOrientation: Int { case unknown, portrait, portraitUpsideDown, landscapeLeft, landscapeRight }
extension ProcessInfo { public enum ThermalState: Int { case nominal, fair, serious, critical }; public var thermalState: ThermalState { .nominal } }
extension String { public struct LocalizationValue: ExpressibleByStringInterpolation { public init(stringLiteral: String) {}; public init(_ value: String) {} }; public init(localized: LocalizationValue) { self = "" } }
public enum UIUserInterfaceIdiom { case phone, pad }
extension UIColor { public var cgColor: Any { 0 } } // no Mac
