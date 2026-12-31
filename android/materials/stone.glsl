// Stone: walls, roofs, tiles, from stone() in Surfaces.metal. The picture is seen
// again, much smaller, close to the eye: a cat looks at it from a hand away.
// A sampler cannot be handed to a function in a Filament material, and each stone
// names its pictures after the files in ios/Data, so the material says which they
// are before including this:
//     #define STONE_BASE materialParams_block
//     #define STONE_NORMAL materialParams_block_n
//     #include "stone.glsl"
// The base picture is sRGB colour, the normal raw numbers; both repeat, linear,
// anisotropy 8 (the Metal's tiled sampler). On the low level plan 2.4 leaves out
// the second look (the close branch) first.

Skin stone(float bump, float upright, float fine) {
    highp vec2 uv = getUV0();
    highp vec3 at = getUserWorldPosition();
    // smoothstep(9.0, 1.5, far) in the Metal; GLSL smoothstep wants its edges in order
    float close = (1.0 - smoothstep(1.5, 9.0, length(getWorldPosition() - getWorldCameraPosition()))) * fine;
    vec3 c = texture(STONE_BASE, uv).rgb;
    vec3 n = bumpFrom(texture(STONE_NORMAL, uv).rgb, bump);
    if (close > 0.0) {
        highp vec2 w = uv * 5.3 + 0.37;
        vec3 d = texture(STONE_BASE, w).rgb;
        c *= mix(1.0, 0.45 + dot(d, vec3(0.36)), close * 0.6);
        n += vec3(texture(STONE_NORMAL, w).xy * 2.0 - 1.0, 0.0) * close * 0.45;
    }
    Skin s = lit(weather(c * tint(), at, upright));
    s.bump = n;
    return s;
}
