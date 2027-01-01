@_exported import Foundation
@_exported import UIKit
@_exported import Observation
@MainActor @preconcurrency public protocol View { associatedtype Body: View; @ViewBuilder var body: Body { get } }
extension Never: View { public typealias Body = Never; public var body: Never { return fatalError() } }
public struct Any_: View { public typealias Body = Never; public var body: Never { return fatalError() } }
@resultBuilder public struct ViewBuilder { public static func buildBlock<each V: View>(_ v: repeat each V) -> Any_ { Any_() }; public static func buildExpression<V: View>(_ v: V) -> Any_ { Any_() }; public static func buildOptional(_ v: Any_?) -> Any_ { Any_() }; public static func buildEither(first: Any_) -> Any_ { first }; public static func buildEither(second: Any_) -> Any_ { second } }
@MainActor @preconcurrency public protocol App { associatedtype Body: Scene; var body: Body { get }; init() }
extension App { public static func main() {} }
@MainActor @preconcurrency public protocol Scene {}
public struct WindowGroup: Scene { public init<V: View>(@ViewBuilder _ c: () -> V) {} }
@propertyWrapper public struct State<T> { public init(wrappedValue: T) { v = wrappedValue }; let v: T; public var wrappedValue: T { get { v } nonmutating set {} }; public var projectedValue: Binding<T> { fatalError() } }
@propertyWrapper public struct Binding<T> { public init(get: @escaping () -> T, set: @escaping (T) -> Void) { g = get }; let g: () -> T; public var wrappedValue: T { get { g() } nonmutating set {} } }
public struct EnvironmentValues { public var scenePhase: ScenePhase = .active; public var layoutDirection: LayoutDirection = .leftToRight; public var verticalSizeClass: UserInterfaceSizeClass? = nil; public var accessibilityReduceMotion = false; public subscript<K: EnvironmentKey>(_ k: K.Type) -> K.Value { get { K.defaultValue } set {} } }
public protocol EnvironmentKey { associatedtype Value; static var defaultValue: Value { get } }
public enum UserInterfaceSizeClass { case compact, regular }
public enum ScenePhase { case active, inactive, background }; public enum LayoutDirection { case leftToRight, rightToLeft }
@propertyWrapper public struct Environment<T> { public init(_ k: KeyPath<EnvironmentValues, T>) { self.k = k }; let k: KeyPath<EnvironmentValues, T>; public var wrappedValue: T { EnvironmentValues()[keyPath: k] } }
@MainActor @preconcurrency public protocol UIViewRepresentable: View where Body == Never { associatedtype UIViewType: UIView; func makeUIView(context: Context) -> UIViewType; func updateUIView(_ v: UIViewType, context: Context); typealias Context = UIViewRepresentableContext }
extension UIViewRepresentable { public typealias Body = Never; public var body: Never { return fatalError() } }
public struct UIViewRepresentableContext {}
public enum HorizontalAlignment { case leading, center, trailing }; public enum VerticalAlignment { case center, top, bottom }
public struct Alignment { public static let bottom = Alignment(), bottomLeading = Alignment(), topLeading = Alignment(), topTrailing = Alignment(), bottomTrailing = Alignment(), leading = Alignment(), trailing = Alignment(), center = Alignment(), top = Alignment() }
public struct ZStack: View { public init<V: View>(@ViewBuilder _ c: () -> V) {}; public typealias Body = Never; public var body: Never { return fatalError() } }
public struct HStack: View { public init<V: View>(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder _ c: () -> V) {}; public typealias Body = Never; public var body: Never { return fatalError() } }
public struct VStack: View { public init<V: View>(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder _ c: () -> V) {}; public typealias Body = Never; public var body: Never { return fatalError() } }
public struct Group: View { public init<V: View>(@ViewBuilder _ c: () -> V) {}; public typealias Body = Never; public var body: Never { return fatalError() } }
public struct Spacer: View { public init() {}; public typealias Body = Never; public var body: Never { return fatalError() } }
public struct ProgressView: View { public init(_ s: String) {}; public typealias Body = Never; public var body: Never { return fatalError() } }
public struct Button: View { public init(_ s: LocalizedStringKey, action: @escaping @MainActor () -> Void) {}; public init<V: View>(action: @escaping @MainActor () -> Void, @ViewBuilder label: () -> V) {}; public typealias Body = Never; public var body: Never { return fatalError() } }
public struct Label: View { public init(_ k: LocalizedStringKey, systemImage: String) {}; @_disfavoredOverload public init<S: StringProtocol>(_ s: S, systemImage: String) {}; public typealias Body = Never; public var body: Never { return fatalError() } }
public struct Image: View { public init(systemName: String) {}; public typealias Body = Never; public var body: Never { return fatalError() } }
public struct TitleAndIconLabelStyle {}; extension TitleAndIconLabelStyle { public static var titleAndIcon: TitleAndIconLabelStyle { .init() } }
public struct Slider: View { public init(value: Binding<Float>, in: ClosedRange<Float>) {}; public typealias Body = Never; public var body: Never { return fatalError() } }
public struct LocalizedStringKey: ExpressibleByStringInterpolation { public init(_ s: String) {}; public init(stringLiteral: String) {}; public init(stringInterpolation: StringInterpolation) {}; public struct StringInterpolation: StringInterpolationProtocol { public init(literalCapacity: Int, interpolationCount: Int) {}; public mutating func appendLiteral(_ s: String) {}; public mutating func appendInterpolation(_ s: String) {}; public mutating func appendInterpolation<F: FormatStyle>(_ v: F.FormatInput, format: F) where F.FormatOutput == String {} } }
public struct Text: View { public init(_ k: LocalizedStringKey) {}; public init(verbatim: String) {}; @_disfavoredOverload public init<S: StringProtocol>(_ s: S) {}; public func monospacedDigit() -> Text { self }; public func font(_ f: Font?) -> Text { self }; public typealias Body = Never; public var body: Never { return fatalError() } }
public struct Font { public enum TextStyle { case largeTitle, title, title2, title3, headline, subheadline, body, callout, footnote, caption, caption2 }; public static func system(_ s: TextStyle) -> Font { Font() };  public static let caption = Font(), footnote = Font(), headline = Font(), title = Font(), title2 = Font(), title3 = Font(), largeTitle = Font(), callout = Font(); public func bold() -> Font { self }; public static func system(size: CGFloat, weight: Weight? = nil) -> Font { Font() }; public struct Weight { public static let heavy = Weight(), semibold = Weight(), regular = Weight() } }
public protocol ShapeStyle {}; public struct Color: ShapeStyle, View { init() {}; public init(red: Double, green: Double, blue: Double) {}; public init(white: Double) {}; public static let white = Color(), black = Color(), red = Color(), orange = Color(), yellow = Color(), clear = Color(); public func opacity(_ d: Double) -> Color { self }; public typealias Body = Never; public var body: Never { return fatalError() } }
extension ShapeStyle where Self == Color { public static var white: Color { Color() }; public static var black: Color { Color() }; public static var red: Color { Color() }; public static var orange: Color { Color() }; public static var yellow: Color { Color() } }
public protocol Shape { func path(in rect: CGRect) -> Path }; extension Shape { public func path(in rect: CGRect) -> Path { Path { _ in } } }; public struct RoundedRectangle: Shape { public init(cornerRadius: CGFloat = 0) {} }; public struct Rectangle: Shape { public init() {} }; public struct Circle: Shape { public init() {} }; public struct Capsule: Shape { public init() {} }; extension Shape where Self == Capsule { public static var capsule: Capsule { Capsule() } }
extension Shape { @MainActor public func fill<S: ShapeStyle>(_ s: S) -> Any_ { Any_() }; @MainActor public func stroke<S: ShapeStyle>(_ s: S, style: StrokeStyle) -> Any_ { Any_() } }
extension InsettableShape { @MainActor public func strokeBorder<S: ShapeStyle>(_ s: S, lineWidth: CGFloat = 1) -> Any_ { Any_() } }
extension Shape where Self == Circle { public static var circle: Circle { Circle() } }
extension Shape where Self == Rectangle { public static var rect: Rectangle { Rectangle() } }
public enum CGLineCap { case butt, round, square }; public enum CGLineJoin { case miter, round, bevel }
public struct StrokeStyle { public init(lineWidth: CGFloat = 1, lineCap: CGLineCap = .butt, lineJoin: CGLineJoin = .miter, dash: [CGFloat] = []) {} }
public struct Path: Shape { public init(_ make: (inout Path) -> Void) {}; public mutating func addLines(_ p: [CGPoint]) {}; public mutating func move(to: CGPoint) {}; public mutating func addCurve(to: CGPoint, control1: CGPoint, control2: CGPoint) {}; public mutating func closeSubpath() {} }
extension Shape where Self == RoundedRectangle { public static func rect(cornerRadius: CGFloat) -> RoundedRectangle { RoundedRectangle() } }
public struct Edge { public static let top = Edge(), bottom = Edge(); public struct Set { public static let leading = Set(), trailing = Set(), horizontal = Set(), vertical = Set(), all = Set(), top = Set(), bottom = Set() } }
public enum Visibility { case hidden, visible }
public struct BorderedButtonStyle {}
public struct EdgeInsets { public var top: CGFloat = 0, leading: CGFloat = 0, bottom: CGFloat = 0, trailing: CGFloat = 0 }
public struct GeometryProxy { public var size: CGSize { .zero }; public var safeAreaInsets: EdgeInsets { EdgeInsets() } }
public struct GeometryReader<C: View>: View { public init(@ViewBuilder content: @escaping (GeometryProxy) -> C) {}; public typealias Body = Never; public var body: Never { return fatalError() } }
public struct ForEach<C: View>: View { public init<D: RandomAccessCollection, I: Hashable>(_ d: D, id: KeyPath<D.Element, I>, @ViewBuilder content: @escaping (D.Element) -> C) {}; public init(_ r: Range<Int>, @ViewBuilder content: @escaping (Int) -> C) {}; public init<D: RandomAccessCollection>(_ d: D, @ViewBuilder content: @escaping (D.Element) -> C) where D.Element: Identifiable {}; public typealias Body = Never; public var body: Never { return fatalError() } }
@MainActor @preconcurrency public protocol ButtonStyle { associatedtype Body: View; @ViewBuilder func makeBody(configuration: Configuration) -> Body; typealias Configuration = ButtonStyleConfiguration }
public struct ButtonStyleConfiguration { public struct Label: View { public typealias Body = Never; public var body: Never { return fatalError() } }; public let label: Label, isPressed: Bool }
extension View { public func buttonStyle<S: ButtonStyle>(_ s: S) -> Any_ { Any_() }; public func bold() -> Any_ { Any_() }; public func clipShape<S: Shape>(_ s: S) -> Any_ { Any_() }; public func overlay<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> Any_ { Any_() }; public func frame(width: CGFloat? = nil, height: CGFloat? = nil) -> Any_ { Any_() } }
extension View { public func labelStyle(_ s: TitleAndIconLabelStyle) -> Any_ { Any_() }; public func monospacedDigit() -> Any_ { Any_() }; public func allowsHitTesting(_ b: Bool) -> Any_ { Any_() }; public func frame(maxWidth: CGFloat, alignment: Alignment) -> Any_ { Any_() }; public func lineLimit(_ n: Int?) -> Any_ { Any_() }; public func ignoresSafeArea() -> Any_ { Any_() }; public func tint(_ c: Color?) -> Any_ { Any_() }; public func foregroundStyle<S: ShapeStyle>(_ s: S) -> Any_ { Any_() }; public func font(_ f: Font?) -> Any_ { Any_() }; public func padding(_ v: CGFloat) -> Any_ { Any_() }; public func padding(_ e: Edge.Set = .all, _ v: CGFloat? = nil) -> Any_ { Any_() }; public func background<S: ShapeStyle>(_ s: S) -> Any_ { Any_() }; public func background<S: ShapeStyle, T: Shape>(_ s: S, in: T) -> Any_ { Any_() }
  public func textSelection(_ s: TextSelection_) -> Any_ { Any_() }; public func persistentSystemOverlays(_ v: Visibility) -> Any_ { Any_() }; public func onChange<T: Equatable>(of: T, _ f: @escaping (T, T) -> Void) -> Any_ { Any_() }; public func onAppear(perform: (() -> Void)? = nil) -> Any_ { Any_() }; public func onDisappear(perform: (() -> Void)? = nil) -> Any_ { Any_() }
  public func onTapGesture(count: Int = 1, perform: @escaping () -> Void) -> Any_ { Any_() }; public func onLongPressGesture(perform: @escaping () -> Void) -> Any_ { Any_() }; public func buttonStyle(_ s: BorderedStyle_) -> Any_ { Any_() }; public func opacity(_ d: Double) -> Any_ { Any_() }; public func shadow(radius: CGFloat) -> Any_ { Any_() }; public func environment<T>(_ k: WritableKeyPath<EnvironmentValues, T>, _ v: T) -> Any_ { Any_() }
  public func frame(maxWidth: CGFloat) -> Any_ { Any_() }; public func frame(width: CGFloat, alignment: Alignment) -> Any_ { Any_() } }
