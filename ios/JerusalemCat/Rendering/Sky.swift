import CoreGraphics
import Foundation
import RealityKit
import simd

/// The light of the sky on everything that does not look at the sun. Sky.floats is written by tools/sky.py from the same photograph as the sky that is seen:
/// red, green, blue and 1 as Float, 512 by 256. Plain numbers, so no picture format has to be understood.
enum Sky {
    private static let wide = 512, high = 256

    @MainActor
    static func light(evening: Bool = false) async -> (light: EnvironmentResource?, problems: [String]) {
        var problems: [String] = []
        do {
            let raw = try Files.data("Sky", "floats")
            guard raw.count == wide * high * 16 else { throw Files.Missing.file("Sky.floats") }
            // the same clouds without the sun: little light, and blue. Dimmed once, off the
            // main actor, into a fresh buffer - the mapped file is never mutated in place.
            let floats = evening ? await Task.detached(priority: .utility) { Sky.dimmed(raw) }.value : raw
            let name = evening ? "Evening" : "Sky"
            do { return (try await EnvironmentResource(equirectangular: picture(floats, bits: 32), withName: name), []) } catch { problems.append("Sky, floats: \(error)") }
            // the same sky in 8 bits: the clouds around the sun lose their strength, the rest stays
            let bytes = floats.withUnsafeBytes { Data($0.bindMemory(to: Float.self).map { UInt8(min(1, max(0, $0)) * 255) }) }
            return (try await EnvironmentResource(equirectangular: picture(bytes, bits: 8), withName: name + "8"), problems)
        } catch { return (nil, problems + ["Sky: \(error)"]) }
    }

    /// The sky's light at the roaming's hour: the same photograph turned so its bright side stands where the sun stands, blue and dim at
    /// night, and with the sun's own colour only in the clouds around it. One is made for a quarter of an hour of the game, as bright as
    /// the brightest minute in it (`strength`), so that the shaders can bring it down to the minute and nothing jumps when the next one comes.
    @MainActor
    static func light(for look: Look) async -> (light: EnvironmentResource?, strength: Float, problems: [String]) {
        do {
            let floats = try Files.data("Sky", "floats")
            guard floats.count == wide * high * 16 else { throw Files.Missing.file("Sky.floats") }
            var ahead = look; ahead.hour += 0.25
            let sky = look.skyLight.y > ahead.skyLight.y ? look.skyLight : ahead.skyLight, sun = look.lightColour
            let shift = Int(((look.sunBearing - 220) / 360 * Float(wide)).rounded())
            let turned = await Task.detached(priority: .utility) { Sky.turn(floats, sky: sky, sun: sky * V3(1, pow(sun.y, 2.2), pow(sun.z, 2.2)), shift: shift) }.value
            let name = "Hour\(Int(look.hour * 4))-\(look.dayOfYear)"
            return (try await EnvironmentResource(equirectangular: picture(turned, bits: 32), withName: name), sky.y, [])
        } catch { return (nil, 1, ["Sky, hour: \(error)"]) }
    }

    /// All pixel work is off the main actor; only RealityKit resource creation is on it.
    nonisolated private static func turn(_ floats: Data, sky: V3, sun: V3, shift: Int) -> Data {
        var turned = Data(count: floats.count)
        floats.withUnsafeBytes { from in turned.withUnsafeMutableBytes { to in
            let f = from.bindMemory(to: Float.self), o = to.bindMemory(to: Float.self)
            for y in 0..<high { for x in 0..<wide {
                let source = ((x - shift) % wide + wide) % wide
                let i = (y * wide + source) * 4, j = (y * wide + x) * 4, c = simd_min(V3(f[i], f[i + 1], f[i + 2]), V3(repeating: 3))
                let near = min(1, max(0, (c.x - 0.9) / 0.9)), lit = c * (sky + (sun - sky) * near) // only what the sun shines through is as bright in red
                (o[j], o[j + 1], o[j + 2], o[j + 3]) = (lit.x, lit.y, lit.z, 1)
            } }
        } }
        return turned
    }

    /// 512x256 RGBA floats, dimmed and blued, alpha kept. Bounded work: 524,288 numbers.
    nonisolated private static func dimmed(_ raw: Data) -> Data {
        let dim: [Float] = [0.030, 0.043, 0.080, 1]
        var out = Data(count: raw.count)
        raw.withUnsafeBytes { from in out.withUnsafeMutableBytes { to in
            let f = from.bindMemory(to: Float.self), o = to.bindMemory(to: Float.self)
            for i in o.indices { o[i] = i % 4 == 3 ? f[i] : min(f[i], 3) * dim[i % 4] }
        } }
        return out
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
