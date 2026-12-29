import Foundation
import CoreGraphics
public final class CGImageSource {}
public let kCGImageSourceShouldAllowFloat: String = ""
public final class CFURL {}; public final class CFDictionary {}
extension URL { public static func bridge(_ u: URL) -> CFURL { CFURL() } }
public func CGImageSourceCreateWithURL(_ u: CFURL, _ o: CFDictionary?) -> CGImageSource? { nil }
public func CGImageSourceCreateImageAtIndex(_ s: CGImageSource, _ i: Int, _ o: CFDictionary?) -> CGImage? { nil }
