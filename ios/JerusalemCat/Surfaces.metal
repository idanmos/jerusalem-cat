// How every surface answers the light. RealityKit adds the sun, its shadows and the sky; the light that comes back
// from the walls around was worked out ahead (tools/bake.cpp) and arrives with the points.
#include <metal_stdlib>
#include <RealityKit/RealityKit.h>
using namespace metal;

constexpr sampler tiled(address::repeat, filter::linear, mip_filter::linear, max_anisotropy(8));
constexpr sampler soft(address::repeat, filter::linear, mip_filter::linear);          // for clouds: nothing in them is sharp, so looking along them costs nothing extra
constexpr sampler framed(address::clamp_to_edge, filter::linear, mip_filter::linear);

constant float3 SUN = float3(-0.573, 0.454, 0.683);       // towards the sun on the baked afternoon: a winter afternoon. The same in Look.swift and tools/export.js. In the roaming the sun moves; see sunDirOf below
constant float3 WARM = float3(1.48, 1.41, 1.26);          // the colour of light that comes back from stone
constant float3 HAZE = float3(0.63, 0.60, 0.56);
constant float CUT = 0.42;                                // what is less solid than this is not there. Only discard_fragment cuts a hole: set_opacity does nothing on an opaque material
constant float3 GLOW = float3(0.80, 0.40, 0.18);

