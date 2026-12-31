// The baked light, ported from finish() in ios/JerusalemCat/Surfaces.metal (plan step 2.3).
// Included by every material that ends in finish(); it names no sampler and no material
// parameter, so it can go into any of them. The look is passed in: it is the
// custom_parameter of the Metal (x light from the walls, y sky, z haze,
// w 0 a place to roam in, 1 a course, 2 a course in the evening).
//
// How the points carry the light (tools/bake.cpp): color.rgb is the tint kept as a
// square root (see tint() in lit.glsl), color.a is how much of the sky the point sees,
// uv1.x is the light that comes back from the walls around. A facade means something
// else by uv1 and color.a and fixes the two lights itself (facade.mat).

const vec3 SUN = vec3(-0.573, 0.454, 0.683);  // towards the sun: a winter afternoon
const vec3 WARM = vec3(1.75, 1.36, 0.95);     // the colour of light that comes back from stone
const vec3 HAZE = vec3(0.63, 0.60, 0.56);
const float CUT = 0.42;                       // what is less solid than this is not there (leaf, feather)
const vec3 GLOW = vec3(0.80, 0.40, 0.18);
const vec3 DUSK = vec3(0.020, 0.027, 0.050);  // the far end of an evening

float chance(highp vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float chance(highp vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float noise(highp vec2 p) {
    highp vec2 i = floor(p), f = p - i;
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(chance(i), chance(i + vec2(1.0, 0.0)), f.x),
               mix(chance(i + vec2(0.0, 1.0)), chance(i + vec2(1.0, 1.0)), f.x), f.y);
}
float cube(float x) { return x * x * x; }
float fifth(float x) { float q = x * x; return q * q * x; }

// What a surface is made of, before the light. The Metal gives the fields defaults;
// GLSL cannot, so makeSkin() below is the default Skin. plainNormal is the Metal's
// smooth (a reserved word in GLSL): no picture of bumps. alpha is not in the Metal
// Skin: there leaf and feather discard under CUT, here the masked blending does it
// from baseColor.a, so they carry the picture's alpha through finish().
struct Skin {
    vec3 color;
    vec3 bump;
    float rough;
    float metal;
    float sky;        // how much of the sky it sees
    float back;       // light from the walls around
    vec3 glow;
    bool plainNormal;
    float alpha;
};

Skin makeSkin(vec3 color) {
    Skin s;
    s.color = color;
    s.bump = vec3(0.0, 0.0, 1.0);
    s.rough = 0.9;
    s.metal = 0.0;
    s.sky = 1.0;
    s.back = 0.0;
    s.glow = vec3(0.0);
    s.plainNormal = false;
    s.alpha = 1.0;
    return s;
}

float day(vec4 look) { return look.w > 1.5 ? 0.0 : 1.0; }

vec3 bumpFrom(vec3 c, float strength) {
    vec3 n = c * 2.0 - 1.0;
    return vec3(n.xy * strength, max(n.z, 0.2));
}

#ifndef FINISH_CONSTANTS_ONLY
// Everything ends here: the haze, the emission, the roughness. prepareMaterial() is
// called in here, after the normal is set and before the rest, as Filament asks; a
// material that calls finish() must not call it again.
void finish(inout MaterialInputs material, Skin s, vec4 look) {
    // Both of these are in Filament's camera-shifted world, so their difference is
    // the true distance to the eye, which is all the haze wants.
    highp float dist = length(getWorldPosition() - getWorldCameraPosition());
    float haze = (1.0 - exp(-pow(max(dist - 12.0, 0.0) / 2600.0, 1.15))) * look.z;
    float toSun = fifth(max(dot(-getWorldViewVector(), SUN), 0.0));
    vec3 light = s.color * WARM * s.back * look.x + s.glow;
    if (!s.plainNormal) material.normal = normalize(s.bump);
    prepareMaterial(material);
    material.baseColor = vec4(clamp(s.color, 0.0, 1.0) * (1.0 - haze), s.alpha);
    // Emissive alpha is the exposure weight: at 0 the emissive is not multiplied by
    // the camera exposure, so the bounce, the glow and the haze land in the same
    // units the Metal wrote them in, whatever sun and exposure Picture settles on.
    // At 1 they would be in nits against a sun of tens of thousands and vanish.
    material.emissive = vec4(light * (1.0 - haze)
        + (look.w > 1.5 ? DUSK : HAZE + GLOW * toSun * 0.16) * haze, 0.0);
    material.roughness = s.rough;
    material.metallic = s.metal;
    material.ambientOcclusion = clamp(s.sky * look.y, 0.0, 1.0);
    material.reflectance = 0.5;  // set_specular(0.5) in the Metal
}
#endif
