import Foundation
import RealityKit

/// The strength of the light. Hold a finger on the numbers at the top of the screen to change it while playing.
struct Look: Equatable {
    var sun: Float = 1         // 1 is the strength in the web game
    var walls: Float = 1       // light that comes back from the walls around, worked out ahead
    var sky: Float = 1         // light from the sky
    var haze: Float = 1
    var night = false          // an evening: a thin moon in place of the sun, and lamps, whose light was worked out ahead like that of the walls

    // A white surface that faces a light of 2145.7 lux comes out as white on the screen
    var lux: Float { 1.655 * 2145.7 * sun * (night ? 0.075 : 1) }
    var forShaders: SIMD4<Float> { [night ? walls * 3.4 : walls, sky, haze, 0] }

    static let toSun = V3(-0.573, 0.454, 0.683)
}