public enum TextSelection_ { case enabled }; public enum BorderedStyle_ { case bordered, plain }
public struct UnitPoint { public static let center = UnitPoint(), bottom = UnitPoint(), top = UnitPoint() }
public struct Animation { public static func spring(duration: TimeInterval = 0.5, bounce: Double = 0) -> Animation { Animation() } }
@MainActor @preconcurrency public protocol Gesture { associatedtype Value }
public struct ChangedGesture<V>: Gesture { public typealias Value = V; public func onEnded(_ f: @escaping (V) -> Void) -> ChangedGesture<V> { self } }
public struct DragGesture: Gesture { public struct Value { public var translation: CGSize, location, startLocation: CGPoint }; public init(minimumDistance: CGFloat = 10) {}; public func onChanged(_ f: @escaping (Value) -> Void) -> ChangedGesture<Value> { .init() } }
public struct MagnifyGesture: Gesture { public struct Value { public var magnification: CGFloat, startLocation: CGPoint }; public init(minimumScaleDelta: CGFloat = 0.01) {}; public func onChanged(_ f: @escaping (Value) -> Void) -> ChangedGesture<Value> { .init() } }
extension View { public func contentShape<S: Shape>(_ s: S) -> Any_ { Any_() }; public func simultaneousGesture<G: Gesture>(_ g: G) -> Any_ { Any_() }; public func position(x: CGFloat = 0, y: CGFloat = 0) -> Any_ { Any_() }; public func zIndex(_ v: Double) -> Any_ { Any_() }; public func scaleEffect(_ s: CGFloat, anchor: UnitPoint = .center) -> Any_ { Any_() }
  public func shadow(color: Color, radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> Any_ { Any_() }; public func animation<V: Equatable>(_ a: Animation?, value: V) -> Any_ { Any_() }; public func disabled(_ b: Bool) -> Any_ { Any_() }; public func accessibilityLabel(_ s: LocalizedStringKey) -> Any_ { Any_() } }
public struct LinearGradient: ShapeStyle, View { public init(colors: [Color], startPoint: UnitPoint, endPoint: UnitPoint) {}; public typealias Body = Never; public var body: Never { return fatalError() } }
extension View { public func frame(height: CGFloat) -> Any_ { Any_() }; public func frame(maxHeight: CGFloat, alignment: Alignment) -> Any_ { Any_() } }
public struct EmptyView: View { public init() {}; public typealias Body = Never; public var body: Never { return fatalError() } }
public struct AnyTransition { public static let opacity = AnyTransition() }
extension Animation { public static func easeOut(duration: Double) -> Animation { Animation() }; public static func easeInOut(duration: Double) -> Animation { Animation() } }
@MainActor public func withAnimation<R>(_ a: Animation? = nil, _ f: () throws -> R) rethrows -> R { try f() }
extension View { public func transition(_ t: AnyTransition) -> Any_ { Any_() } }
extension View { public func defersSystemGestures(on: Edge.Set) -> Any_ { Any_() }; public func statusBarHidden(_ b: Bool = true) -> Any_ { Any_() } } // no Mac

public struct Angle { public static func degrees(_ d: Double) -> Angle { Angle() } }
extension View {
  public func phaseAnimator<P: Equatable, C: View>(_ p: some Sequence<P>, @ViewBuilder content: @escaping (Any_, P) -> C, animation: @escaping (P) -> Animation? = { _ in nil }) -> Any_ { Any_() }
  public func rotationEffect(_ a: Angle) -> Any_ { Any_() }
  public func multilineTextAlignment(_ a: TextAlignment) -> Any_ { Any_() }
  public func offset(x: CGFloat = 0, y: CGFloat = 0) -> Any_ { Any_() }
}
public enum TextAlignment { case leading, center, trailing }
public enum DynamicTypeSize: Int, Comparable { case xSmall, small, medium, large, xLarge, xxLarge, xxxLarge, accessibility1, accessibility2; public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue } }
extension View {
  public func dynamicTypeSize(_ r: ClosedRange<DynamicTypeSize>) -> Any_ { Any_() }
  @available(iOS 26, macOS 26, *) public func containerCornerOffset(_ e: Edge.Set, sizeToFit: Bool = false) -> Any_ { Any_() }
}
// a Mac's window
public struct Window: Scene { public init<V: View>(_ t: LocalizedStringKey, id: String, @ViewBuilder content: () -> V) {} }
extension Scene { public func defaultSize(width: CGFloat, height: CGFloat) -> some Scene { self }; public func windowStyle(_ s: WindowStyle_) -> some Scene { self } }
public struct WindowStyle_ { public static let hiddenTitleBar = WindowStyle_() }
extension View { public func frame(minWidth: CGFloat? = nil, minHeight: CGFloat? = nil) -> Any_ { Any_() } }
extension View { public func gesture<G: Gesture>(_ g: G) -> Any_ { Any_() } }
extension View { public func onReceive(_ p: NotificationCenter.Publisher_, perform: @escaping (Notification) -> Void) -> Any_ { Any_() } }
extension NotificationCenter { public struct Publisher_ {}; public func publisher(for: Notification.Name) -> Publisher_ { Publisher_() } }
extension View { public func onChange<T: Equatable>(of: T, initial: Bool, _ f: @escaping (T, T) -> Void) -> Any_ { Any_() } }