static float chance(float2 p) { p = fract(p * float2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
static float chance(float3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
static float noise(float2 p) {
    float2 i = floor(p), f = p - i;
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(chance(i), chance(i + float2(1, 0)), f.x), mix(chance(i + float2(0, 1)), chance(i + float2(1, 1)), f.x), f.y);
}
static float fall(float a, float b, float x) { return 1.0 - smoothstep(a, b, x); } // 1 below a, 0 above b. A smoothstep with its edges the other way round is not defined
static float cube(float x) { return x * x * x; }
static float fifth(float x) { float q = x * x; return q * q * x; }
static float layers(float2 p) { return noise(p) * 0.55 + noise(p * 2.03 + 7.1) * 0.3 + noise(p * 4.1 + 3.7) * 0.15; }

// What a surface is made of, before the light
struct Skin {
    float3 color;
    float3 bump = float3(0, 0, 1);
    float rough = 0.9;
    float metal = 0;
    float sky = 1;      // how much of the sky it sees
    float back = 0;     // light from the walls around
    float3 glow = float3(0);
    bool smooth = false; // no picture of bumps
    bool floor = false;  // the ground of the roaming: its light from the lamps is in a picture
    float low = 0.25;    // how much of that light comes back from the ground to what stands on it
};

// custom_parameter: x light from the walls, y sky, z haze, each already scaled by the hour, and w the place
// (0 a place to roam in, 1 a course, 2 a course in the evening) with the sun's bearing and height packed into its
// fraction by Look.forShaders: the bearing in tenths of a degree, the height in nine-hundredths. Everything about
// the hour follows from the sun's height, with the same edges as in Look.swift, so nothing jumps at sunset.
constant float3 DUSK = float3(0.020, 0.027, 0.050);        // the far end of an evening
constant float3 LAMPWARM = float3(1.90, 1.15, 0.55);       // the colour of a lamp's light on stone
constant float DAY_LOOK = 1.611307;                        // the baked afternoon, for surfaces whose custom_parameter is a pose (people, animals)
static float placeOf(float4 look) { return floor(look.w); } // only the integer stores the mode
static float sunHeightOf(float4 look) { float code = fract(look.w) * 3600000.0; return clamp((code - floor(code / 1000.0) * 1000.0 - 50.0) / 450.0 - 1.0, -1.0, 1.0); }
static float sunBearingOf(float4 look) { return floor(fract(look.w) * 3600000.0 / 1000.0) / 10.0; } // degrees from north
static float3 sunDirOf(float4 look) { float b = sunBearingOf(look) * 0.0174533, s = sunHeightOf(look), c = sqrt(max(0.0, 1.0 - s * s)); return float3(c * sin(b), s, -c * cos(b)); }
static float daylightOf(float4 look) { return smoothstep(-0.10, 0.08, sunHeightOf(look)); }
static float lampsOf(float4 look) { return 1.0 - smoothstep(-0.07, 0.05, sunHeightOf(look)); }
static float lanesLit(float4 look) { return placeOf(look) < 1.0 ? lampsOf(look) : 0.0; } // the lamps of the roaming
static float darknessOf(float4 look) { return 1.0 - smoothstep(-0.28, 0.01, sunHeightOf(look)); }
static float day(realitykit::surface_parameters p) { return daylightOf(p.uniforms().custom_parameter()); }
static float lamps(realitykit::surface_parameters p) { return lampsOf(p.uniforms().custom_parameter()); }
// After dark the lanes of the roaming are lit by their own lamps. tools/lamps.py worked it out ahead in Data/ground_lamps.png, with the shadows: the light on the
// ground in red for the warm lanterns and in green for the white street lamps, and in blue the two lamps that a place sees; its last rows say where those hang.
// What stands on the ground is lit from there, dot by dot, so that stone shows its face to its lamp. No light of RealityKit's own is spent on it.
constant float3 LANTERN = float3(1.0, 0.74, 0.46), STREET = float3(1.0, 0.94, 0.84);
constant float4 LAMPS[5] = {float4(0.0), float4(LANTERN * 4.2, 13.0), float4(STREET * 11.0, 25.0), float4(LANTERN * 2.6, 10.0), float4(STREET * 8.0, 20.0)}; // how strong, and how far it reaches: KINDS in lamps.py
static float3 oneLamp(metal::texture2d<half> map, uint2 place, float3 at, float3 n) {
    float3 a = round(float3(map.read(place).rgb) * 255.0), b = round(float3(map.read(place + uint2(1, 0)).rgb) * 255.0);
    float4 lamp = LAMPS[min(uint(b.z), 4u)];
    float3 to = float3((a.x * 256.0 + a.y) / 65535.0 * 124.0 - 62.0, a.z * 0.05 - 4.0, (b.x * 256.0 + b.y) / 65535.0 * 124.0 - 62.0) - at;
    float q = dot(to, to);
    if (b.z < 0.5 || q > lamp.w * lamp.w) return float3(0.0);
    to /= sqrt(q);
    float gives = b.z == 2.0 ? smoothstep(0.06, 0.45, to.y) * (1.0 - 0.4 * smoothstep(0.5, 1.0, to.y)) : fall(0.45, 0.85, -to.y), k = q / (lamp.w * lamp.w), ends = max(1.0 - k * k, 0.0);
    float faces = dot(n, to);
    if (q < 0.026 && faces < 0.0 && b.z < 2.0) return lamp.rgb * gives * 1.3; // the glass of the lantern itself
    float3 light = lamp.rgb * gives * ends * ends * max(faces, 0.0) / max(q, 0.12);
    return light / sqrt(1.0 + light.r * light.r / 9.0); // never over 3, or the stone and the door beside a lantern burn out to white
}
static float3 byLamps(realitykit::surface_parameters p, Skin s, float3 at) {
    float3 flat = p.geometry().normal(), n = s.smooth ? flat : normalize(p.geometry().tangent() * s.bump.x + p.geometry().bitangent() * s.bump.y + flat * s.bump.z);
    float2 there = (at.xz + flat.xz * 0.3) / 124.0 + 0.5; // a wall asks a little before itself
    if (any(abs(there - 0.5) > 0.49)) return float3(0.0);
    auto map = p.textures().specular();
    float2 ground = float2(map.sample(framed, there, level(0.0)).rg);
    float3 light = (LANTERN * ground.r * ground.r + STREET * ground.g * ground.g) * 1.5;
    uint pair = uint(round(float(map.read(uint2(there * 512.0)).b) * 255.0));
    if (pair == 0) return light * (s.floor ? 1.0 : s.low);
    uint2 place = uint2(pair % 128 * 4, 511 - pair / 128);
    float3 one = oneLamp(map, place, at, n) + oneLamp(map, place + uint2(2, 0), at, n);
    if (!s.floor) return one + light * s.low;
    float3 even = oneLamp(map, place, at, flat) + oneLamp(map, place + uint2(2, 0), at, flat);
    return light * clamp((one.g + 0.01) / (even.g + 0.01), 0.45, 1.8); // the picture knows the shadows, this every stone
}
static void finish(realitykit::surface_parameters p, Skin s, float4 look, float on) { // on: how much the lamps of the roaming burn
    float3 at = p.geometry().world_position();
    float3 seen = (p.uniforms().world_to_view() * float4(at, 1.0)).xyz;
    float far = length(seen);
    float haze = (1.0 - exp(-pow(max(far - 12.0, 0.0) / 2600.0, 1.15))) * look.z;
    float toSun = fifth(max(dot(-p.geometry().view_direction(), sunDirOf(look)), 0.0)) * daylightOf(look);
    float3 light = s.color * mix(LAMPWARM, WARM, daylightOf(look)) * s.back * look.x + s.glow;
    if (on > 0.0) light += s.color * byLamps(p, s, at) * on;
    auto out = p.surface();
    out.set_base_color(half3(saturate(s.color) * (1.0 - haze)));
    out.set_emissive_color(half3(light * (1.0 - haze) + mix(DUSK, HAZE + GLOW * toSun * 0.16, daylightOf(look)) * haze));
    if (!s.smooth) out.set_normal(normalize(s.bump));
    out.set_roughness(half(s.rough));
    out.set_metallic(half(s.metal));
    out.set_ambient_occlusion(half(saturate(s.sky * look.y)));
    out.set_specular(half(0.5));
}
static void finish(realitykit::surface_parameters p, Skin s) { float4 look = p.uniforms().custom_parameter(); finish(p, s, look, lanesLit(look)); }

static float3 bumpFrom(float3 c, float strength) { float3 n = c * 2.0 - 1.0; return float3(n.xy * strength, max(n.z, 0.2)); }
static float3 tint(realitykit::surface_parameters p) { float3 c = p.geometry().color().rgb; return c * c; } // stored as a square root

// weather on stone: large patches, and dark streaks where the rain runs down
// Its clouds come from a picture (Data/clouds.png), the same noise as above worked out ahead: most of the screen is stone, and this runs for every dot of it.
static float3 weather(realitykit::surface_parameters p, float3 c, float3 at, float upright) {
    auto one = [&](float2 q) { return float(p.textures().custom().sample(soft, q / 64.0).r); };
    auto many = [&](float2 q) { return float(p.textures().custom().sample(soft, q / 64.0).g); };
    float2 q = at.xz + at.y * float2(0.31, 0.17);
    float col = at.x + at.z;
    float streak = smoothstep(0.45, 0.95, one(float2(col * 2.6, at.y * 0.22))) * smoothstep(0.3, 0.75, one(float2(col * 0.35, at.y * 0.5 + 9.0)));
    c *= (0.80 + 0.34 * many(q * 0.13)) * (0.90 + 0.18 * many(q * 0.9 + 4.0));
    c *= mix(float3(1.0), float3(0.66, 0.58, 0.50), streak * upright * 0.62);
    return mix(c, c * float3(1.05, 0.97, 0.86), smoothstep(0.35, 0.75, many(q * 0.31 + 20.0)));
}

// The roaming, whose sun moves. An upright wall sees half of the sky at most, and the sky's light on it counts only that half already: it was taken
// twice, so every wall was half as light as it should be. From wall to wall the light goes on down a lane, and the eye opens up for the shade.
// What comes back was worked out for one afternoon: a wall that looks away from the sun looks at one that stands in it.
static void inShade(realitykit::surface_parameters p, thread Skin &s) {
    float4 look = p.uniforms().custom_parameter();
    if (placeOf(look) >= 1.0) return;
    float3 n = p.geometry().normal();
    s.sky = pow(saturate(s.sky / (0.5 + 0.5 * max(n.y, 0.0))), 0.55);
    s.back *= 1.0 + 3.0 * daylightOf(look) * max(-dot(n.xz, sunDirOf(look).xz), 0.0);
}
static Skin lit(realitykit::surface_parameters p, float3 color) {
    Skin s;
    s.color = color;
    s.sky = p.geometry().color().a;
    s.back = p.geometry().uv1().x;
    inShade(p, s);
    return s;
}

// The walls of the roaming. Every run of a course, from one upright joint to another, takes one of the five high courses of the picture,
// by chance and sometimes turned round, so the courses are 27 to 29 cm high, as on the houses here, and no wall repeats itself.
constant float COURSE = 0.28, RUN = 1.82; // metres
constant float4 COURSES[5] = {            // in the picture: where a course begins, how high it is, where an upright joint stands in it, and what makes it as pale as the others
    float4(0.0117, 0.1504, 0.8516, 1.02), float4(0.1621, 0.1553, 0.7676, 1.14), float4(0.3174, 0.1523, 0.9189, 1.24),
    float4(0.4697, 0.1572, 0.3506, 0.86), float4(0.8574, 0.1543, 0.8975, 0.95)};
struct Laid { float2 at, dx, dy; float turn, tone; };
static Laid laid(float2 uv, float2 dx, float2 dy, float house) { // uv as the model has it: 3 m a picture, and 1 at the foot of the house
    float high = (1.0 - uv.y) * 3.0, y = high / COURSE + 0.02 * sin(high * 7.3 + house), row = floor(y);
    float x = uv.x * 3.0 / RUN + chance(float2(row * 1.7 + 0.3, house + 3.1)), run = floor(x);
    float any = chance(float2(run * 1.3 + 0.7, row * 0.77 + house));
    float4 k = COURSES[int(any * 4.999)];
    Laid l;
    l.turn = fract(any * 37.0) < 0.5 ? 1.0 : -1.0;
    l.tone = k.w * (0.94 + 0.12 * fract(any * 91.0));
    l.at = float2(k.z + (x - run) * l.turn, k.x + (1.0 - y + row) * k.y);
    float2 size = float2(3.0 / RUN * l.turn, 3.0 / COURSE * k.y);
    l.dx = dx * size; l.dy = dy * size; // how fine the picture is along the wall. The jump from stone to stone would blur every joint
    return l;
}

// What a house is made of. Before, every one of them wore the rock-faced stone; on photographs of the real lanes a quarter of the walls do. tools/finishes.py has
// the count, the sources and the choice. It writes one number into uv1.y of all walls of a house: the look of its lower part, 16 times the look above that,
// and 256 times the height where the two meet, in steps of 5 cm.
constant float4 STONES[4] = { // looks 1 to 4, dressed, worn, in wide mortar, rubble. In walls.jpg: where their rows begin, how high one is, how many; and how high in metres
    float4(1504.0, 136.0, 4.0, 0.27), float4(960.0, 136.0, 4.0, 0.27), float4(0.0, 160.0, 4.0, 0.32), float4(320.0, 160.0, 4.0, 0.32)};
constant float3 PAINTS[6] = { // looks 5 to 10: bare cement, and plaster in cream, ochre, white, terracotta and brown
    float3(0.45, 0.41, 0.36), float3(0.71, 0.59, 0.44), float3(0.58, 0.42, 0.21), float3(0.70, 0.64, 0.56), float3(0.50, 0.23, 0.13), float3(0.44, 0.33, 0.22)};
struct Made { float3 color, bump; float tone, grain; }; // tone: of this stone alone. grain: how much of rock there is close to the eye
static Made madeOf(realitykit::surface_parameters p, float2 uv, float look, float house, float bump) {
    float2 dx = dfdx(uv), dy = dfdy(uv), m = float2(uv.x, 1.0 - uv.y) * 3.0; // metres along the wall, and over its foot
    Made s;
    s.grain = 1.0;
    if (look < 0.5) {
        Laid l = laid(uv, dx, dy, house);
        s.tone = l.tone;
        s.color = float3(p.textures().base_color().sample(tiled, l.at, gradient2d(l.dx, l.dy)).rgb) * l.tone;
        s.bump = bumpFrom(float3(p.textures().normal().sample(tiled, l.at, gradient2d(l.dx, l.dy)).rgb), bump) * float3(l.turn, 1.0, 1.0);
    } else if (look < 4.5) { // as laid, but every row of walls.jpg begins and ends at an upright joint, and some are turned upside down too: four rows look like sixteen
        float4 k = STONES[int(look) - 1];
        float crooked = k.w > 0.3 ? 0.05 : 0.02, y = m.y / k.w + crooked * (sin(m.x * 1.9 + house) + 0.5 * sin(m.x * 4.7 + m.y)) + 0.02 * sin(m.y * 7.3 + house), row = floor(y);
        float x = m.x / RUN + chance(float2(row * 1.7 + 0.3, house + 3.1)), run = floor(x), any = chance(float2(run * 1.3 + 0.7, row * 0.77 + house));
        float2 turn = float2(fract(any * 37.0) < 0.5 ? 1.0 : -1.0, fract(any * 53.0) < 0.5 ? 1.0 : -1.0), f = (float2(x - run, y - row) - 0.5) * turn + 0.5;
        float2 at = float2(f.x, (k.x + (floor(any * k.z * 0.999) + 1.0 - f.y) * k.y) / 2048.0), size = float2(3.0 / RUN, 3.0 / k.w * k.y / 2048.0) * turn;
        s.tone = 0.94 + 0.12 * fract(any * 91.0);
        s.color = float3(p.textures().roughness().sample(tiled, at, gradient2d(dx * size, dy * size)).rgb) * s.tone;
        s.bump = bumpFrom(float3(p.textures().metallic().sample(tiled, at, gradient2d(dx * size, dy * size)).rgb), bump) * float3(turn, 1.0);
        s.grain = 0.6;
        if (look > 1.5 && fract(house * 0.29) < 0.4) { // cement over a place that was mended: it fills the hollows, and the faces of some stones still look out
            float2 cloud = float2(p.textures().custom().sample(soft, (m * float2(0.7, 1.0) + house * float2(3.7, 9.1)) / 64.0, gradient2d(dx * 0.04, dy * 0.04)).rg);
            float mended = smoothstep(0.0, 0.03, cloud.g - 0.52 - 0.28 * s.color.r);
            s.color = mix(s.color, PAINTS[0] * (0.8 + 0.35 * cloud.r), mended);
            s.bump = mix(s.bump, float3(0.0, 0.0, 1.0), 0.8 * mended);
        }
    } else { // plaster, laid by hand. On one house in three it has come off, mostly at the foot, and the grey coat under it shows
        bool cement = look < 5.5;
        float2 cloud = float2(p.textures().custom().sample(soft, (m * 1.1 + house * float2(7.3, 3.1)) / 64.0, gradient2d(dx * 0.05, dy * 0.05)).rg);
        float2 at = uv * (cement ? 4.1 : 1.5) + (cement ? cloud * 0.5 : float2(0.0)); // cement is thrown on with a brush. The cloud bends the picture, or its repeat would show
        float fine = cement ? 4.1 : 1.5;
        float3 n = float3(p.textures().ambient_occlusion().sample(tiled, at, gradient2d(dx * fine, dy * fine)).rgb);
        float off = cloud.g + 0.5 * (n.x - 0.5) - 0.60 - 0.34 * fract(house * 0.61) - 0.13 * smoothstep(0.1, 1.5, m.y), bare = smoothstep(0.0, 0.01, off);
        float3 paint = PAINTS[int(look) - 5] * (0.92 + 0.16 * fract(house * 0.37)) * (0.93 + 0.14 * cloud.r);
        paint *= float3(p.textures().emissive_color().sample(tiled, uv * 1.5, gradient2d(dx * 1.5, dy * 1.5)).rgb) / float3(0.754, 0.642, 0.500);
        s.color = mix(paint, float3(0.36, 0.31, 0.25) * (0.8 + 0.4 * cloud.r), bare * (cement ? 0.4 : 1.0)) * (1.0 - 0.35 * fall(0.0, 0.012, abs(off)));
        s.bump = bumpFrom(n, bump * (cement ? 5.0 : mix(1.6, 3.5, bare)));
        s.tone = 1.0;
        s.grain = 0.0; // the picture seen close is of stone, and has joints
    }
    return s;
}

// ---- stone: walls, roofs, tiles. The picture is seen again, much smaller, close to the eye: a cat looks at it from a hand away
static Skin stone(realitykit::surface_parameters p, float bump, float upright, float fine) {
    float2 uv = p.geometry().uv0();
    float3 at = p.geometry().world_position();
    float near = (1.0 - smoothstep(1.5, 9.0, length((p.uniforms().world_to_view() * float4(at, 1.0)).xyz))) * fine;
    float3 c, n, t = tint(p);
    bool own = upright > 0.0 && p.geometry().uv1().y < 0.0; // a stone cut by itself (tools/steps.py) brings its own place in the picture
    bool laidOut = upright > 0.0 && !own && placeOf(p.uniforms().custom_parameter()) < 1.0;
    if (laidOut) {
        float house = dot(floor(p.geometry().color().rgb * 255.0 + 0.5), float3(1.0, 0.37, 0.11)), made = floor(p.geometry().uv1().y + 0.5), high = (1.0 - uv.y) * 3.0;
        float over = high - floor(made / 256.0) * 0.05 - 0.02 * sin(uv.x * 11.0 + house), below = fmod(made, 16.0), above = fmod(floor(made / 16.0), 16.0), look = over > 0.0 ? above : below;
        if (high < -4.0 && look > 5.5) look = 5.0; // the low band that stands out at the foot of a plastered house is of cement
        Made s = madeOf(p, uv, look, house, bump);
        c = s.color;
        n = s.bump;
        c *= mix(float3(0.72, 0.67, 0.60), float3(1.0), smoothstep(-0.1, 0.5, high + (s.tone - 1.0) * 1.2)); // damp and mud at the foot, stone by stone
        near *= s.grain;
        t.g = min(t.g, t.r * 0.88); // on every photograph the stone here has clearly more red than green, and some houses were olive
        if (look > 4.5) t = float3(1.0);
        if (made > 255.5 && abs(over) < 0.2) { // where a floor was added
            if (above > 4.5) c *= 1.0 - 0.4 * step(over, 0.0) * smoothstep(-0.03, 0.0, over); // the plaster is thicker than the wall below it
            else { // a course of smooth stones runs along, a hand high, and throws a shadow
                float stone = smoothstep(0.0, 0.01, over) * fall(0.14, 0.15, over), joint = fall(0.004, 0.010, abs(fract(uv.x * 3.0 / 0.84 + house) - 0.5) * 0.84);
                c = mix(c * (1.0 - 0.45 * step(over, 0.0) * smoothstep(-0.05, 0.0, over)), float3(0.72, 0.65, 0.56) * (1.0 - 0.4 * joint), stone);
                n = mix(n, float3(0.0, 0.25 * smoothstep(0.10, 0.14, over), 1.0), stone);
                if (stone > 0.5) t = tint(p);
            }
        }
    } else {
        c = float3(p.textures().base_color().sample(tiled, uv).rgb);
        n = bumpFrom(float3(p.textures().normal().sample(tiled, uv).rgb), bump);
    }
    if (near > 0.0) {
        float2 w = uv * 5.3 + 0.37, side = float2(1.0);
        if (laidOut || own) { side = fract(w / float2(0.84, 0.22)) * 2.0 - 1.0; w = float2(0.31, 0.185) + abs(side) * float2(0.42, 0.11); } // the longest stone of the picture, to and fro: a small wall inside every stone was seen
        float3 d = float3(p.textures().base_color().sample(tiled, w).rgb);
        c *= mix(1.0, 0.45 + dot(d, float3(0.36)), near * 0.6);
        n += float3((float3(p.textures().normal().sample(tiled, w).rgb).xy * 2.0 - 1.0) * sign(side), 0.0) * near * 0.45;
    }
    Skin s = lit(p, weather(p, c * t, at, upright));
    s.bump = n;
    return s;
}
[[visible]] void wallSurface(realitykit::surface_parameters p) { finish(p, stone(p, 1.0, 1.0, 1.0)); }
// A flat roof here is sealed with sheets of bitumen a metre wide, each lapped over the one before, and painted white against the sun. The paint goes where feet
// and brooms go and where water stood. https://commons.wikimedia.org/wiki/File:איטום_הגג.jpg. uv0 runs along and across the sheets, `roof` is its own number: tools/roofs.py
static Skin sealed(realitykit::surface_parameters p, float roof) {
    Skin s = stone(p, 0.35, 0.0, 1.0);
    auto cloud = [&](float2 q) { return float2(p.textures().custom().sample(soft, q / 64.0).rg); };
    float2 m = p.geometry().uv0() * 3.4, own = float2(chance(float2(roof, 1.7)), chance(float2(roof, 5.1))) * 40.0;
    float fine = max(length((p.uniforms().world_to_view() * float4(p.geometry().world_position(), 1.0)).xyz) * 0.0007, 0.002);
    float row = floor(m.y), across = m.y - row, end = m.x + chance(float2(row, roof)) * 10.0, roll = floor(end / 10.0);
    float tone = chance(float2(row + 0.5, roll * 3.1 + roof)), lap = min(across, end - roll * 10.0);   // from the edge of the sheet above; a roll is ten metres long
    float2 large = cloud(m * 0.35 + own), middle = cloud(m * 1.7 + own), small = cloud(m * 7.0);
    float worn = smoothstep(0.50, 0.66, large.y * 0.55 + middle.y * 0.30 + small.y * 0.15 + (tone - 0.5) * 0.10 + (chance(float2(roof, 9.3)) - 0.5) * 0.16 + 0.10 * fall(0.0, 0.16, across));
    float water = large.x + (middle.y - 0.5) * 0.16 + (small.y - 0.5) * 0.05, pool = smoothstep(0.62, 0.635, water), rim = pool * fall(0.635, 0.665, water); // rain stood here, and left its dust along the edge
    float3 paint = float3(0.60, 0.595, 0.57) * (0.93 + 0.10 * tone), sheet = float3(0.265, 0.262, 0.255) * (0.85 + 0.3 * small.x);
    float3 c = mix(paint, sheet, worn * 0.8);
    c *= mix(1.0, 0.91, pool) * mix(float3(1.0), float3(0.78, 0.73, 0.66), rim * (0.3 + 0.7 * small.x));
    c *= 0.90 + 0.20 * middle.x;
    c *= 1.0 - 0.72 * fall(0.0, 0.010 + fine, lap) * min(1.0, 0.010 / fine);                            // bitumen that came out of the seam
    s.color = mix(c, c * s.color / 0.5, 0.35);
    s.bump.y += 0.35 * fall(0.0, 0.05, lap) * fall(0.01, 0.03, fine);
    s.rough = 0.82;
    return s;
}
[[visible]] void roofSurface(realitykit::surface_parameters p) { float roof = p.geometry().uv1().y; finish(p, roof > 1.5 ? sealed(p, roof) : stone(p, 0.8, 0.0, 1.0)); }
[[visible]] void tileSurface(realitykit::surface_parameters p) { Skin s = stone(p, 1.3, 0.0, 0.5); s.rough = 0.78; finish(p, s); }

// The tower over the roofs in the north is the Clal Center of 1972: pale concrete, one dark band of windows on every floor, blank posts at
// the corners, and a cooler here and there. https://commons.wikimedia.org/wiki/File:Mercaz_Clal_exterior2.jpg
static Skin office(realitykit::surface_parameters p, float2 m, float2 size, float seed) {
    float3 at = p.geometry().world_position();
    float soft = max(length((p.uniforms().world_to_view() * float4(at, 1.0)).xyz) * 0.0006, 0.01);
    float2 one = float2(1.3, 3.8), id = floor(m / one), f = m - (id + float2(0.5, 0.0)) * one; // a pane, and a floor: 57 m and 15 floors
    float a = chance(id + seed), b = chance(id * 1.7 + seed + 3.0);
    float band = smoothstep(-soft, soft, min(min(f.y - 1.7, 3.2 - f.y), min(m.x, size.x - m.x) - 0.9)) * step(6.0, size.x) * step(1.0, id.y) * step(m.y, size.y - 2.4);
    float cooler = smoothstep(-soft, soft, min(0.42 - abs(f.x), min(f.y - 1.7, 2.4 - f.y))) * step(0.88, b);
    float3 pane = mix(float3(0.09), a < 0.3 ? float3(0.20, 0.19, 0.17) : float3(0.035, 0.040, 0.046), smoothstep(-soft, soft, 0.58 - abs(f.x)));
    pane *= mix(0.45, 1.0, smoothstep(0.0, 0.6, 3.2 - f.y)); // the floor above throws its shade
    Skin s;
    s.color = weather(p, mix(float3(0.66, 0.63, 0.58), mix(pane, float3(0.55, 0.55, 0.53), cooler), band), at, 1.0);
    s.rough = mix(0.9, 0.25, band * (1.0 - cooler));
    s.glow = float3(1.0, 0.76, 0.48) * band * (1.0 - cooler) * lamps(p) * step(0.90, a) * 0.35;
    return s;
}

// The two towers of 29 floors beside the market, Etz Chaim: glass balconies at the corners, and stone with small windows between them.
// https://ashtrom.co.il/en/projects/tree-of-life
static Skin flats(realitykit::surface_parameters p, float2 m, float2 size, float seed) {
    float3 at = p.geometry().world_position();
    float soft = max(length((p.uniforms().world_to_view() * float4(at, 1.0)).xyz) * 0.0006, 0.01);
    float2 one = float2(size.x * 0.44 / 3.0, 3.25), id = floor(float2(m.x - size.x * 0.28, m.y) / one), f = float2(m.x - size.x * 0.28, m.y) - (id + float2(0.5, 0.0)) * one;
    float a = chance(id + seed), core = min(m.x, size.x - m.x) - size.x * 0.28;
    float corner = fall(-soft, soft, core) * smoothstep(-soft, soft, min(f.y - 0.45, 3.2 - f.y));             // the pale edge of every floor stays
    float hole = smoothstep(-soft, soft, min(core, min(0.42 - abs(f.x), min(f.y - 1.1, 2.4 - f.y))));
    float dark = max(corner, hole) * step(m.y, size.y - 4.0);
    Skin s;
    s.color = weather(p, mix(float3(0.64, 0.57, 0.46), mix(float3(0.030, 0.035, 0.040), float3(0.050, 0.075, 0.065), corner), dark), at, 0.4);
    s.rough = mix(0.9, 0.2, dark);
    s.glow = float3(1.0, 0.68, 0.36) * dark * lamps(p) * step(0.76, mix(a, chance(floor(m / float2(1.7, 3.25)) + seed), step(core, 0.0))) * 0.35; // behind a balcony one room is lit, not all of the floor
    return s;
}

// what a pane mirrors: the sky above the roofs across the street, or else the wall there
static float mirrored(realitykit::surface_parameters p) { return mix(0.25, 1.0, smoothstep(0.05, 0.40, reflect(-p.geometry().view_direction(), p.geometry().normal()).y)); }
// A painted window that seems to stand a hand deep in the wall: a wooden frame, a curtain or closed shutters, and iron bars on the lowest floor.
// https://commons.wikimedia.org/wiki/File:Windows_in_Nachlaot.JPG. f: from its middle, w: half its size, r: four chances of its own, fine: a dot of the screen
struct Pane { float3 color, glow; float rough, sky; };
static Pane painted(realitykit::surface_parameters p, float2 f, float2 w, float floor, float4 r, float fine, float far, float3 stone) {
    float3 v = p.geometry().view_direction();
    float deep = 0.18 * (1.0 - smoothstep(25.0, 60.0, far));
    float2 g = f - float2(dot(v, p.geometry().tangent()), dot(v, p.geometry().bitangent())) / max(dot(v, p.geometry().normal()), 0.12) * deep, in = w - abs(g);
    float pane = smoothstep(-fine, fine, min(in.x, in.y)), shut = step(r.z, 0.35), cloth = step(r.y, 0.55) * (1.0 - shut);
    float3 paint = r.w < 0.35 ? float3(0.55, 0.53, 0.48) : r.w < 0.6 ? float3(0.09, 0.17, 0.13) : r.w < 0.8 ? float3(0.12, 0.22, 0.28) : float3(0.17, 0.10, 0.06);
    float wood = fall(-fine, fine, min(min(in.x, in.y) - 0.055, min(abs(g.x) - 0.03, abs(g.y - 0.35 * w.y) - 0.022)));
    float slat = mix(0.72, 0.45 + 0.55 * smoothstep(0.0, 0.6, fract(g.y / 0.045)), 1.0 - smoothstep(0.004, 0.015, fine));
    float3 behind = mix(float3(0.020, 0.024, 0.028), float3(0.21, 0.195, 0.165) * (0.8 + 0.2 * sin(g.x * 75.0 + 9.0 * r.x)), cloth);
    float solid = max(wood, shut);
    Pane s;
    s.color = mix(behind, paint * mix(1.0, slat, shut * (1.0 - wood)), solid) * mix(0.45, 1.0, smoothstep(0.0, 0.35, in.y + 2.0 * max(-g.y, 0.0)));
    s.color = mix(stone * (g.y < -w.y ? 0.95 : g.y > w.y ? 0.40 : 0.65), s.color, pane);
    float home = pane * (1.0 - solid) * step(0.52, r.x * 0.5 + r.y * 0.5) * lamps(p); // someone is home
    s.glow = mix(float3(1.0, 0.62, 0.28), float3(1.0, 0.72, 0.42), cloth) * home * (0.45 + 0.35 * smoothstep(-w.y, w.y, g.y));
    float iron = (floor < 0.5 ? 1.0 : 0.0) * max(fall(0.008 - 0.5 * fine, 0.008 + 0.5 * fine, abs(fract(f.x / 0.13) - 0.5) * 0.13), fall(0.012 - 0.5 * fine, 0.012 + 0.5 * fine, abs(abs(f.y) - 0.42))) * min(1.0, 0.016 / fine);
    s.color = mix(s.color, float3(0.045, 0.045, 0.043), iron);
    s.glow *= 1.0 - iron;
    s.rough = mix(0.08, 0.75, max(max(solid, iron), 1.0 - pane));
    s.sky = mix(mirrored(p), 0.6, max(max(solid, iron), 1.0 - pane));
    return s;
}

// ---- houses further off: their windows are painted. uv1 is the length and height of the wall, alpha its number
[[visible]] void facadeSurface(realitykit::surface_parameters p) {
    float2 uv = p.geometry().uv0(), size = p.geometry().uv1();
    float3 at = p.geometry().world_position();
    float look = floor(size.y / 256.0); // what the house is made of, as on the walls near by: tools/finishes.py
    size.y -= look * 256.0;
    float tower = step(17.0, size.y); // the high ones are of our time: smooth stone in small courses, not blocks cut by hand
    float seed = p.geometry().color().a * 160.0;
    bool roaming = placeOf(p.uniforms().custom_parameter()) < 1.0;
    Skin s;
    bool clal = at.x > 40.0 && at.x < 135.0 && at.z > -205.0 && at.z < -150.0, market = at.x > -80.0 && at.x < -5.0 && at.z > -290.0 && at.z < -215.0;
    if (roaming && size.y > 50.0 && (clal || market)) {
        s = clal ? office(p, float2(uv.x, 1.0 - uv.y) * 3.0, size, seed) : flats(p, float2(uv.x, 1.0 - uv.y) * 3.0, size, seed);
        s.sky = 0.82;
        s.back = 0.10;
        finish(p, s);
        return;
    }
    float3 stone, paint = tint(p);
    float sky = 0.82;
    if (roaming && tower < 1.0) {
        Made one = madeOf(p, uv, look, floor(p.geometry().color().a * 255.0 + 0.5), 0.9);
        stone = one.color;
        s.bump = one.bump;
        if (look > 4.5) paint = float3(1.0);
    } else {
        stone = float3(p.textures().base_color().sample(tiled, uv * (1.0 + 2.0 * tower)).rgb);
        s.bump = bumpFrom(float3(p.textures().normal().sample(tiled, uv).rgb), 0.9 * (1.0 - tower));
        if (roaming) paint = mix(paint, float3(dot(paint, float3(0.333))), 0.7); // sawn stone is paler than the old: https://commons.wikimedia.org/wiki/File:Klal22.jpg
    }
    float3 c = mix(stone, float3(0.67, 0.60, 0.52), 0.7 * tower) * paint;
    float2 m = float2(uv.x, 1.0 - uv.y) * 3.0;
    if (size.x > 2.2 && size.y > 2.4) {
        float n = max(1.0, floor(size.x / (2.7 + fract(seed * 0.37) * 0.9) + 0.3)), floors = max(1.0, floor(size.y / 3.15 + 0.25));
        float2 cell = float2(size.x / n, size.y / floors), id = floor(m / cell), f = (fract(m / cell) - 0.5) * cell;
        float r1 = chance(id + seed * 1.7), r2 = chance(id * 1.3 + seed + 5.0), r3 = chance(id * 2.1 + seed * 0.7 + 9.0);
        float has = step(0.16, r1) * step(0.0, id.y) * step(id.y + 0.5, floors);
        float2 w = float2(min(0.44 + 0.14 * chance(float2(seed, 3.0)), cell.x * 0.36), 0.66);
        f.y -= 0.08;
        float d = max(abs(f.x) - w.x, abs(f.y) - w.y), far = length((p.uniforms().world_to_view() * float4(at, 1.0)).xyz);
        float soft = max(far * 0.0016, 0.01), open = smoothstep(soft, -soft, d) * has, frame = smoothstep(soft, -soft, d - 0.15) * has * (1.0 - open);
        if (roaming && tower < 1.0) { // stones round it, long and short in turn, a wedge over it and a sill that throws a shadow: as on the houses near by
            float2 a = abs(f) - w;
            float turn = step(0.5, fract(f.y / 0.56)), high = f.y - w.y, low = -w.y - f.y, rim = has * (1.0 - open);
            float side = smoothstep(soft, -soft, max(a.x - 0.14 - 0.10 * turn, a.y)), top = smoothstep(soft, -soft, max(a.x - 0.14 - 0.35 * high, max(-high, high - 0.26))), sill = smoothstep(soft, -soft, max(a.x - 0.20, max(-low, low - 0.10)));
            float gap = high > 0.0 ? abs(fract((f.x / (1.0 + 1.2 * high)) / 0.21) - 0.5) * 0.21 : abs(fract(f.y / 0.28) - 0.5) * 0.28, joint = fall(0.004, 0.004 + soft, gap) * 0.012 / (0.008 + soft);
            c *= 1.0 - 0.45 * has * smoothstep(soft, -soft, max(a.x - 0.20, max(0.10 - low, low - 0.22)));
            c = mix(c, float3(0.68, 0.60, 0.50) * (1.0 - 0.5 * joint * (1.0 - sill)) * (0.95 + 0.1 * turn), rim * max(max(side, top), sill));
            s.bump = mix(s.bump, float3(0, 0, 1), 0.7 * rim * max(max(side, top), sill));
        } else c = mix(c, c * 1.18 + 0.02, frame * 0.7);
        if (roaming && tower < 1.0) {
            if (open > 0.0) {
                Pane one = painted(p, f, w, id.y, float4(r1, r2, r3, fract(seed * 0.618)), max(far * 0.0006, 0.002), far, c);
                c = mix(c, one.color, open);
                s.rough = mix(0.92, one.rough, open);
                s.bump = mix(s.bump, float3(0, 0, 1), open);
                s.glow = one.glow * open;
                sky = mix(sky, one.sky, open);
            }
        } else {
        float shut = step(r3, 0.42);
        float3 inside = mix(float3(0.02, 0.026, 0.032), r2 < 0.5 ? float3(0.30, 0.28, 0.23) : float3(0.10, 0.16, 0.17), shut);
        inside *= 1.0 - 0.6 * (1.0 - smoothstep(0.0, 0.45, w.y - f.y)); // the thickness of the wall throws its shade
        c = mix(c, inside, open);
        s.rough = mix(0.92, mix(0.12, 0.8, shut), open);
        s.bump = mix(s.bump, float3(0, 0, 1), open);
        s.glow = float3(1.0, 0.58, 0.24) * open * (1.0 - shut) * step(mix(0.88, 0.52, lamps(p)), r2) * (roaming ? 0.7 * lamps(p) : 0.7); // someone is home
        }
    }
    s.color = weather(p, c, at, 1.0) * mix(0.62, 1.0, smoothstep(-0.4, 2.4, m.y));
    s.sky = sky;
    s.back = 0.10;
    finish(p, s);
}

// ---- the street of the roaming. In the map red is asphalt, blue a lane paved with slabs, green soil, green with blue the paving of the park, and what is left are the courts
struct Floor { float3 color; float2 lean = float2(0); float rough = 0.9; }; // lean: where it faces besides up, east and south
// Between two joints that nobody measured: which stone, and how far it is to the joint before and after it. They stand one apart, give or take a fifth
static float3 between(float x, float row) {
    float i = floor(x + 0.5), j = i + 0.4 * chance(float2(i * 0.17, row)) - 0.2, side = x < j ? -1.0 : 1.0, o = i + side + 0.4 * chance(float2((i + side) * 0.17, row)) - 0.2;
    return side > 0.0 ? float3(i, x - j, o - x) : float3(i - 1.0, x - o, j - x);
}
// stones laid by hand in rows, none quite straight and some of them broken: 27 by 21 cm in the courts, larger ones in the lane of Rabbi Aryeh.
// https://commons.wikimedia.org/wiki/File:130675_jerusalem-nahlaot_PikiWiki_Israel.jpg and https://commons.wikimedia.org/wiki/File:130677_jerusalem-nahlaot_PikiWiki_Israel.jpg
static Floor laidByHand(float2 q, float2 fine, float2 cloud, float crumb, float2 size, float3 stone) {
    float2 a = q + 0.03 * sin(q.yx * float2(1.9, 1.3)) + 0.07 * (cloud - 0.5);
    float3 row = between(a.y / size.y, 0.5), one = between(a.x / size.x + chance(float2(row.x * 0.061, 0.9)), row.x * 0.061);
    float2 d = float2(min(one.y, one.z) * size.x, min(row.y, row.z) * size.y), worn = max(1.0 - d / 0.03, 0.0);
    float x = chance(float2(one.x * 0.13, row.x * 0.061 + 3.0)), y = fract(x * 57.0), z = fract(x * 311.0);
    float f = d.x < d.y ? fine.x : fine.y, seen = 1.0 - smoothstep(0.3, 1.0, f / size.y); // smaller than a dot of the screen, only the middle colour is left
    float joint = smoothstep(-0.5 * f - 0.004, 0.5 * f + 0.004, 0.03 * length(worn) - 0.026 + 0.008 * y + 0.05 * crumb) * min(1.0, 0.015 / f);
    float split = abs((one.y - one.z) * size.x + (y - 0.5) * 3.0 * (row.y - row.z) * size.y + 0.20 * (cloud.x - cloud.y)); // where a broken one has its crack
    joint = max(joint, step(0.8, z) * fall(0.0, 0.004 + 0.5 * f, split + 0.03 * crumb) * min(1.0, 0.005 / f));
    Floor s;
    s.color = stone * mix(float3(1.0), x < 0.35 ? float3(0.98, 0.84, 0.76) : float3(0.88, 0.94, 1.04), seen * z * 0.8) * (1.0 + seen * 0.36 * (y - 0.5)) * (0.74 + 0.48 * cloud.y);
    s.color = mix(s.color, mix(float3(0.20, 0.155, 0.105), float3(0.12, 0.13, 0.06), smoothstep(0.62, 0.85, cloud.x)), joint); // soil between them, and here and there a weed
    s.lean = worn * float2(one.y < one.z ? -0.6 : 0.6, row.y < row.z ? -0.6 : 0.6) * min(1.0, 0.03 / f) + (float2(y, z) - 0.5) * 0.2 * seen + (cloud - 0.5) * 0.25 * seen;
    s.rough = 0.86;
    return s;
}
// slabs of 24 by 48 cm, every row half a slab on from the last, and no two alike. https://commons.wikimedia.org/wiki/File:Jerusalem_Nahlaot_P1060230.JPG
static Floor slabs(realitykit::surface_parameters p, float2 q, float2 gx, float2 gy, float2 cloud) {
    float2 w = q * float2(4.2, 2.1);
    w.y += 0.5 * fmod(abs(floor(w.x)), 2.0);
    float2 id = floor(w), from = floor(float2(chance(id * 0.31), chance(id * 0.17 + 5.0)) * float2(10.0, 5.0)); // the picture holds ten by five of them
    w = (from + w - id) * float2(0.1, 0.2);
    gradient2d much = gradient2d(gx * 0.42, gy * 0.42);
    Floor s;
    s.color = float3(p.textures().metallic().sample(tiled, w, much).rgb) * float3(1.08, 1.04, 0.97) * (0.62 + 0.36 * cloud.y);
    s.lean = float2(1.3, -1.3) * (float3(p.textures().normal().sample(tiled, w, much).rgb).xy * 2.0 - 1.0);
    s.rough = 0.70;
    return s;
}
// the floor of Sharizli Park: small red pavers and pale bands. https://commons.wikimedia.org/wiki/File:Jerusalem_Nahlaot_pergola_P1060264.JPG
static Floor pavers(float2 q, float2 fine, float2 cloud) {
    float2 size = float2(0.10, 0.20), w = q / size;
    float pale = smoothstep(-0.5 * fine.x, 0.5 * fine.x, 0.4 - fract(q.x / 3.0) * 3.0);
    w.y += 0.5 * fmod(abs(floor(w.x)), 2.0);
    float2 id = floor(w), d = (0.5 - abs(w - id - 0.5)) * size;
    float f = d.x < d.y ? fine.x : fine.y;
    Floor s;
    s.color = mix(float3(0.36, 0.26, 0.21), float3(0.46, 0.42, 0.37), pale) * (1.0 + 0.3 * (chance(id * 0.13) - 0.5) * (1.0 - smoothstep(0.05, 0.15, f))) * (0.80 + 0.36 * cloud.y);
    s.color *= 1.0 - 0.5 * fall(-0.5 * f, 0.5 * f + 0.002, min(d.x, d.y) - 0.002) * min(1.0, 0.005 / f);
    s.rough = 0.85;
    return s;
}
// asphalt: grey and dusty, cracked, with patches where somebody dug, and now and then an iron cover. https://commons.wikimedia.org/wiki/File:PikiWiki_Israel_13159_Mazkeret_Moshe_Jerusalem.jpg
static float2 onMap(float2 q) { return (q + float2(240.0, 308.0)) / 561.0; }
static Floor asphalt(realitykit::surface_parameters p, float2 q, float2 gx, float2 gy, float f, float2 cloud, float2 small, float strip) { // strip: how far in from the seam of a long patch, painted in the map
    Floor s;
    s.color = float3(p.textures().emissive_color().sample(tiled, q * 0.31, gradient2d(gx * 0.31, gy * 0.31)).rgb) * float3(2.78, 2.50, 2.20) * (0.78 + 0.44 * cloud.y); // old, and pale with dust
    float2 cell = float2(3.1, 5.3), id = floor(q / cell);
    float a = chance(id * 0.37 + 0.5), b = fract(a * 57.0), c = fract(a * 311.0), e = fract(a * 1713.0);
    float2 size = float2(mix(0.25, 1.1, b * b), mix(0.4, 2.2, c)), past = abs(q - (id + 0.5) * cell - (float2(e, b) - 0.5) * (cell - 2.0 * size)) - size;
    float d = max(past.x, past.y) + 0.06 * (small.y - 0.5), has = step(a, 0.6) * (1.0 - smoothstep(0.03, 0.12, f)); // from afar a wide road would look spotted
    strip += 0.03 * (small.y - 0.5);
    s.color *= (1.0 + has * fall(-f, f, d) * (e < 0.35 ? -0.40 : e < 0.65 ? -0.18 : 0.14)) * (1.0 - 0.20 * smoothstep(-f, f, strip));
    float tar = fall(0.008 - 0.5 * f, 0.008 + 0.5 * f, has > 0.0 ? min(abs(d), d < 0.0 ? 1.0 : abs(strip)) : abs(strip)) * min(1.0, 0.018 / f) * 0.8; // the newer patch covers the older seam
    float crack = fall(0.0, 0.008 + 0.2 * f, abs(cloud.x + 0.10 * small.y - 0.55)) * smoothstep(0.42, 0.60, small.x) * min(1.0, 0.012 / f);
    s.color *= 1.0 - 0.55 * max(tar, crack);
    s.rough = 0.92;
    float2 far = float2(2.6, 8.0), no = floor(q / far), middle = (no + 0.3 + 0.4 * float2(chance(no * 0.31 + 2.0), chance(no * 0.17 + 9.0))) * far;
    float r = length(q - middle);
    if (r < 0.36 && chance(no * 0.23 + 4.0) < 0.22 && float(p.textures().custom().sample(framed, onMap(middle), level(0.0)).r) > 0.97) { // a cover, only where all of it lies on asphalt
        float lid = fall(0.29 - 0.5 * f, 0.29 + 0.5 * f, r), rim = fall(0.35 - 0.5 * f, 0.35 + 0.5 * f, r);
        float3 iron = float3(0.115, 0.105, 0.095) * (1.0 + 0.5 * smoothstep(0.15, 0.25, abs(fract(r / 0.045) - 0.5)) * fall(0.01, 0.04, f));
        s.color = mix(s.color, mix(float3(0.17, 0.16, 0.145), iron, lid) * (1.0 - 0.6 * fall(0.0, 0.008 + f, abs(r - 0.29))), rim);
        s.rough = mix(s.rough, 0.55, lid);
    }
    return s;
}
static Skin street(realitykit::surface_parameters p, float3 at) {
    float2 q = at.xz, gx = dfdx(q), gy = dfdy(q), fine = abs(gx) + abs(gy) + 0.0005; // fine: how much ground one dot of the screen covers
    float f = max(fine.x, fine.y), near = 1.0 - smoothstep(1.0, 7.0, length((p.uniforms().world_to_view() * float4(at, 1.0)).xyz));
    auto clouds = [&](float2 q) { return float2(p.textures().ambient_occlusion().sample(soft, q / 64.0).rg); }; // as in weather: one layer, and three
    float2 cloud = clouds(q * 0.3), small = clouds(q * 1.7 + 5.0);
    float3 grain = float3(p.textures().base_color().sample(tiled, q * 1.9).rgb), map = float3(p.textures().custom().sample(framed, onMap(q), bias(-1.5)).rgb);
    float crumb = grain.g - 0.467; // so much more or less than its middle
    float3 k = map + (small.y - 0.5) * float3(0.40, 0.30, 0.12) + crumb * 0.35; // no edge is a ruler's
    float wide = 0.03 + 0.6 * f;
    float road = smoothstep(0.5 - wide, 0.5 + wide, k.r), blue = smoothstep(0.72 - wide, 0.72 + wide, k.b) * (1.0 - road), green = smoothstep(0.6 - wide, 0.6 + wide, k.g) * (1.0 - road);
    float park = min(blue, green), soil = green - park, paved = blue - park, rest = 1.0 - road - soil - paved - park;
    // The city bake includes an eight-metre apron around the walkable rectangle.
    bool connected = p.textures().roughness().get_width() != p.textures().roughness().get_height();
    float2 there = connected ? (q + float2(166.0, 298.0)) / float2(224.0, 354.0) : q / 124.0 + 0.5;
    float4 light = float4(p.textures().roughness().sample(framed, there));
    float here = connected ? 1.0 : step(max(abs(q.x), abs(q.y)), 61.5), around = float(p.textures().roughness().sample(framed, there, level(2.6)).r); // the same light a metre wide: it falls beside a wall
    Floor s;
    s.color = float3(0.0); s.rough = 0.0;
    auto add = [&](Floor one, float share, bool turned = false) { s.color += one.color * share; s.lean += (turned ? one.lean.yx : one.lean) * share; s.rough += one.rough * share; };
    if (road > 0.0) add(asphalt(p, q, gx, gy, f, cloud, small, (map.g - 0.118) * 2.0), road);
    if (paved > 0.0) { if (map.g > 0.25) add(laidByHand(q.yx, fine.yx, small, crumb, float2(0.46, 0.34), float3(0.40, 0.345, 0.285)), paved, true); else add(slabs(p, q, gx, gy, cloud), paved); }
    if (park > 0.0) add(pavers(q, fine, cloud), park);
    if (rest > 0.0) add(laidByHand(q, fine, small, crumb, float2(0.27, 0.21), float3(0.49, 0.42, 0.315)), rest);
    s.color += mix(grain * float3(0.34, 0.39, 0.52), float3(0.11, 0.15, 0.05), 0.7 * smoothstep(0.48, 0.66, cloud.y)) * soil; // red earth, green after the first rain
    s.rough += 0.95 * soil;
    float shade = light.r / max(around, 0.05), foot = here * max(smoothstep(1.2, 1.6, shade + small.y - 0.5), fall(0.7, 0.95, shade)), edge = road * fall(0.60, 0.98, k.r);
    s.color = mix(s.color, float3(0.21, 0.16, 0.11) * (0.5 + small.y), max(0.8 * foot, 0.6 * edge * smoothstep(0.42, 0.60, small.y))); // earth gathers at the foot of a wall, and along the asphalt
    s.color *= mix(1.0, 0.55 + dot(grain, float3(0.30)), 0.35 + 0.45 * near); // each is worn in its own way
    s.lean += (grain.rg - grain.gb - float2(0.284, 0.205)) * 0.5 * near;
    // Moisture gathers unevenly in the courtyard paving. Keep gradients defined outside the branch.
    float2 yard = q - float2(5.6, 5.8);
    float3 reflected = float3(0.0);
    float courtyard = fall(6.25, 24.0, dot(yard, yard)) * saturate(rest + paved) * near;
    if (courtyard > 0.0) {
        auto flecks = [&](float scale, float2 shift) {
            return float2(p.textures().ambient_occlusion().sample(soft, q * scale + shift,
                          gradient2d(gx * scale, gy * scale)).rg);
        };
        float2 chips = flecks(0.24, float2(0.21, 0.35));
        float2 pores = flecks(2.31, float2(0.67, 0.15));
        float pool = 0.67 * small.y + 0.33 * cloud.x + 0.16 * (chips.y - 0.5) + 0.16 * crumb;
        float worn = fall(0.12, 0.54, length(s.lean));
        float wet = smoothstep(0.395, 0.58, pool) * courtyard * worn;
        float pits = fall(0.12, 0.32, pores.x + 0.25 * crumb);
        float mineral = 1.0 + (chips.y - 0.5) * 0.46 + (pores.y - 0.5) * 0.42 - pits * 0.18;
        s.color *= mix(float3(1.0), float3(1.10, 0.97, 0.81) * mineral, courtyard);
        s.color *= 1.0 - 0.49 * wet;
        s.lean += (pores - 0.5) * (0.22 * courtyard - 0.14 * wet);
        // Water on smooth limestone catches the open sky at grazing angles.
        // The baked light map attenuates reflections beneath the bench and along the wall.
        float3 view = normalize(p.geometry().view_direction());
        float3 surface = normalize(float3(s.lean.x * 0.48, 1.0, s.lean.y * 0.48));
        float incidence = saturate(dot(view, surface));
        float sheen = 0.033 + 0.64 * fifth(1.0 - incidence);
        float sky = smoothstep(0.06, 0.58, reflect(-view, surface).y);
        float3 bounce = mix(float3(0.65, 0.43, 0.24), float3(0.49, 0.65, 0.86), sky);
        reflected = bounce * (wet * sheen * light.r * day(p) * 1.35);
        s.rough = mix(s.rough, 0.16 + chips.y * 0.15, wet);
        // Use the courtyard facade axis and the bench footprint from CourtyardLedges.
        float2 local = q - float2(8.1, 6.0);
        float2 facade = float2(dot(local, float2(-0.063, -0.998)), dot(local, float2(-0.998, 0.063)));
        float2 bench = max(abs(facade - float2(0.78, 0.42)) - float2(0.67, 0.42), 0.0);
        float shelter = 0.52 * exp(-length(bench) * 7.0) + 0.38 * exp(-abs(facade.y) * 5.0);
        s.color *= (1.0 - courtyard * shelter) * mix(float3(1.0), float3(0.96, 0.88, 0.78), courtyard);
        reflected *= 1.0 - shelter;
    }
    Skin skin;
    skin.color = s.color;
    skin.bump = float3(dot(s.lean, p.geometry().tangent().xz), dot(s.lean, p.geometry().bitangent().xz), 1.0); // the ground was laid in many pieces, each with axes of its own
    skin.rough = s.rough;
    skin.sky = mix(0.85, light.r * light.r, here);
    skin.back = mix(0.08, light.g * light.g, here);
    // Outside the local lamp texture, the rectangular street bake stores
    // square-root lantern irradiance in blue. Fade in beyond the shared apron.
    if (connected) {
        float outside = smoothstep(61.0, 65.0, max(abs(q.x), abs(q.y)));
        skin.glow += skin.color * LAMPWARM * (light.b * light.b * 0.30 * lamps(p) * outside);
    }
    skin.glow += reflected;
    skin.floor = true;
    inShade(p, skin);
    return skin;
}
// ---- the street: soil, asphalt and paving from the painted map (custom), light from its own picture (roughness)
[[visible]] void groundSurface(realitykit::surface_parameters p) {
    float3 at = p.geometry().world_position();
    float2 q = at.xz;
    auto clouds = [&](float2 q) { return float2(p.textures().ambient_occlusion().sample(soft, q / 64.0).rg); }; // as in weather: one layer, and three
    bool course = placeOf(p.uniforms().custom_parameter()) >= 1.0; // there the map's place and the light come with the points
    if (!course) { finish(p, street(p, at)); return; }
    float3 k = float3(p.textures().custom().sample(framed, course ? p.geometry().uv0() : (q + float2(240.0, 308.0)) / 561.0).rgb);
    k = k * k * (k * 0.305306 + 0.682171) + k * 0.012523; // the map is a picture, its weights are straight
    float green = course ? p.geometry().uv1().y : 0.0;     // of the whole place, or, below zero, only where the map is all garden
    if (green < 0.0) green = smoothstep(0.92, 0.98, k.g);
    k += float3(0.0, 0.12, 0.10);
    k.g += (0.5 - k.r) * 0.2 * clouds(q * 0.3).x;
    k /= dot(k, float3(1.0));
    float home = course ? 0.0 : (1.0 - smoothstep(55.0, 75.0, length(q))); // the alleys here are paved with stone
    k = mix(k, float3(k.r * 0.12, k.g * 0.55, k.b + k.r * 0.88 + k.g * 0.45), home);
    float near = (1.0 - smoothstep(1.0, 7.0, length((p.uniforms().world_to_view() * float4(at, 1.0)).xyz)));
    float3 soil = float3(p.textures().base_color().sample(tiled, q / 3.6).rgb) * mix(float3(0.82, 0.72, 0.58), float3(0.4, 0.46, 0.24), smoothstep(0.3, 0.7, clouds(q * 0.35).y));
    if (green > 0.0) {
        float3 lawn = mix(float3(0.21, 0.47, 0.11), float3(0.44, 0.58, 0.21), smoothstep(0.42, 0.75, clouds(q * 0.05 + 7.0).y * 0.6 + clouds(q * 0.6).y * 0.4));
        soil = mix(soil, float3(p.textures().base_color().sample(tiled, q / 3.6).rgb) * lawn, green);
    }
    float3 road = float3(p.textures().emissive_color().sample(tiled, q * 0.31).rgb) * 0.62 * (0.8 + 0.35 * clouds(q * 0.23).y);
    float2 w = q * 0.42;
    float3 slab = float3(p.textures().metallic().sample(tiled, w).rgb) * float3(1.22, 1.06, 0.86) * (0.78 + 0.36 * clouds(q * 0.17 + 3.0).y);
    float3 grain = float3(p.textures().base_color().sample(tiled, q * 1.9).rgb);
    slab *= mix(1.0, 0.55 + dot(grain, float3(0.30)), 0.5 + 0.4 * near); // each stone is worn in its own way
    slab *= 0.86 + 0.28 * chance(floor(w * float2(10.0, 5.0)));
    float3 n = bumpFrom(float3(p.textures().normal().sample(tiled, w).rgb), 1.3 * k.b);
    n += float3(grain.rg - grain.gb, 0.0) * 0.5 * near;
    float4 light = float4(p.textures().roughness().sample(framed, q / 124.0 + 0.5));
    float here = step(max(abs(q.x), abs(q.y)), 61.5);
    Skin s;
    s.color = soil * k.g + road * k.r + slab * k.b;
    s.bump = n;
    s.rough = mix(0.93, 0.78, k.b);
    s.sky = mix(0.85, light.r * light.r, here);
    s.back = mix(0.08, light.g * light.g, here);
    if (course) { s.sky = p.geometry().color().a; s.back = p.geometry().uv1().x; }
    finish(p, s);
}

// ---- the hills beyond
[[visible]] void hillSurface(realitykit::surface_parameters p) {
    float2 q = p.geometry().world_position().xz;
    auto many = [&](float2 q) { return float(p.textures().custom().sample(soft, q / 64.0).g); };
    float a = many(q * 0.004), b = many(q * 0.021 + 5.0), e = many(q * 0.09);
    Skin s;
    s.color = mix(float3(0.40, 0.35, 0.25), float3(0.55, 0.48, 0.36), b);
    s.color = mix(s.color, float3(0.11, 0.14, 0.075), smoothstep(0.44, 0.6, a * 0.6 + b * 0.25 + e * 0.22)) * (0.75 + 0.5 * e);
    s.rough = 1.0;
    s.smooth = true;
    finish(p, s);
}

// ---- small things
// How far away the cat is. The roaming writes it into the last digits of the near plane, the one number of the eye that every surface is told; a course and the sun's shadows have none
static float catAway(realitykit::surface_parameters p) {
    float4x4 lens = p.uniforms().view_to_projection();
    float away = (lens[3][2] - 0.05) * 100000.0;
    return lens[2][3] < -0.5 && away > 0.1 && away < 20.0 ? away : 0.0;
}
// Dots that lie evenly, for what fades: neighbours differ as much as they can
static float grain(realitykit::surface_parameters p) { return fract(52.9829189 * fract(dot(floor(p.geometry().screen_position().xy), float2(0.06711056, 0.00583715)))); }
// What stands between the eye and the cat opens up softly, so that nothing ever hides it. `wide`: how far around the cat, in metres. `near`: what is closer to the eye than this opens too. `reach`: how far it opens where no cat is told. `low`: how far below the middle of the picture it still does
static bool opens(realitykit::surface_parameters p, float wide, float near, float reach, float low) {
    float cat = catAway(p);
    if (cat > 0.0) reach = cat;
    if (reach == 0.0) return false;
    float3 seen = (p.uniforms().world_to_view() * float4(p.geometry().world_position(), 1.0)).xyz;
    float2 beside = seen.xy / max(-seen.z, 0.01) * reach;
    float far = length(seen), before = max((cat > 0.0 ? smoothstep(cat - 0.15, cat + 0.05, far) : smoothstep(reach - 0.5, reach, far)), smoothstep(low * 0.7, low, -beside.y));
    float stays = smoothstep(near * 0.5833333, near, far) * max(before, smoothstep(wide, wide * 2.0, length(beside)));
    return grain(p) >= stays;
}
static bool thingOpens(realitykit::surface_parameters p) { return opens(p, 0.24, 0.5, 0.0, 0.46); } // a pot, a post, a pipe; what the cat stands on stays
// What may open hides nothing from the chip. So each comes twice, and what is too far from the eye to open wears the one that cannot (World.letOpen)
#define OPENS(thing, test) \
    [[visible]] void thing##Surface(realitykit::surface_parameters p) { if (test) discard_fragment(); thing##Dots(p); } \
    [[visible]] void thing##Whole(realitykit::surface_parameters p) { thing##Dots(p); }
static void plainDots(realitykit::surface_parameters p) {
    Skin s = lit(p, tint(p)); s.smooth = true; s.rough = 0.62;
    float shine = p.geometry().uv1().y;
    s.glow = s.color * lamps(p) * (shine > 1.5 ? float3(9.0, 8.6, 7.8) : shine * float3(5.0, 3.6, 2.2)); // a lamp, lit as the sun sets; 2 is a white one
    finish(p, s);
}
OPENS(plain, thingOpens(p))
// What something polished mirrors in a lane: the sky over the roofs, house beside house, and the road. The light that RealityKit brings back knows the sky alone,
// the same on every side, and in that a parked car looks like clay.
static float3 laneAround(float3 r, float3 at, float day) {
    float round = atan2(r.x, r.z) * 2.6 + dot(at.xz, float2(0.06, 0.05)), house = floor(round), roof = 0.32 + 0.22 * chance(float2(house, 3.0));
    float3 sky = mix(float3(0.62, 0.74, 0.88), float3(0.18, 0.32, 0.62), smoothstep(0.3, 1.0, r.y));
    float3 wall = float3(0.40, 0.33, 0.24) * (0.55 + 0.6 * chance(float2(house, 7.0))), road = float3(0.17, 0.16, 0.15);
    float3 seen = mix(road, mix(wall, sky, smoothstep(roof - 0.02, roof + 0.02, r.y)), smoothstep(-0.06, 0.02, r.y));
    return mix(DUSK + seen * 0.015, seen, day);
}
// feathers that lie on each other like tiles, for the birds that tools/sculpt.py makes. uv0: the row and the place in it; uv1: how clear they are, and how wet it shines
static void plumageDots(realitykit::surface_parameters p) {
    float2 q = p.geometry().uv0(), how = p.geometry().uv1();
    float row = floor(q.x), at = fract(q.x), side = fract(q.y + 0.5 * fmod(abs(row), 2.0)) - 0.5;
    float tip = at + side * side * 1.6;                                     // how far along its feather a dot is; past the tip the next row begins
    float shade = tip < 1.0 ? tip : tip - 1.0, vane = noise(float2(side * 46.0, q.x * 3.0)) - 0.5;
    Skin s = lit(p, tint(p));
    float down = noise(float2(q.y * 9.0, q.x * 2.2)) - 0.5;
    s.color *= 1.0 + how.x * (0.34 * (0.5 - shade) + 0.20 * vane - 0.20 * (1.0 - smoothstep(0.0, 0.30, shade))) + 0.22 * down * (1.0 - smoothstep(0.3, 0.6, how.y));
    s.color = mix(s.color, float3(0.22, 0.26, 0.31), smoothstep(0.75, 1.0, how.y) * smoothstep(0.25, 0.95, p.geometry().normal().y) * 0.7); // the sky in an eye
    s.rough = mix(0.58, 0.14, saturate(how.y));
    s.smooth = true;
    float polish = smoothstep(0.45, 0.75, how.y);
    if (polish > 0.0) {
        float3 v = p.geometry().view_direction(), n = normalize(p.geometry().normal());
        s.glow = laneAround(reflect(-v, n), p.geometry().world_position(), day(p)) * (0.16 + 0.84 * fifth(1.0 - saturate(dot(n, v)))) * polish * mix(0.4, 1.0, s.sky); // more than lacquer gives back by the book: a lane is brighter than our numbers for it
    }
    finish(p, s);
}
OPENS(plumage, thingOpens(p)) // also a parked car
static void metalDots(realitykit::surface_parameters p) { Skin s = lit(p, tint(p)); s.smooth = true; s.rough = 0.42; s.metal = 0.7; finish(p, s); }
OPENS(metal, thingOpens(p))
[[visible]] void glassSurface(realitykit::surface_parameters p) {
    Skin s = lit(p, float3(0.02, 0.025, 0.03)); s.smooth = true; s.rough = 0.06;
    float3 lamp = float3(1.0, 0.60, 0.27) * step(0.45, chance(floor(p.geometry().world_position() * 0.42) + 3.0)) * 0.55; // in the evening somebody is home
    if (placeOf(p.uniforms().custom_parameter()) < 1.0) {
        s.sky = mirrored(p); // the light worked out ahead finds no sky deep in a window, and without a sky nothing comes back from the pane: a black hole
        float2 at = p.geometry().uv0();
        float number = floor(at.x), x = at.x - number;
        if (number > 0.5) { // from tools/panes.py: which window, how far across it and how far up. All of it is lit, or none, and half of them have a curtain
            float who = chance(float2(number * 0.137, 0.71)), apart = fract(who * 311.0) * 0.45 - 0.12, side = 0.5 - abs(x - 0.5);
            float cloth = step(0.5, fract(who * 57.0)) * fall(0.49, 0.51, side + apart), fold = 0.82 + 0.18 * sin(x * 55.0 + who * 40.0);
            s.color = mix(s.color, float3(0.21, 0.195, 0.165) * fold, cloth);
            lamp = step(0.45, who) * mix(float3(1.0, 0.60, 0.27) * 0.55 * smoothstep(-0.6, 0.8, at.y), float3(1.0, 0.72, 0.42) * 0.5 * fold, cloth);
        }
    }
    s.glow = lamp * lamps(p);
    finish(p, s);
}
// the lakes and the brooks of a park: still, dark green water that mirrors the sky, and more of it the further one looks
[[visible]] void waterSurface(realitykit::surface_parameters p) {
    float2 q = p.geometry().world_position().xz;
    float t = p.uniforms().time(), far = length((p.uniforms().world_to_view() * float4(p.geometry().world_position(), 1.0)).xyz);
    auto many = [&](float2 q) { return float2(p.textures().custom().sample(soft, q / 64.0).rg) - 0.5; };
    float2 wave = many(q * 1.7 + t * float2(0.5, 0.32)) + many(q.yx * 3.9 - t * float2(0.6, -0.45)) * 0.7;
    Skin s = lit(p, mix(float3(0.030, 0.046, 0.026), float3(0.058, 0.066, 0.036), many(q * 0.16).y + 0.5));
    s.bump = normalize(float3(wave.x, -wave.y, 0.0) * 0.16 / (1.0 + far * 0.03) + float3(0.0, 0.0, 1.0));
    s.rough = 0.05 + min(far * 0.0012, 0.12);
    finish(p, s);
}
// ---- grass and reeds: each blade is a triangle, darker at its root. The low sun shines through it. uv1.y is how high above the root
[[visible]] void grassSurface(realitykit::surface_parameters p) {
    Skin s = lit(p, tint(p));
    float through = cube(max(dot(-p.geometry().view_direction(), sunDirOf(p.uniforms().custom_parameter())), 0.0));
    s.glow = s.color * float3(1.5, 1.2, 0.5) * (0.06 + through * 0.4) * s.sky * day(p);
    s.rough = 0.8;
    s.smooth = true;
    finish(p, s);
}
[[visible]] void grassWind(realitykit::geometry_parameters p) {
    float t = p.uniforms().time(), high = p.geometry().uv1().y;
    float3 at = p.geometry().world_position();
    float gust = 0.5 + 0.5 * sin(t * 0.5 - at.x * 0.09 + at.z * 0.05), a = t * 2.1 - at.x * 0.6 + at.z * 0.35; // gusts cross the meadow
    p.geometry().set_world_position_offset(float3(1.0, 0.0, 0.45) * high * (0.05 + 0.13 * gust + 0.07 * sin(a) + 0.02 * sin(a * 3.3 + at.x * 5.0)));
}
static void propDots(realitykit::surface_parameters p) {
    Skin s = lit(p, float3(p.textures().base_color().sample(tiled, p.geometry().uv0()).rgb) * tint(p));
    s.rough = 0.7;
    s.smooth = true;
    finish(p, s);
}
OPENS(prop, thingOpens(p))
static void barkDots(realitykit::surface_parameters p) {
    float2 uv = p.geometry().uv0() * float2(3.0, 1.0);
    float3 c = float3(p.textures().base_color().sample(tiled, uv).rgb);
    Skin s = lit(p, float3(0.125, 0.107, 0.088) * (0.2 + dot(c, float3(0.85))));
    s.bump = bumpFrom(float3(p.textures().normal().sample(tiled, uv).rgb), 2.4);
    finish(p, s);
}
OPENS(bark, opens(p, 0.35, 1.2, 1.4, 100.0))
static void woodDots(realitykit::surface_parameters p) {
    float2 uv = p.geometry().uv0().yx;
    float3 c = float3(p.textures().base_color().sample(tiled, uv).rgb);
    Skin s = lit(p, tint(p) * (0.45 + dot(c, float3(0.42)))); // old paint over wood
    s.bump = bumpFrom(float3(p.textures().normal().sample(tiled, uv).rgb), 0.8);
    s.rough = 0.72;
    finish(p, s);
}

[[visible]] void woodSurface(realitykit::surface_parameters p) { woodDots(p); }
// Allow extra clearance below the cat for paws and tail behind a market counter.
[[visible]] void shopWoodSurface(realitykit::surface_parameters p) {
    if (opens(p, 0.38, 0.5, 0.0, 0.66)) discard_fragment();
    woodDots(p);
}

// ---- leaves: they let the low sun through, and the wind moves them
[[visible]] void leafSurface(realitykit::surface_parameters p) {
    half4 c = p.textures().base_color().sample(tiled, p.geometry().uv0());
    if (c.a < CUT || opens(p, 0.6, 1.2, 2.4, 100.0)) discard_fragment();
    Skin s = lit(p, float3(c.rgb) * tint(p));
    float through = cube(max(dot(-p.geometry().view_direction(), sunDirOf(p.uniforms().custom_parameter())), 0.0));
    s.glow = s.color * float3(1.7, 1.15, 0.6) * (0.08 + through * 0.45) * s.sky * day(p);
    s.rough = 0.86;
    s.smooth = true;
    finish(p, s);
}
[[visible]] void leafWind(realitykit::geometry_parameters p) {
    float t = p.uniforms().time();
    float3 at = p.geometry().world_position();
    float a = t * 1.35 + at.x * 0.22 + at.z * 0.27, gust = 0.55 + 0.45 * sin(t * 0.37 + at.x * 0.03), flutter = sin(t * 7.0 + dot(at, float3(5.0, 3.0, 4.0)));
    float3 sway = float3(sin(a) + 0.4 * sin(a * 2.7 + at.y * 2.0), 0.25 * sin(a * 1.9 + at.x), cos(a * 0.9) + 0.4 * sin(a * 3.1 + at.x * 2.0));
    float held = 1.0 - p.geometry().uv1().y; // a plant in a pot and ivy on a wall hardly move, a tree does (tools/green.py)
    p.geometry().set_world_position_offset((sway * 0.05 + float3(flutter, flutter * 0.6, -flutter) * 0.012) * gust * held);
}

// ---- feathers: white on their sheet, coloured by the points. The low sun shines through the wings
[[visible]] void featherSurface(realitykit::surface_parameters p) {
    half4 c = p.textures().base_color().sample(tiled, p.geometry().uv0());
    if (c.a < CUT) discard_fragment();
    Skin s = lit(p, float3(c.rgb) * tint(p));
    float through = max(dot(-p.geometry().normal(), sunDirOf(p.uniforms().custom_parameter())), 0.0);
    s.glow = s.color * float3(1.3, 0.95, 0.62) * (0.04 + 0.18 * through) * s.sky * day(p); // less wash: the white dove was a blob against the sky
    s.rough = 0.8;
    s.smooth = true;
    finish(p, s);
}

// ---- cloth and signs: their pictures are on one sheet of the place. uv1.y is how far a point of a cloth is from where it hangs
[[visible]] void clothSurface(realitykit::surface_parameters p) {
    float2 uv = p.geometry().uv0();
    float3 c = float3(p.textures().base_color().sample(framed, uv).rgb);
    float2 w = uv * float2(4.0, 8.0) * 120.0;
    float threads = 0.06 * (1.0 - smoothstep(0.15, 0.4, max(fwidth(w.x), fwidth(w.y)))); // seen from a hand away only, further off they would draw rings
    Skin s = lit(p, c * tint(p) * (0.94 + threads * sin(w.x * 6.2832) * sin(w.y * 6.2832)));
    float through = max(dot(-p.geometry().normal(), sunDirOf(p.uniforms().custom_parameter())), 0.0); // the sun shines through it
    s.glow = s.color * float3(1.3, 0.95, 0.6) * (0.05 + 0.4 * through) * s.sky * day(p);
    s.smooth = true;
    finish(p, s);
}
// Shared vermilion wool. Reduce sheen in the creases, leaving a soft rim on grazing fibers.
static Skin wool(realitykit::surface_parameters p, float yarn, float folds) {
    float3 n = p.geometry().normal();
    float rim = cube(1.0 - saturate(abs(dot(n, p.geometry().view_direction()))));
    Skin s;
    s.color = float3(0.37, 0.021, 0.011) * yarn * folds;
    s.sky = 0.90;
    s.back = 0.15;
    s.rough = 0.84;
    s.smooth = true;
    float through = max(dot(-n, sunDirOf(p.uniforms().custom_parameter())), 0.0);
    s.glow = (s.color * (0.05 + through * 0.28) + float3(0.041, 0.013, 0.006) * rim) * mix(0.16, 1.0, day(p));
    return s;
}

// Sample the same four-texels-per-metre lantern bake on moving fur and wool.
// The upper coat catches direct light. Reduce spill above the stalls.
static float3 marketLamp(realitykit::surface_parameters p) {
    float3 at = p.geometry().world_position();
    float factor = lanesLit(p.uniforms().custom_parameter()) *
        smoothstep(61.0, 65.0, max(abs(at.x), abs(at.z))) * (1.0 - smoothstep(3.0, 6.0, at.y));
    if (factor <= 0.0) return float3(0.0);
    float2 uv = (at.xz + float2(166.0, 298.0)) / float2(224.0, 354.0);
    float strength = float(p.textures().roughness().sample(framed, uv, level(0.5)).b);
    float facing = smoothstep(-0.7, 0.85, p.geometry().normal().y);
    return LAMPWARM * (factor * strength * strength * (0.14 + 0.39 * facing));
}

// the hero's cape: red wool with a golden hem
[[visible]] void capeSurface(realitykit::surface_parameters p) {
    float2 uv = p.geometry().uv0();
    float hem = max(smoothstep(0.90, 0.92, abs(uv.x * 2.0 - 1.0)) * (1.0 - smoothstep(0.96, 0.98, abs(uv.x * 2.0 - 1.0))), smoothstep(0.935, 0.945, uv.y) * (1.0 - smoothstep(0.972, 0.982, uv.y)));
    // Fade subpixel threads instead of letting the weave sparkle during camera movement.
    float2 frequency = float2(199.0, 302.0);
    float2 footprint = fwidth(uv) * frequency;
    float visibility = 1.0 - smoothstep(1.0, 3.14, max(footprint.x, footprint.y));
    float weave = 0.94 + visibility * 0.19 * sin(uv.x * frequency.x) * sin(uv.y * frequency.y);
    float pleat = cos((uv.x * 2.0 - 1.0) * 10.0 + 2.4 * uv.y);
    Skin s = wool(p, weave, 0.83 + 0.21 * pleat + 0.11 * (noise(uv * float2(44, 71)) - 0.5));
    // Narrow double-stitched border with the dye showing through the threads.
    float stitch = 0.61 + 0.28 * visibility * sin(uv.y * 174.0 + uv.x * 105.0);
    s.color = mix(s.color, float3(0.68, 0.26, 0.048) * weave, hem * stitch);
    s.rough = mix(s.rough, 0.61, hem);
    s.glow += s.color * marketLamp(p);
    finish(p, s);
}
[[visible]] void clothWind(realitykit::geometry_parameters p) {
    float t = p.uniforms().time(), loose = p.geometry().uv1().y;
    float3 at = p.geometry().world_position();
    float a = t * 1.7 + at.x * 0.8 + at.z * 0.9, gust = 0.5 + 0.5 * sin(t * 0.43 + at.x * 0.05);
    p.geometry().set_world_position_offset(p.geometry().normal() * (sin(a) * 0.16 + sin(a * 2.3 + at.y * 3.0) * 0.05) * loose * gust);
}
[[visible]] void signSurface(realitykit::surface_parameters p) {
    Skin s = lit(p, float3(p.textures().base_color().sample(framed, p.geometry().uv0()).rgb));
    s.smooth = true;
    s.rough = 0.6;
    finish(p, s);
}

// ---- the small city of the map screen. All of its light was worked out ahead (tools/city.cpp), and it comes out of the haze at its edges
[[visible]] void citySurface(realitykit::surface_parameters p) {
    float4 c = float4(p.geometry().color());
    bool land = p.geometry().uv1().x > 0.5;
    float3 light = (land ? float3(p.textures().base_color().sample(framed, p.geometry().uv0()).rgb) : c.rgb * c.rgb) * 2.5;
    p.surface().set_base_color(half3(0));
    p.surface().set_metallic(half(1.0));
    p.surface().set_emissive_color(half3(mix(HAZE, light, c.a)));
}

// ---- a soft ball of light: flames, sparks, the shine of what is looked for. custom_parameter: its colour and strength
[[visible]] void glowSurface(realitykit::surface_parameters p) {
    float4 light = p.uniforms().custom_parameter();
    float facing = saturate(dot(normalize(p.geometry().normal()), normalize(p.geometry().view_direction())));
    p.surface().set_emissive_color(half3(light.rgb));
    p.surface().set_opacity(half(saturate(facing * facing * facing * light.w)));
}

// ---- people. The limbs move here; the first texture number says which one a point belongs to: 0 trunk, 1 head, 2/3 left arm, 4/5 right arm, 6/7 left leg, 8/9 right leg.
// custom_parameter: x where in the step the legs are, y how far they step, z a wave of the hand and twice how far of 31 the whole person has faded, w turn of the head. As LIMBS in people.js
static float3 spinX(float3 v, float a) { float c = cos(a), s = sin(a); return float3(v.x, v.y * c - v.z * s, v.y * s + v.z * c); }
static float3 spinY(float3 v, float a) { float c = cos(a), s = sin(a); return float3(v.x * c + v.z * s, v.y, v.z * c - v.x * s); }
static float3 spinZ(float3 v, float a) { float c = cos(a), s = sin(a); return float3(v.x * c - v.y * s, v.x * s + v.y * c, v.z); }
static float3 limb(float3 v, float place, float l, float4 pose, float t) { // place: 1 for a point of a grown person, less for a child's, 0 for a direction
    float ph = pose.x, st = pose.y, wave = pose.z;
    if (l > 0.5 && l < 1.5) { float3 o = float3(0.0, 1.5, 0.02) * place; v = spinY(v - o, pose.w) + o; }
    else if (l > 1.5 && l < 5.5) {
        bool right = l > 3.5;
        float side = right ? 1.0 : -1.0, k = right ? wave : 0.0;
        float3 shoulder = float3(side * 0.145, 1.37, 0.012) * place, elbow = float3(side * 0.196, 1.125, 0.012) * place;
        float up = mix(-side * sin(ph) * 0.42 * st, 2.75, k), bend = mix(0.12 + st * (0.22 + 0.16 * max(0.0, -side * sin(ph))), 0.35, k);
        if (fmod(l, 2.0) > 0.5) { v = spinX(v - elbow, bend); if (right) v = spinZ(v, sin(t * 8.0 + ph) * 0.45 * wave); v += elbow; }
        v = spinX(v - shoulder, up) + shoulder;
    }
    else if (l > 5.5) {
        float a = ph + (l < 7.5 ? 0.0 : 3.14159);
        float3 hip = float3(0.0, 0.9, 0.0) * place, knee = float3(0.0, 0.5, 0.004) * place;
        if (fmod(l, 2.0) > 0.5) v = spinX(v - knee, -(0.06 + 0.85 * max(0.0, cos(a))) * st) + knee;
        v = spinX(v - hip, sin(a) * 0.42 * st) + hip;
    }
    if (l < 5.5) v = spinY(v, sin(ph) * 0.07 * st); // the shoulders turn against the legs
    if (l < 5.5 && place > 0.0) { // the trunk is alive too: it rolls and sways with the step, and breathes at rest
        float3 hip = float3(0.0, 0.9, 0.0) * place;
        v = spinZ(v - hip, sin(ph) * 0.045 * st) + hip;
        v.x += place * 0.02 * sin(ph) * st;
        v.y += place * 0.008 * sin(t * 1.6 + ph) * (1.0 - st);
    }
    v.y -= place * 0.03 * st * abs(sin(ph));
    return v;
}
[[visible]] void personLimbs(realitykit::geometry_parameters p) {
    float4 pose = p.uniforms().custom_parameter();
    pose.z = fmod(pose.z, 2.0);
    float t = p.uniforms().time(), tag = p.geometry().uv1().y + 0.5, size = tag > 65536.0 ? 0.72 : 1.0; // a child is marked by one more bit
    tag = fmod(tag, 65536.0);
    float k = floor(tag / 1024.0) / 63.0, second = floor(fmod(tag, 1024.0) / 32.0), first = floor(fmod(tag, 32.0));
    float3 v = p.geometry().model_position(), n = p.geometry().normal(), to = limb(v, size, first, pose, t), up = limb(n, 0.0, first, pose, t);
    if (k > 0.0) { to = mix(to, limb(v, size, second, pose, t), k); up = mix(up, limb(n, 0.0, second, pose, t), k); }
    p.geometry().set_model_position_offset(to - v);
    p.geometry().set_normal(normalize(up));
}
// skin, cloth, hair, shoes, eyes and knitting (tools/people.py). uv0: side and height on the resting body
// Decode light packed by PeopleBodies alongside the animation pose.
static float4 hourOf(realitykit::surface_parameters p) { return float4(p.material_constants().roughness_scale(), 1.0, 1.0, 1.0 + (2200000.0 + floor(p.material_constants().metallic_scale() * 900.0) + 50.0) / 3600000.0); }
[[visible]] void personSurface(realitykit::surface_parameters p) {
    if (grain(p) < floor(p.uniforms().custom_parameter().z / 2.0) / 31.0) discard_fragment(); // stands between the eye and the cat
    float2 q = p.geometry().uv0();
    float kind = p.geometry().uv1().x + 0.5;
    float3 n = p.geometry().normal(), c = tint(p);
    Skin s;
    s.sky = p.geometry().color().a * (0.62 + 0.38 * smoothstep(-0.6, 0.6, n.y));
    s.smooth = true;
    s.rough = 0.9;
    if (kind < 1.0) { // blood under the skin: the edge of the light is warm
        s.rough = 0.52;
        float edge = dot(n, SUN);
        s.glow = c * float3(0.85, 0.22, 0.12) * 0.16 * smoothstep(-0.35, 0.05, edge) * (1.0 - smoothstep(0.05, 0.5, edge)) * s.sky * daylightOf(hourOf(p));
        c *= 1.0 + 0.10 * (noise(q * 260.0) - 0.5);
    }
    else if (kind < 2.0) c *= 0.93 + 0.14 * noise(float2(q.x * 900.0, q.y * 320.0)) + 0.06 * (noise(q * 14.0) - 0.5);
    else if (kind < 3.0) { float hair = noise(float2(q.x * 620.0 + 9.0 * noise(q * 30.0), q.y * 60.0)); c *= 0.62 + 0.76 * hair; s.rough = 0.66; }
    else if (kind < 4.0) s.rough = 0.42;
    else if (kind < 5.0) {
        float r = length(float2(abs(q.x) - 0.0305, q.y - 1.6185));
        c = mix(c * (0.7 + 0.8 * smoothstep(0.0025, 0.0055, r)), float3(0.70, 0.66, 0.62), smoothstep(0.0056, 0.0064, r));
        c *= smoothstep(0.0022, 0.0029, r) * (1.0 - 0.45 * smoothstep(0.0, 0.007, q.y - 1.6185));
        c += float3(0.55) * (1.0 - smoothstep(0.0008, 0.0014, length(float2(abs(q.x) - 0.0322, q.y - 1.6208)))); // a spark of the sky
        s.rough = 0.12;
    }
    else if (kind < 6.0) c *= 0.80 + 0.4 * abs(sin(q.y * 620.0 + 0.6 * sin(q.x * 1100.0)));
    s.color = c;
    s.back = 0.13 * (1.0 - 0.5 * s.sky);
    float on = p.material_constants().specular_scale();
    s.back *= 1.0 - 0.85 * on;
    finish(p, s, hourOf(p), on);
}
// ---- the mountain gazelle: one skin over twenty-two bones, two of which carry each point. Shapes and bones: tools/gazelles.py
// custom_parameter: x where in the step the legs are, y 0...1 walking, 1...2 walk into gallop, z a leap from stretched 1 to gathered -1, w how low the head is (0...511) * 8 + its turn + 4
static float3 around(float3 v, float3 joint, float place, float a) { return spinX(v - joint * place, a) + joint * place; }
static float3 gazelleBone(float3 v, float place, float bone, float4 pose, float t) {
    float ph = pose.x, run = saturate(pose.y - 1.0) * 0.75, walk = saturate(pose.y) * (1.0 - saturate(pose.y - 1.0)), leap = pose.z, down = floor(pose.w / 8.0) / 511.0, look = fmod(pose.w, 8.0) - 4.0;
    float bow = run * 0.36 * sin(ph + 2.2) - leap * 0.16; // the back bends and stretches in a gallop, chest and loins against each other, and the head stays where it is
    float3 loins = float3(0.0, 0.61, 0.07);
    if (bone < 0.5) return around(v, loins, place, bow * 0.45);
    if (bone < 1.5) return around(v, loins, place, -bow * 0.8);
    if (bone < 4.5) {
        float3 root = float3(0.0, 0.6, -0.25), middle = float3(0.0, 0.735, -0.345), nape = float3(0.0, 0.885, -0.425);
        if (bone > 3.5) { // a head that grazes bites off a mouthful now and then
            v = around(v, nape, place, down * 0.72 + run * 0.2 - bow * 0.25 + 0.07 * sin(t * 2.1 + ph) * down);
            v = spinY(v - nape * place, look * 0.55) + nape * place;
        }
        if (bone > 2.5) { v = around(v, middle, place, -down * 0.36 - run * 0.1); v = spinY(v - middle * place, look * 0.3 * (1.0 - down)) + middle * place; }
        v = around(v, root, place, -down * 1.98 - run * 0.28 - bow * 0.2 + 0.04 * sin(ph * 2.0) * walk);
        return around(spinY(v - root * place, look * 0.25 * (1.0 - down)) + root * place, loins, place, bow * 0.45);
    }
    if (bone < 5.5) return around(around(v, float3(0.0, 0.625, 0.335), place, 0.12 + run * 1.3 + 0.35 * sin(t * 9.0 + ph) * step(0.6, sin(t * 0.9 + ph))), loins, place, -bow * 0.8); // the tail flicks, and stands up in flight
    float leg = floor((bone - 6.0) / 4.0), part = bone - 6.0 - leg * 4.0, side = fmod(leg, 2.0);
    bool fore = leg < 1.5;
    float a = ph + side * 3.1416 + (fore ? 0.0 : 1.7), g = ph + side * 0.45 + (fore ? 0.0 : 2.6);
    float swing = mix(sin(a) * 0.36 * walk, sin(g) * 0.92, run) + leap * (fore ? (leap > 0.0 ? -0.95 : -0.42) : leap > 0.0 ? 0.85 : 0.6);
    float bend = mix(max(0.0, cos(a)) * 0.7 * walk, max(0.0, cos(g)) * 1.4, run) + (fore ? max(0.0, -leap) * 0.95 : max(0.0, -leap) * 0.35);
    if (fore) {
        if (part > 2.5) v = around(v, float3(0.0, 0.078, -0.237), place, bend * 0.6);
        if (part > 1.5) v = around(v, float3(0.0, 0.254, -0.243), place, bend * 1.35);
        if (part > 0.5) v = around(v, float3(0.0, 0.462, -0.212), place, -bend * 0.4);
        return around(around(v, float3(0.0, 0.58, -0.235), place, -swing), loins, place, bow * 0.45);
    }
    if (part > 2.5) v = around(v, float3(0.0, 0.078, 0.321), place, bend * 0.6);
    if (part > 1.5) v = around(v, float3(0.0, 0.3, 0.35), place, -bend * 1.25);
    if (part > 0.5) v = around(v, float3(0.0, 0.445, 0.212), place, bend * 0.8);
    return around(around(v, float3(0.0, 0.575, 0.25), place, -swing), loins, place, -bow * 0.8);
}
[[visible]] void gazelleLimbs(realitykit::geometry_parameters p) {
    float4 pose = p.uniforms().custom_parameter();
    float t = p.uniforms().time(), tag = p.geometry().uv1().y + 0.5, k = floor(tag / 1024.0) / 63.0, second = floor(fmod(tag, 1024.0) / 32.0), first = floor(fmod(tag, 32.0));
    float3 v = p.geometry().model_position(), n = p.geometry().normal(), to = gazelleBone(v, 1.0, first, pose, t), up = gazelleBone(n, 0.0, first, pose, t);
    if (k > 0.0) { to = mix(to, gazelleBone(v, 1.0, second, pose, t), k); up = mix(up, gazelleBone(n, 0.0, second, pose, t), k); }
    p.geometry().set_model_position_offset(to - v);
    p.geometry().set_normal(normalize(up));
}
[[visible]] void gazelleSurface(realitykit::surface_parameters p) {
    float2 uv = p.geometry().uv0();
    float4 made = p.geometry().color();
    float z = uv.x, y = uv.y, x = abs(p.geometry().uv1().x), part = floor(made.r * 255.0 / 40.0 + 0.5);
    z += 0.05 * smoothstep(-0.10, 0.20, z);
    float3 back = float3(0.272, 0.158, 0.082), pale = float3(0.40, 0.262, 0.150), white = float3(0.80, 0.75, 0.66), dark = float3(0.045, 0.029, 0.019), c;
    float hair = noise(float2(z * 150.0 + x * 90.0, y * 420.0 + x * 160.0)) - 0.5, patch = noise(float2(z * 9.0, y * 11.0 + x * 7.0)) - 0.5; // short hair that lies close
    float rough = 0.86, wet = 0.0;
    if (part < 0.5) {
        float yy = y + hair * 0.006 + patch * 0.008;
        // the trunk: brown above, a darker band along the side, white below
        float low = 0.487 + 0.10 * z * z - 0.05 * z, band = (1.0 - smoothstep(0.036, 0.050, x) * (1.0 - smoothstep(0.03, 0.06, abs(z + 0.225)))) * smoothstep(low - 0.004, low + 0.008, yy) * (1.0 - smoothstep(low + 0.030, low + 0.056, yy)) * smoothstep(-0.27, -0.17, z) * (1.0 - smoothstep(0.17, 0.27, z));
        c = mix(pale, back, smoothstep(low + 0.03, low + 0.12, yy));
        float limb = max(smoothstep(0.034, 0.054, x) * (1.0 - smoothstep(0.025, 0.075, abs(z + 0.225))), smoothstep(0.030, 0.050, x) * smoothstep(0.17, 0.235, z)); // shoulder and thigh are brown down to the leg
        c = mix(white, mix(c, mix(pale, back, 0.45), limb), max(limb, smoothstep(low - 0.006, low + 0.010, yy)));
        c = mix(c, dark * 1.5, band * 0.82);
        // the rump: white around the tail, with a thin dark edge
        float rump = z - 0.352 - 0.35 * max(0.0, 0.56 - y) - 0.75 * max(0.0, x - 0.022) - max(0.0, y - 0.615) * 0.6;
        c = mix(c, dark * 2.6, 0.55 * smoothstep(-0.016, -0.004, rump) * (1.0 - smoothstep(0.000, 0.010, rump)) * smoothstep(0.42, 0.47, y));
        c = mix(c, white, smoothstep(0.000, 0.012, rump) * smoothstep(0.38, 0.42, y));
        // the neck: brown all round, a paler throat
        float neck = smoothstep(0.0, 0.05, -(z + 0.255) - (0.60 - y) * 0.5), throat = -(z + 0.255) - (y - 0.585) * 0.52;
        c = mix(c, mix(mix(back, pale, 0.25), white * 0.93, smoothstep(0.020, 0.052, throat + hair * 0.01)), neck * smoothstep(0.55, 0.60, y));
        // legs: brown outside, white inside
        float leg = 1.0 - smoothstep(0.42, 0.50, y), outside = smoothstep(-0.010, 0.006, x - 0.0575 + hair * 0.004);
        c = mix(c, mix(white * 0.95, mix(pale, back, 0.35), outside), leg);
        c = mix(c, back * 0.8, leg * (1.0 - smoothstep(0.0, 0.02, abs(y - 0.262))) * step(z, 0.0) * 0.5 * outside); // the tuft at the knee
        // the head: a brown blaze, two white stripes from the eyes to the nose, a dark line beside each, white below
        float head = smoothstep(-0.022, 0.024, -(z + 0.424) + (y - 0.90) * 0.35 + hair * 0.01) * smoothstep(0.80, 0.83, y);
        if (head > 0.0) {
            float down = saturate((-z - 0.49) / 0.10), ridge = y - (0.950 - down * 0.066), wide = mix(0.030, 0.0125, down);
            float3 h = mix(back * float3(1.15, 0.92, 0.75), back, smoothstep(0.0, 0.3, down));
            float stripe = smoothstep(wide * 0.62, wide * 0.74, x) * (1.0 - smoothstep(wide * 1.02, wide * 1.15, x + max(0.0, -ridge - 0.02) * 0.5)) * (1.0 - smoothstep(-0.492, -0.478, z));
            h = mix(h, white, stripe * 0.92);
            float line = -ridge - mix(0.026, 0.014, down);
            h = mix(h, dark * 1.8, 0.85 * smoothstep(0.0, 0.004, line) * (1.0 - smoothstep(0.009, 0.014, line)) * (1.0 - smoothstep(-0.508, -0.496, z)));
            h = mix(h, mix(pale, back, 0.4), smoothstep(-0.505, -0.485, z) * smoothstep(0.026, 0.032, x));
            h = mix(h, white, smoothstep(0.018, 0.030, line - 0.022 * smoothstep(-0.52, -0.46, z) + hair * 0.004));
            h = mix(h, dark * 1.6, 0.8 * (1.0 - smoothstep(0.006, 0.014, length(float2(x, (z + 0.558) * 0.8)))) * step(0.875, y)); // the spot above the nose
            float ring = length(float2(z + 0.4965, (y - 0.9205) * 1.12));
            h = mix(h, dark * 0.8, (1.0 - smoothstep(0.0115, 0.0195, ring)) * step(0.022, x));
            float nose = 1.0 - smoothstep(-0.603, -0.596, z);
            h = mix(h, dark * 0.6, nose * smoothstep(0.858, 0.863, y)); wet = nose;
            c = mix(c, h, head);
        }
        c = mix(c, dark, (1.0 - smoothstep(0.545, 0.60, y)) * smoothstep(0.405, 0.412, z) * (1.0 - smoothstep(0.016, 0.02, x)) * step(0.46, y)); // the black end of the tail
        c *= 1.0 + hair * 0.34 + patch * 0.10;
    }
    else if (part < 1.5) { float3 up = p.geometry().normal(); c = mix(float3(0.016, 0.008, 0.005), float3(0.20, 0.24, 0.29), smoothstep(0.25, 0.95, up.y) * 0.7); wet = 1.0; } // the sky in a wet dark eye
    else if (part < 2.5) { c = float3(0.034, 0.026, 0.021) * (0.8 + 0.6 * smoothstep(0.0, 0.03, y)); rough = 0.45; }
    else if (part < 4.5) { c = float3(0.070, 0.056, 0.044) * (part < 3.5 ? 0.7 + 0.5 * smoothstep(0.96, 1.18, y) : 1.0); rough = 0.55; }
    else c = mix(pale, back, 0.45) * (1.0 + hair * 0.3);
    Skin s;
    s.color = c;
    s.sky = made.a * (0.62 + 0.38 * smoothstep(-0.6, 0.6, p.geometry().normal().y));
    s.back = 0.13 * (1.0 - 0.5 * s.sky);
    s.rough = mix(rough, 0.12, wet);
    s.smooth = true;
    finish(p, s, float4(1.0, 1.0, 1.0, DAY_LOOK), 0.0); // a pose, not the hour: the baked afternoon
}

// ---- the big animals of the zoo: the same bones as the gazelle, with joints of their own. Shapes: tools/beasts.py
// custom_parameter: x where in the step the legs are, y how much it walks, z the elephant's trunk from hanging 0 to raised 1, w how low the head is (0...511) * 8 + its turn + 4
// for each kind, as height and place along the body: neck, middle of the neck, nape, tail; fore: shoulder, elbow, wrist, foot; hind: hip, knee, hock, foot
constant float2 JOINTS[60] = {
    float2(1.85, -0.95), float2(1.95, -1.20), float2(2.00, -1.30), float2(1.80, 1.26), float2(1.65, -0.60), float2(1.02, -0.62), float2(0.56, -0.60), float2(0.14, -0.61), float2(1.55, 0.78), float2(0.98, 0.72), float2(0.52, 0.92), float2(0.14, 0.90),
    float2(2.55, -0.62), float2(3.45, -1.10), float2(4.18, -1.42), float2(2.32, 0.87), float2(2.30, -0.50), float2(1.62, -0.53), float2(1.02, -0.54), float2(0.24, -0.54), float2(2.05, 0.58), float2(1.50, 0.58), float2(0.98, 0.82), float2(0.24, 0.76),
    float2(1.05, -0.42), float2(1.34, -0.74), float2(1.54, -0.92), float2(1.12, 0.69), float2(1.00, -0.42), float2(0.68, -0.40), float2(0.42, -0.41), float2(0.12, -0.41), float2(1.02, 0.46), float2(0.70, 0.40), float2(0.47, 0.60), float2(0.12, 0.54),
    float2(1.20, -0.75), float2(1.12, -1.00), float2(1.05, -1.20), float2(1.30, 1.13), float2(1.10, -0.60), float2(0.64, -0.60), float2(0.37, -0.58), float2(0.12, -0.59), float2(1.05, 0.72), float2(0.66, 0.68), float2(0.42, 0.84), float2(0.12, 0.80),
    float2(0.91, -0.10), float2(1.08, -0.26), float2(1.385, -0.20), float2(0.90, 0.17), float2(0.80, 0.03), float2(0.70, 0.03), float2(0.42, 0.055), float2(0.03, 0.03), float2(0.80, 0.03), float2(0.70, 0.03), float2(0.42, 0.055), float2(0.03, 0.03)};
constant float4 BOWS[5] = {float4(-0.12, -0.05, 0.10, 0.24), float4(-0.50, -0.25, 0.45, 0.27), float4(-1.45, -0.30, 0.62, 0.40), float4(-0.42, -0.10, 0.22, 0.27), float4(-1.55, -0.85, 0.35, 0.30)}; // how far neck, middle and nape bend to eat, and how far the legs swing
static float3 bent(float3 v, float2 joint, float place, float a) { return around(v, float3(0.0, joint.x, joint.y), place, a); }
static float3 beastBone(float3 v, float place, float bone, float4 pose, float t, int kind) {
    if (bone < 1.5) return v;
    int j = kind * 12;
    float4 bow = BOWS[kind];
    float ph = pose.x, walk = pose.y, down = floor(pose.w / 8.0) / 511.0, look = fmod(pose.w, 8.0) - 4.0;
    if (bone > 21.5 || bone < 4.5) {
        if (bone > 21.5) { // the trunk curls more and more towards its tip, and is never quite still
            float up = pose.z, sway = 0.10 * sin(t * 0.9 + ph), curl = up * 0.95 + sway + down * 0.18 * sin(t * 1.3 + ph * 2.0);
            if (bone > 23.5) v = around(v, float3(0.0, 0.70, -2.07), place, curl * 1.2 - 0.3 * down);
            if (bone > 22.5) v = around(v, float3(0.0, 1.22, -2.05), place, curl);
            v = around(v, float3(0.0, 1.75, -1.92), place, curl * 0.8);
        }
        if (bone > 3.5) { v = bent(v, JOINTS[j + 2], place, down * bow.z + 0.03 * sin(t * 2.1 + ph) * down); float3 n = float3(0.0, JOINTS[j + 2].x, JOINTS[j + 2].y); v = spinY(v - n * place, look * 0.45) + n * place; }
        if (bone > 2.5) v = bent(v, JOINTS[j + 1], place, down * bow.y);
        v = bent(v, JOINTS[j], place, down * bow.x + 0.03 * sin(ph * 2.0) * walk);
        float3 n = float3(0.0, JOINTS[j].x, JOINTS[j].y);
        return spinY(v - n * place, look * 0.25 * (1.0 - down)) + n * place;
    }
    if (bone < 5.5) { float3 n = float3(0.0, JOINTS[j + 3].x, JOINTS[j + 3].y); return kind == 4 ? v : spinZ(v - n * place, 0.22 * sin(t * 1.7 + ph)) + n * place; }
    float leg = floor((bone - 6.0) / 4.0), part = bone - 6.0 - leg * 4.0, side = fmod(leg, 2.0);
    bool fore = leg < 1.5;
    int k = j + (fore ? 4 : 8);
    float a = ph + side * 3.1416 + (fore ? 0.0 : kind == 1 ? 0.5 : 1.6), swing = sin(a) * bow.w * walk, bend = max(0.0, cos(a)) * walk * (kind == 0 || kind == 3 ? 0.5 : 0.75);
    bool back = !fore || kind == 4;                          // the hock, and a wader's ankle, fold the other way
    if (part > 2.5) v = bent(v, JOINTS[k + 3], place, bend * 0.5);
    if (part > 1.5) v = bent(v, JOINTS[k + 2], place, back && kind != 0 ? -bend * 1.1 : bend * 1.1);
    if (part > 0.5) v = bent(v, JOINTS[k + 1], place, back ? bend * 0.7 : -bend * 0.35);
    return bent(v, JOINTS[k], place, -swing);
}
[[visible]] void beastLimbs(realitykit::geometry_parameters p) {
    float4 pose = p.uniforms().custom_parameter();
    int kind = int(p.geometry().color().g * 255.0 / 40.0 + 0.5);
    float t = p.uniforms().time(), tag = p.geometry().uv1().y + 0.5, k = floor(tag / 1024.0) / 63.0, second = floor(fmod(tag, 1024.0) / 32.0), first = floor(fmod(tag, 32.0));
    float3 v = p.geometry().model_position(), n = p.geometry().normal(), to = beastBone(v, 1.0, first, pose, t, kind), up = beastBone(n, 0.0, first, pose, t, kind);
    if (k > 0.0) { to = mix(to, beastBone(v, 1.0, second, pose, t, kind), k); up = mix(up, beastBone(n, 0.0, second, pose, t, kind), k); }
    p.geometry().set_model_position_offset(to - v);
    p.geometry().set_normal(normalize(up));
}
/// How far a point is from the line between two patches of a giraffe
static float patches(float2 p) {
    float2 i = floor(p), f = p - i;
    float a = 9.0, b = 9.0;
    for (int x = -1; x < 2; x++) for (int y = -1; y < 2; y++) {
        float2 g = float2(float(x), float(y)), h = i + g;
        float d = length(g + 0.15 + 0.7 * float2(chance(h), chance(h + 17.3)) - f);
        if (d < a) { b = a; a = d; } else b = min(b, d);
    }
    return b - a;
}
[[visible]] void beastSurface(realitykit::surface_parameters p) {
    float2 uv = p.geometry().uv0();
    float4 made = p.geometry().color();
    float3 n = p.geometry().normal(), c;
    float z = uv.x, y = uv.y, x = abs(p.geometry().uv1().x), part = floor(made.r * 255.0 / 40.0 + 0.5), rough = 0.88, wet = 0.0;
    int kind = int(made.g * 255.0 / 40.0 + 0.5);
    float along = kind == 0 ? 1.0 : kind == 3 ? 1.2 : 3.0, fine = noise(float2(z * 90.0 + x * 60.0, y * 210.0 + x * 80.0) * (kind == 0 || kind == 3 ? 0.35 : 1.0)) - 0.5, patch = noise(float2(z + x, y - x * 0.6) * 5.0 * along) - 0.5;
    if (part < 0.5) {
        if (kind == 0 || kind == 3) { // a bare skin in folds, dusty on the back, darker where it is worn and wet below
            float folds = noise(float2(z * 26.0 + patch * 3.0, y * 13.0)) * noise(float2(z * 11.0, y * 38.0 + x * 20.0 + patch * 4.0));
            c = kind == 0 ? float3(0.150, 0.132, 0.118) : float3(0.225, 0.203, 0.178);
            c = mix(c, float3(0.28, 0.225, 0.165), 0.32 * smoothstep(0.1, 0.9, n.y) + 0.35 * (1.0 - smoothstep(0.05, 0.55, y)));
            c *= 0.72 + 0.62 * folds + patch * 0.35 + fine * 0.22;
            if (kind == 0) c = mix(c, float3(0.30, 0.185, 0.150) * (0.85 + fine * 0.5), 0.45 * (1.0 - smoothstep(-1.95, -1.75, z)) * smoothstep(0.45, 0.62, noise(float2(x * 34.0, y * 22.0)))); // the pink freckles of an old trunk
        } else if (kind == 1) {
            float size = y > 2.75 && z < -0.5 ? 8.5 : y < 1.4 ? 9.5 : 6.2, gap = patches(float2(z + x * 0.35, y * 0.92 + x * 0.25) * size), leg = smoothstep(0.75, 1.15, y), face = (1.0 - smoothstep(-1.58, -1.46, z));
            float3 pale = float3(0.62, 0.47, 0.30), spot = mix(float3(0.285, 0.130, 0.050), float3(0.175, 0.078, 0.032), noise(float2(z, y) * 6.0));
            float on = smoothstep(0.075, 0.135, gap + fine * 0.03) * leg * (1.0 - face * 0.85) * smoothstep(-0.95, -0.45, n.y + 0.6 * smoothstep(1.2, 1.7, y));
            c = mix(pale, spot, on);
            c = mix(c, float3(0.24, 0.115, 0.05), (1.0 - smoothstep(0.004, 0.012, x)) * smoothstep(0.2, 0.7, n.z) * step(2.7, y)); // the short mane
            c = mix(c, float3(0.30, 0.20, 0.13), (1.0 - smoothstep(-1.98, -1.86, z))); c = mix(c, float3(0.05, 0.03, 0.02), smoothstep(4.505, 4.53, y));
            c *= 1.0 + fine * 0.28 + patch * 0.1;
        } else if (kind == 2) {
            float3 white = float3(0.72, 0.68, 0.61), black = float3(0.026, 0.021, 0.019);
            float w = patch * 1.6, turn = smoothstep(0.12, 0.42, z + (0.95 - y) * 0.35), neck = (1.0 - smoothstep(-0.52, -0.36, z)), leg = 1.0 - smoothstep(0.66, 0.80, y), face = (1.0 - smoothstep(-1.02, -0.93, z));
            float s = sin(mix(z * 52.0 + (y - 0.9) * 5.0, (y * 0.94 - z * 0.42) * 40.0, turn) + w);            // upright on the trunk, lying down over the haunch
            s = mix(s, sin((z * 0.78 - y * 0.62) * 58.0 + w), neck); s = mix(s, sin(y * 84.0 + x * 12.0 + w * 1.4), leg); s = mix(s, sin((y * 0.75 - z * 0.66) * 96.0 + x * 150.0 + w), face);
            c = mix(black, white, smoothstep(-0.12, 0.16, s + fine * 0.35));
            c = mix(c, black * 1.3, (1.0 - smoothstep(0.024, 0.034, length(float2(z + 1.078, y - 1.508)))) * step(0.04, x));
            c = mix(c, white * 0.95, (1.0 - smoothstep(-0.9, -0.55, n.y)) * step(0.6, y) * (1.0 - face)); c = mix(c, black * 1.4, (1.0 - smoothstep(1.235, 1.285, y)) * face);
            c *= 1.0 + fine * 0.2;
        } else {
            c = mix(float3(0.80, 0.60, 0.555), float3(0.78, 0.40, 0.345), saturate(0.55 * noise(float2(z * 60.0, y * 24.0)) + 0.35 * (1.0 - smoothstep(0.80, 0.90, y)) + 0.4 * step(0.055, x) * noise(float2(z * 30.0, y * 90.0))));
            c = mix(c, float3(0.045, 0.03, 0.03), (1.0 - smoothstep(0.815, 0.835, y - (z - 0.05) * 0.22)) * step(0.045, x) * step(0.04, z) * step(0.74, y)); // the black edge of the folded wing
            c = mix(c, float3(0.74, 0.215, 0.20), step(y, 0.735)); c = mix(c, float3(0.80, 0.52, 0.47), (1.0 - smoothstep(-0.275, -0.262, z)) * step(1.3, y)); c *= 0.92 + fine * 0.22;
        }
    }
    else if (part < 1.5) { c = mix(float3(0.016, 0.009, 0.006), float3(0.20, 0.24, 0.29), smoothstep(0.25, 0.95, n.y) * 0.7); if (kind == 4) c = float3(0.62, 0.50, 0.20); wet = 1.0; }
    else if (part < 2.5) { c = (kind == 3 ? float3(0.135, 0.115, 0.092) : float3(0.034, 0.027, 0.022)) * (0.8 + 0.5 * noise(float2(z * 40.0 + x * 90.0, y * (kind == 3 ? 8.0 : 60.0)))); rough = 0.6; }
    else { c = float3(0.60, 0.53, 0.41) * (y < 0.2 ? 0.55 : 1.0) * (0.85 + 0.3 * noise(float2(z * 9.0, y * 30.0))); rough = 0.42; }
    Skin s;
    s.color = c;
    s.sky = made.a * (0.60 + 0.40 * smoothstep(-0.6, 0.6, n.y));
    s.back = 0.13 * (1.0 - 0.5 * s.sky);
    s.rough = mix(rough, 0.12, wet);
    s.smooth = true;
    finish(p, s, float4(1.0, 1.0, 1.0, DAY_LOOK), 0.0); // a pose, not the hour: the baked afternoon
}
// ---- the sky: a photograph, brighter than the screen where the sun is. On a course it is the baked afternoon
// as it always was; in the roaming the same clouds dim and cool through twilight, the last light stands where the
// sun set (or the first where it rises), stars come out between the clouds, and the sun and a thin moon are drawn
// where they really are. The photograph's own sun is held down in the roaming, so there are never two.
// The roaming's sky. The photograph gives its clouds alone: its broad brightness, which is a sun of its own, is divided out, and the sun of the hour lights them. The fourth number is how much cloud there is
static float4 liveSky(realitykit::surface_parameters p, float3 v, float3 sun, float2 uv, float up) {
    const float3 seen = float3(0.2126, 0.7152, 0.0722);
    float3 c = pow(float3(p.textures().emissive_color().sample(framed, uv, level(0.0)).rgb), float3(2.2));
    float broad = 0.0; // four looks at a small copy between its dots, or its squares would be seen
    for (int i = 0; i < 4; i++) {
        float2 q = float2(uv.x + (float(i & 1) - 0.5) / 64.0, clamp(uv.y + (float(i >> 1) - 0.5) / 16.6, 0.03, 0.97));
        broad += dot(pow(float3(p.textures().emissive_color().sample(soft, q, level(6.0)).rgb), float3(2.2)), seen) * 0.25;
    }
    float3 tone = pow(float3(p.textures().emissive_color().sample(soft, uv, level(4.0)).rgb), float3(2.2)); // its colour is too coarse to be read dot by dot
    float smoothed = dot(pow(float3(p.textures().emissive_color().sample(soft, uv, level(3.0)).rgb), float3(2.2)), seen), grain = (dot(c, seen) - smoothed) / max(broad, 0.001);
    float shape = smoothed / max(broad, 0.001) + grain * smoothstep(0.015, 0.05, abs(grain)); // less than that is only the squares a jpeg is made of
    float cloud = smoothstep(0.42, 1.0, tone.r / max(tone.b, 0.001)) * smoothstep(0.90, 1.27, shape) * 0.9;
    float near = max(dot(v, sun), 0.0), low = 1.0 - smoothstep(0.02, 0.42, sun.y);
    float3 white = mix(float3(1.0, 0.97, 0.92), float3(1.0, 0.55, 0.30), low); // the sun on a cloud, gold when it is low
    float3 blue = mix(float3(0.085, 0.21, 0.56), float3(0.42, 0.62, 0.86), exp(-max(up, 0.0) / 14.0)) * (1.0 + 0.8 * pow(near, 4.0));
    float3 lit = mix(float3(0.50, 0.56, 0.66), white * 1.15, smoothstep(0.94, 1.38, shape)) * (1.0 + pow(near, 10.0));
    return float4(mix(blue, lit, cloud) + white * (0.22 * pow(near, 10.0) + 0.8 * pow(near, 90.0)), cloud);
}
[[visible]] void skySurface(realitykit::surface_parameters p) {
    float3 v = normalize(p.geometry().model_position());
    float4 look = p.uniforms().custom_parameter();
    float turn = atan2(v.x, -v.z) - atan2(SUN.x, -SUN.z), up = asin(clamp(v.y, -1.0, 1.0)) * 57.29578;
    float2 uv = float2(fract(0.5968 + turn / 6.2831853), (90.0 - max(up, -2.0)) / 93.516);
    float3 c = pow(float3(p.textures().emissive_color().sample(framed, uv, level(0.0)).rgb), float3(2.2));
    c = min(c / max(1.0 - c, float3(0.03)), float3(14.0)) * 1.5;
    if (placeOf(look) == 2.0) { // the evening course: the same clouds after sunset, a last light low in the west, and stars between them
        float cloud = saturate(dot(c, float3(0.2)) * 0.8), west = atan2(sin(turn), cos(turn));
        float2 q = float2(turn * 57.3, up) * 1.7;
        float star = smoothstep(0.985, 1.0, chance(floor(q))) * (1.0 - smoothstep(0.05, 0.32, length(fract(q) - 0.5))) * (0.3 + 0.7 * chance(floor(q) + 4.0));
        c = mix(float3(0.040, 0.055, 0.110), float3(0.013, 0.022, 0.054), smoothstep(2.0, 48.0, up)) + float3(0.030, 0.034, 0.046) * cloud * cloud
          + float3(0.16, 0.062, 0.026) * exp(-max(up, 0.0) * 0.16) * exp(-west * west * 0.8) + star * (1.0 - cloud) * smoothstep(6.0, 22.0, up) * 0.55;
        p.surface().set_emissive_color(half3(mix(c, DUSK, (1.0 - smoothstep(0.2, 4.0, up)) * 0.6)));
        return;
    }
    float daylight = daylightOf(look), darkness = darknessOf(look), height = sunHeightOf(look);
    float3 sun = sunDirOf(look);
    float cloud = saturate(dot(c, float3(0.2)) * 0.8);
    if (placeOf(look) == 0.0) { float4 live = liveSky(p, v, sun, uv, up); c = live.rgb; cloud = live.a; }
    c *= mix(float3(0.012, 0.018, 0.040), float3(1.0), daylight);
    // the last light where the sun stands at the horizon, east at dawn and west at dusk, gone by full day and night
    float horizon = exp(-pow(height / 0.09, 2.0));
    float towards = pow(max(dot(normalize(float3(v.x, 0.0, v.z)), normalize(float3(sun.x, 0.0, sun.z))), 0.0), 3.0);
    c += float3(0.55, 0.22, 0.07) * horizon * towards * exp(-max(up, 0.0) * 0.10);
    if (placeOf(look) == 0.0) {
        float disc = smoothstep(0.99985, 0.99995, dot(v, sun)) * smoothstep(-0.01, 0.02, height);
        c += (mix(float3(1.0, 0.42, 0.18), float3(1.0, 0.93, 0.84), smoothstep(0.0, 0.6, height)) * disc * 6.0
              + float3(1.0, 0.75, 0.5) * pow(max(dot(v, sun), 0.0), 180.0) * 0.35 * daylight) * (1.0 - cloud * 0.7);
        // a thin moon, where Look.toLight puts the moonlight: opposite the sun, 38 degrees up at midnight
        float bearing = (sunBearingOf(look) + 180.0 * darkness) * 0.0174533;
        float moonHeight = asin(clamp(height, -1.0, 1.0)) * (1.0 - darkness) + 0.663 * darkness;
        float3 moon = float3(cos(moonHeight) * sin(bearing), sin(moonHeight), -cos(moonHeight) * cos(bearing));
        float crescent = saturate(smoothstep(0.99985, 0.99995, dot(v, moon))
                                  - smoothstep(0.99985, 0.99995, dot(v, normalize(moon + float3(0.012, 0.004, 0.0)))));
        c += float3(0.75, 0.82, 0.95) * crescent * darkness * 1.2 * (1.0 - cloud * 0.7);
    }
    float2 q = float2(turn * 57.3, up) * 1.7;
    bool town = placeOf(look) == 0.0; // its lights leave about two hundred stars of a whole sky, and shine on the haze and on the clouds from below
    float few = town ? 0.9965 : 0.985, star = smoothstep(few, 1.0, chance(floor(q))) * (1.0 - smoothstep(0.05, 0.32, length(fract(q) - 0.5))) * (0.3 + 0.7 * chance(floor(q) + 4.0));
    c += star * (1.0 - cloud) * smoothstep(6.0, 22.0, up) * 0.55 * darkness;
    if (town) c += (float3(0.046, 0.034, 0.025) * exp(-max(up, 0.0) / 14.0) + float3(0.007, 0.006, 0.006) + float3(0.026, 0.021, 0.017) * cloud) * darkness;
    p.surface().set_emissive_color(half3(mix(c, mix(DUSK, HAZE, daylight), (1.0 - smoothstep(0.4, 5.0, up)) * 0.75)));
}

// Pigment follows each eye in head space. Only the cornea reflects the world as the camera moves.
static Skin eye(realitykit::surface_parameters p, float3 rest, float3 iris, float daylight) {
    float side = sign(rest.x), turn = side * 0.24;
    float3 d = normalize(rest - float3(side * 0.18, 2.965, -2.33));
    float3 o = float3(d.x * cos(turn) + d.z * sin(turn), d.y, d.z * cos(turn) - d.x * sin(turn));
    float2 q = o.xy / max(0.35, -o.z);
    float r = length(q);
    float2 radial = q / max(r, 0.001);
    float footprint = max(length(dfdx(q)), length(dfdy(q)));
    float detail = fall(0.025, 0.12, footprint);
    // Sample around a circle to avoid an angular seam. Blend small fibres away in chase views.
    float spokes = 0.5, flecks = 0.5;
    if (detail > 0.0) {
        float2 seed = radial * (10.0 + r * 1.6) + side * 8.7;
        spokes = mix(0.5, noise(seed), detail);
        flecks = mix(0.5, noise(seed * 2.8 + q * 4.5), detail);
    }
    float2 pupil = mix(float2(0.53, 0.62), float2(0.155, 0.60), smoothstep(0.04, 0.94, daylight));
    // Compress both sides of the daylight pupil while retaining a round aperture in low light.
    float2 aperture = radial / pupil;
    float pinch = 0.38 * smoothstep(0.25, 0.98, daylight);
    float rim = r - 1.0 / max(mix(length(aperture), abs(aperture.x) + abs(aperture.y), pinch), 0.01);
    float grain = 0.50 + 0.64 * spokes + 0.36 * flecks;
    float collar = fall(0.025, 0.18, abs(rim - 0.10 - 0.09 * (spokes - 0.5)));
    float3 c = iris * mix(float3(1.18, 1.14, 0.96), float3(0.46, 0.63, 0.74), smoothstep(0.27, 0.88, r));
    c *= grain * mix(0.72, 1.28, fall(-0.52, 0.4, q.y));
    c *= mix(float3(1.0), float3(1.10, 1.04, 0.78), collar);
    c *= 1.0 - 0.73 * smoothstep(0.71, 0.96, r);
    float edge = clamp(footprint * 0.7, 0.01, 0.075);
    c = mix(float3(0.004, 0.004, 0.006), c, smoothstep(-edge, edge, rim));
    // The upper lid shades the iris. A dark limbal ring softens into the corner of the eye.
    float lid = q.y - 0.12 * side * q.x + 0.32 * q.x * q.x;
    c *= mix(1.12, 0.32, smoothstep(-0.19, 0.56, lid));
    c = mix(c, float3(0.05, 0.023, 0.011), 0.91 * smoothstep(0.49, 0.67, lid));
    if (o.z > -0.05) c = float3(0.08, 0.045, 0.03);
    Skin s;
    s.color = c;
    s.rough = 0.08;
    s.smooth = true;
    // Reuse the lane lighting model, with a broad sky reflection and a warm point at dusk.
    float3 reflection = reflect(-normalize(p.geometry().view_direction()), normalize(p.geometry().normal()));
    float3 street = laneAround(reflection, p.geometry().world_position(), daylight);
    float clear = fall(0.78, 1.06, r) * fall(0.35, 0.56, lid);
    float highlight = smoothstep(0.982, 0.998, dot(reflection, normalize(float3(-0.32, 0.71, -0.75))));
    float glint = smoothstep(0.989, 0.999, dot(reflection, normalize(float3(0.36, 0.53, -0.82))));
    float3 sheen = street * mix(0.035, 0.16, smoothstep(0.13, 0.62, reflection.y));
    sheen += float3(1.08, 1.18, 1.32) * highlight * mix(0.25, 1.0, daylight);
    sheen += float3(0.86, 0.47, 0.20) * glint * mix(0.65, 0.18, daylight);
    s.glow = c * mix(0.26, 0.17, daylight) + sheen * clear;
    return s;
}

// Tabby markings live in decimetres on the unposed skin. The same pigment follows every shell.
static float3 tabby(float3 c, float3 at, float fiber, float fur) {
    float x = abs(at.x), y = at.y, z = at.z;
    float ginger = smoothstep(0.07, 0.25, c.r - c.g) * smoothstep(0.03, 0.15, fur);
    float ripple = (fiber - 0.5) * 0.09;
    float flank = z + 0.22 * sin(3.2 * y + z * 1.4) + ripple;
    float band = smoothstep(0.38, 0.95, cos(14.0 * flank)) * smoothstep(-1.52, -1.1, z);
    float rings = smoothstep(-0.20, 0.62, cos(13.6 * (z + ripple + 0.16 * at.x)));
    band = mix(band, rings, smoothstep(1.46, 1.85, z));
    float mask = smoothstep(2.93, 3.15, y) * fall(3.28, 3.43, y) * fall(-1.94, -1.72, z);
    float brow = x + 0.075 * sin(12.0 * (y - 3.0)) + ripple * 0.34;
    band = max(band, mask * smoothstep(0.0, 0.88, cos(41.0 * brow)));
    float cheek = fall(-2.0, -1.76, z) * smoothstep(0.29, 0.39, x) * smoothstep(2.63, 2.84, y) * fall(2.92, 3.08, y);
    band = max(band, cheek * smoothstep(0.0, 0.82, cos(49.0 * (y - z * 0.32 + ripple * 0.45))));
    float3 gold = c * float3(1.13, 1.32, 1.38) + float3(0.035, 0.015, 0.005);
    return mix(c, gold * mix(float3(1), float3(0.38, 0.30, 0.27), band * (0.67 + 0.33 * max(mask, smoothstep(1.55, 1.88, z)))), ginger);
}

// Bare nose in head coordinates. Highlight the rims but keep the nares matte.
static Skin leather(float3 rest) {
    float2 uv = float2(abs(rest.x) / 0.084, (rest.y - 2.862) / 0.056);
    float2 d = uv - float2(0.57, 0.04);
    d.y -= d.x * 0.58;
    float r = length(d / float2(0.25, 0.148));
    float pore = chance(floor(rest.xy * 380.0));
    float3 rose = mix(float3(0.24, 0.044, 0.038), float3(0.74, 0.226, 0.164), smoothstep(-0.9, 0.45, uv.y));
    rose *= (0.87 + pore * 0.23) * (1.0 - 0.43 * fall(0.0, 0.085, uv.x) * fall(-0.42, 0.14, uv.y));
    Skin s;
    s.color = mix(float3(0.037, 0.007, 0.005), rose, smoothstep(0.62, 1.23, r));
    s.rough = mix(0.88, 0.37, smoothstep(0.65, 1.2, r));
    s.back = 0.15;
    s.smooth = true;
    return s;
}

// ---- the cat. The points come from Fur.metal: uv0 and uv1.x are the place on the resting body, uv1.y the height in the fur
[[visible]] void furSurface(realitykit::surface_parameters p) {
    float4 coat = p.geometry().color();
    float3 rest = float3(p.geometry().uv0(), p.geometry().uv1().x);
    float h = p.geometry().uv1().y, fur = coat.a;
    float3 c = coat.rgb;
    c = c * c * (c * 0.305306 + 0.682171) + c * 0.012523;
    if (h < -2.5) {
        float across = (rest.y - 2.45) * 0.54 - (rest.z + 1.43) * 0.84;
        float pleat = sin(across * 61.0 + rest.x * 2.2 + 0.6 * sin(rest.x * 12.0));
        finish(p, wool(p, 0.79 + 0.38 * chance(floor(rest * 85.0)), 0.84 + 0.26 * pleat));
        return;
    }
    if (h < -1.5) { finish(p, leather(rest)); return; }
    if (h < -0.5) { finish(p, eye(p, rest, c, day(p))); return; }
    bool hero = h >= 2.0;
    if (hero) h -= 2.0;
    // Keep fine shafts on the skin while the camera moves. Fade grain below pixel size.
    float footprint = max(length(dfdx(rest)), length(dfdy(rest)));
    float detail = fall(0.006, 0.027, footprint);
    float FINE = hero ? 100.0 : 46.0; // finer hair clumps on the player only
    float3 q = rest * FINE, cell = floor(q);
    if (h > 0.0) { // most dots of a layer are the air between hairs, so the cheapest question comes first
        if (fur < 0.06) { discard_fragment(); return; }
        float along = h / (0.55 + 0.45 * chance(cell + 19.7));
        if (along > 1.0) { discard_fragment(); return; }
        float3 jitter = float3(chance(cell + 7.1), chance(cell + 3.7), chance(cell + 11.3)) - 0.5;
        if (length(fract(q) - 0.5 - jitter * 0.45) > mix(0.68, 0.2, along)) { discard_fragment(); return; }
    }
    float fiber = chance(cell);
    if (hero && fur > 0.02) {
        float x = abs(rest.x), y = rest.y, z = rest.z;
        float head = fall(-1.96, -1.44, z);
        // Clumps flow away from the muzzle and down the flank. The broad markings
        // and the pale guard hairs share the same unposed coordinates on all layers.
        float2 cheek = float2(x + 0.17 * (y - 3.0), y - 0.32 * x - 0.38 * z);
        float2 flank = float2(z - 0.26 * y, y + 0.47 * z + 0.7 * x);
        float2 flow = mix(flank, cheek, head);
        float lock = noise(flow * float2(13.0, 43.0));
        float strand = noise(flow * float2(29.0, 155.0) + lock * 1.6);
        float texture = mix(lock, strand, detail * 0.65);
        c = tabby(c, rest, mix(texture, fiber, 0.25 * detail), fur);
        c *= float3(0.98, 1.05, 1.12) * (0.72 + texture * 0.56);
        float pale = smoothstep(0.52, 0.93, texture + h * 0.15) * smoothstep(0.05, 0.38, fur);
        c = mix(c, float3(1.0, 0.76, 0.48), 0.28 * pale);

        // Trace the fur around the eye socket, leaving the cornea and whiskers intact.
        if (z < -2.2 && y < 3.23) {
            float2 socket = float2(x - 0.18, y - 2.965 - 0.14 * (x - 0.18));
            float radius = length(socket * float2(0.89, 1.14));
            float liner = fall(0.089, 0.128, radius) * fall(-2.38, -2.20, z);
            float brow = fall(0.0, 0.044, abs(radius - 0.151)) * smoothstep(0.045, 0.105, socket.y);
            c *= 1.0 - liner * 0.64;
            c = mix(c, float3(0.98, 0.70, 0.42), brow * (0.20 + texture * 0.30));
        }
        // The rose pigment in the mesh separates the concave pinna from its ginger back.
        if (y > 3.21 && z < -1.78) {
            float inner = smoothstep(0.23, 0.40, coat.b) * smoothstep(3.23, 3.37, y);
            float height = saturate((y - 3.26) / 0.42);
            float across = (x - 0.28 - 0.087 * height) / max(0.05, 0.235 - height * 0.17);
            float ridge = abs(across + 0.48 - 0.42 * height + 0.06 * (fiber - 0.5));
            float bowl = fall(0.12, 0.85, abs(across)) * fall(0.28, 0.93, height);
            float3 rose = mix(float3(0.34, 0.072, 0.052), float3(0.92, 0.35, 0.215), height);
            rose *= (1.0 - 0.58 * bowl + 0.48 * fall(0.01, 0.15, ridge)) * (0.84 + texture * 0.32);
            c = mix(c, rose, inner);
        }
    }
    if (hero && rest.z < -2.28 && rest.y < 3.15 && fur > 0.005) {
        float x = abs(rest.x), y = rest.y;
        float bib = fall(2.785, 2.87, y + x * 0.13) * fall(0.20, 0.32, x) * fall(-2.36, -2.28, rest.z);
        c = mix(c, float3(1, 0.886, 0.70), bib * 0.76);
        float line = abs(y - (2.725 - 0.026 * sin(20.0 * x)));
        float lip = fall(0.001, 0.011, line) * fall(0.087, 0.145, x);
        float groove = fall(0.002, 0.012, x) * smoothstep(2.709, 2.73, y) * fall(2.80, 2.86, y);
        c *= 1.0 - 0.75 * max(groove, lip) * fall(-2.46, -2.4, rest.z);
        float2 pore = float2(x, y) - float2(0.095, 2.77);
        float freckles = length(fract(float2(x * 22.0 + y * 8.0, y * 31.0)) - 0.5);
        c *= 1.0 - 0.67 * fall(0.035, 0.16, freckles) * fall(0.05, 0.093, length(pore * float2(1, 1.8)));
    }
    float deep = mix(1.0, mix(0.52, 1.18, h), smoothstep(0.02, 0.3, fur)); // darker near the skin
    Skin s;
    float variation = (0.77 + 0.46 * fiber) * (0.9 + 0.2 * chance(floor(q * 2.7)));
    s.color = c * mix(1.0, variation, hero ? detail * 0.68 : 1.0) * deep;
    s.rough = mix(0.46, 0.72, smoothstep(0.0, 0.08, fur));
    s.sky = mix(0.55, 1.0, h);
    s.back = mix(0.16, 0.05, lamps(p)); // at night the lamps of the lanes fall on the cat; the uniform wash steps back
    s.color = mix(s.color, dot(s.color, float3(0.3, 0.6, 0.1)) * float3(1.3, 0.95, 0.7), 0.35 * lanesLit(p.uniforms().custom_parameter())); // in little light an eye sees less colour: ginger, not red
    s.low = 0.6;
    s.smooth = true;
    float edge = cube(1.0 - saturate(dot(p.geometry().normal(), p.geometry().view_direction())));
    // Warm tips facing the sun and cool skylight above the muzzle after sunset.
    float3 normal = p.geometry().normal();
    float sunward = saturate(dot(normal, sunDirOf(p.uniforms().custom_parameter()))) * day(p);
    float skyFill = lamps(p) * smoothstep(-0.72, 0.62, normal.y);
    float tips = edge * smoothstep(0.02, 0.2, fur);
    s.glow = s.color * (tips * (float3(0.5, 0.4, 0.3) + float3(0.63, 0.41, 0.22) * sunward)
                      + float3(0.125, 0.165, 0.235) * skyFill + marketLamp(p));
    finish(p, s);
}

// the shade under the belly, which the sky's light cannot reach
[[visible]] void shadeSurface(realitykit::surface_parameters p) {
    // Plane UVs remain local when RealityKit batches transformed entities.
    float2 delta = (p.geometry().uv0() - 0.5) * float2(3.4, 2.08);
    float d = dot(delta, delta);
    p.surface().set_emissive_color(half3(0));
    p.surface().set_opacity(half((0.45 * exp(-1.95 * d) + 0.38 * exp(-7.0 * d)) * fall(0.65, 1.0, d)));
}
