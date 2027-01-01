// How every surface answers the light. RealityKit adds the sun, its shadows and the sky; the light that comes back
// from the walls around was worked out ahead (tools/bake.cpp) and arrives with the points.
#include <metal_stdlib>
#include <RealityKit/RealityKit.h>
using namespace metal;

constexpr sampler tiled(address::repeat, filter::linear, mip_filter::linear, max_anisotropy(8));
constexpr sampler soft(address::repeat, filter::linear, mip_filter::linear);          // for clouds: nothing in them is sharp, so looking along them costs nothing extra
constexpr sampler framed(address::clamp_to_edge, filter::linear, mip_filter::linear);

constant float3 SUN = float3(-0.573, 0.454, 0.683);       // towards the sun on the baked afternoon: a winter afternoon. The same in Look.swift and tools/export.js. In the roaming the sun moves; see sunDirOf below
constant float3 WARM = float3(1.75, 1.36, 0.95);          // the colour of light that comes back from stone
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
};

// custom_parameter: x light from the walls, y sky, z haze, each already scaled by the hour, and w the place
// (0 a place to roam in, 1 a course, 2 a course in the evening) with the sun's bearing and height packed into its
// fraction by Look.forShaders: the bearing in tenths of a degree, the height in nine-hundredths. Everything about
// the hour follows from the sun's height, with the same edges as in Look.swift, so nothing jumps at sunset.
constant float3 DUSK = float3(0.020, 0.027, 0.050);        // the far end of an evening
constant float3 LAMPWARM = float3(1.90, 1.15, 0.55);       // the colour of a lamp's light on stone
constant float3 NIGHTFILL = float3(1.15, 1.02, 0.92);      // the rest of a town at night: windows, sky and far lamps together
static float placeOf(float4 look) { return floor(look.w); } // only the integer stores the mode
static float sunHeightOf(float4 look) { float code = fract(look.w) * 3600000.0; return clamp((code - floor(code / 1000.0) * 1000.0 - 50.0) / 450.0 - 1.0, -1.0, 1.0); }
static float sunBearingOf(float4 look) { return floor(fract(look.w) * 3600000.0 / 1000.0) / 10.0; } // degrees from north
static float3 sunDirOf(float4 look) { float b = sunBearingOf(look) * 0.0174533, s = sunHeightOf(look), c = sqrt(max(0.0, 1.0 - s * s)); return float3(c * sin(b), s, -c * cos(b)); }
static float daylightOf(float4 look) { return smoothstep(-0.10, 0.08, sunHeightOf(look)); }
static float lampsOf(float4 look) { return 1.0 - smoothstep(-0.07, 0.05, sunHeightOf(look)); }
static float darknessOf(float4 look) { return 1.0 - smoothstep(-0.28, 0.01, sunHeightOf(look)); }
// People and animals keep a pose in custom_parameter, so the hour reaches them by two numbers they have no other use for
// (World.poseLight): the walls' light as the roughness scale, and the sun's height, from 0 to 1, as the metallic scale.
static float4 hourOf(realitykit::surface_parameters p) { return float4(p.material_constants().roughness_scale(), 1.0, 1.0, 1.0 + (2200000.0 + floor(p.material_constants().metallic_scale() * 900.0) + 50.0) / 3600000.0); }
static float day(realitykit::surface_parameters p) { return daylightOf(p.uniforms().custom_parameter()); }
static float lamps(realitykit::surface_parameters p) { return lampsOf(p.uniforms().custom_parameter()); }
static void finish(realitykit::surface_parameters p, Skin s, float4 look) {
    float3 at = p.geometry().world_position();
    float3 seen = (p.uniforms().world_to_view() * float4(at, 1.0)).xyz;
    float far = length(seen);
    float haze = (1.0 - exp(-pow(max(far - 12.0, 0.0) / 2600.0, 1.15))) * look.z;
    float toSun = fifth(max(dot(-p.geometry().view_direction(), sunDirOf(look)), 0.0)) * daylightOf(look);
    float3 dark = placeOf(look) < 1.0 ? NIGHTFILL : LAMPWARM; // where the lanterns are baked, what is left of the night is cooler than they are
    float3 light = s.color * mix(dark, WARM, daylightOf(look)) * s.back * look.x + s.glow;
    auto out = p.surface();
    out.set_base_color(half3(saturate(s.color) * (1.0 - haze)));
    out.set_emissive_color(half3(light * (1.0 - haze) + mix(DUSK, HAZE + GLOW * toSun * 0.16, daylightOf(look)) * haze));
    if (!s.smooth) out.set_normal(normalize(s.bump));
    out.set_roughness(half(s.rough));
    out.set_metallic(half(s.metal));
    out.set_ambient_occlusion(half(saturate(s.sky * look.y)));
    out.set_specular(half(0.5));
}
static void finish(realitykit::surface_parameters p, Skin s) { finish(p, s, p.uniforms().custom_parameter()); }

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

