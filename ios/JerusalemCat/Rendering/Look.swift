import Foundation
import RealityKit

/// The strength of the light. Hold a finger on the numbers at the top of the screen to change it while playing.
///
/// On a course the light is the one winter afternoon the place was baked with (`toSun`, a sun 27 degrees up in the
/// south-west), and in the evening course a thin moon and the lamps. In the free roaming the light is alive: `hour`
/// is the time of day in solar time (12 is the sun at its highest), a whole day lasts 24 minutes, and the sun stands
/// where it really stands over Jerusalem on `dayOfYear`, so the length of the day, the height of the noon sun and the
/// hour the lamps come on all follow the season. Everything below is a smooth function of the sun's height, so the
/// light never jumps: the sun reddens and weakens as it sets, the sky dims through twilight, the lamps and the lit
/// windows fade in, and at night a moon takes the sun's place from the other side of the sky.
///
/// The baked light of a place (tools/bake.cpp) is not made again for every hour. What was worked out ahead is how
/// much of the sky a point sees and how much light the walls around give back on that one afternoon; here those two
/// numbers are only scaled by the hour (`forShaders`), which is exact at the baked hour and near enough away from
/// it. The lamps of the roaming have a picture of their own (tools/lamps.py); at night a fifth of the walls' number
/// stays beside it, for what the walls give back.
struct Look: Equatable {
    var sun: Float = 1         // 1 is the strength in the web game
    var walls: Float = 1       // light that comes back from the walls around, worked out ahead
    var sky: Float = 1         // light from the sky
    var haze: Float = 1
    var night = false          // an evening course: a thin moon in place of the sun, and lamps, whose light was worked out ahead like that of the walls
    var live = false           // the free roaming: the hour below is the light, and it moves
    var made: Float?           // how strong the sky's own light (Sky.light(for:)) was made: it is swapped a quarter of an hour at a time, and the shaders dim it to the minute
    var hour: Float = 14.4     // solar time, 0 to 24. The roaming starts here, near the baked afternoon, so the first minutes look as they always did and the lamps come soon after
    var dayOfYear = Look.today // the season, 1 to 365

    /// A day of the roaming, in seconds of playing: 24 minutes (Idan, Dec 30), so an hour of the game is a minute.
    static let daySeconds: Float = 24 * 60
    static var today: Int { Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 1 }

    // Jerusalem, 31.7767 degrees north. The sun's declination through the year (Cooper's formula) and its hour angle
    // give its height and its bearing; x is east and z is south, as everywhere in the game.
    private var solar: (sinHeight: Float, bearing: Float) { // bearing in degrees from north, clockwise
        let latitude = 31.7767 * Double.pi / 180
        let declination = -23.44 * cos(2 * Double.pi / 365 * Double(dayOfYear + 10)) * Double.pi / 180
        let angle = 15 * (Double(hour) - 12) * Double.pi / 180
        let sinHeight = sin(latitude) * sin(declination) + cos(latitude) * cos(declination) * cos(angle)
        var bearing = atan2(sin(angle), cos(angle) * sin(latitude) - tan(declination) * cos(latitude)) + Double.pi
        if bearing < 0 { bearing += 2 * Double.pi }
        return (Float(sinHeight), Float(bearing * 180 / Double.pi))
    }
    /// How high the sun is, as the sine of its height: 0.454 on the baked afternoon, below 0 at night.
    var sunHeight: Float { live && !night ? solar.sinHeight : night ? -0.2 : 0.454 }
    var sunBearing: Float { live && !night ? solar.bearing : 220 }

    private func smooth(_ low: Float, _ high: Float, _ value: Float) -> Float {
        let t = clamp((value - low) / (high - low)); return t * t * (3 - 2 * t)
    }
    /// 1 by day, 0 in the night, through twilight. The same edges are in Surfaces.metal, which is told only the
    /// sun's height and bearing (see `forShaders`).
    var daylight: Float { smooth(-0.10, 0.08, sunHeight) }
    /// The street lamps and the lit windows: on from a little before sunset to a little after sunrise.
    var lamps: Float { 1 - smooth(-0.07, 0.05, sunHeight) }
    /// 1 in full night, when the stars are out and the moon has taken over.
    /// Refresh the environment at twilight every quarter hour, less often under stable light.
    var skyStep: Int { darkness == 1 ? -2 : daylight < 1 ? Int(hour * 4) : 100 + Int(hour * 2) }

