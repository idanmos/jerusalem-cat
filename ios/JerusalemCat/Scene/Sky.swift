import CoreGraphics
import Foundation
import RealityKit

/// The light of the sky on everything that does not look at the sun. Sky.floats is written by tools/sky.py from the same photograph as the sky that is seen:
/// red, green, blue and 1 as Float, 512 by 256. Plain numbers, so no picture format has to be understood.
enum Sky {
    private static let wide = 512, high = 256

    @MainActor
    static func light(evening: Bool = false) async -> (light: EnvironmentResource?, problems: [String]) {
        var problems: [String] = []
        do {
            var floats = try Files.data("Sky", "floats")
            guard floats.count == wide * high * 16 else { throw Files.Missing.file("Sky.floats") }
            if evening { // the same clouds without the sun: little light, and blue
                let dim: [Float] = [0.030, 0.043, 0.080, 1]
                floats.withUnsafeMutableBytes { let p = $0.bindMemory(to: Float.self); for i in p.indices { p[i] = i % 4 == 3 ? p[i] : min(p[i], 3) * dim[i % 4] } }
            }
            let name = evening ? "Evening" : "Sky"
            do { return (try await EnvironmentResource(equirectangular: picture(floats, bits: 32), withName: name), []) } catch { problems.append("Sky, floats: \(error)") }
            // the same sky in 8 bits: the clouds around the sun lose their strength, the rest stays
            let bytes = floats.withUnsafeBytes { Data($0.bindMemory(to: Float.self).map { UInt8(min(1, max(0, $0)) * 255) }) }
            return (try await EnvironmentResource(equirectangular: picture(bytes, bits: 8), withName: name + "8"), problems)
        } catch { return (nil, problems + ["Sky: \(error)"]) }
    }

    private static func picture(_ data: Data, bits: Int) throws -> CGImage {
        var info = CGImageAlphaInfo.premultipliedLast.rawValue
        if bits == 32 { info |= CGBitmapInfo.floatComponents.rawValue | CGBitmapInfo.byteOrder32Little.rawValue }
        guard let space = CGColorSpace(name: bits == 32 ? CGColorSpace.extendedLinearSRGB : CGColorSpace.linearSRGB), let provider = CGDataProvider(data: data as CFData),
              let image = CGImage(width: wide, height: high, bitsPerComponent: bits, bitsPerPixel: bits * 4, bytesPerRow: wide * bits / 2, space: space,
                                  bitmapInfo: CGBitmapInfo(rawValue: info), provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { throw Files.Missing.file("CGImage") }
        return image
    }
}