static Skin lit(realitykit::surface_parameters p, float3 color) {
    Skin s;
    s.color = color;
    s.sky = p.geometry().color().a;
    s.back = p.geometry().uv1().x;
    return s;
}

// The light of the lanterns on a wall, worked out ahead like that of the day (bake.cpp): nothing until dusk, and nothing in a place that has none.
static Skin lanternLit(realitykit::surface_parameters p, Skin s) { s.glow += s.color * LAMPWARM * (p.geometry().uv1().y * 0.30 * lamps(p)); return s; }

// ---- stone: walls, roofs, tiles. The picture is seen again, much smaller, close to the eye: a cat looks at it from a hand away
static Skin stone(realitykit::surface_parameters p, float bump, float upright, float fine) {
    float2 uv = p.geometry().uv0();
    float3 at = p.geometry().world_position();
    float near = (1.0 - smoothstep(1.5, 9.0, length((p.uniforms().world_to_view() * float4(at, 1.0)).xyz))) * fine;
    float3 c = float3(p.textures().base_color().sample(tiled, uv).rgb);
    float3 n = bumpFrom(float3(p.textures().normal().sample(tiled, uv).rgb), bump);
    if (near > 0.0) {
        float2 w = uv * 5.3 + 0.37;
        float3 d = float3(p.textures().base_color().sample(tiled, w).rgb);
        c *= mix(1.0, 0.45 + dot(d, float3(0.36)), near * 0.6);
        n += float3(float3(p.textures().normal().sample(tiled, w).rgb).xy * 2.0 - 1.0, 0.0) * near * 0.45;
    }
    Skin s = lit(p, weather(p, c * tint(p), at, upright));
    s.bump = n;
    return lanternLit(p, s);
}
[[visible]] void wallSurface(realitykit::surface_parameters p) { finish(p, stone(p, 1.0, 1.0, 1.0)); }
[[visible]] void roofSurface(realitykit::surface_parameters p) { finish(p, stone(p, 0.8, 0.0, 1.0)); }
[[visible]] void tileSurface(realitykit::surface_parameters p) { Skin s = stone(p, 1.3, 0.0, 0.5); s.rough = 0.78; finish(p, s); }