public struct FillStyle { public init(eoFill: Bool = false) {} }
extension Shape { @MainActor public func fill<S: ShapeStyle>(_ s: S, style: FillStyle) -> Any_ { Any_() } }
public struct Material_: ShapeStyle {}; extension ShapeStyle where Self == Material_ { public static var ultraThinMaterial: Material_ { Material_() } }
public enum ColorScheme { case light, dark }; extension EnvironmentValues { public var colorScheme: ColorScheme { get { .light } set {} } }
@available(iOS 26, macOS 26, tvOS 26, *) public struct Glass { public static var regular: Glass { Glass() }; public func tint(_ c: Color?) -> Glass { self } }
extension View { @available(iOS 26, macOS 26, tvOS 26, *) public func glassEffect<S: Shape>(_ g: Glass = .regular, in: S) -> Any_ { Any_() } }
extension AnyTransition { public static func scale(scale: CGFloat) -> AnyTransition { AnyTransition() }; public func combined(with: AnyTransition) -> AnyTransition { self } }
extension View { public func accessibilityValue(_ k: LocalizedStringKey) -> Any_ { Any_() } }
extension View { public func id<T: Hashable>(_ i: T) -> Any_ { Any_() } }
@MainActor public final class UIHostingController<V: View>: UIViewController { public init(rootView: V) { super.init() }; public var safeAreaRegions = SafeAreaRegions() } // no Mac
public struct SafeAreaRegions: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue } }
public struct ContentTransition { public static func numericText(countsDown: Bool = false) -> ContentTransition { ContentTransition() } }
extension AnyTransition { public static let identity = AnyTransition() }
extension View {
  public func contentTransition(_ t: ContentTransition) -> Any_ { Any_() }
  public func fontDesign(_ design: Font.Design?) -> Any_ { Any_() }
  public func task(priority: TaskPriority = .userInitiated, _ action: @escaping @MainActor @Sendable () async -> Void) -> Any_ { Any_() }
}
extension Font { public enum Design { case `default`, serif, rounded, monospaced } }
public protocol InsettableShape: Shape { associatedtype InsetShape: InsettableShape; func inset(by amount: CGFloat) -> InsetShape }
extension RoundedRectangle: InsettableShape { public func inset(by amount: CGFloat) -> RoundedRectangle { self } }
extension Circle: InsettableShape { public func inset(by amount: CGFloat) -> Circle { self } }
extension Capsule: InsettableShape { public func inset(by amount: CGFloat) -> Capsule { self } }
extension Path { public mutating func addLine(to: CGPoint) {}; public mutating func addQuadCurve(to: CGPoint, control: CGPoint) {} }
public struct RadialGradient: ShapeStyle { public init(colors: [Color], center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat) {} }
extension AnyTransition { public static func offset(x: CGFloat = 0, y: CGFloat = 0) -> AnyTransition { AnyTransition() }; public static func scale(scale: CGFloat, anchor: UnitPoint) -> AnyTransition { AnyTransition() } }
extension Font { public func weight(_ w: Weight) -> Font { self } }
extension View {
  public func brightness(_ amount: Double) -> Any_ { Any_() }
  public func accessibilityHidden(_ hidden: Bool) -> Any_ { Any_() }
  public func background<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> Any_ { Any_() }
}

