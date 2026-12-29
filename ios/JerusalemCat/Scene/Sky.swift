import Foundation
import CoreGraphics
import ImageIO
import RealityKit

/// The light of the sky on everything that does not look at the sun. Sky.exr is written by tools/sky.py from the same photograph as the sky that is seen.
enum Sky {
    @MainActor
    static func light() async throws -> EnvironmentResource {
        let url = try Files.url("Sky", "exr")
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldAllowFloat: true] as CFDictionary) else { throw Files.Missing.file("Sky.exr") }
        return try await EnvironmentResource(equirectangular: image, withName: "Sky")
    }
}