// ---- houses further off: their windows are painted. uv1 is the length and height of the wall, alpha its number
[[visible]] void facadeSurface(realitykit::surface_parameters p) {
    float2 uv = p.geometry().uv0(), size = p.geometry().uv1();
    float3 at = p.geometry().world_position();
    float tower = step(17.0, size.y); // the high ones are of our time: smooth stone in small courses, not blocks cut by hand
    float3 stone = float3(p.textures().base_color().sample(tiled, uv * (1.0 + 2.0 * tower)).rgb);
    float3 c = mix(stone, float3(0.67, 0.60, 0.52), 0.7 * tower) * tint(p);
    float seed = p.geometry().color().a * 160.0;
    Skin s;
    s.bump = bumpFrom(float3(p.textures().normal().sample(tiled, uv).rgb), 0.9 * (1.0 - tower));
    float2 m = float2(uv.x, 1.0 - uv.y) * 3.0;
    if (size.x > 2.2 && size.y > 2.4) {
        float n = max(1.0, floor(size.x / (2.7 + fract(seed * 0.37) * 0.9) + 0.3)), floors = max(1.0, floor(size.y / 3.15 + 0.25));
        float2 cell = float2(size.x / n, size.y / floors), id = floor(m / cell), f = (fract(m / cell) - 0.5) * cell;
        float r1 = chance(id + seed * 1.7), r2 = chance(id * 1.3 + seed + 5.0), r3 = chance(id * 2.1 + seed * 0.7 + 9.0);
        float has = step(mix(0.16, 0.03, tower), r1) * step(0.0, id.y) * step(id.y + 0.5, floors);
        float2 w = float2(min(0.44 + 0.14 * chance(float2(seed, 3.0)), cell.x * 0.36), 0.66);
        // a high house of our time has whole columns of balconies: a deep dark opening over a wall of stone
        float balcony = tower * step(chance(float2(id.x * 3.1 + seed, 7.0)), 0.42) * step(0.5, id.y);
        w = mix(mix(w, float2(min(0.72, cell.x * 0.3), 0.72), tower), float2(cell.x * 0.44, 1.12), balcony);
        float edge = min(fract(m.y / cell.y), 1.0 - fract(m.y / cell.y)) * cell.y; // the line of each floor
        c *= 1.0 - tower * (0.16 * (1.0 - smoothstep(0.05, 0.16, edge)) + 0.10 * chance(float2(id.x * 1.7 + seed, 2.0)));
        f.y -= 0.08;
        float d = max(abs(f.x) - w.x, abs(f.y) - w.y), far = length((p.uniforms().world_to_view() * float4(at, 1.0)).xyz);
        float soft = max(far * 0.0016, 0.01), open = smoothstep(soft, -soft, d) * has, frame = smoothstep(soft, -soft, d - 0.15) * has * (1.0 - open);
        c = mix(c, c * 1.18 + 0.02, frame * 0.7);
        float shut = step(r3, 0.42);
        float3 inside = mix(float3(0.02, 0.026, 0.032), r2 < 0.5 ? float3(0.30, 0.28, 0.23) : float3(0.10, 0.16, 0.17), shut);
        inside *= 1.0 - 0.6 * (1.0 - smoothstep(0.0, 0.45, w.y - f.y)); // the thickness of the wall throws its shade
        float rail = balcony * step(f.y + w.y, 0.92); // its wall, lit, with a shadow under the floor above it
        inside = mix(mix(inside, float3(0.10, 0.085, 0.07), balcony * 0.7), c * 1.06, rail);
        c = mix(c, inside, open);
        s.rough = mix(0.92, mix(mix(0.12, 0.8, shut), 0.9, balcony), open);
        s.bump = mix(s.bump, float3(0, 0, 1), open);
        s.glow = float3(1.0, 0.58, 0.24) * open * (1.0 - shut) * (1.0 - rail) * step(mix(0.88, 0.52, lamps(p)), r2) * 0.7; // someone is home
    }
    s.color = weather(p, c, at, 1.0) * mix(0.62, 1.0, smoothstep(-0.4, 2.4, m.y));
    s.sky = 0.82;
    s.back = 0.10;
    finish(p, s);
}