// the ceramic: ready pictures laid in a canvas
extension Image { public init(_ name: String) {}; public func resizable() -> Image { self }; public func scaledToFit() -> Image { self } }
public struct GraphicsContext {
  public var opacity: Double = 1
  public struct ResolvedImage {}
  public struct Shading { public static func color(_ c: Color) -> Shading { Shading() } }
  public func resolve(_ image: Image) -> ResolvedImage { ResolvedImage() }
  public func draw(_ image: ResolvedImage, in rect: CGRect) {}
  public mutating func clip(to path: Path) {}
  public func stroke(_ path: Path, with shading: Shading, lineWidth: CGFloat = 1) {}
}
public struct Canvas: View {
  public init(_ draw: @escaping (inout GraphicsContext, CGSize) -> Void) {}
  public typealias Body = Never; public var body: Never { return fatalError() }
}
extension Path { public init(_ rect: CGRect) {} }
public struct AccessibilityChildBehavior { public static let ignore = AccessibilityChildBehavior(), contain = AccessibilityChildBehavior(), combine = AccessibilityChildBehavior() }
extension View { public func accessibilityElement(children: AccessibilityChildBehavior = .ignore) -> some View { self } }
extension View { public func accessibilityValue(_ t: Text) -> Any_ { Any_() }; @_disfavoredOverload public func accessibilityValue<S: StringProtocol>(_ t: S) -> Any_ { Any_() } }
extension View { public func accessibilityLabel(_ t: Text) -> Any_ { Any_() }; @_disfavoredOverload public func accessibilityLabel<S: StringProtocol>(_ t: S) -> Any_ { Any_() } }
extension AnyTransition { public static func move(edge: Edge) -> AnyTransition { AnyTransition() } }
extension Text { public func fontWeight(_ w: Font.Weight?) -> Text { self } }
extension View { public func frame(maxWidth: CGFloat?, minHeight: CGFloat? = nil) -> Any_ { Any_() } }
