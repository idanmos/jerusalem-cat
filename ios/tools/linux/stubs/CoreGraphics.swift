@_exported import Foundation
public final class CFData { public init() {} }
extension Data { public var bridged: CFData { CFData() } }
public final class CGDataProvider { public init?(data: CFData) {} }
public final class CGColorSpace { public init?(name: String) {}; public static let extendedLinearSRGB = "", linearSRGB = "" }
public enum CGImageAlphaInfo: UInt32 { case premultipliedLast = 1 }
public enum CGColorRenderingIntent { case defaultIntent }
public struct CGBitmapInfo: OptionSet { public let rawValue: UInt32; public init(rawValue: UInt32) { self.rawValue = rawValue }; public static let floatComponents = CGBitmapInfo(rawValue: 256), byteOrder32Little = CGBitmapInfo(rawValue: 8192) }
public final class CGImage: @unchecked Sendable { public let width = 1, height = 1; public init?(width: Int, height: Int, bitsPerComponent: Int, bitsPerPixel: Int, bytesPerRow: Int, space: CGColorSpace, bitmapInfo: CGBitmapInfo, provider: CGDataProvider, decode: UnsafePointer<CGFloat>?, shouldInterpolate: Bool, intent: CGColorRenderingIntent) {} }