    var darkness: Float { 1 - smooth(-0.28, 0.01, sunHeight) } // full dark when the sun is some 16 degrees down, as in life
    /// The sun's strength beside the baked afternoon's, which is 1. It follows the sun's height, as the real light
    /// does, and is a little stronger at a summer noon.
    private var sunStrength: Float { smooth(-0.02, 0.09, sunHeight) * min(1.18, 0.55 + 0.99 * sunHeight) }

    /// Towards the sun, or at night towards the moon. The moon rises in the east as the sun sets, stands in the
    /// south at midnight 38 degrees up, and sets in the west before dawn: its bearing is the sun's turned half a
    /// circle, reached gradually through twilight while both lights are weak, so the shadows never swing.
    var toLight: V3 {
        guard live, !night else { return Look.toSun }
        let bearing = (sunBearing + 180 * darkness) * Float.pi / 180
        let height = asin(clamp(sunHeight, -1, 1)) * (1 - darkness) + 0.663 * darkness // 38 degrees, in radians
        return V3(cos(height) * sin(bearing), sin(height), -cos(height) * cos(bearing))
    }
    /// The colour of the sun, and of the moon at night, as the screen writes it. The lower the sun, the more air is before it, and
    /// blue is lost there first, then green. White is the sun of a summer noon, as for a camera set to daylight: stone is pale all day,
    /// and gold only before sunset. A course keeps the colour of its one afternoon.
    var lightColour: V3 {
        guard live, !night else { return night ? V3(0.72, 0.84, 1) : V3(1, 0.81, 0.61) }
        let degrees = asin(clamp(sunHeight, 0, 1)) * 180 / .pi
        let air = min(16, 1 / (max(0, sunHeight) + 0.50572 * pow(degrees + 6.07995, -1.6364))) - 1 // Kasten and Young, 1989
        let day = V3(1, exp(-0.087 * air), exp(-0.23 * air)), seen = V3(1, pow(day.y, 1 / 2.2), pow(day.z, 1 / 2.2)) // Rayleigh, and the dust of a clear day
        return seen + (V3(0.72, 0.84, 1) - seen) * darkness
    }
    /// The light of the whole sky beside a clear noon's, which is 1. An open shade is lit by this alone, so it is cool. After sunset it is
    /// blue for as long as the twilight lasts. While the sun is low the eye opens up for the shade, and so does this.
    var skyLight: V3 {
        let night = V3(0.065, 0.090, 0.155), dusk = V3(0.24, 0.32, 0.50), day = V3(repeating: 1.15 - 0.15 * smooth(0.1, 0.5, sunHeight))
        return night + (dusk - night) * (1 - darkness) + (day - dusk) * daylight
    }

    // A white surface that faces a light of 2145.7 lux comes out as white on the screen
    var lux: Float {
        let strength = night ? 0.075 : live ? 1.34 * sunStrength * (1 - darkness) + 0.12 * darkness : 1
        return 1.655 * 2145.7 * sun * strength
    }
    /// The one real lamp, which stands before the cats in the scene at home after dark, in lumens. The lanes are lit by their own lamps: tools/lamps.py
    var beside: Float { 9000 * lamps }
    /// What the shaders are told: x the walls' light, y the sky's, z the haze, each already scaled by the hour, and
    /// w the place (0 roaming, 1 a course, 2 an evening course) with the sun's bearing and height packed into its
    /// fraction, since four numbers are all a material carries. The bearing in tenths of a degree and the height
    /// in nine-hundredths, kept away from the ends so a rounding step can never wrap one into the other.
    /// Surfaces.metal and tools/linux/preview.cpp unpack it the same way.
    var forShaders: SIMD4<Float> {
        let place: Float = night ? 2 : live ? 0 : 1
        let bearing = (sunBearing.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
        let packed = (floor(bearing * 10) * 1000 + floor((clamp(sunHeight, -1, 1) + 1) / 2 * 900) + 50) / 3_600_000
        guard live, !night else { return [night ? walls * 3.4 : walls, sky, haze, place + packed] }
        let wallsScale = (0.2 * daylight + 0.55 * sunStrength) * (1 - lamps) + 0.25 * lamps
        return [walls * wallsScale, sky * min(1, skyLight.y / (made ?? 1)), haze * lerp(0.55, 1, daylight), place + packed]
    }
    /// What the surfaces make of all this. Two hours with nearly the same numbers look the same.
    var felt: SIMD8<Float> { let s = forShaders, d = toLight * 0.4; return [s.x, s.y, s.z, daylight, lamps, d.x, d.y, d.z] }

    static let toSun = V3(-0.573, 0.454, 0.683) // towards the sun on the baked afternoon: 27 degrees up, bearing 220
}
