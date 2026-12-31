// The baked light as most surfaces take it, from lit() and tint() in Surfaces.metal.
// Only for materials that require color and uv1: getColor() and getUV1() do not
// exist in the others, which is why this is not part of finish.glsl.

vec3 tint() { vec3 c = getColor().rgb; return c * c; }  // stored as a square root

Skin lit(vec3 color) {
    Skin s = makeSkin(color);
    s.sky = getColor().a;   // how much of the sky the point sees
    s.back = getUV1().x;    // light from the walls around
    return s;
}