// ---- the street: soil, asphalt and paving from the painted map (custom), light from its own picture (roughness)
[[visible]] void groundSurface(realitykit::surface_parameters p) {
    float3 at = p.geometry().world_position();
    float2 q = at.xz;
    auto clouds = [&](float2 q) { return float2(p.textures().ambient_occlusion().sample(soft, q / 64.0).rg); }; // as in weather: one layer, and three
    bool course = placeOf(p.uniforms().custom_parameter()) >= 1.0; // there the map's place and the light come with the points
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
    // the light on the ground is a picture: a square of 124 metres around Nahlaot, or the whole rectangle when the market is joined to it
    bool joined = p.textures().roughness().get_width() != p.textures().roughness().get_height();
    float2 on = joined ? (q - float2(-166.0, -298.0)) / float2(224.0, 354.0) : q / 124.0 + 0.5;
    float4 light = float4(p.textures().roughness().sample(framed, on));
    float here = step(max(abs(on.x - 0.5), abs(on.y - 0.5)), 0.496);
    Skin s;
    s.color = soil * k.g + road * k.r + slab * k.b;
    s.bump = n;
    s.rough = mix(0.93, 0.78, k.b);
    s.sky = mix(0.85, light.r * light.r, here);
    s.back = mix(0.08, light.g * light.g, here);
    if (!course) s.glow = s.color * LAMPWARM * (light.b * light.b * 0.9 * lamps(p) * here);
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
[[visible]] void plainSurface(realitykit::surface_parameters p) {
    Skin s = lit(p, tint(p)); s.smooth = true; s.rough = 0.62;
    s.glow = s.color * p.geometry().uv1().y * lamps(p) * float3(5.0, 3.6, 2.2); // a lamp, lit as the sun sets
    finish(p, s);
}
// feathers that lie on each other like tiles, for the birds that tools/sculpt.py makes. uv0: the row and the place in it; uv1: how clear they are, and how wet it shines
[[visible]] void plumageSurface(realitykit::surface_parameters p) {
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
    finish(p, s);
}
[[visible]] void metalSurface(realitykit::surface_parameters p) { Skin s = lit(p, tint(p)); s.smooth = true; s.rough = 0.42; s.metal = 0.7; finish(p, lanternLit(p, s)); }
[[visible]] void glassSurface(realitykit::surface_parameters p) {
    Skin s = lit(p, float3(0.02, 0.025, 0.03)); s.smooth = true; s.rough = 0.06;
    s.glow = float3(1.0, 0.60, 0.27) * lamps(p) * step(0.45, chance(floor(p.geometry().world_position() * 0.42) + 3.0)) * 0.55; // in the evening somebody is home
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
[[visible]] void propSurface(realitykit::surface_parameters p) {
    Skin s = lit(p, float3(p.textures().base_color().sample(tiled, p.geometry().uv0()).rgb) * tint(p));
    s.rough = 0.7;
    s.smooth = true;
    finish(p, lanternLit(p, s));
}
[[visible]] void barkSurface(realitykit::surface_parameters p) {
    float2 uv = p.geometry().uv0() * float2(3.0, 1.0);
    float3 c = float3(p.textures().base_color().sample(tiled, uv).rgb);
    Skin s = lit(p, float3(0.125, 0.107, 0.088) * (0.2 + dot(c, float3(0.85))));
    s.bump = bumpFrom(float3(p.textures().normal().sample(tiled, uv).rgb), 2.4);
    finish(p, lanternLit(p, s));
}
[[visible]] void woodSurface(realitykit::surface_parameters p) {
    float2 uv = p.geometry().uv0().yx;
    float3 c = float3(p.textures().base_color().sample(tiled, uv).rgb);
    Skin s = lit(p, tint(p) * (0.45 + dot(c, float3(0.42)))); // old paint over wood
    s.bump = bumpFrom(float3(p.textures().normal().sample(tiled, uv).rgb), 0.8);
    s.rough = 0.72;
    finish(p, lanternLit(p, s));
}

// ---- leaves: they let the low sun through, and the wind moves them
[[visible]] void leafSurface(realitykit::surface_parameters p) {
    half4 c = p.textures().base_color().sample(tiled, p.geometry().uv0());
    if (c.a < CUT) discard_fragment();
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
    p.geometry().set_world_position_offset(sway * 0.05 * gust + float3(flutter, flutter * 0.6, -flutter) * 0.012 * gust);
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
    Skin s = lit(p, c * tint(p) * (0.94 + 0.06 * sin(w.x * 6.2832) * sin(w.y * 6.2832)));
    float through = max(dot(-p.geometry().normal(), sunDirOf(p.uniforms().custom_parameter())), 0.0); // the sun shines through it
    s.glow = s.color * float3(1.3, 0.95, 0.6) * (0.05 + 0.4 * through) * s.sky * day(p);
    s.smooth = true;
    finish(p, s);
}
// the hero's cape: red wool with a golden hem
[[visible]] void capeSurface(realitykit::surface_parameters p) {
    float2 uv = p.geometry().uv0();
    float hem = max(smoothstep(0.90, 0.92, abs(uv.x * 2.0 - 1.0)) * (1.0 - smoothstep(0.96, 0.98, abs(uv.x * 2.0 - 1.0))), smoothstep(0.935, 0.945, uv.y) * (1.0 - smoothstep(0.972, 0.982, uv.y)));
    float weave = 0.92 + 0.08 * sin(uv.x * 420.0) * sin(uv.y * 640.0);
    Skin s;
    s.color = mix(float3(0.392, 0.013, 0.019), float3(0.68, 0.39, 0.08), hem) * weave;
    s.sky = 0.9;
    s.back = 0.12;
    s.rough = mix(0.82, 0.45, hem);
    s.smooth = true;
    float through = max(dot(-p.geometry().normal(), sunDirOf(p.uniforms().custom_parameter())), 0.0); // the low sun shines through it
    s.glow = s.color * float3(1.3, 0.9, 0.6) * (0.06 + 0.5 * through) * mix(0.25, 1.0, day(p));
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
// custom_parameter: x where in the step the legs are, y how far they step, z a wave of the hand, w turn of the head. As LIMBS in people.js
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
    float t = p.uniforms().time(), tag = p.geometry().uv1().y + 0.5, size = tag > 65536.0 ? 0.72 : 1.0; // a child is marked by one more bit
    tag = fmod(tag, 65536.0);
    float k = floor(tag / 1024.0) / 63.0, second = floor(fmod(tag, 1024.0) / 32.0), first = floor(fmod(tag, 32.0));
    float3 v = p.geometry().model_position(), n = p.geometry().normal(), to = limb(v, size, first, pose, t), up = limb(n, 0.0, first, pose, t);
    if (k > 0.0) { to = mix(to, limb(v, size, second, pose, t), k); up = mix(up, limb(n, 0.0, second, pose, t), k); }
    p.geometry().set_model_position_offset(to - v);
    p.geometry().set_normal(normalize(up));
}
// skin, cloth, hair, shoes, eyes and knitting (tools/people.py). uv0: side and height on the resting body
[[visible]] void personSurface(realitykit::surface_parameters p) {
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
    s.back = mix(0.13, 0.42, lampsOf(hourOf(p))) * (1.0 - 0.5 * s.sky); // at night the lamps of the street stand for more of it
    finish(p, s, hourOf(p));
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
    finish(p, s, hourOf(p));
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
    finish(p, s, hourOf(p));
}
// ---- the sky: a photograph, brighter than the screen where the sun is. On a course it is the baked afternoon
// as it always was; in the roaming the same clouds dim and cool through twilight, the last light stands where the
// sun set (or the first where it rises), stars come out between the clouds, and the sun and a thin moon are drawn
// where they really are. The photograph's own sun is held down in the roaming, so there are never two.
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
    if (placeOf(look) == 0.0) c = min(c, float3(1.3)); // the roaming: the photograph's sun gives way to the real one below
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
    float star = smoothstep(0.985, 1.0, chance(floor(q))) * (1.0 - smoothstep(0.05, 0.32, length(fract(q) - 0.5))) * (0.3 + 0.7 * chance(floor(q) + 4.0));
    c += star * (1.0 - cloud) * smoothstep(6.0, 22.0, up) * 0.55 * darkness;
    p.surface().set_emissive_color(half3(mix(c, mix(DUSK, HAZE, daylight), (1.0 - smoothstep(0.4, 5.0, up)) * 0.75)));
}

// the eyes are balls in the skin of the head; `o` is the way from the middle of the ball
static Skin eye(float3 rest, float3 iris) {
    float side = sign(rest.x), turn = side * 0.24;
    float3 d = normalize(rest - float3(side * 0.18, 2.965, -2.33));
    float3 o = float3(d.x * cos(turn) + d.z * sin(turn), d.y, d.z * cos(turn) - d.x * sin(turn));
    float2 q = o.xy / max(0.35, -o.z);
    float r = length(q), a = atan2(q.y, q.x);
    float lines = chance(float2(floor(a * 26.0), 1.0)) * 0.5 + chance(float2(floor(a * 57.0), 2.0)) * 0.5;
    float3 c = mix(iris * 1.25, iris * float3(0.62, 0.8, 0.7), smoothstep(0.2, 0.75, r)) * (0.72 + 0.5 * lines);
    c = mix(c, float3(0.78, 0.62, 0.2), (1.0 - smoothstep(0.28, 0.5, r)) * 0.55) * mix(0.75, 1.15, (1.0 - smoothstep(-0.5, 0.5, q.y)));
    c *= smoothstep(0.9, 1.14, length(q / float2(0.17, 0.5))) * 0.985 + 0.015; // in the sun the pupil is a slit
    c = mix(c, float3(0.10, 0.055, 0.03), smoothstep(0.86, 1.12, r) * 0.85);
    if (o.z > -0.05) c = float3(0.08, 0.045, 0.03);
    Skin s;
    s.color = c;
    s.rough = 0.08;
    s.smooth = true;
    s.glow = c * 0.22 + (1.0 - smoothstep(0.11, 0.17, length(q - float2(0.2, 0.27)))) * 0.8;
    return s;
}

// ---- the cat. The points come from Fur.metal: uv0 and uv1.x are the place on the resting body, uv1.y the height in the fur
[[visible]] void furSurface(realitykit::surface_parameters p) {
    float4 coat = p.geometry().color();
    float3 rest = float3(p.geometry().uv0(), p.geometry().uv1().x);
    float h = p.geometry().uv1().y, fur = coat.a;
    float3 c = coat.rgb;
    c = c * c * (c * 0.305306 + 0.682171) + c * 0.012523;
    if (h < -0.5) { finish(p, eye(rest, c)); return; }
    const float FINE = 46.0; // hairs in a decimetre
    float3 q = rest * FINE, cell = floor(q);
    if (h > 0.0) { // most dots of a layer are the air between hairs, so the cheapest question comes first
        if (fur < 0.06) { discard_fragment(); return; }
        float along = h / (0.55 + 0.45 * chance(cell + 19.7));
        if (along > 1.0) { discard_fragment(); return; }
        float3 jitter = float3(chance(cell + 7.1), chance(cell + 3.7), chance(cell + 11.3)) - 0.5;
        if (length(fract(q) - 0.5 - jitter * 0.45) > mix(0.68, 0.2, along)) { discard_fragment(); return; }
    }
    float deep = mix(1.0, mix(0.42, 1.18, h), smoothstep(0.02, 0.3, fur)); // darker near the skin
    Skin s;
    s.color = c * (0.8 + 0.4 * chance(cell)) * (0.9 + 0.2 * chance(floor(q * 2.7))) * deep;
    s.rough = mix(0.46, 0.72, smoothstep(0.0, 0.08, fur));
    s.sky = mix(0.55, 1.0, h);
    s.back = mix(0.16, 0.05, lamps(p)); // at night a real lamp light falls on the cat; the uniform wash steps back
    s.smooth = true;
    float edge = cube(1.0 - saturate(dot(p.geometry().normal(), p.geometry().view_direction())));
    s.glow = s.color * edge * smoothstep(0.02, 0.2, fur) * float3(0.5, 0.4, 0.3); // the light catches the tips
    finish(p, s);
}

// the shade under the belly, which the sky's light cannot reach
[[visible]] void shadeSurface(realitykit::surface_parameters p) {
    float d = length(p.geometry().model_position().xz * float2(1.0, 0.62)) / 0.13;
    p.surface().set_emissive_color(half3(0));
    p.surface().set_opacity(half(0.55 * pow(saturate(1.0 - d), 1.6)));
}
