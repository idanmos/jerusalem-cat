// Weather on stone: large patches, and dark streaks where the rain runs down.
// From weather() in Surfaces.metal. Its clouds come from a picture (ios/Data/clouds.png,
// raw numbers, repeat, linear, no anisotropy: the Metal's soft sampler), the same noise
// as chance() worked out ahead: most of the screen is stone, and this runs for every
// dot of it. Four reads of it here; on the low level plan 2.4 leaves out two of them.
// Only for materials that declare the clouds sampler.

vec3 weather(vec3 c, highp vec3 at, float upright) {
    highp vec2 q = at.xz + at.y * vec2(0.31, 0.17);
    highp float col = at.x + at.z;
    float streak = smoothstep(0.45, 0.95, texture(materialParams_clouds, vec2(col * 2.6, at.y * 0.22) / 64.0).r)
                 * smoothstep(0.3, 0.75, texture(materialParams_clouds, vec2(col * 0.35, at.y * 0.5 + 9.0) / 64.0).r);
    c *= (0.80 + 0.34 * texture(materialParams_clouds, q * 0.13 / 64.0).g)
       * (0.90 + 0.18 * texture(materialParams_clouds, (q * 0.9 + 4.0) / 64.0).g);
    c *= mix(vec3(1.0), vec3(0.66, 0.58, 0.50), streak * upright * 0.62);
    return mix(c, c * vec3(1.05, 0.97, 0.86),
               smoothstep(0.35, 0.75, texture(materialParams_clouds, (q * 0.31 + 20.0) / 64.0).g));
}
